-- Check the bridges, then report them.

-- src/reconcile.py stops with an error if any problem_count is not 0.
create or replace table reconciliation_checks as
select 'Bridges with an unexplained amount' as check_name, count(*) as problem_count
from bridge_unexplained where unexplained_kes is distinct from 0
union all
-- A bridge can add up even if a match is lost, because the sale and the payment
-- are equal. So we also check that everything marked Matched has a match.
select 'Sales or payments marked Matched with no match record, or the reverse',
    (select count(*) from (select receipt_no from sale_status where status = 'Matched') a full join matches b on b.receipt_no = a.receipt_no where a.receipt_no is null or b.receipt_no is null)
    + (select count(*) from (select transaction_code from payment_status where status = 'Matched') a full join (select distinct transaction_code from matches) b on b.transaction_code = a.transaction_code where a.transaction_code is null or b.transaction_code is null)
union all
select 'Tills missing from a bridge',
    abs((select count(*) from bridge_unexplained) - 3 * (select count(*) from branches))
union all
select 'Payments in the wrong till that do not cancel out between shops',
    (coalesce((select sum(amount_kes) from bridge_lines where bridge = 1 and line_no in (9, 10)), 0) <> 0)::int
union all
select 'Bridge 1 payments that differ from bridge 3 payments', count(*)
from bridge_lines a
join bridge_lines b on b.till_number = a.till_number and b.bridge = 3 and b.line_no = 2
where a.bridge = 1 and a.line_no = 13 and a.amount_kes <> b.amount_kes
union all
select 'Bridge 2 withdrawals that differ from bridge 3 withdrawals', count(*)
from bridge_lines a
join bridge_lines b on b.till_number = a.till_number and b.bridge = 3 and b.line_no = 6
where a.bridge = 2 and a.line_no = 1 and a.amount_kes <> -b.amount_kes
union all
select 'Bank matches lost or repeated',
    abs((select count(*) from bank_matches where withdrawn is not null) - (select count(*) from statement where transaction_type = 'Withdrawal to bank'))
    + abs((select count(*) from bank_matches where deposited is not null) - (select count(*) from bank_deposits));

-- title: Summary
-- note: Every unexplained_kes must be 0.
select
    case bridge when 1 then '1. Sales to till payments' when 2 then '2. Till to bank' else '3. Opening to closing balance' end as bridge,
    sum(start_kes) as start_kes, sum(reasons_kes) as reasons_kes, sum(end_kes) as end_kes, sum(unexplained_kes) as unexplained_kes,
    count(*) filter (unexplained_kes = 0) || ' of ' || count(*) as tills_that_add_up
from bridge_unexplained
group by all
order by bridge;

-- title: Bridge 1: sales to till payments
-- note: Read from top to bottom. Money paid into the wrong till moves between shops, so those two lines cancel out in total.
select
    line, sum(items)::int as items, sum(amount_kes) as total_kes,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-01'), 0) as nairobi_cbd,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-02'), 0) as thika,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-03'), 0) as nakuru,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-04'), 0) as kisumu,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-05'), 0) as mombasa,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-06'), 0) as eldoret
from bridge_lines
where bridge = 1
group by line_no, line
order by line_no;

-- title: Bridge 2: till to bank
-- note: Money in transit left the till on the last night and is due after the bank file ends. It is a normal timing difference, not a loss.
select
    line, sum(items)::int as items, sum(amount_kes) as total_kes,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-01'), 0) as nairobi_cbd,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-02'), 0) as thika,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-03'), 0) as nakuru,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-04'), 0) as kisumu,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-05'), 0) as mombasa,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-06'), 0) as eldoret
from bridge_lines
where bridge = 2
group by line_no, line
order by line_no;

-- title: Bridge 3: opening to closing till balance
-- note: The closing balance is read from the last row of the statement, not calculated from the lines above it.
select
    line, sum(items)::int as items, sum(amount_kes) as total_kes,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-01'), 0) as nairobi_cbd,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-02'), 0) as thika,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-03'), 0) as nakuru,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-04'), 0) as kisumu,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-05'), 0) as mombasa,
    coalesce(sum(amount_kes) filter (till_number = 'TILL-06'), 0) as eldoret
from bridge_lines
where bridge = 3
group by line_no, line
order by line_no;

-- title: Withdrawals that did not arrive in full
select status, withdrawn_on::varchar as withdrawn_on, b.branch_name, transaction_code, withdrawn, coalesce(deposited, 0) as deposited, withdrawn - coalesce(deposited, 0) as difference_kes
from bank_matches m
join branches b on b.till_number = m.till_number
where status <> 'Received in full'
order by status, withdrawn_on, b.branch_name;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from reconciliation_checks;
