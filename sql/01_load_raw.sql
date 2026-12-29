-- Load the raw files exactly as they are.
-- Every column stays as text, so nothing is silently changed or dropped.
-- source_row keeps the original file order (1 = first row after the header).

create or replace table raw_branches as
select row_number() over () as source_row, *
from read_csv('data/raw/shop/branches.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_cashiers as
select row_number() over () as source_row, *
from read_csv('data/raw/shop/cashiers.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_pos_sales as
select row_number() over () as source_row, *
from read_csv('data/raw/shop/pos_sales.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_mpesa_statement as
select row_number() over () as source_row, *
from read_csv('data/raw/shop/mpesa_statement.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_refunds as
select row_number() over () as source_row, *
from read_csv('data/raw/shop/refunds.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_bank_deposits as
select row_number() over () as source_row, *
from read_csv('data/raw/shop/bank_deposits.csv', header = true, all_varchar = true, parallel = false);
