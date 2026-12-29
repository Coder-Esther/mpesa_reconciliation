-- Check the matching, then report it.

-- src/match_sales.py stops with an error if any problem_count is not 0.
create or replace table matching_checks as
select 'M-Pesa sales lost or repeated' as check_name,
    abs((select count(*) from sale_status) - (select count(*) from sales where payment_method = 'M-Pesa')) as problem_count
union all
select 'KES of M-Pesa sales changed',
    ((select sum(amount) from sale_status) <> (select sum(amount) from sales where payment_method = 'M-Pesa'))::int
union all
select 'Payments lost or repeated',
    abs((select count(*) from payment_status) - (select count(*) from statement where transaction_type = 'Customer payment'))
union all
select 'KES of payments changed',
    ((select sum(paid_in) from payment_status) <> (select sum(paid_in) from statement where transaction_type = 'Customer payment'))::int
union all
select 'Matched payments whose shares do not add up to the payment', count(*)
from (
    select m.transaction_code
    from matches m
    join statement p on p.transaction_code = m.transaction_code
    group by m.transaction_code, p.paid_in
    having sum(m.payment_share) <> p.paid_in or count(*) > 2
)
union all
select 'Receipts or payments both matched and on the review list',
    (select count(*) from review_list where receipt_no in (select receipt_no from matches))
    + (select count(*) from review_list where transaction_code in (select transaction_code from matches))
union all
select 'Corrected sale times still outside opening hours', count(*)
from sale_times
where corrected_time::time < '08:00:00' or corrected_time::time >= '21:00:00';

-- title: Step 0: shop clocks that were wrong
-- note: Every other shop and day had a median gap under 15 minutes. median_gap_seconds is payment time minus sale time, so a positive number means the shop clock was slow.
select branch_id, branch_name, sale_date::varchar as sale_date, sales_compared, median_gap_seconds::int as median_gap_seconds, correction_seconds
from shop_clock join branches using (branch_id)
where correction_seconds <> 0
order by branch_id, sale_date;

-- title: Matches by step
-- note: difference_kes is sales minus payments. It is not zero in step 1 because some exact codes have a different amount.
select step, method, confidence, count(*) as receipts, count(distinct transaction_code) as payments, sum(sale_amount) as sales_kes, sum(payment_share) as payments_kes, sum(sale_amount - payment_share) as difference_kes
from matches
group by all
order by step, method, confidence;

-- title: Matched, but something disagrees
-- note: The code shows which payment it is, but the amount or till needs explaining. These become exceptions in stage 6.
select 'Sale is more than the payment' as problem, count(*) as receipts, sum(sale_amount - payment_share) as sales_minus_payments_kes from matches where sale_amount > payment_share
union all
select 'Sale is less than the payment', count(*), sum(sale_amount - payment_share) from matches where sale_amount < payment_share
union all
select 'Paid into another shop''s till', count(*), sum(sale_amount - payment_share) from matches where not same_till;

-- title: Every M-Pesa sale accounted for
select is_voided, status, detail, count(*) as receipts, sum(amount) as sales_kes
from sale_status
group by all
order by is_voided, status, receipts desc;

-- title: Every customer payment accounted for
select status, count(*) as payments, sum(paid_in) as payments_kes
from payment_status
group by status
order by payments desc;

-- title: Review list
select r.reason, r.receipt_no, s.branch_id, s.cashier_id, s.amount as sale_amount, r.transaction_code, p.paid_in, r.gap_seconds
from review_list r
join sales s on s.receipt_no = r.receipt_no
join statement p on p.transaction_code = r.transaction_code
order by r.transaction_code, r.receipt_no;

-- title: How reliable is matching by till, amount and time?
-- note: A test on High confidence sales with one receipt, where the code already tells us the right payment. We ignore the code, search all payments with the step 3 rule, and see whether it finds the same payment.
with known as (
    select m.receipt_no, m.transaction_code, s.till_number, s.amount, t.corrected_time
    from matches m
    join sales s on s.receipt_no = m.receipt_no
    join sale_times t on t.receipt_no = m.receipt_no
    where m.confidence = 'High' and m.method = 'Exact code'
),
found as (
    select
        k.receipt_no,
        count(p.transaction_code) as candidates,
        coalesce(bool_or(p.transaction_code = k.transaction_code), false) as right_one_found
    from known k
    left join statement p
        on p.transaction_type = 'Customer payment'
        and p.till_number = k.till_number
        and p.paid_in = k.amount
        and abs(epoch(p.completed_at) - epoch(k.corrected_time)) <= getvariable('normal_gap_seconds')
    group by k.receipt_no
)
select
    case
        when candidates = 1 and right_one_found then 'One candidate, right payment'
        when candidates = 1 then 'One candidate, wrong payment'
        when candidates > 1 then 'Several candidates, so sent to review'
        else 'No candidate, so left unmatched'
    end as result,
    count(*) as sales,
    round(100.0 * count(*) / sum(count(*)) over (), 2) as percent
from found
group by result
order by sales desc;

-- title: Could a repaired code belong to another payment?
-- note: For each repaired sale we count how many codes on the whole statement, used or not, are one slip away. One means there was no other choice.
-- damerau_levenshtein is slow over millions of pairs, so rule most out cheaply
-- first: one slip always leaves the first four or the last four characters intact.
with similar_codes as materialized (
    select m.receipt_no, s.mpesa_code, p.transaction_code
    from matches m
    join sales s on s.receipt_no = m.receipt_no
    join statement p
        on left(p.transaction_code, 4) = left(s.mpesa_code, 4)
        or right(p.transaction_code, 4) = right(s.mpesa_code, 4)
    where m.step = 2
),
close_codes as (
    select receipt_no, count(*) as codes_one_slip_away
    from similar_codes
    where damerau_levenshtein(mpesa_code, transaction_code) = 1
    group by receipt_no
)
select codes_one_slip_away, count(*) as repaired_sales
from close_codes
group by codes_one_slip_away
order by codes_one_slip_away;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from matching_checks;
