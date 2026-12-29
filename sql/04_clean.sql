-- Build clean tables beside the raw ones. The raw tables are never changed.
-- source_row links every clean row back to its line in the original file.
-- The constraints (primary key, not null, check) make the build stop if a rule
-- we rely on is broken.
--
-- The rule numbers match cleaning_log in 05_cleaning_log.sql.
-- Not done here, because they need judgement and belong in matching (stage 4):
-- repairing mistyped codes and correcting any shop clock that is wrong.

create or replace table branches (
    branch_id varchar primary key,
    branch_name varchar not null,
    county varchar not null,
    till_number varchar not null unique,
    opening_balance decimal(12, 2) not null
);
insert into branches
select branch_id, branch_name, county, till_number, opening_balance from raw_branches;

create or replace table cashiers (
    cashier_id varchar primary key,
    branch_id varchar not null,
    role varchar not null
);
insert into cashiers
select cashier_id, branch_id, role from raw_cashiers;

-- Rule 2: codes are trimmed and put in capitals. The typed code is kept.
-- Rule 3: blank codes stay blank and are labelled, never filled in.
-- Rule 4: codes of the wrong length are labelled, not repaired.
-- Rule 5: voided sales are kept and flagged, not deleted.
create or replace table sales (
    receipt_no varchar primary key,
    sale_time timestamp not null,
    branch_id varchar not null,
    till_number varchar not null,
    cashier_id varchar not null,
    payment_method varchar not null check (payment_method in ('M-Pesa', 'Cash', 'Card')),
    amount decimal(12, 2) not null check (amount > 0),
    typed_code varchar,
    mpesa_code varchar,
    code_status varchar not null,
    is_voided boolean not null,
    source_row bigint not null
);
insert into sales
with tidy as (
    select *, nullif(upper(trim(mpesa_code)), '') as tidy_code
    from raw_pos_sales
)
select
    t.receipt_no,
    t.sale_datetime,
    t.branch_id,
    b.till_number,
    t.cashier_id,
    t.payment_method,
    t.amount,
    t.mpesa_code,
    t.tidy_code,
    case
        when t.payment_method <> 'M-Pesa' then 'not needed'
        when t.tidy_code is null then 'missing'
        when length(t.tidy_code) <> 10 then 'wrong length'
        else 'valid format'
    end,
    t.status = 'Voided',
    t.source_row
from tidy t
join raw_branches b on b.branch_id = t.branch_id;

-- Rule 1: keep the first copy of each repeated export row. Rows count as
-- repeats only if every column matches. If two rows shared a code but differed
-- anywhere, both would be kept here and the primary key would stop the build.
create or replace table statement (
    transaction_code varchar primary key,
    completed_at timestamp not null,
    till_number varchar not null,
    branch_id varchar not null,
    transaction_type varchar not null check (transaction_type in ('Customer payment', 'Refund', 'Reversal', 'Charge', 'Withdrawal to bank')),
    paid_in decimal(12, 2) not null,
    withdrawn decimal(12, 2) not null,
    balance decimal(12, 2) not null,
    customer_ref varchar,
    original_code varchar,
    source_row bigint not null,
    check ((paid_in > 0 and withdrawn = 0) or (withdrawn > 0 and paid_in = 0))
);
insert into statement
with numbered as (
    select
        *,
        row_number() over (
            partition by transaction_code, completed_at, till_number, transaction_type,
                paid_in, withdrawn, balance, customer_ref, original_code
            order by source_row
        ) as copy_no
    from raw_mpesa_statement
)
select
    n.transaction_code, n.completed_at, n.till_number, b.branch_id, n.transaction_type,
    n.paid_in, n.withdrawn, n.balance, n.customer_ref, n.original_code, n.source_row
from numbered n
join raw_branches b on b.till_number = n.till_number
where n.copy_no = 1;

create or replace table refunds (
    refund_no varchar primary key,
    refund_time timestamp not null,
    receipt_no varchar not null,
    branch_id varchar not null,
    cashier_id varchar not null,
    approved_by varchar not null,
    amount decimal(12, 2) not null check (amount > 0),
    mpesa_code varchar not null unique,
    source_row bigint not null
);
insert into refunds
select refund_no, refund_datetime, receipt_no, branch_id, cashier_id, approved_by, amount, mpesa_code, source_row
from raw_refunds;

create or replace table bank_deposits (
    reference varchar primary key,
    deposit_date date not null,
    till_number varchar not null,
    amount decimal(12, 2) not null check (amount > 0),
    source_row bigint not null
);
insert into bank_deposits
select reference, date, till_number, amount, source_row
from raw_bank_deposits;
