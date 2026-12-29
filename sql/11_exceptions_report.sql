-- Check the exceptions, then report them.

-- Exceptions and bridges are built by different queries, so they should agree.
create or replace temp view tie_out as
with expected as (
    select * from (values
        ('Code not on the statement', 1, 2, -1),
        ('Code already used on another receipt', 1, 3, -1),
        ('Sale amount is more than the payment', 1, 7, -1),
        ('Sale amount is less than the payment', 1, 8, 1),
        ('Paid into another shop''s till', 1, 9, -1),
        ('No code and no payment found', 1, 4, -1),
        ('Payments for voided sales (two types)', 1, 11, 1),
        ('Payments with no M-Pesa sale (three types)', 1, 12, 1),
        ('Money in transit to the bank', 2, 2, -1),
        ('Withdrawal not received by the bank', 2, 3, -1),
        ('Bank received less than was withdrawn', 2, 4, -1),
        ('Bank received more than was withdrawn', 2, 5, 1),
        ('Bank deposit with no withdrawal', 2, 6, 1),
        ('Payments reversed (all types)', 3, 4, -1)
    ) as v(exception_type, bridge, line_no, sign)
),
listed as (
    select
        case
            when exception_type in ('Possible double payment', 'M-Pesa sale recorded as cash', 'Payment with no sale recorded') then 'Payments with no M-Pesa sale (three types)'
            when exception_type in ('Payment for a voided sale', 'Voided sale, payment returned') then 'Payments for voided sales (two types)'
            when exception_type in ('Payment reversed after a completed sale', 'Reversal with no completed sale') then 'Payments reversed (all types)'
            else exception_type
        end as exception_type,
        branch_id, value_kes
    from exceptions
    union all
    -- Reversals of voided sales are normal, and are listed under the sale.
    select 'Payments reversed (all types)', r.branch_id, r.withdrawn
    from statement r
    join exceptions e on e.exception_type = 'Voided sale, payment returned' and e.transaction_code = r.original_code
    where r.transaction_type = 'Reversal'
),
actual as (
    select exception_type, branch_id, count(*) as items, sum(value_kes) as value_kes
    from listed
    group by all
)
select
    e.exception_type, e.bridge, b.branch_id,
    coalesce(a.items, 0) as exception_items, coalesce(l.items, 0) as bridge_items,
    coalesce(a.value_kes, 0) as exceptions_kes, coalesce(l.amount_kes * e.sign, 0) as bridge_kes
from expected e
cross join branches b
left join actual a on a.exception_type = e.exception_type and a.branch_id = b.branch_id
left join bridge_lines l on l.bridge = e.bridge and l.line_no = e.line_no and l.till_number = b.till_number;

-- src/find_exceptions.py stops with an error if any problem_count is not 0.
create or replace table exception_checks as
select 'Shops where exceptions and bridges disagree' as check_name,
    count(*) as problem_count
from tie_out where exception_items <> bridge_items or exceptions_kes <> bridge_kes
union all
select 'Unmatched or review sales with no exception', count(*)
from sale_status s
where s.status <> 'Matched'
  and s.receipt_no not in (select receipt_no from exceptions where receipt_no is not null)
  and not exists (
      select 1 from exceptions e
      where e.exception_type = 'Same code on two receipts, unclear which was paid' and e.transaction_code = s.mpesa_code
  )
union all
select 'Unmatched or review payments with no exception', count(*)
from payment_status p
where p.status <> 'Matched'
  and p.transaction_code not in (select transaction_code from exceptions where transaction_code is not null)
  and p.transaction_code not in (select transaction_code from review_list where receipt_no in (select receipt_no from exceptions where receipt_no is not null))
union all
select 'Exceptions with no evidence or a negative value', count(*)
from exceptions where coalesce(evidence, '') = '' or value_kes < 0
union all
select 'Exceptions lost or repeated when the final table was built',
    abs((select count(*) from exceptions) - (select count(*) from found));

-- title: Exceptions by type
-- note: Do not add the KES values into one total. money_effect shows why: they are different kinds of money, and one sale can appear under two types.
select e.group_name, e.exception_type, count(*) as items, sum(e.value_kes) as value_kes, e.money_effect
from exceptions e
join exception_types t on t.exception_type = e.exception_type
group by all
order by any_value(t.type_no);

-- title: Needs investigating: patterns and one-offs
-- note: A pattern is a reason to ask questions. It is not proof of wrongdoing by any cashier or customer.
select
    exception_type,
    pattern,
    string_agg(distinct branch_name, ', ' order by branch_name) as shops,
    count(*) as items, sum(value_kes) as value_kes,
    min(event_time)::date::varchar as first_date, max(event_time)::date::varchar as last_date
from exceptions e
where group_name = 'Needs investigating'
group by all
order by items desc, value_kes desc;

-- title: What to do next
select group_name, exception_type, next_step
from exception_types
where next_step not like 'None%'
order by type_no;

-- title: How strong is the evidence for "recorded as cash"?
-- note: Is it just chance that a payment sits beside a cash sale with the same till and amount within three minutes? We compare payments with no M-Pesa sale (double payments left out) with payments that already have one, where any such cash sale is a coincidence.
with tested as (
    select
        p.transaction_code, p.status,
        exists (
            select 1 from sale_facts s
            where s.payment_method = 'Cash' and s.till_number = p.till_number and s.amount = p.paid_in
              and abs(epoch(p.completed_at) - epoch(s.corrected_time)) <= getvariable('normal_gap_seconds')
        ) as has_cash_sale
    from payment_status p
    where p.status <> 'Review'
      and p.transaction_code not in (select transaction_code from double_payments)
)
select if(status = 'Matched', 'Payments that have an M-Pesa sale', 'Payments with no M-Pesa sale') as payments, count(*) as tested, count(*) filter (has_cash_sale) as beside_a_cash_sale, round(100.0 * count(*) filter (has_cash_sale) / count(*), 2) as percent
from tested
group by status
order by status;

-- title: Exceptions agree with the bridges
-- note: These two totals come from different queries. They are compared shop by shop, and shown here in total.
select exception_type, bridge, sum(exception_items)::int as exception_items, sum(bridge_items)::int as bridge_items, sum(exceptions_kes) as exceptions_kes, sum(bridge_kes) as bridge_kes
from tie_out
group by all
order by bridge, exception_type;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from exception_checks;
