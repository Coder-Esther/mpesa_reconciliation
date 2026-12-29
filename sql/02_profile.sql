-- Profile the raw tables. Each query after a "-- title:" line becomes one
-- table in reports/02_data_profile.md.

-- title: Row counts and keys
-- note: A key should identify one row. extra_rows is how many rows repeat a key already seen.
select 'branches' as file, 'branch_id' as key, count(*) as row_count, count(distinct branch_id) as unique_keys, count(*) - count(distinct branch_id) as extra_rows from raw_branches
union all select 'cashiers', 'cashier_id', count(*), count(distinct cashier_id), count(*) - count(distinct cashier_id) from raw_cashiers
union all select 'pos_sales', 'receipt_no', count(*), count(distinct receipt_no), count(*) - count(distinct receipt_no) from raw_pos_sales
union all select 'mpesa_statement', 'transaction_code', count(*), count(distinct transaction_code), count(*) - count(distinct transaction_code) from raw_mpesa_statement
union all select 'refunds', 'refund_no', count(*), count(distinct refund_no), count(*) - count(distinct refund_no) from raw_refunds
union all select 'bank_deposits', 'reference', count(*), count(distinct reference), count(*) - count(distinct reference) from raw_bank_deposits;

-- title: Repeated statement rows
-- note: If every column matches, including the balance, the row was exported twice. A real second payment would have its own code and move the balance.
with repeated as (
    select
        transaction_code,
        any_value(transaction_type) as transaction_type,
        any_value(paid_in)::decimal(12, 2) as paid_in,
        count(*) - 1 as extra_rows,
        count(distinct (completed_at, till_number, transaction_type, paid_in, withdrawn, balance, coalesce(customer_ref, ''), coalesce(original_code, ''))) as versions
    from raw_mpesa_statement
    group by transaction_code
    having count(*) > 1
)
select
    transaction_type,
    sum(extra_rows)::int as extra_rows,
    count(*) filter (versions = 1) as codes_with_identical_rows,
    count(*) filter (versions > 1) as codes_with_different_rows,
    sum(paid_in * extra_rows) as paid_in_counted_twice_kes
from repeated
group by transaction_type;

-- title: Blank values
-- note: Columns not listed have no blanks.
with blanks as (
    select 'pos_sales' as file, 'mpesa_code' as column_name, payment_method || ', ' || status as row_type, count(*) as row_count, count(*) filter (coalesce(trim(mpesa_code), '') = '') as blank from raw_pos_sales group by all
    union all select 'mpesa_statement', 'customer_ref', transaction_type, count(*), count(*) filter (coalesce(trim(customer_ref), '') = '') from raw_mpesa_statement group by all
    union all select 'mpesa_statement', 'original_code', transaction_type, count(*), count(*) filter (coalesce(trim(original_code), '') = '') from raw_mpesa_statement group by all
)
select * from blanks where blank > 0 order by file desc, column_name, row_count desc;

-- title: Time ranges
-- note: unreadable counts dates that could not be converted. days counts the different dates in the file.
select 'pos_sales' as file, min(sale_datetime) as first, max(sale_datetime) as last, count(distinct sale_datetime[:10]) as days, count(*) filter (try_cast(sale_datetime as timestamp) is null) as unreadable from raw_pos_sales
union all select 'mpesa_statement', min(completed_at), max(completed_at), count(distinct completed_at[:10]), count(*) filter (try_cast(completed_at as timestamp) is null) from raw_mpesa_statement
union all select 'refunds', min(refund_datetime), max(refund_datetime), count(distinct refund_datetime[:10]), count(*) filter (try_cast(refund_datetime as timestamp) is null) from raw_refunds
union all select 'bank_deposits', min(date), max(date), count(distinct date), count(*) filter (try_cast(date as timestamp) is null) from raw_bank_deposits;

-- title: Coverage by shop
-- note: October to December has 92 days. A shop with fewer has missing days.
select
    b.branch_id, b.branch_name,
    (select count(distinct sale_datetime[:10]) from raw_pos_sales s where s.branch_id = b.branch_id) as days_with_sales,
    (select count(distinct completed_at[:10]) from raw_mpesa_statement m where m.till_number = b.till_number and m.transaction_type = 'Customer payment') as days_with_payments,
    (select count(*) from raw_mpesa_statement m where m.till_number = b.till_number and m.transaction_type = 'Withdrawal to bank') as withdrawals,
    (select count(*) from raw_bank_deposits d where d.till_number = b.till_number) as bank_deposits
from raw_branches b
order by b.branch_id;

-- title: Records outside opening hours
-- note: Shops open 08:00 to 21:00. Nightly charges and withdrawals are expected at 23:59, so they are left out.
select 'Sale' as record, branch_id as shop_or_till, count(*) as row_count, min(sale_datetime[12:]) as earliest, max(sale_datetime[12:]) as latest
from raw_pos_sales
where sale_datetime[12:] < '08:00:00' or sale_datetime[12:] >= '21:00:00'
group by all
union all
select transaction_type, till_number, count(*), min(completed_at[12:]), max(completed_at[12:])
from raw_mpesa_statement
where transaction_type not in ('Charge', 'Withdrawal to bank')
  and (completed_at[12:] < '08:00:00' or completed_at[12:] >= '21:00:00')
group by all
order by record, shop_or_till;

-- title: Sales by payment method and status
select payment_method, status, count(*) as receipts, sum(amount::decimal(12, 2)) as amount_kes, min(amount::decimal(12, 2)) as smallest, max(amount::decimal(12, 2)) as largest
from raw_pos_sales
group by all
order by receipts desc;

-- title: Statement by transaction type
-- note: Raw rows, so the repeated rows above are still included.
select transaction_type, count(*) as row_count, sum(paid_in::decimal(12, 2)) as paid_in_kes, sum(withdrawn::decimal(12, 2)) as withdrawn_kes
from raw_mpesa_statement
group by all
order by row_count desc;

-- title: Format of M-Pesa codes typed by cashiers
-- note: Every code on the statement is 10 characters, in capitals.
select
    case
        when length(mpesa_code) <> 10 then length(mpesa_code) || ' characters'
        when mpesa_code <> upper(mpesa_code) then '10 characters, some lowercase'
        else '10 characters, capitals'
    end as code_format,
    count(*) as receipts,
    sum(amount::decimal(12, 2)) as amount_kes
from raw_pos_sales
where mpesa_code is not null
group by all
order by receipts desc;

-- title: Broken links and invalid values
-- note: Each count should be 0. Anything else needs explaining before we join tables.
select 'Sales with an unknown cashier, or a cashier from another shop' as problem, count(*) as row_count from raw_pos_sales s left join raw_cashiers c on c.cashier_id = s.cashier_id and c.branch_id = s.branch_id where c.cashier_id is null
union all select 'Statement rows with an unknown till', count(*) from raw_mpesa_statement m where m.till_number not in (select till_number from raw_branches)
union all select 'Refunds with no matching receipt', count(*) from raw_refunds r where r.receipt_no not in (select receipt_no from raw_pos_sales)
union all select 'Refunds with no matching statement refund', count(*) from raw_refunds r where r.mpesa_code not in (select transaction_code from raw_mpesa_statement where transaction_type = 'Refund')
union all select 'Reversals with no matching customer payment', count(*) from raw_mpesa_statement r where r.transaction_type = 'Reversal' and not exists (select 1 from raw_mpesa_statement p where p.transaction_code = r.original_code and p.transaction_type = 'Customer payment')
union all select 'Bank deposits with no matching withdrawal', count(*) from raw_bank_deposits d where d.reference not in (select transaction_code from raw_mpesa_statement where transaction_type = 'Withdrawal to bank')
union all select 'Withdrawals to bank with no matching deposit', count(*) from raw_mpesa_statement m where m.transaction_type = 'Withdrawal to bank' and m.transaction_code not in (select reference from raw_bank_deposits)
union all select 'Sales with an amount of zero, below zero or unreadable', count(*) from raw_pos_sales where coalesce(try_cast(amount as decimal(12, 2)), 0) <= 0
union all select 'Statement rows that do not move money in exactly one direction', count(*) from raw_mpesa_statement where (paid_in::decimal(12, 2) > 0) = (withdrawn::decimal(12, 2) > 0);
