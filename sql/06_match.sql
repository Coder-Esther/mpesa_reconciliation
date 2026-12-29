-- Match M-Pesa sales to customer payments, strongest evidence first.
--
--   Step 0  find and correct shop clocks that are wrong
--   Step 1  exact code
--   Step 2  repaired code (one typing slip), only if amount, till and time agree
--   Step 3  no code: same till, same amount, close in time
--
-- Once a sale or payment is used, later steps cannot use it again. Anything
-- unclear goes to review_list and is not matched.
--
-- Confidence
--   High    the typed code, amount and till all agree
--   Medium  one of them is wrong or missing, and everything else agrees

-- After the clock is corrected, exact-code payments arrive from 150 seconds
-- before to 60 seconds after the sale, apart from delayed confirmations (the
-- longest took 1 h 49 min). These limits leave a little room.
set variable normal_gap_seconds = 180;
set variable longest_delay_seconds = 3 * 60 * 60;

create or replace temp view payments as
select * from statement where transaction_type = 'Customer payment';


-- STEP 0: SHOP CLOCKS ---------------------------------------------------------
-- An exact code tells us which payment belongs to a sale without using time.
-- So on each day we can compare the shop's clock with the provider's clock.
-- One late payment cannot move a median, but a wrong clock moves the whole day.
create or replace table shop_clock as
select
    s.branch_id,
    s.sale_time::date as sale_date,
    count(*) as sales_compared,
    median(epoch(p.completed_at) - epoch(s.sale_time)) as median_gap_seconds,
    -- Correct only gaps over 15 minutes with at least 10 sales as evidence,
    -- rounded to the nearest quarter of an hour.
    case
        when count(*) >= 10 and abs(median_gap_seconds) > 900
            then (round(median_gap_seconds / 900) * 900)::int
        else 0
    end as correction_seconds
from sales s
join payments p on p.transaction_code = s.mpesa_code and p.paid_in = s.amount
group by s.branch_id, s.sale_time::date;

-- One row per sale, for all payment methods, with the time we can trust.
create or replace table sale_times as
select
    s.receipt_no,
    s.sale_time + to_seconds(coalesce(c.correction_seconds, 0)) as corrected_time,
    coalesce(c.correction_seconds, 0) as correction_seconds
from sales s
left join shop_clock c on c.branch_id = s.branch_id and c.sale_date = s.sale_time::date;

create or replace temp view mpesa_sales as
select s.*, t.corrected_time
from sales s
join sale_times t on t.receipt_no = s.receipt_no
where s.payment_method = 'M-Pesa';


-- RESULT TABLES ---------------------------------------------------------------
-- payment_share is the part of the payment that belongs to this receipt.
create or replace table matches (
    receipt_no varchar primary key,
    transaction_code varchar not null,
    step integer not null,
    method varchar not null,
    confidence varchar not null check (confidence in ('High', 'Medium')),
    sale_amount decimal(12, 2) not null,
    payment_share decimal(12, 2) not null,
    same_till boolean not null,
    gap_seconds bigint not null
);

create or replace table review_list (
    receipt_no varchar not null,
    transaction_code varchar not null,
    step integer not null,
    reason varchar not null,
    gap_seconds bigint not null,
    primary key (receipt_no, transaction_code)
);


-- STEP 1: EXACT CODE ----------------------------------------------------------
create or replace temp table code_links as
with linked as (
    select
        s.receipt_no, s.amount, p.transaction_code, p.paid_in,
        s.till_number = p.till_number as same_till,
        epoch(p.completed_at)::bigint - epoch(s.corrected_time)::bigint as gap_seconds,
        count(*) over (partition by p.transaction_code) as receipts_on_code,
        sum(s.amount) over (partition by p.transaction_code) as total_of_receipts
    from mpesa_sales s
    join payments p on p.transaction_code = s.mpesa_code
),
tested as (
    select
        *,
        -- Could this receipt, by itself, be the one that was paid?
        count(*) filter (amount = paid_in and abs(gap_seconds) <= getvariable('normal_gap_seconds'))
            over (partition by transaction_code) as receipts_that_fit,
        amount = paid_in and abs(gap_seconds) <= getvariable('normal_gap_seconds') as this_one_fits,
        -- Timing is judged from the first receipt on the code. When one payment
        -- covers two receipts, the second is printed a little later.
        max(gap_seconds) over (partition by transaction_code) as first_receipt_gap
    from linked
)
select
    *,
    case
        when first_receipt_gap >= -getvariable('normal_gap_seconds') and receipts_on_code = 1 then 'one receipt'
        when first_receipt_gap >= -getvariable('normal_gap_seconds') and receipts_on_code = 2 and total_of_receipts = paid_in then 'two receipts'
        when receipts_on_code = 1 then 'review: payment came long before the sale'
        when receipts_that_fit = 1 and this_one_fits then 'one receipt'
        when receipts_that_fit = 1 then 'code already used'
        else 'review: code is on several receipts and it is unclear which was paid'
    end as decision
from tested;

insert into matches
select
    receipt_no, transaction_code, 1,
    if(decision = 'two receipts', 'Exact code, one payment for two receipts', 'Exact code'),
    if(same_till and (amount = paid_in or decision = 'two receipts'), 'High', 'Medium'),
    amount,
    if(decision = 'two receipts', amount, paid_in),
    same_till, gap_seconds
from code_links
where decision in ('one receipt', 'two receipts');

insert into review_list
select receipt_no, transaction_code, 1, decision.replace('review: ', ''), gap_seconds
from code_links
where decision like 'review%';

-- What is still free to use. These are views, so they shrink after each step.
create or replace temp view free_sales as
select * from mpesa_sales
where receipt_no not in (select receipt_no from matches)
  and receipt_no not in (select receipt_no from review_list);

create or replace temp view free_payments as
select * from payments
where transaction_code not in (select transaction_code from matches)
  and transaction_code not in (select transaction_code from review_list);


-- STEP 2: REPAIRED CODE -------------------------------------------------------
-- damerau_levenshtein counts the typing slips between two codes: a character
-- missed, added or wrong, or two neighbours swapped. We allow one slip.
create or replace temp table repair_candidates as
select
    s.receipt_no, s.amount, p.transaction_code, p.paid_in,
    s.till_number = p.till_number as same_till,
    epoch(p.completed_at)::bigint - epoch(s.corrected_time)::bigint as gap_seconds,
    count(*) over (partition by s.receipt_no) as payments_for_sale,
    count(*) over (partition by p.transaction_code) as sales_for_payment
from free_sales s
join free_payments p on damerau_levenshtein(s.mpesa_code, p.transaction_code) = 1;

insert into matches
select receipt_no, transaction_code, 2, 'Repaired code', 'Medium', amount, paid_in, same_till, gap_seconds
from repair_candidates
where payments_for_sale = 1 and sales_for_payment = 1
  and amount = paid_in and same_till
  and abs(gap_seconds) <= getvariable('normal_gap_seconds');

insert into review_list
select receipt_no, transaction_code, 2, 'code is one slip away, but something else disagrees', gap_seconds
from repair_candidates
where receipt_no not in (select receipt_no from matches)
  and transaction_code not in (select transaction_code from matches);


-- STEP 3: TILL, AMOUNT AND TIME -----------------------------------------------
-- Matched only if the sale has no code, and each side has exactly one candidate.
-- If the cashier typed a different code, a time match would contradict it, so
-- that goes to review. Voided sales are left out: no payment is expected.
create or replace temp table time_candidates as
select
    s.receipt_no, s.amount, s.code_status, p.transaction_code, p.paid_in,
    epoch(p.completed_at)::bigint - epoch(s.corrected_time)::bigint as gap_seconds,
    count(*) over (partition by s.receipt_no) as payments_for_sale,
    count(*) over (partition by p.transaction_code) as sales_for_payment
from free_sales s
join free_payments p on p.till_number = s.till_number and p.paid_in = s.amount
where not s.is_voided
  and epoch(p.completed_at) - epoch(s.corrected_time)
      between -getvariable('normal_gap_seconds') and getvariable('longest_delay_seconds');

insert into matches
select receipt_no, transaction_code, 3, 'Till, amount and time', 'Medium', amount, paid_in, true, gap_seconds
from time_candidates
where payments_for_sale = 1 and sales_for_payment = 1
  and code_status = 'missing'
  and gap_seconds <= getvariable('normal_gap_seconds');

insert into review_list
select
    receipt_no, transaction_code, 3,
    case
        when payments_for_sale > 1 or sales_for_payment > 1 then 'more than one possible pair'
        when code_status <> 'missing' then 'till, amount and time agree, but the typed code is different'
        else 'till and amount agree, but the payment came late'
    end,
    gap_seconds
from time_candidates
where receipt_no not in (select receipt_no from matches)
  and transaction_code not in (select transaction_code from matches);


-- FINAL STATUS: one row for every M-Pesa sale and every payment ---------------
create or replace table sale_status as
select
    s.receipt_no, s.branch_id, s.cashier_id, s.is_voided, s.amount, s.mpesa_code,
    case
        when m.receipt_no is not null then 'Matched'
        when s.receipt_no in (select receipt_no from review_list) then 'Review'
        else 'Unmatched'
    end as status,
    case
        when m.receipt_no is not null then m.method
        when s.receipt_no in (select receipt_no from review_list) then 'On the review list'
        when s.receipt_no in (select receipt_no from code_links where decision = 'code already used') then 'Code already used on another receipt'
        when s.mpesa_code is null and s.is_voided then 'Voided with no code, no payment expected'
        when s.mpesa_code is null then 'No code and no payment found'
        else 'Code is not on the statement'
    end as detail
from mpesa_sales s
left join matches m on m.receipt_no = s.receipt_no;

create or replace table payment_status as
select
    p.transaction_code, p.completed_at, p.till_number, p.customer_ref, p.paid_in,
    case
        when p.transaction_code in (select transaction_code from matches) then 'Matched'
        when p.transaction_code in (select transaction_code from review_list) then 'Review'
        else 'Unmatched'
    end as status
from payments p;
