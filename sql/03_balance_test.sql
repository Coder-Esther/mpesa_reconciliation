-- Is the till statement complete?
-- For every row: previous balance + paid in - withdrawn should equal the balance
-- shown. If a row were missing, the next balance would not add up.

-- Step 1: number the rows of each till in time order. copy_no = 1 is the first
-- copy of a transaction; copy_no = 2 is a repeated export row.
create or replace temp view statement_rows as
select
    source_row,
    transaction_code,
    completed_at::timestamp as completed_at,
    till_number,
    paid_in::decimal(12, 2) as paid_in,
    withdrawn::decimal(12, 2) as withdrawn,
    balance::decimal(12, 2) as balance,
    row_number() over (partition by transaction_code order by source_row) as copy_no
from raw_mpesa_statement;

-- Step 2: recalculate each balance from the row before it. The first row of a
-- till has no row before it, so it starts from the shop's opening balance.
create or replace macro balance_check(keep_copies) as table
with with_previous as (
    select
        s.*,
        coalesce(
            lag(s.balance) over (partition by s.till_number order by s.completed_at, s.source_row),
            b.opening_balance::decimal(12, 2)
        ) as previous_balance
    from statement_rows s
    join raw_branches b on b.till_number = s.till_number
    where s.copy_no = 1 or keep_copies
)
select *, balance - (previous_balance + paid_in - withdrawn) as difference
from with_previous;

-- title: Balance test with the repeated rows left in
-- note: rows_that_fail is the number of rows where the recalculated balance differs from the one shown.
select till_number, count(*) as rows_tested, count(*) filter (difference <> 0) as rows_that_fail, sum(difference) as total_difference_kes
from balance_check(true)
group by till_number
order by till_number;

-- title: Balance test with the repeated rows removed
-- note: The real test. closing_balance is the last balance shown on 31 December.
select
    till_number,
    count(*) as rows_tested,
    count(*) filter (difference <> 0) as rows_that_fail,
    arg_min(previous_balance, (completed_at, source_row)) as opening_balance,
    sum(paid_in) as paid_in_kes,
    sum(withdrawn) as withdrawn_kes,
    arg_max(balance, (completed_at, source_row)) as closing_balance,
    opening_balance + paid_in_kes - withdrawn_kes - closing_balance as unexplained_kes
from balance_check(false)
group by till_number
order by till_number;

-- title: Would the test notice a missing payment?
-- note: We hide one payment per till (the 1,000th row) and repeat the test. It should fail once per till, by the hidden amount.
with numbered as (
    select *, row_number() over (partition by till_number order by completed_at, source_row) as row_no
    from statement_rows
    where copy_no = 1
),
hidden as (
    select * from numbered where row_no = 1000
),
retest as (
    select
        till_number,
        balance - (lag(balance) over (partition by till_number order by row_no) + paid_in - withdrawn) as difference
    from numbered
    where row_no <> 1000
)
select r.till_number, h.paid_in - h.withdrawn as hidden_amount_kes, count(*) filter (r.difference <> 0) as rows_that_fail, sum(r.difference) as difference_found_kes
from retest r
join hidden h on h.till_number = r.till_number
group by all
order by r.till_number;
