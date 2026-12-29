-- Record what each cleaning rule did, then prove nothing else changed.
-- Every number is counted from the tables, never typed in.

create or replace table cleaning_log as
select 1 as rule_no, 'statement' as table_name,
    'Remove repeated export rows, keeping the first copy' as rule,
    'Every column matches, including the balance, so the money moved once' as reason,
    count(*) as rows_affected,
    sum(paid_in::decimal(12, 2) + withdrawn::decimal(12, 2)) as value_of_rows_kes,
    -sum(paid_in::decimal(12, 2) + withdrawn::decimal(12, 2)) as change_to_total_kes
from raw_mpesa_statement r
where not exists (select 1 from statement s where s.source_row = r.source_row)
union all
select 2, 'sales',
    'Trim M-Pesa codes and put them in capitals',
    'Every code on the statement is in capitals. The typed code is kept in typed_code',
    count(*), sum(amount), 0
from sales where typed_code <> mpesa_code
union all
select 3, 'sales',
    'Label M-Pesa sales that have no code as missing',
    'Filling in a code would be a guess. Matching will look for the payment',
    count(*), sum(amount), 0
from sales where code_status = 'missing'
union all
select 4, 'sales',
    'Label codes that are not 10 characters as wrong length',
    'A character was missed or added. Any repair happens in matching, with a confidence level',
    count(*), sum(amount), 0
from sales where code_status = 'wrong length'
union all
select 5, 'sales',
    'Flag voided sales and keep them',
    'A voided sale is not income, but a payment against one needs to be seen',
    count(*), sum(amount), 0
from sales where is_voided
order by rule_no;

create or replace temp view row_and_value_control as
select 'sales' as table_name,
    (select count(*) from raw_pos_sales) as raw_rows,
    (select count(*) from sales) as clean_rows,
    (select sum(amount::decimal(18, 6)) from raw_pos_sales)::decimal(18, 2) as raw_kes,
    (select sum(amount) from sales)::decimal(18, 2) as clean_kes
union all select 'statement',
    (select count(*) from raw_mpesa_statement), (select count(*) from statement),
    (select sum(paid_in::decimal(18, 6) + withdrawn::decimal(18, 6)) from raw_mpesa_statement), (select sum(paid_in + withdrawn) from statement)
union all select 'refunds',
    (select count(*) from raw_refunds), (select count(*) from refunds),
    (select sum(amount::decimal(18, 6)) from raw_refunds), (select sum(amount) from refunds)
union all select 'bank_deposits',
    (select count(*) from raw_bank_deposits), (select count(*) from bank_deposits),
    (select sum(amount::decimal(18, 6)) from raw_bank_deposits), (select sum(amount) from bank_deposits);

create or replace temp view logged_removals as
select 'statement' as table_name, rows_affected as rows_removed, change_to_total_kes
from cleaning_log where rule_no = 1;

-- src/clean_data.py stops with an error if any problem_count is not 0.
create or replace table cleaning_checks as
select 'Row changes not explained by the log' as check_name,
    count(*) filter (raw_rows - coalesce(rows_removed, 0) <> clean_rows) as problem_count
from row_and_value_control left join logged_removals using (table_name)
union all
select 'KES changes not explained by the log',
    count(*) filter (raw_kes + coalesce(change_to_total_kes, 0) <> clean_kes)
from row_and_value_control left join logged_removals using (table_name)
union all
select 'Amounts rounded when converted from text',
    (select count(*) from raw_pos_sales where amount::decimal(18, 6) <> amount::decimal(12, 2))
    + (select count(*) from raw_mpesa_statement where paid_in::decimal(18, 6) <> paid_in::decimal(12, 2) or withdrawn::decimal(18, 6) <> withdrawn::decimal(12, 2) or balance::decimal(18, 6) <> balance::decimal(12, 2))
    + (select count(*) from raw_refunds where amount::decimal(18, 6) <> amount::decimal(12, 2))
    + (select count(*) from raw_bank_deposits where amount::decimal(18, 6) <> amount::decimal(12, 2))
union all
select 'Tills whose balance no longer adds up',
    count(*)
from (
    select b.till_number
    from branches b
    join statement s on s.till_number = b.till_number
    group by b.till_number, b.opening_balance
    having b.opening_balance + sum(s.paid_in) - sum(s.withdrawn) <> arg_max(s.balance, (s.completed_at, s.source_row))
)
union all
select 'Cash or card sales that have an M-Pesa code', count(*)
from sales where payment_method <> 'M-Pesa' and mpesa_code is not null
union all
select 'Sales with a status we do not know', count(*)
from raw_pos_sales where status is null or status not in ('Completed', 'Voided');

-- title: Cleaning rules
-- note: value_of_rows_kes is the value of the rows a rule touched. change_to_total_kes is how much the rule changed the table's total. Rows can fall under more than one rule, so do not add the values together.
select * from cleaning_log order by rule_no;

-- title: Before and after
-- note: For the statement, KES is money in plus money out.
select
    table_name, raw_rows, clean_rows, clean_rows - raw_rows as row_change,
    raw_kes::decimal(18, 2) as raw_kes, clean_kes, (clean_kes - raw_kes)::decimal(18, 2) as kes_change
from row_and_value_control;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from cleaning_checks;

-- title: M-Pesa sales after cleaning
-- note: This is where matching starts in stage 4.
select code_status, count(*) filter (not is_voided) as completed_sales, sum(amount) filter (not is_voided) as completed_kes, count(*) filter (is_voided) as voided_sales, coalesce(sum(amount) filter (is_voided), 0) as voided_kes
from sales
where payment_method = 'M-Pesa'
group by code_status
order by completed_sales desc;
