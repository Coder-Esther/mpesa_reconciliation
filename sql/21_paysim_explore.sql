-- Explore PaySim. Shape, time and account history use every row, because a
-- sample would break them. Amounts and hours use the 10% sample.

-- src/explore_paysim.py stops with an error if any problem_count is not 0.
create or replace table paysim_checks as
select 'Rows different from the 6,362,620 in the file' as check_name, abs(count(*) - 6362620) as problem_count from paysim
union all
select 'Rows with a blank value', count(*) from paysim
where step is null or type is null or amount is null or sender is null or receiver is null or is_fraud is null or is_flagged_fraud is null
    or sender_old_balance is null or sender_new_balance is null or receiver_old_balance is null or receiver_new_balance is null
union all
select 'Repeated rows', (select count(*) from paysim) - (select count(*) from (select distinct * exclude row_id from paysim))
union all
select 'Fraud outside TRANSFER and CASH_OUT', count(*) from paysim where is_fraud and type not in ('TRANSFER', 'CASH_OUT')
union all
select 'Rows out of step order', count(*) from (select step, lag(step) over (order by row_id) as previous from paysim) where previous > step;

-- title: The full dataset
select count(*) as transactions, count(*) filter (is_fraud) as fraud, round(100.0 * count(*) filter (is_fraud) / count(*), 4) as fraud_percent, max(step) as hours, max(day) as days, min(amount) as smallest_amount, max(amount) as largest_amount
from paysim;

-- title: Does the 10% sample keep the true fraud rate?
-- note: standard_error is how far a random 10% sample would usually land from the full rate.
with rates as (
    select 'Full data' as data, 1 as sort, count(*) as transactions, count(*) filter (is_fraud) as fraud, avg(is_fraud::int) as rate, median(amount) as middle_amount from paysim
    union all
    select 'Random 10% sample', 2, count(*), count(*) filter (is_fraud), avg(is_fraud::int), median(amount) from paysim_sample
)
select data, transactions, fraud, round(100 * rate, 4) as fraud_percent, round(100 * sqrt(rate * (1 - rate) / transactions), 4)::varchar as standard_error, middle_amount::decimal(14, 2) as middle_amount
from rates order by sort;

-- title: Is the sampling method fair?
-- note: Our sample's fraud rate is a little high, so we checked all ten possible 10% samples. They centre on the true rate, and ours (sample 0) is the highest by luck. We kept it, because choosing a nicer-looking sample would be cherry-picking. It is only for exploring.
select (hash(row_id) % 10)::int as sample, count(*) as transactions, count(*) filter (is_fraud) as fraud, round(100.0 * avg(is_fraud::int), 4) as fraud_percent
from paysim
group by sample
order by sample;

-- title: Why evaluation data must keep the true rate
-- note: One simple rule, "a transfer or cash-out over 200,000", scored on two versions of the same data. The balanced version keeps every fraud and an equal number of random normal rows. The rule is identical, and it catches the same fraud, but its precision looks far better than it would be in real use.
with normal_ranked as (
    select *, row_number() over (order by hash(row_id)) as place from paysim where not is_fraud
),
versions as (
    select 'True rate' as evaluation_data, 1 as sort, type, amount, is_fraud from paysim
    union all
    select 'Balanced 50/50', 2, type, amount, is_fraud from paysim where is_fraud
    union all
    select 'Balanced 50/50', 2, type, amount, is_fraud from normal_ranked where place <= (select count(*) from paysim where is_fraud)
),
scored as (
    select *, type in ('TRANSFER', 'CASH_OUT') and amount > 200000 as alert from versions
)
select evaluation_data, round(100.0 * avg(is_fraud::int), 2) as fraud_percent, count(*) filter (alert) as alerts, count(*) filter (alert and is_fraud) as fraud_caught,
    round(100.0 * count(*) filter (alert and is_fraud) / count(*) filter (is_fraud), 1) as recall_percent,
    round(100.0 * count(*) filter (alert and is_fraud) / count(*) filter (alert), 2) as precision_percent
from scored
group by evaluation_data, sort
order by sort;

-- title: Fraud by transaction type
-- note: All fraud is in two types. The model only needs to look at those.
select type, count(*) as transactions, count(*) filter (is_fraud) as fraud, round(100.0 * avg(is_fraud::int), 3) as fraud_percent
from paysim
group by type
order by transactions desc;

-- title: Fraud by day
-- note: Fraud is steady, but normal traffic collapses after day 17. So the fraud rate jumps because the simulation runs out of normal customers, not because there is more fraud. On day 31 every transaction is fraud.
select day, count(*) as transactions, count(*) filter (is_fraud) as fraud, round(100.0 * avg(is_fraud::int), 3) as fraud_percent
from paysim
group by day
order by day;

-- title: Busy and quiet periods
select
    case when day <= 17 then 'Days 1 to 17' when day <= 30 then 'Days 18 to 30' else 'Day 31' end as period,
    count(*) as transactions, count(*) filter (is_fraud) as fraud, round(100.0 * avg(is_fraud::int), 3) as fraud_percent,
    count(*) // count(distinct day) as transactions_per_day, count(*) filter (is_fraud) // count(distinct day) as fraud_per_day
from paysim
group by period
order by min(day);

-- title: Fraud by hour of the day (10% sample)
-- note: Fraud happens evenly around the clock, but normal customers sleep. Hour will look like a powerful signal. In real life fraudsters may not behave this way, so treat it with care.
select
    case when hour between 0 and 7 then '00:00 to 08:00' when hour between 8 and 19 then '08:00 to 20:00' else '20:00 to 24:00' end as time_of_day,
    count(*) as transactions, count(*) filter (is_fraud) as fraud, round(100.0 * avg(is_fraud::int), 3) as fraud_percent
from paysim_sample
group by time_of_day
order by time_of_day;

-- title: Amounts of transfers and cash-outs (10% sample)
select
    type, if(is_fraud, 'Fraud', 'Normal') as kind, count(*) as transactions,
    quantile_cont(amount, 0.1)::decimal(14, 2) as lowest_tenth_below, median(amount)::decimal(14, 2) as middle_amount, quantile_cont(amount, 0.9)::decimal(14, 2) as highest_tenth_above, max(amount) as largest
from paysim_sample
where type in ('TRANSFER', 'CASH_OUT')
group by type, is_fraud
order by type, kind;

-- title: Odd fraud amounts
select 'Fraud of exactly 10,000,000' as item, count(*) as transactions from paysim where is_fraud and amount = 10000000
union all
select 'Normal transactions of exactly 10,000,000', count(*) from paysim where not is_fraud and amount = 10000000
union all
select 'Fraud with an amount of 0', count(*) from paysim where is_fraud and amount = 0
union all
select 'Normal transactions with an amount of 0', count(*) from paysim where not is_fraud and amount = 0;

-- title: One fraud, two rows
-- note: Almost every fraud transfer has a fraud cash-out for the same amount in the same hour. So most fraud rows look like pairs, not separate events. The account names do not link them, so we cannot follow the money from account to account.
select
    count(*) as fraud_transfers,
    count(*) filter (exists (select 1 from paysim c where c.is_fraud and c.type = 'CASH_OUT' and c.step = t.step and c.amount = t.amount)) as with_a_matching_cash_out,
    count(*) filter (exists (select 1 from paysim c where c.type = 'CASH_OUT' and c.sender = t.receiver)) as cash_out_by_the_same_account
from paysim t
where t.is_fraud and t.type = 'TRANSFER';

-- title: How often accounts appear again
-- note: A sender almost never appears twice, so there is no sender history to learn from. Receivers do repeat, so features can use a receiver's past.
select 'Sender' as account, count(*) as accounts, count(*) filter (times = 1) as seen_once, round(100.0 * count(*) filter (times = 1) / count(*), 2) as seen_once_percent, max(times) as most_times
from (select sender, count(*) as times from paysim group by sender)
union all
select 'Receiver of a transfer or cash-out', count(*), count(*) filter (times = 1), round(100.0 * count(*) filter (times = 1) / count(*), 2), max(times)
from (select receiver, count(*) as times from paysim where type in ('TRANSFER', 'CASH_OUT') group by receiver);

-- title: Is the receiver new? (transfers and cash-outs)
-- note: "New" means the receiver had no transaction of any type in an earlier hour. Transactions in the same hour do not count, because we do not know their order.
with first_seen as (
    select receiver, min(step) as first_step from paysim group by receiver
)
select if(p.is_fraud, 'Fraud', 'Normal') as kind, count(*) as transactions, count(*) filter (f.first_step = p.step) as new_receiver, round(100.0 * count(*) filter (f.first_step = p.step) / count(*), 1) as new_receiver_percent
from paysim p
join first_seen f on f.receiver = p.receiver
where p.type in ('TRANSFER', 'CASH_OUT')
group by p.is_fraud
order by kind;

-- title: The built-in flag
-- note: isFlaggedFraud is the simulation's own alert. It catches almost nothing.
select count(*) filter (is_flagged_fraud) as flagged, count(*) filter (is_flagged_fraud and is_fraud) as flagged_and_fraud, count(*) filter (is_fraud) as all_fraud, round(100.0 * count(*) filter (is_flagged_fraud and is_fraud) / count(*) filter (is_fraud), 2) as recall_percent
from paysim;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from paysim_checks;
