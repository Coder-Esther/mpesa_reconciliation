-- One table of exceptions, each with its evidence and next step.
--
-- Three groups:
--   Likely honest error   the records point to an ordinary mistake
--   Needs investigating   the records do not explain it, or it breaks a rule
--   Normal event          expected, listed so that nobody chases it
--
-- "Needs investigating" is not an accusation. The data shows what happened, not
-- why. A single item is marked One-off, because one item is not a pattern.
--
-- money_effect says what kind of money is involved. The values must not be added
-- into one total: some is owed to customers, some never arrived, some is only late.

-- The limit for a normal payment, the same as in 06_match.sql.
set variable normal_gap_seconds = 180;
-- Two payments count as a possible double payment if the same customer paid the
-- same amount into the same till within this time.
set variable double_payment_seconds = 10 * 60;
-- How many times something must repeat before we call it a pattern.
set variable pattern_size = 3;

create or replace table exception_types (
    type_no integer primary key,
    exception_type varchar not null unique,
    group_name varchar not null check (group_name in ('Likely honest error', 'Needs investigating', 'Normal event')),
    money_effect varchar not null,
    next_step varchar not null
);
insert into exception_types values
    (1, 'Code not on the statement', 'Needs investigating', 'No payment received', 'Ask for the customer''s M-Pesa message and the receipt copy. Ask the shop how the payment was confirmed.'),
    (2, 'Code already used on another receipt', 'Needs investigating', 'No payment received', 'Compare both receipts and ask the cashier how the second payment was confirmed. Check whether the goods left the shop.'),
    (3, 'Same code on two receipts, unclear which was paid', 'Needs investigating', 'No payment received', 'Check both receipts and ask the customer whether they bought twice or the sale was entered twice.'),
    (4, 'Payment reversed after a completed sale', 'Needs investigating', 'Received, then taken back', 'Ask the provider who requested the reversal and why. Check whether the goods came back.'),
    (5, 'Refund broke the refund rules', 'Needs investigating', 'Paid out', 'Get the signed refund form, find out who owns the number that was paid, and ask the original customer if they had a refund.'),
    (6, 'Withdrawal not received by the bank', 'Needs investigating', 'Left the till, not in the bank', 'Send the withdrawal code to the provider and the bank and ask them to trace it.'),
    (7, 'Bank received less than was withdrawn', 'Needs investigating', 'Left the till, not in the bank', 'Ask the bank for the deposit advice and whether a fee was taken.'),
    (8, 'Sale amount is more than the payment', 'Likely honest error', 'Sale and payment differ', 'Check the till roll. Correct the sale if it was mistyped, or ask for the balance if the customer underpaid.'),
    (9, 'Sale amount is less than the payment', 'Likely honest error', 'Sale and payment differ', 'Check the till roll. Correct the sale if it was mistyped, or refund the customer if they overpaid.'),
    (10, 'Paid into another shop''s till', 'Likely honest error', 'Received in the wrong till', 'Move the amount between the two shops in the accounts. Check the till number shown to customers.'),
    (11, 'Payment for a voided sale', 'Likely honest error', 'May be owed to a customer', 'Find out whether the customer took the goods. Reinstate the sale or refund the customer.'),
    (12, 'Possible double payment', 'Likely honest error', 'May be owed to a customer', 'Contact the customer and refund the second payment if they paid twice by mistake.'),
    (13, 'M-Pesa sale recorded as cash', 'Likely honest error', 'Received, recorded wrongly', 'Change the payment method to M-Pesa. Check that the cash count for that day was short by this amount.'),
    (14, 'Payment with no sale recorded', 'Likely honest error', 'Received, not recorded', 'Check stock and the shop''s notes for that time, then record the sale or refund the customer.'),
    (15, 'M-Pesa code mistyped', 'Likely honest error', 'Received in full', 'Correct the code on the sale.'),
    (16, 'M-Pesa code typed in lowercase', 'Likely honest error', 'Received in full', 'None for the sale. Set the shop system to put codes in capitals.'),
    (17, 'M-Pesa code left blank', 'Likely honest error', 'Received in full', 'Add the matched code to the sale.'),
    (18, 'Shop clock wrong', 'Likely honest error', 'No money involved', 'Set the shop computer to update its time automatically.'),
    (19, 'Statement row exported twice', 'Likely honest error', 'Counted twice, moved once', 'Remove the repeat, as cleaning does, and find out why the export repeats rows.'),
    (20, 'Money in transit to the bank', 'Normal event', 'Timing only', 'Confirm that it arrives in the next bank file.'),
    (21, 'Payment confirmation delayed', 'Normal event', 'Received in full', 'None.'),
    (22, 'One payment for two receipts', 'Normal event', 'Received in full', 'None.'),
    (23, 'Voided sale with no payment', 'Normal event', 'No money involved', 'None.'),
    -- Types 24 to 31 do not occur in October to December 2025. The daily check
    -- (stage 13) needs them, because new files can contain them.
    (24, 'No code and no payment found', 'Needs investigating', 'No payment received', 'Ask the cashier how the payment was confirmed and look for the customer''s M-Pesa message.'),
    (25, 'Match needs a person to decide', 'Needs investigating', 'Not settled yet', 'Compare the receipt with the possible payment and decide whether they belong together.'),
    (26, 'Reversal with no completed sale', 'Needs investigating', 'Received, then taken back', 'Ask the provider what was reversed and why, and look for the sale.'),
    (27, 'Refund records and statement disagree', 'Needs investigating', 'Paid out', 'Compare the refund form with the till statement and find the missing or different record.'),
    (28, 'Bank received more than was withdrawn', 'Needs investigating', 'In the bank, not explained', 'Ask the bank for the deposit advice.'),
    (29, 'Bank deposit with no withdrawal', 'Needs investigating', 'In the bank, not explained', 'Ask the bank who paid it in and check the reference and till number.'),
    (30, 'Voided sale, payment returned', 'Normal event', 'Received, then returned', 'None.'),
    (31, 'Voided sale with an unknown code', 'Normal event', 'No money involved', 'None. The sale was cancelled, so no payment is expected.');

-- reference identifies the item. pattern_key is what we count to see whether a
-- type keeps happening for the same cashier, customer, shop or amount.
create or replace temp table found (
    type_no integer not null,
    reference varchar not null,
    receipt_no varchar,
    transaction_code varchar,
    event_time timestamp not null,
    branch_id varchar not null,
    cashier_id varchar,
    customer_ref varchar,
    value_kes decimal(12, 2) not null,
    pattern_key varchar,
    evidence varchar not null,
    primary key (type_no, reference)
);

create or replace temp macro kes(amount) as 'KES ' || format('{:,.2f}', amount::double);

create or replace temp view sale_facts as
select s.*, t.corrected_time, st.status, st.detail
from sales s
join sale_times t on t.receipt_no = s.receipt_no
left join sale_status st on st.receipt_no = s.receipt_no;

create or replace temp view match_facts as
select
    m.*, s.branch_id, s.cashier_id, s.corrected_time, s.is_voided, s.typed_code,
    p.branch_id as paid_branch_id, p.till_number as paid_till, p.customer_ref, p.completed_at, p.paid_in
from matches m
join sale_facts s on s.receipt_no = m.receipt_no
join statement p on p.transaction_code = m.transaction_code;


-- SALES WITH NO PAYMENT -------------------------------------------------------
insert into found
select 1, receipt_no, receipt_no, mpesa_code, corrected_time, branch_id, cashier_id, null, amount,
    'shop ' || branch_id,
    'The typed code ' || mpesa_code || ' is not on any till, and the statement is complete. No unused payment has a similar code, or the same till, amount and time.'
from sale_facts where detail = 'Code is not on the statement' and not is_voided;

insert into found
select 24, receipt_no, receipt_no, null, corrected_time, branch_id, cashier_id, null, amount,
    'cashier ' || cashier_id,
    'No code was typed, and no unused payment has the same till and amount at that time.'
from sale_facts where detail = 'No code and no payment found';

insert into found
select 31, receipt_no, receipt_no, mpesa_code, corrected_time, branch_id, cashier_id, null, amount, null,
    'The sale is voided and its code ' || mpesa_code || ' did not pay for it.'
from sale_facts
where is_voided and detail in ('Code is not on the statement', 'Code already used on another receipt');

insert into found
select 2, s.receipt_no, s.receipt_no, s.mpesa_code, s.corrected_time, s.branch_id, s.cashier_id, null, s.amount,
    'cashier ' || s.cashier_id,
    'Code ' || s.mpesa_code || ' already paid for receipt ' || m.receipt_no || ' (cashier ' || m.cashier_id || '), '
        || round((epoch(s.corrected_time) - epoch(m.corrected_time)) / 60)::int || ' minutes earlier. The payment was ' || kes(m.paid_in) || ', enough for one receipt.'
from sale_facts s
join match_facts m on m.transaction_code = s.mpesa_code
where s.detail = 'Code already used on another receipt' and not s.is_voided;

insert into found
select 3, r.transaction_code, null, r.transaction_code, min(s.corrected_time), min(s.branch_id), min(s.cashier_id), min(p.customer_ref),
    sum(s.amount) - min(p.paid_in),
    'cashier ' || min(s.cashier_id),
    'Receipts ' || string_agg(r.receipt_no, ' and ' order by r.receipt_no) || ' total ' || kes(sum(s.amount)) || ' but share one payment of ' || kes(min(p.paid_in)) || '.'
from review_list r
join sale_facts s on s.receipt_no = r.receipt_no
join statement p on p.transaction_code = r.transaction_code
where r.step = 1 and r.reason like 'code is on several receipts%'
group by r.transaction_code;

-- Everything else on the review list, one row per receipt.
insert into found
select 25, r.receipt_no, r.receipt_no, if(count(*) = 1, min(r.transaction_code), null), min(s.corrected_time), min(s.branch_id), min(s.cashier_id), null,
    min(s.amount), null,
    'Possible payment: ' || string_agg(r.transaction_code || ' (' || r.reason || ', ' || round(r.gap_seconds / 60)::int || ' minutes after the sale)', '; ' order by r.transaction_code) || '.'
from review_list r
join sale_facts s on s.receipt_no = r.receipt_no
where r.reason not like 'code is on several receipts%'
group by r.receipt_no;


-- MONEY TAKEN BACK OR PAID OUT ------------------------------------------------
-- One payment can cover two receipts, so the receipts are grouped.
insert into found
select 4, r.transaction_code, min(m.receipt_no), r.original_code, r.completed_at, r.branch_id, min(m.cashier_id), r.customer_ref, r.withdrawn,
    'customer ' || r.customer_ref,
    'Payment ' || r.original_code || ' was reversed ' || round((epoch(r.completed_at) - epoch(min(m.completed_at))) / 3600, 1) || ' hours later. Receipt ' || string_agg(m.receipt_no, ' and ' order by m.receipt_no) || ' still shows as completed.'
from statement r
join match_facts m on m.transaction_code = r.original_code
where r.transaction_type = 'Reversal' and not m.is_voided
group by r.transaction_code, r.original_code, r.completed_at, r.branch_id, r.customer_ref, r.withdrawn;

insert into found
select 26, transaction_code, null, transaction_code, completed_at, branch_id, null, customer_ref, withdrawn,
    'customer ' || customer_ref,
    'Reverses payment ' || coalesce(original_code, '(not given)') || ', which is not matched to any sale.'
from statement
where transaction_type = 'Reversal'
  and (original_code is null or original_code not in (select transaction_code from matches));

-- The rules: a supervisor must approve, and the money must go to the payer.
insert into found
with refund_facts as (
    select
        r.*, out.customer_ref as refunded_to, m.customer_ref as paid_by,
        a.role is distinct from 'Supervisor' or r.approved_by = r.cashier_id as approval_broken,
        out.customer_ref is distinct from m.customer_ref as customer_differs
    from refunds r
    left join cashiers a on a.cashier_id = r.approved_by
    join statement out on out.transaction_code = r.mpesa_code
    left join match_facts m on m.receipt_no = r.receipt_no
)
select 5, refund_no, receipt_no, mpesa_code, refund_time, branch_id, cashier_id, refunded_to, amount,
    'cashier ' || cashier_id,
    concat_ws(' ',
        if(approval_broken, 'Approved by ' || approved_by || ', who is not a supervisor' || if(approved_by = cashier_id, ' and also gave the refund.', '.'), null),
        if(customer_differs, 'Sent to ' || refunded_to || ', but ' || coalesce(paid_by, 'an unknown customer') || ' paid for the sale.', null))
from refund_facts
where approval_broken or customer_differs;

-- Every refund should be in both the shop's refund file and the till statement.
insert into found
select 27, coalesce(r.mpesa_code, p.transaction_code), r.receipt_no, coalesce(r.mpesa_code, p.transaction_code),
    coalesce(p.completed_at, r.refund_time), coalesce(p.branch_id, r.branch_id), r.cashier_id, p.customer_ref,
    abs(coalesce(p.withdrawn, 0) - coalesce(r.amount, 0)), null,
    case
        when r.refund_no is null then kes(p.withdrawn) || ' was refunded from the till, but the shop has no refund record.'
        when p.transaction_code is null then 'Refund ' || r.refund_no || ' for ' || kes(r.amount) || ' is recorded, but it is not on the statement.'
        else 'Refund ' || r.refund_no || ' is recorded as ' || kes(r.amount) || ', but ' || kes(p.withdrawn) || ' left the till.'
    end
from refunds r
full join (select * from statement where transaction_type = 'Refund') p on p.transaction_code = r.mpesa_code
where p.withdrawn is distinct from r.amount;


-- TILL TO BANK ----------------------------------------------------------------
insert into found
select
    case b.status when 'Not received' then 6 when 'Received short' then 7 else 20 end,
    b.transaction_code, null, b.transaction_code, w.completed_at, w.branch_id, null, null,
    b.withdrawn - coalesce(b.deposited, 0),
    case b.status when 'Not received' then 'shop ' || w.branch_id when 'Received short' then 'shortfall of ' || kes(b.withdrawn - b.deposited) end,
    case b.status
        when 'Not received' then kes(b.withdrawn) || ' left the till and was due the next day. No deposit has this reference.'
        when 'Received short' then kes(b.withdrawn) || ' left the till and ' || kes(b.deposited) || ' arrived.'
        else 'Left the till on the last night of the period. Due after the bank file ends.'
    end
from bank_matches b
join statement w on w.transaction_code = b.transaction_code
where b.status in ('Not received', 'Received short', 'In transit');

insert into found
select if(m.withdrawn is null, 29, 28), m.transaction_code || ' ' || m.till_number, null, m.transaction_code, m.deposit_date, b.branch_id, null, null,
    m.deposited - coalesce(m.withdrawn, 0), null,
    if(m.withdrawn is null, kes(m.deposited) || ' arrived, but this till has no withdrawal with this reference.',
        kes(m.withdrawn) || ' left the till and ' || kes(m.deposited) || ' arrived.')
from bank_matches m
join branches b on b.till_number = m.till_number
where m.status in ('Received over', 'Deposit with no withdrawal');


-- MATCHED, BUT SOMETHING DISAGREES --------------------------------------------
insert into found
select if(sale_amount > payment_share, 8, 9), receipt_no, receipt_no, transaction_code, corrected_time, branch_id, cashier_id, customer_ref,
    abs(sale_amount - payment_share), null,
    'Sale is ' || kes(sale_amount) || ' and payment is ' || kes(payment_share) || '.'
        || if(floor(sale_amount / 10) = payment_share, ' The sale has one extra digit at the end.', '')
from match_facts
where sale_amount <> payment_share and not is_voided;

insert into found
select 10, receipt_no, receipt_no, transaction_code, corrected_time, branch_id, cashier_id, customer_ref, payment_share, null,
    'Sold at ' || branch_id || ' but paid into ' || paid_till || ' (' || paid_branch_id || '). Code, amount and time agree.'
from match_facts where not same_till and not is_voided;

-- Listed under the shop whose till holds the money.
insert into found
with voided as (
    select
        *,
        receipt_no in (select receipt_no from refunds)
            or transaction_code in (select original_code from statement where original_code is not null) as returned
    from match_facts
    where is_voided
)
select if(returned, 30, 11), receipt_no, receipt_no, transaction_code, corrected_time, paid_branch_id, cashier_id, customer_ref, payment_share, null,
    'The sale is voided, ' || if(returned, 'and payment ' || transaction_code || ' was refunded or reversed.',
        'but payment ' || transaction_code || ' was received and has not been refunded or reversed.')
from voided;


-- PAYMENTS WITH NO M-PESA SALE ------------------------------------------------
create or replace temp view unmatched_payments as
select u.*, b.branch_id
from payment_status u
join branches b on b.till_number = u.till_number
where u.status = 'Unmatched';

-- The payment that was matched, and an extra one from the same customer.
create or replace temp table double_payments as
select u.transaction_code, m.receipt_no, m.transaction_code as first_code, m.cashier_id,
    abs(epoch(u.completed_at) - epoch(m.completed_at))::int as seconds_apart
from unmatched_payments u
join match_facts m
    on m.customer_ref = u.customer_ref and m.paid_till = u.till_number and m.paid_in = u.paid_in
    and abs(epoch(u.completed_at) - epoch(m.completed_at)) <= getvariable('double_payment_seconds')
qualify row_number() over (partition by u.transaction_code order by seconds_apart) = 1;

-- A cash sale at the same till, for the same amount, at the same time. Used only
-- if there is exactly one candidate on each side.
create or replace temp table recorded_as_cash as
select u.transaction_code, s.receipt_no, s.cashier_id,
    (epoch(u.completed_at) - epoch(s.corrected_time))::int as gap_seconds
from unmatched_payments u
join sale_facts s
    on s.payment_method = 'Cash' and not s.is_voided
    and s.till_number = u.till_number and s.amount = u.paid_in
    and abs(epoch(u.completed_at) - epoch(s.corrected_time)) <= getvariable('normal_gap_seconds')
where u.transaction_code not in (select transaction_code from double_payments)
qualify count(*) over (partition by u.transaction_code) = 1 and count(*) over (partition by s.receipt_no) = 1;

insert into found
select 12, u.transaction_code, d.receipt_no, u.transaction_code, u.completed_at, u.branch_id, d.cashier_id, u.customer_ref, u.paid_in, null,
    'Same customer, till and amount as payment ' || d.first_code || ', ' || d.seconds_apart || ' seconds apart. Only one sale (' || d.receipt_no || ') was recorded.'
from unmatched_payments u
join double_payments d on d.transaction_code = u.transaction_code;

insert into found
select 13, u.transaction_code, c.receipt_no, u.transaction_code, u.completed_at, u.branch_id, c.cashier_id, u.customer_ref, u.paid_in, null,
    'Cash receipt ' || c.receipt_no || ' has the same till and amount, ' || abs(c.gap_seconds) || ' seconds from the payment. No M-Pesa sale fits.'
from unmatched_payments u
join recorded_as_cash c on c.transaction_code = u.transaction_code;

insert into found
select 14, transaction_code, null, transaction_code, completed_at, branch_id, null, customer_ref, paid_in, null,
    'No M-Pesa or cash sale fits this payment, and it is not a repeat of another one.'
from unmatched_payments
where transaction_code not in (select transaction_code from double_payments)
  and transaction_code not in (select transaction_code from recorded_as_cash);


-- TYPING, CLOCK AND NORMAL EVENTS ---------------------------------------------
insert into found
select if(step = 2, 15, 17), receipt_no, receipt_no, transaction_code, corrected_time, branch_id, cashier_id, customer_ref, payment_share, null,
    if(step = 2, 'Typed ' || typed_code || ', payment is ' || transaction_code || '. ', 'No code typed. Matched to ' || transaction_code || '. ')
        || 'Till, amount and time agree.'
from match_facts where step in (2, 3);

-- Cleaning puts these codes in capitals, so they match exactly in step 1.
insert into found
select 16, receipt_no, receipt_no, transaction_code, corrected_time, branch_id, cashier_id, customer_ref, payment_share, null,
    'Typed ' || typed_code || ', payment is ' || transaction_code || '. Only the capitals differ.'
from match_facts
where step = 1 and typed_code <> transaction_code;

insert into found
select 18, branch_id || ' ' || sale_date, null, null, sale_date, branch_id, null, null, 0, null,
    'Payments were ' || round(median_gap_seconds / 60)::int || ' minutes after the sale time, at the middle of ' || sales_compared || ' sales with an exact code.'
from shop_clock where correction_seconds <> 0;

insert into found
select 21, receipt_no, receipt_no, transaction_code, corrected_time, branch_id, cashier_id, customer_ref, payment_share, null,
    'Payment confirmed ' || round(gap_seconds / 60)::int || ' minutes after the sale. The code agrees.'
from match_facts where gap_seconds > getvariable('normal_gap_seconds');

insert into found
select 22, transaction_code, null, transaction_code, min(corrected_time), min(branch_id), min(cashier_id), min(customer_ref), min(paid_in), null,
    'Receipts ' || string_agg(receipt_no, ' and ' order by receipt_no) || ' add up to the payment exactly.'
from match_facts
where method = 'Exact code, one payment for two receipts'
group by transaction_code;

insert into found
select 23, receipt_no, receipt_no, null, corrected_time, branch_id, cashier_id, null, amount, null,
    'The sale is voided, has no code, and no payment is linked to it.'
from sale_facts where detail = 'Voided with no code, no payment expected';

-- The reference counts the copies. A row number would change as the file grows,
-- and the daily check would then report the same repeat as new every day.
insert into found
select 19, r.transaction_code || ' copy ' || (1 + row_number() over (partition by r.transaction_code order by r.source_row)), null, r.transaction_code, r.completed_at::timestamp, b.branch_id, null, r.customer_ref,
    r.paid_in::decimal(12, 2) + r.withdrawn::decimal(12, 2), null,
    'File row ' || r.source_row || ' repeats an earlier row in every column, including the balance.'
from raw_mpesa_statement r
join branches b on b.till_number = r.till_number
where r.source_row not in (select source_row from statement);


-- THE FINAL TABLE -------------------------------------------------------------
create or replace table exceptions as
select
    'E' || lpad((row_number() over (order by f.type_no, f.event_time, f.reference))::varchar, 4, '0') as exception_id,
    t.group_name,
    t.exception_type,
    f.reference,
    f.event_time,
    f.branch_id,
    b.branch_name,
    f.cashier_id,
    f.customer_ref,
    f.receipt_no,
    f.transaction_code,
    f.value_kes,
    t.money_effect,
    case
        when f.pattern_key is null then null
        when count(*) over same_pattern >= getvariable('pattern_size') then 'Repeated: ' || count(*) over same_pattern || ' for ' || f.pattern_key
        else 'One-off'
    end as pattern,
    f.evidence,
    t.next_step
from found f
join exception_types t on t.type_no = f.type_no
join branches b on b.branch_id = f.branch_id
window same_pattern as (partition by f.type_no, f.pattern_key);
