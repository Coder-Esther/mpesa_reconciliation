-- Load the raw files exactly as they are.
-- Every column stays as text, so nothing is silently changed or dropped.
-- The folder is set by load_raw in src/common.py.
-- source_row keeps the original file order (1 = first row after the header).

create or replace table raw_branches as
select row_number() over () as source_row, *
from read_csv(getvariable('shop_folder') || '/branches.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_cashiers as
select row_number() over () as source_row, *
from read_csv(getvariable('shop_folder') || '/cashiers.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_pos_sales as
select row_number() over () as source_row, *
from read_csv(getvariable('shop_folder') || '/pos_sales.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_mpesa_statement as
select row_number() over () as source_row, *
from read_csv(getvariable('shop_folder') || '/mpesa_statement.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_refunds as
select row_number() over () as source_row, *
from read_csv(getvariable('shop_folder') || '/refunds.csv', header = true, all_varchar = true, parallel = false);

create or replace table raw_bank_deposits as
select row_number() over () as source_row, *
from read_csv(getvariable('shop_folder') || '/bank_deposits.csv', header = true, all_varchar = true, parallel = false);
