-- Choose the alert threshold that costs least.
--
--   cost = missed frauds x cost of a missed fraud
--        + false alerts  x cost of checking one
--
-- ASSUMPTIONS, not facts. PaySim's currency is made up, so costs are counted in
-- "checks": checking one false alert costs 1, and missing one fraud costs 100.
-- 50 and 200 are also tried, to see how much the answer depends on this.
create or replace table cost_assumptions as
select * from (values (50, false), (100, true), (200, false)) as v(missed_fraud_cost, is_main);

-- One row per transaction and approach, so all three are treated the same way.
create or replace temp view long_scores as
select row_id, split, step, day, is_fraud, amount, approach, score
from (select row_id, split, step, day, is_fraud, amount, rule as "Simple rule", logistic as "Logistic regression", lightgbm as "LightGBM" from model_scores)
unpivot (score for approach in ("Simple rule", "Logistic regression", "LightGBM"));

-- Every possible threshold on the VALIDATION days. If we alert on this score and
-- everything above it, how many frauds and false alerts do we get?
create or replace temp table validation_thresholds as
with by_score as (
    select approach, score, count(*) filter (is_fraud) as fraud, count(*) filter (not is_fraud) as normal
    from long_scores
    where split = 'validation'
    group by approach, score
)
select
    approach,
    score as threshold,
    sum(fraud) over highest_first as fraud_caught,
    sum(normal) over highest_first as false_alerts,
    sum(fraud) over (partition by approach) - sum(fraud) over highest_first as fraud_missed
from by_score
window highest_first as (partition by approach order by score desc);

-- The cheapest threshold for each approach and cost. If two cost the same, take
-- the higher one, because it raises fewer alerts.
create or replace table chosen_thresholds as
select
    v.approach, c.missed_fraud_cost, c.is_main, v.threshold,
    v.fraud_missed * c.missed_fraud_cost + v.false_alerts as validation_cost
from validation_thresholds v
cross join cost_assumptions c
qualify row_number() over (
    partition by v.approach, c.missed_fraud_cost
    order by v.fraud_missed * c.missed_fraud_cost + v.false_alerts, v.threshold desc
) = 1;

-- Apply the chosen thresholds, unchanged, to every period.
create or replace table threshold_results as
select
    s.split, s.approach, t.missed_fraud_cost, t.is_main,
    count(distinct s.day) as days,
    count(*) filter (s.score >= t.threshold) as alerts,
    count(*) filter (s.is_fraud) as fraud,
    count(*) filter (s.is_fraud and s.score >= t.threshold) as fraud_caught,
    count(*) filter (s.is_fraud and s.score < t.threshold) as fraud_missed,
    count(*) filter (not s.is_fraud and s.score >= t.threshold) as false_alerts,
    fraud_missed * t.missed_fraud_cost + false_alerts as cost,
    fraud * t.missed_fraud_cost as cost_of_no_alerts
from long_scores s
join chosen_thresholds t on t.approach = s.approach
group by s.split, s.approach, t.missed_fraud_cost, t.is_main;
