-- What is new since the last daily check? src/daily_check.py loads the last
-- check's exceptions into previous_exceptions (empty the first time).
--
-- New means "not in the last list", not "dated today". A withdrawal that never
-- arrived is dated the day it left the till, but is only known a day later.
-- An exception is recognised by its type and reference, because exception_id
-- can change from day to day.

create or replace temp table compared as
select
    coalesce(e.group_name, p.group_name) as group_name,
    coalesce(e.exception_type, p.exception_type) as exception_type,
    coalesce(e.reference, p.reference) as reference,
    case when p.reference is null then 'New' when e.reference is null then 'Cleared' else 'Still open' end as change,
    coalesce(e.value_kes, p.value_kes::decimal(12, 2)) as value_kes
from exceptions e
full join previous_exceptions p on p.exception_type = e.exception_type and p.reference = e.reference;

create or replace table exceptions_to_save as
select c.change, e.*
from exceptions e
join compared c on c.exception_type = e.exception_type and c.reference = e.reference and c.change <> 'Cleared'
order by e.exception_id;

create or replace temp view file_dates as
select 'pos_sales.csv' as file, count(*) as rows, min(sale_time)::date as first_day, max(sale_time)::date as last_day from sales
union all select 'mpesa_statement.csv', count(*), min(completed_at)::date, max(completed_at)::date from statement
union all select 'refunds.csv', count(*), min(refund_time)::date, max(refund_time)::date from refunds
union all select 'bank_deposits.csv', count(*), min(deposit_date), max(deposit_date) from bank_deposits;

-- These do not stop the check, but they can explain odd results.
create or replace table daily_warnings as
select file || ' ends on ' || last_day || ', but the statement ends on ' || (select max(completed_at)::date from statement) || '. Is a newer file missing?' as warning
from file_dates
where file in ('pos_sales.csv', 'bank_deposits.csv') and last_day <> (select max(completed_at)::date from statement)
union all
select b.branch_name || ' has customer payments on ' || p.last_day || ' but no sales. Is that shop''s sales export missing?'
from (select branch_id, max(completed_at)::date as last_day from statement where transaction_type = 'Customer payment' group by branch_id) p
join branches b on b.branch_id = p.branch_id
where p.last_day = (select max(completed_at)::date from statement)
  and not exists (select 1 from sales s where s.branch_id = p.branch_id and s.sale_time::date = p.last_day)
union all
select check_name || ': ' || problem_count from cleaning_checks where check_name = 'Cash or card sales that have an M-Pesa code' and problem_count <> 0
union all
select check_name || ': ' || problem_count || '. A shop clock may be wrong.' from matching_checks where check_name = 'Corrected sale times still outside opening hours' and problem_count <> 0;

create or replace table daily_checks as
select 'Exceptions lost or repeated when compared with the last check' as check_name,
    abs((select count(*) from exceptions_to_save) - (select count(*) from exceptions)) as problem_count;

-- title: Warnings
select * from daily_warnings order by warning;

-- title: Summary
-- note: Do not add the KES values into one total. money_effect shows why: they are different kinds of money, and one sale can appear under two types.
select
    c.group_name, c.exception_type,
    count(*) filter (c.change = 'New') as new,
    coalesce(sum(c.value_kes) filter (c.change = 'New'), 0) as new_value_kes,
    count(*) filter (c.change = 'Still open') as still_open,
    count(*) filter (c.change = 'Cleared') as cleared,
    t.money_effect
from compared c
join exception_types t on t.exception_type = c.exception_type
group by c.group_name, c.exception_type, t.money_effect, t.type_no
order by t.type_no;

-- title: New items that need investigating
-- note: An item here is a question to ask, not proof that a cashier or customer did anything wrong. pattern counts every item in the files, not only the new ones.
select event_time::varchar as event_time, branch_name, exception_type, reference, cashier_id, value_kes, pattern, evidence, next_step
from exceptions_to_save
where change = 'New' and group_name = 'Needs investigating'
order by exception_type, event_time;

-- title: Do the records agree?
-- note: Each line starts at one total and must reach the other through known reasons. unexplained_kes must be 0.
select
    case bridge when 1 then 'M-Pesa sales to till payments' when 2 then 'Till withdrawals to bank deposits' else 'Opening to closing till balance' end as comparison,
    sum(start_kes) as start_kes, sum(reasons_kes) as reasons_kes, sum(end_kes) as end_kes, sum(unexplained_kes) as unexplained_kes
from bridge_unexplained
group by bridge
order by bridge;

-- title: The files
select file, rows, first_day::varchar as first_day, last_day::varchar as last_day from file_dates;
