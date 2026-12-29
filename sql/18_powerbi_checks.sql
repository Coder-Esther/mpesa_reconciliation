-- Check the Power BI tables, then list the numbers the dashboard should show.

-- Every key used in a number table, and whether its lookup table has it once.
create or replace temp view links as
select 'exceptions to exception_types' as link, (select count(*) from powerbi.exceptions) as rows_before, (select count(*) from powerbi.exceptions join powerbi.exception_types using (type_no)) as rows_after
union all select 'exceptions to dates', (select count(*) from powerbi.exceptions), (select count(*) from powerbi.exceptions join powerbi.dates using (date))
union all select 'exceptions to shops', (select count(*) from powerbi.exceptions), (select count(*) from powerbi.exceptions join powerbi.shops using (branch_id))
union all select 'exceptions to cashiers', (select count(*) from powerbi.exceptions), (select count(*) from powerbi.exceptions join powerbi.cashiers using (cashier_id))
union all select 'sales to dates', (select count(*) from powerbi.sales), (select count(*) from powerbi.sales join powerbi.dates using (date))
union all select 'sales to shops', (select count(*) from powerbi.sales), (select count(*) from powerbi.sales join powerbi.shops using (branch_id))
union all select 'sales to cashiers', (select count(*) from powerbi.sales), (select count(*) from powerbi.sales join powerbi.cashiers using (cashier_id))
union all select 'till_movements to dates', (select count(*) from powerbi.till_movements), (select count(*) from powerbi.till_movements join powerbi.dates using (date))
union all select 'till_movements to shops', (select count(*) from powerbi.till_movements), (select count(*) from powerbi.till_movements join powerbi.shops using (branch_id))
union all select 'reconciliation to shops', (select count(*) from powerbi.reconciliation), (select count(*) from powerbi.reconciliation join powerbi.shops using (branch_id))
union all select 'rates to shops', (select count(*) from powerbi.rates), (select count(*) from powerbi.rates join powerbi.shops using (branch_id))
union all select 'rates to cashiers', (select count(*) from powerbi.rates), (select count(*) from powerbi.rates join powerbi.cashiers using (cashier_id))
union all select 'findings to shops', (select count(*) from powerbi.findings), (select count(*) from powerbi.findings join powerbi.shops using (branch_id));

-- src/export_power_bi.py stops with an error if any problem_count is not 0.
create or replace table powerbi_checks as
select 'Links that lose or repeat rows' as check_name, count(*) as problem_count from links where rows_before <> rows_after
union all
select 'Lookup keys that are not unique',
    (select count(*) - count(distinct branch_id) from powerbi.shops)
    + (select count(*) - count(distinct cashier_id) from powerbi.cashiers)
    + (select count(*) - count(distinct date) from powerbi.dates)
    + (select count(*) - count(distinct type_no) from powerbi.exception_types)
union all
select 'Sales rows or KES that differ from the clean table',
    (((select count(*) from powerbi.sales) <> (select count(*) from sales)) or ((select sum(amount_kes) from powerbi.sales) <> (select sum(amount) from sales)))::int
union all
select 'Exception types whose rows or KES differ', count(*)
from (select exception_type, count(*) as n, sum(value_kes) as kes from exceptions group by all) a
full join (select exception_type, count(*) as n, sum(value_kes) as kes from powerbi.exceptions join powerbi.exception_types using (type_no) group by all) b using (exception_type)
where a.n is distinct from b.n or a.kes is distinct from b.kes
union all
select 'Till movements that differ from the statement',
    ((select sum(amount_kes) from powerbi.till_movements) <> (select sum(paid_in + withdrawn) from statement))::int
union all
select 'Bridge lines lost or changed',
    (((select count(*) from powerbi.reconciliation) <> (select count(*) from bridge_lines)) or ((select sum(amount_kes) from powerbi.reconciliation) <> (select sum(amount_kes) from bridge_lines)))::int
union all
select 'Rates that differ from the pattern items',
    (((select sum(chances) from powerbi.rates) <> (select count(*) from pattern_items)) or ((select sum(items) from powerbi.rates) <> (select count(*) filter (happened) from pattern_items)))::int;

-- title: The links are safe
-- note: rows_after must equal rows_before. If a lookup key were missing or repeated, Power BI's totals would be wrong.
select * from links;

-- title: Numbers to check: summary and exceptions
-- note: With no slicers selected. These come from SQL on the stage 3 to 6 tables, not from the exported files.
with numbers as (
    select 1 as place, 'M-Pesa sales KES' as measure, sum(amount)::decimal(18, 2) as expected from sales where payment_method = 'M-Pesa' and not is_voided
    union all select 2, 'M-Pesa sales', count(*) from sales where payment_method = 'M-Pesa' and not is_voided
    union all select 3, 'Matched %', round(100.0 * count(*) filter (status = 'Matched') / count(*), 2) from sale_status where not is_voided
    union all select 4, 'Till payments KES', sum(paid_in) from statement where transaction_type = 'Customer payment'
    union all select 5, 'Sales minus payments KES', (select sum(amount) from sales where payment_method = 'M-Pesa' and not is_voided) - (select sum(paid_in) from statement where transaction_type = 'Customer payment')
    union all select 6, 'Sent to bank KES', sum(withdrawn) from statement where transaction_type = 'Withdrawal to bank'
    union all select 7, 'Received by bank KES', sum(amount) from bank_deposits
    union all select 8, 'Unexplained KES', sum(abs(unexplained_kes)) from bridge_unexplained
    union all select 9, 'Exceptions', count(*) from exceptions
    union all select 10, 'Items to investigate', count(*) from exceptions where group_name = 'Needs investigating'
    union all select 11, 'No payment received KES', sum(value_kes) from exceptions where money_effect = 'No payment received'
    union all select 12, 'Taken back KES', sum(value_kes) from exceptions where money_effect = 'Received, then taken back'
    union all select 13, 'Refunds to check KES', sum(value_kes) from exceptions where money_effect = 'Paid out'
    union all select 14, 'Not in the bank KES', sum(value_kes) from exceptions where money_effect = 'Left the till, not in the bank'
    union all select 15, 'May be owed to customers KES', sum(value_kes) from exceptions where money_effect = 'May be owed to a customer'
    union all select 16, 'Received, not recorded KES', sum(value_kes) from exceptions where money_effect = 'Received, not recorded'
)
select measure, expected from numbers order by place;

-- title: Numbers to check: shops
-- note: Use a table with the shop column.
with investigate as (
    select branch_id, count(*) as items from exceptions where group_name = 'Needs investigating' group by branch_id
),
sold as (
    select branch_id, count(*) as sales from sales where payment_method = 'M-Pesa' and not is_voided group by branch_id
)
select b.branch_name as shop, i.items as items_to_investigate, s.sales as m_pesa_sales, round(1000.0 * i.items / s.sales, 2) as items_per_1000_sales
from branches b
join sold s on s.branch_id = b.branch_id
left join investigate i on i.branch_id = b.branch_id
order by b.branch_id;

-- title: Numbers to check: cashiers
-- note: Choose one problem in the slicer. These cashiers are listed because the stage 7 test found them unusual on that problem. An unusual rate is a reason to ask questions, not proof of wrongdoing.
select
    a.measure as problem, a.group_name as cashier_id, a.items, a.chances,
    round(1000.0 * a.items / a.chances, 2) as rate_per_1000,
    round(1000.0 * (c.pool_items - c.items) / (c.pool_chances - c.chances), 2) as rate_of_colleagues,
    round(1000.0 * (a.pool_items - a.items) / (a.pool_chances - a.chances), 2) as rate_of_all_others
from pattern_tests a
join pattern_tests c on c.measure = a.measure and c.group_name = a.group_name and c.compared_with = 'colleagues in the same shop'
where a.compared_with = 'all other cashiers' and a.finding like 'Strong%'
order by a.measure, a.group_name;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from powerbi_checks;
