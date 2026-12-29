-- Clean tables for Power BI, shaped as a star: small lookup tables (shops,
-- cashiers, dates, exception_types) around the tables that hold the numbers.
--
-- Power BI follows these links, so each lookup key must be unique and every key
-- in a number table must exist in its lookup. 18_powerbi_checks.sql proves both.
-- src/export_power_bi.py writes one CSV file for each table in this schema.

drop schema if exists powerbi cascade;
create schema powerbi;

-- LOOKUP TABLES ---------------------------------------------------------------
create table powerbi.shops as
select branch_id, branch_name as shop, county, till_number
from branches order by branch_id;

-- Some exceptions have no known cashier. A "Not known" row keeps them visible.
create table powerbi.cashiers as
select c.cashier_id, b.branch_name as home_shop, c.role
from cashiers c join branches b on b.branch_id = c.branch_id
union all
select 'Not known', 'Not known', 'Not known'
order by 1;

-- Every day in the period, with no gaps.
create table powerbi.dates as
select
    day::date as date,
    date_trunc('month', day)::date as month_start,
    strftime(day, '%a') as weekday,
    isodow(day) as weekday_no
from generate_series(
    (select min(completed_at)::date from statement)::timestamp,
    (select max(completed_at)::date from statement)::timestamp,
    interval 1 day
) as days(day);

create table powerbi.exception_types as
select
    type_no, exception_type, group_name,
    case group_name when 'Needs investigating' then 1 when 'Likely honest error' then 2 else 3 end as group_order,
    money_effect, next_step
from exception_types order by type_no;

-- NUMBER TABLES ---------------------------------------------------------------
-- One row per receipt. Hours use the corrected shop clock.
create table powerbi.sales as
select
    s.receipt_no, t.corrected_time::date as date, hour(t.corrected_time) as hour,
    s.branch_id, s.cashier_id, s.payment_method, s.amount as amount_kes,
    if(s.is_voided, 'Voided', 'Completed') as sale_status,
    coalesce(m.status, 'Not M-Pesa') as match_status,
    coalesce(x.confidence, 'None') as match_confidence
from sales s
join sale_times t on t.receipt_no = s.receipt_no
left join sale_status m on m.receipt_no = s.receipt_no
left join matches x on x.receipt_no = s.receipt_no
order by s.receipt_no;

-- One row per exception.
create table powerbi.exceptions as
select
    e.exception_id, t.type_no, e.event_time::date as date, hour(e.event_time) as hour,
    e.branch_id, coalesce(e.cashier_id, 'Not known') as cashier_id, coalesce(e.customer_ref, 'Not known') as customer_ref,
    e.reference, e.receipt_no, e.transaction_code, e.value_kes,
    coalesce(e.pattern, 'Not tested') as pattern, e.evidence
from exceptions e
join exception_types t on t.exception_type = e.exception_type
order by e.exception_id;

-- One row per till, day and kind of movement. amount_kes is always positive.
create table powerbi.till_movements as
select completed_at::date as date, branch_id, transaction_type, count(*) as items, sum(paid_in + withdrawn) as amount_kes
from statement
group by all order by all;

-- One row per bridge line and shop. Start plus reasons equals end.
create table powerbi.reconciliation as
select
    l.bridge as bridge_no,
    case l.bridge when 1 then '1. Sales to till payments' when 2 then '2. Till to bank' else '3. Opening to closing balance' end as bridge,
    l.bridge * 100 + l.line_no as line_order,
    l.line_type, l.line, b.branch_id, l.items, l.amount_kes
from bridge_lines l
join branches b on b.till_number = l.till_number
order by line_order, branch_id;

-- One row per problem, shop and cashier. chances is the base for a fair rate.
create table powerbi.rates as
select measure as problem, base, branch_id, coalesce(cashier_id, 'Not known') as cashier_id,
    count(*) as chances, count(*) filter (happened) as items
from pattern_items
group by all order by all;

-- The luck test from stage 7, for cashiers and shops. It covers all three months.
create table powerbi.findings as
select
    p.measure as problem, p.dimension as compared, p.group_name as who, coalesce(c.branch_id, p.group_name) as branch_id,
    p.compared_with, p.items, p.chances, round(p.expected_items, 1) as expected_items,
    split_part(p.finding, ':', 1) as finding
from pattern_tests p
left join cashiers c on p.dimension = 'cashier' and c.cashier_id = p.group_name
where p.dimension in ('cashier', 'shop')
order by all;
