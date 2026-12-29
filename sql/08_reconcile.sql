-- Three bridges, one set of lines per till.
--
--   Bridge 1  completed M-Pesa sales  ->  customer payments on the till
--   Bridge 2  till withdrawals        ->  bank deposits
--   Bridge 3  opening till balance    ->  closing till balance
--
-- A bridge starts at one total, adds or subtracts each known reason, and must
-- end at the other total. Every line is counted from its own records. No line
-- is worked out as "whatever is left", so an unexplained amount would show.
--
-- line_type is start, reason or end. Amounts carry their sign:
--   start + all reasons = end

-- Withdrawals reach the bank the next day. The bank file has no closing date in
-- it, so we use its last deposit date. Money due after that date is in transit.
set variable bank_file_end = (select max(deposit_date) from bank_deposits);

create or replace table bridge_lines (
    bridge integer not null,
    line_no integer not null,
    line_type varchar not null check (line_type in ('start', 'reason', 'end')),
    line varchar not null,
    till_number varchar not null,
    items bigint not null,
    amount_kes decimal(14, 2) not null,
    primary key (bridge, line_no, till_number)
);


-- BRIDGE 1: SALES TO TILL PAYMENTS --------------------------------------------
create or replace temp view completed_sales as
select s.*, b.till_number
from sale_status s
join branches b on b.branch_id = s.branch_id
where not s.is_voided;

-- One row per match, with the till of the shop that sold and the till that was paid.
create or replace temp view matched as
select m.*, s.is_voided, s.till_number as shop_till, p.till_number as paid_till
from matches m
join sales s on s.receipt_no = m.receipt_no
join statement p on p.transaction_code = m.transaction_code;

insert into bridge_lines
select 1, 1, 'start', 'Completed M-Pesa sales', till_number, count(*), sum(amount)
from completed_sales group by till_number
union all
select 1, 2, 'reason', 'Less: sales whose code is not on the statement', till_number, count(*), -sum(amount)
from completed_sales where detail = 'Code is not on the statement' group by till_number
union all
select 1, 3, 'reason', 'Less: sales whose code was already used on another receipt', till_number, count(*), -sum(amount)
from completed_sales where detail = 'Code already used on another receipt' group by till_number
union all
select 1, 4, 'reason', 'Less: sales with no code and no payment found', till_number, count(*), -sum(amount)
from completed_sales where detail = 'No code and no payment found' group by till_number
union all
select 1, 5, 'reason', 'Less: sales on the review list', till_number, count(*), -sum(amount)
from completed_sales where status = 'Review' group by till_number
union all
select 1, 6, 'reason', 'Add: payments on the review list', till_number, count(*), sum(paid_in)
from payment_status where status = 'Review' group by till_number
union all
select 1, 7, 'reason', 'Less: sale recorded for more than was paid', shop_till, count(*), -sum(sale_amount - payment_share)
from matched where not is_voided and sale_amount > payment_share group by shop_till
union all
select 1, 8, 'reason', 'Add: sale recorded for less than was paid', shop_till, count(*), sum(payment_share - sale_amount)
from matched where not is_voided and sale_amount < payment_share group by shop_till
union all
select 1, 9, 'reason', 'Less: this shop''s sales paid into another till', shop_till, count(*), -sum(payment_share)
from matched where not is_voided and shop_till <> paid_till group by shop_till
union all
select 1, 10, 'reason', 'Add: other shops'' sales paid into this till', paid_till, count(*), sum(payment_share)
from matched where not is_voided and shop_till <> paid_till group by paid_till
union all
select 1, 11, 'reason', 'Add: payments for voided sales', paid_till, count(*), sum(payment_share)
from matched where is_voided group by paid_till
union all
select 1, 12, 'reason', 'Add: payments with no matching sale', till_number, count(*), sum(paid_in)
from payment_status where status = 'Unmatched' group by till_number
union all
select 1, 13, 'end', 'Customer payments on the till statement', till_number, count(*), sum(paid_in)
from statement where transaction_type = 'Customer payment' group by till_number;


-- BRIDGE 2: TILL TO BANK ------------------------------------------------------
-- The bank's reference is the withdrawal's code, so this is an exact match.
-- A full join keeps rows that exist on one side only.
create or replace table bank_matches as
select
    coalesce(w.transaction_code, d.reference) as transaction_code,
    coalesce(w.till_number, d.till_number) as till_number,
    w.completed_at::date as withdrawn_on,
    d.deposit_date,
    w.withdrawn,
    d.amount as deposited,
    case
        when w.transaction_code is null then 'Deposit with no withdrawal'
        when d.reference is null and w.completed_at::date + 1 > getvariable('bank_file_end') then 'In transit'
        when d.reference is null then 'Not received'
        when d.amount < w.withdrawn then 'Received short'
        when d.amount > w.withdrawn then 'Received over'
        else 'Received in full'
    end as status
from (select * from statement where transaction_type = 'Withdrawal to bank') w
full join bank_deposits d on d.reference = w.transaction_code and d.till_number = w.till_number;

insert into bridge_lines
select 2, 1, 'start', 'Withdrawals from the till to the bank', till_number, count(*), sum(withdrawn)
from statement where transaction_type = 'Withdrawal to bank' group by till_number
union all
select 2, 2, 'reason', 'Less: in transit, due after the bank file ends', till_number, count(*), -sum(withdrawn)
from bank_matches where status = 'In transit' group by till_number
union all
select 2, 3, 'reason', 'Less: due at the bank but not received', till_number, count(*), -sum(withdrawn)
from bank_matches where status = 'Not received' group by till_number
union all
select 2, 4, 'reason', 'Less: received short', till_number, count(*), -sum(withdrawn - deposited)
from bank_matches where status = 'Received short' group by till_number
union all
select 2, 5, 'reason', 'Add: received over', till_number, count(*), sum(deposited - withdrawn)
from bank_matches where status = 'Received over' group by till_number
union all
select 2, 6, 'reason', 'Add: deposits with no withdrawal', till_number, count(*), sum(deposited)
from bank_matches where status = 'Deposit with no withdrawal' group by till_number
union all
select 2, 7, 'end', 'Deposits received by the bank', till_number, count(*), sum(amount)
from bank_deposits group by till_number;


-- BRIDGE 3: OPENING TO CLOSING TILL BALANCE -----------------------------------
insert into bridge_lines
select 3, 1, 'start', 'Opening balance', till_number, 1, opening_balance
from branches
union all
select 3, 2, 'reason', 'Add: customer payments', till_number, count(*), sum(paid_in)
from statement where transaction_type = 'Customer payment' group by till_number
union all
select 3, 3, 'reason', 'Less: refunds to customers', till_number, count(*), -sum(withdrawn)
from statement where transaction_type = 'Refund' group by till_number
union all
select 3, 4, 'reason', 'Less: payments reversed', till_number, count(*), -sum(withdrawn)
from statement where transaction_type = 'Reversal' group by till_number
union all
select 3, 5, 'reason', 'Less: charges', till_number, count(*), -sum(withdrawn)
from statement where transaction_type = 'Charge' group by till_number
union all
select 3, 6, 'reason', 'Less: withdrawals to the bank', till_number, count(*), -sum(withdrawn)
from statement where transaction_type = 'Withdrawal to bank' group by till_number
union all
select 3, 7, 'end', 'Closing balance shown on the statement', till_number, 1, arg_max(balance, (completed_at, source_row))
from statement group by till_number;


-- UNEXPLAINED -----------------------------------------------------------------
create or replace view bridge_unexplained as
select
    bridge, till_number,
    -- A till can have no lines on one side, such as no deposits yet. That is 0.
    coalesce(sum(amount_kes) filter (line_type = 'start'), 0) as start_kes,
    coalesce(sum(amount_kes) filter (line_type = 'reason'), 0) as reasons_kes,
    coalesce(sum(amount_kes) filter (line_type = 'end'), 0) as end_kes,
    start_kes + reasons_kes - end_kes as unexplained_kes
from bridge_lines
group by bridge, till_number;
