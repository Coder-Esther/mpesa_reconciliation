-- Check the model table, then report it.

create or replace temp view splits as
select * from (values
    ('train', 1, 'Fit the models'),
    ('validation', 2, 'Choose settings and the alert threshold'),
    ('test', 3, 'Main result, used once'),
    ('late test', 4, 'Does the model cope when traffic changes?'),
    ('left out', 5, 'Day 31 has no normal transactions')
) as v(split, place, purpose);

-- Rebuild the history a second, slower way for 5,000 random transactions: join
-- each one to the same receiver's rows from strictly earlier hours.
create or replace temp table history_recheck as
with picked as (
    select m.*, p.receiver
    from model_data m join paysim p on p.row_id = m.row_id
    order by hash(m.row_id) limit 5000
)
select
    k.row_id,
    k.receiver_past_count, k.receiver_count_last_24h, k.receiver_past_total, k.hours_since_receiver_seen,
    count(e.row_id) as recheck_count,
    count(e.row_id) filter (e.step >= k.step - 24) as recheck_last_24h,
    coalesce(sum(e.amount), 0)::double as recheck_total,
    k.step - max(e.step) as recheck_hours_since
from picked k
left join paysim e on e.receiver = k.receiver and e.step < k.step
group by k.row_id, k.step, k.receiver_past_count, k.receiver_count_last_24h, k.receiver_past_total, k.hours_since_receiver_seen;

-- src/build_features.py stops with an error if any problem_count is not 0.
create or replace table feature_checks as
select 'Transfers and cash-outs lost or repeated' as check_name,
    abs((select count(*) from model_data) - (select count(*) from paysim where type in ('TRANSFER', 'CASH_OUT')))
    + (select count(*) - count(distinct row_id) from model_data) as problem_count
union all
select 'Fraud lost', abs((select count(*) from model_data where is_fraud) - (select count(*) from paysim where is_fraud))
union all
select 'Balance, flag or account columns in the model table', count(*)
from duckdb_columns()
where table_name = 'model_data'
  and (column_name like '%balance%' or column_name like '%flag%' or column_name in ('sender', 'receiver', 'type'))
union all
select 'Splits that overlap in time', count(*)
from (select split, min(step) as first_step, max(step) as last_step from model_data group by split) a
join (select split, min(step) as first_step, max(step) as last_step from model_data group by split) b
    on a.split < b.split and a.first_step <= b.last_step and b.first_step <= a.last_step
union all
select 'Rechecked transactions whose history differs', count(*)
from history_recheck
where receiver_past_count <> recheck_count
   or receiver_count_last_24h <> recheck_last_24h
   or abs(receiver_past_total - recheck_total) > 0.01
   or hours_since_receiver_seen is distinct from recheck_hours_since
union all
select 'History that is not from an earlier hour', count(*) from model_data where hours_since_receiver_seen < 1;

-- title: Why the balance columns are left out
-- note: Simple yes/no rules made from the excluded columns, on all transfers and cash-outs. PaySim cancels fraudulent transactions, so the balances show the outcome. The [dataset page](https://www.kaggle.com/datasets/ealaxi/paysim1) says these columns must not be used for fraud detection. A rule this perfect is a warning sign, not a success.
with rules as (
    select 'Amount equals the sender''s old balance' as rule, amount = sender_old_balance as alert, is_fraud from paysim where type in ('TRANSFER', 'CASH_OUT')
    union all
    select 'Receiver''s balance is 0 before and after', receiver_old_balance = 0 and receiver_new_balance = 0, is_fraud from paysim where type in ('TRANSFER', 'CASH_OUT')
    union all
    select 'isFlaggedFraud is 1', is_flagged_fraud, is_fraud from paysim where type in ('TRANSFER', 'CASH_OUT')
)
select rule, count(*) filter (alert) as alerts, count(*) filter (alert and is_fraud) as fraud_caught,
    round(100.0 * count(*) filter (alert and is_fraud) / count(*) filter (alert), 1) as precision_percent,
    round(100.0 * count(*) filter (alert and is_fraud) / count(*) filter (is_fraud), 1) as recall_percent
from rules
group by rule
order by recall_percent desc;

-- title: What is left out, and why
select * from (values
    ('oldbalanceOrg, newbalanceOrig, oldbalanceDest, newbalanceDest', 'They reveal the outcome, because fraud is cancelled in the simulation.'),
    ('isFlaggedFraud', 'It is another system''s answer, not information about the transaction. It is also true for only 16 rows.'),
    ('nameOrig, nameDest', 'A model could memorise accounts instead of learning behaviour. The receiver is used only to look up its past.'),
    ('step, day', 'They would teach the model which days had less traffic, and future days never repeat. Used only to split the data.'),
    ('Another transaction for the same amount in the same hour', 'It marks almost every fraud, but the matching row may come later in the hour, so it may not be known in time.'),
    ('Earlier fraud on the receiver', 'Fraud is usually confirmed days or weeks later. We do not know when, so using it could leak.')
) as v(left_out, reason);

-- title: What the models can use
select * from (values
    ('is_transfer', 'Transaction', '1 for a transfer, 0 for a cash-out'),
    ('amount', 'Transaction', 'Amount'),
    ('hour', 'Transaction', 'Hour of the day, 0 to 23'),
    ('is_night', 'Transaction', '1 from 00:00 to 08:00'),
    ('receiver_is_new', 'Earlier hours', '1 if the receiver has not been seen before'),
    ('receiver_past_count', 'Earlier hours', 'Times the receiver has been seen, any type'),
    ('receiver_count_last_24h', 'Earlier hours', 'The same, in the last 24 hours only'),
    ('receiver_past_total', 'Earlier hours', 'Total amount of those transactions'),
    ('receiver_past_average', 'Earlier hours', 'Average amount of those transactions'),
    ('amount_vs_receiver_average', 'Both', 'Amount divided by that average'),
    ('hours_since_receiver_seen', 'Earlier hours', 'Hours since the receiver was last seen')
) as v(feature, known_from, meaning);

-- title: The time split
-- note: Each period comes after the one before it, and nothing is rebalanced. fraud_percent is the natural rate among transfers and cash-outs. It is higher than 0.13% because the types with no fraud are left out. One limit: the exploration in stage 9 looked at all 31 days, so the ideas for features were not completely blind to the test days. No model or threshold has been fitted to them.
select
    m.split, min(m.day) as first_day, max(m.day) as last_day, count(*) as transactions, count(*) filter (m.is_fraud) as fraud,
    round(100.0 * avg(m.is_fraud::int), 3) as fraud_percent, s.purpose
from model_data m join splits s on s.split = m.split
group by m.split, s.purpose, s.place
order by s.place;

-- title: Do the features separate fraud from normal? (training days only)
-- note: Looked at in the training days only, so the test days cannot influence our choices. Averages are for transactions where the value is known.
select
    if(is_fraud, 'Fraud', 'Normal') as kind, count(*) as transactions,
    round(100 * avg(is_transfer), 1) as transfer_percent,
    median(amount)::decimal(14, 2) as middle_amount,
    round(100 * avg(is_night), 1) as night_percent,
    round(100 * avg(receiver_is_new), 1) as new_receiver_percent,
    round(avg(receiver_past_count), 1) as average_past_count,
    round(median(amount_vs_receiver_average), 2) as middle_amount_vs_average
from model_data
where split = 'train'
group by is_fraud
order by kind;

-- title: Is history fair on early days?
-- note: On day 1 there is little past to look at, so more normal receivers seem new. From day 2 the share stays close to its long-run level, so the effect on training is small.
select
    case when day = 1 then 'Day 1' when day = 2 then 'Day 2' when day <= 12 then 'Days 3 to 12' when day <= 14 then 'Days 13 to 14' when day <= 17 then 'Days 15 to 17' else 'Days 18 to 30' end as period,
    round(100 * avg(receiver_is_new) filter (not is_fraud), 1) as new_receiver_percent_normal,
    round(avg(receiver_past_count) filter (not is_fraud), 1) as average_past_count_normal
from model_data
where day <= 30
group by period
order by min(day);

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error. The history of 5,000 random transactions is worked out a second way and compared.
select * from feature_checks;
