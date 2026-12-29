-- Check the thresholds, then report them.

create or replace temp view results as
select
    *,
    round(alerts / days)::int as alerts_per_day,
    round(100.0 * fraud_caught / nullif(alerts, 0), 1) as precision_percent,
    round(100.0 * fraud_caught / fraud, 1) as recall_percent,
    round(100.0 * (cost_of_no_alerts - cost) / cost_of_no_alerts, 1) as saving_percent
from threshold_results;

-- src/choose_threshold.py stops with an error if any problem_count is not 0.
create or replace table threshold_checks as
select 'Transactions lost or repeated' as check_name,
    (select count(*) from long_scores) - 3 * (select count(*) from model_scores) as problem_count
union all
select 'Validation cost that changes when the threshold is applied', count(*)
from threshold_results r
join chosen_thresholds t on t.approach = r.approach and t.missed_fraud_cost = r.missed_fraud_cost
where r.split = 'validation' and r.cost <> t.validation_cost
union all
select 'Results where caught and missed do not add up', count(*)
from threshold_results where fraud_caught + fraud_missed <> fraud or fraud_caught + false_alerts <> alerts
union all
select 'Missing approach, cost or period', abs(count(*) - 27) from threshold_results;

-- title: The assumptions
-- note: These are assumptions, not facts. PaySim's currency is made up, so costs are counted in "checks". A real business would replace them with its own figures.
select 'Checking one false alert' as item, '1' as assumed_cost
union all
select 'Missing one fraud (main case)', missed_fraud_cost::varchar from cost_assumptions where is_main
union all
select 'Missing one fraud (also tried)', string_agg(missed_fraud_cost::varchar, ' and ' order by missed_fraud_cost) from cost_assumptions where not is_main;

-- title: Main result: the threshold applied to the test days
-- note: Each threshold was chosen on validation days 13 and 14, then applied once to days 15 to 17. saving_percent is compared with having no alerts, when every fraud is missed.
select approach, alerts_per_day, fraud_caught, fraud_missed, false_alerts, precision_percent, recall_percent, cost, saving_percent
from results
where split = 'test' and is_main
order by cost;

-- title: How much does the answer depend on the assumed cost?
-- note: LightGBM on the test days. The dearer a missed fraud is, the lower the threshold and the more alerts are worth checking. break_even is 1 / (missed_fraud_cost + 1), the best threshold if the scores were exact probabilities. It is a check on the chosen threshold, not used to choose it.
select r.missed_fraud_cost, round(t.threshold, 5) as threshold, round(1 / (r.missed_fraud_cost + 1), 5) as break_even,
    r.alerts_per_day, r.precision_percent, r.recall_percent, r.cost, r.saving_percent
from results r
join chosen_thresholds t on t.approach = r.approach and t.missed_fraud_cost = r.missed_fraud_cost
where r.split = 'test' and r.approach = 'LightGBM'
order by r.missed_fraud_cost;

-- title: What if the team can only check a fixed number?
-- note: LightGBM. For each limit, the lowest threshold that stayed within it on the validation days, then applied to the test days. validation_alerts_per_day can be well under the limit, because many validation transactions share one score and must be alerted together or not at all.
with limits as (
    select unnest([100, 300, 1000, 2000, 5000]) as most_alerts_per_day
),
validation_days as (
    select count(distinct day) as days from long_scores where split = 'validation'
),
picked as (
    select l.most_alerts_per_day, v.threshold, round((v.fraud_caught + v.false_alerts) / d.days)::int as validation_alerts_per_day
    from limits l
    cross join validation_days d
    join validation_thresholds v on v.approach = 'LightGBM' and v.fraud_caught + v.false_alerts <= l.most_alerts_per_day * d.days
    qualify row_number() over (partition by l.most_alerts_per_day order by v.threshold) = 1
)
select
    p.most_alerts_per_day, round(p.threshold, 5) as threshold, p.validation_alerts_per_day,
    round(count(*) filter (s.score >= p.threshold) / count(distinct s.day))::int as test_alerts_per_day,
    round(100.0 * count(*) filter (s.is_fraud and s.score >= p.threshold) / count(*) filter (s.score >= p.threshold), 1) as test_precision_percent,
    round(100.0 * count(*) filter (s.is_fraud and s.score >= p.threshold) / count(*) filter (s.is_fraud), 1) as test_recall_percent,
    count(*) filter (s.is_fraud and s.score < p.threshold) * c.missed_fraud_cost
        + count(*) filter (not s.is_fraud and s.score >= p.threshold) as test_cost
from picked p
join long_scores s on s.approach = 'LightGBM' and s.split = 'test'
join cost_assumptions c on c.is_main
group by p.most_alerts_per_day, p.threshold, p.validation_alerts_per_day, c.missed_fraud_cost
order by p.most_alerts_per_day;

-- title: Does the threshold hold up over time?
-- note: The same LightGBM threshold in each period, with a missed fraud costing 100. best_possible_cost is what the cheapest threshold for that period would have cost, which nobody could know in advance.
with by_score as (
    select split, score, count(*) filter (is_fraud) as fraud, count(*) filter (not is_fraud) as normal
    from long_scores where approach = 'LightGBM' group by split, score
),
running as (
    select split,
        (sum(fraud) over (partition by split) - sum(fraud) over (partition by split order by score desc))
            * (select missed_fraud_cost from cost_assumptions where is_main)
        + sum(normal) over (partition by split order by score desc) as cost
    from by_score
),
best as (
    select split, min(cost) as best_possible_cost from running group by split
)
select r.split, r.alerts_per_day, r.precision_percent, r.recall_percent, r.cost, b.best_possible_cost, r.saving_percent
from results r join best b on b.split = r.split
where r.approach = 'LightGBM' and r.is_main
order by case r.split when 'validation' then 1 when 'test' then 2 else 3 end;

-- title: What if we count whole frauds, not rows?
-- note: Most frauds are two rows: a transfer and a cash-out for the same amount in the same hour. The main result charges for each missed row. If one alert is enough to act, that counts some frauds twice. Here a fraud is one hour and amount, and is missed only if none of its rows has an alert. The threshold is chosen again on the validation days. This check was added after seeing the main result, so the main threshold was not changed.
with fraud_events as (
    select split, true as is_fraud, max(score) as score
    from long_scores where approach = 'LightGBM' and is_fraud
    group by split, step, amount
),
units as (
    select * from fraud_events
    union all
    select split, false, score from long_scores where approach = 'LightGBM' and not is_fraud
),
running as (
    select score as threshold,
        (sum(count(*) filter (is_fraud)) over () - sum(count(*) filter (is_fraud)) over (order by score desc)) * any_value(c.missed_fraud_cost)
        + sum(count(*) filter (not is_fraud)) over (order by score desc) as cost
    from units join cost_assumptions c on c.is_main
    where split = 'validation'
    group by score
),
options as (
    select 1 as place, 'Rows (main result)' as threshold_chosen_by, threshold from chosen_thresholds where approach = 'LightGBM' and is_main
    union all
    select 2, 'Whole frauds', (select threshold from running order by cost, threshold desc limit 1)
)
select
    o.threshold_chosen_by, round(o.threshold, 5) as threshold,
    (select round(count(*) filter (score >= o.threshold) / count(distinct day))::int from long_scores where approach = 'LightGBM' and split = 'test') as alerts_per_day,
    count(*) filter (u.is_fraud) as frauds,
    count(*) filter (u.is_fraud and u.score >= o.threshold) as frauds_with_an_alert,
    count(*) filter (not u.is_fraud and u.score >= o.threshold) as false_alerts,
    count(*) filter (u.is_fraud and u.score < o.threshold) * any_value(c.missed_fraud_cost)
        + count(*) filter (not u.is_fraud and u.score >= o.threshold) as cost_per_whole_fraud
from options o cross join units u join cost_assumptions c on c.is_main
where u.split = 'test'
group by o.place, o.threshold_chosen_by, o.threshold
order by o.place;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from threshold_checks;
