# Choosing an alert threshold

The data is simulated. This file is written by `src/choose_threshold.py`, so do not edit it by hand. Costs are assumptions, counted in checks, not money.

### The assumptions

These are assumptions, not facts. PaySim's currency is made up, so costs are counted in "checks". A real business would replace them with its own figures.

| item | assumed_cost |
|---|---|
| Checking one false alert | 1 |
| Missing one fraud (main case) | 100 |
| Missing one fraud (also tried) | 50 and 200 |

### Main result: the threshold applied to the test days

Each threshold was chosen on validation days 13 and 14, then applied once to days 15 to 17. saving_percent is compared with having no alerts, when every fraud is missed.

| approach | alerts_per_day | fraud_caught | fraud_missed | false_alerts | precision_percent | recall_percent | cost | saving_percent |
|---|---|---|---|---|---|---|---|---|
| LightGBM | 4,494 | 656 | 166 | 12,827 | 4.9 | 79.8 | 29,427 | 64.2 |
| Simple rule | 2,094 | 419 | 403 | 5,863 | 6.7 | 51.0 | 46,163 | 43.8 |
| Logistic regression | 592 | 331 | 491 | 1,445 | 18.6 | 40.3 | 50,545 | 38.5 |

### How much does the answer depend on the assumed cost?

LightGBM on the test days. The dearer a missed fraud is, the lower the threshold and the more alerts are worth checking. break_even is 1 / (missed_fraud_cost + 1), the best threshold if the scores were exact probabilities. It is a check on the chosen threshold, not used to choose it.

| missed_fraud_cost | threshold | break_even | alerts_per_day | precision_percent | recall_percent | cost | saving_percent |
|---|---|---|---|---|---|---|---|
| 50 | 0.03118 | 0.01961 | 1,262 | 13.2 | 60.7 | 19,437 | 52.7 |
| 100 | 0.00913 | 0.0099 | 4,494 | 4.9 | 79.8 | 29,427 | 64.2 |
| 200 | 0.00526 | 0.00498 | 5,597 | 4.0 | 80.8 | 47,728 | 71.0 |

### What if the team can only check a fixed number?

LightGBM. For each limit, the lowest threshold that stayed within it on the validation days, then applied to the test days. validation_alerts_per_day can be well under the limit, because many validation transactions share one score and must be alerted together or not at all.

| most_alerts_per_day | threshold | validation_alerts_per_day | test_alerts_per_day | test_precision_percent | test_recall_percent | test_cost |
|---|---|---|---|---|---|---|
| 100 | 0.54783 | 100 | 108 | 88.9 | 34.9 | 53,536 |
| 300 | 0.37116 | 268 | 135 | 79.6 | 39.3 | 49,983 |
| 1,000 | 0.17714 | 993 | 263 | 47.1 | 45.3 | 45,417 |
| 2,000 | 0.03102 | 2,000 | 1,269 | 13.2 | 60.9 | 35,407 |
| 5,000 | 0.00905 | 4,999 | 4,511 | 4.9 | 79.9 | 29,376 |

### Does the threshold hold up over time?

The same LightGBM threshold in each period, with a missed fraud costing 100. best_possible_cost is what the cheapest threshold for that period would have cost, which nobody could know in advance.

| split | alerts_per_day | precision_percent | recall_percent | cost | best_possible_cost | saving_percent |
|---|---|---|---|---|---|---|
| validation | 4,979 | 3.9 | 79.7 | 19,468 | 19,468 | 60.1 |
| test | 4,494 | 4.9 | 79.8 | 29,427 | 29,193 | 64.2 |
| late test | 788 | 26.4 | 80.7 | 72,234 | 63,758 | 78.5 |

### What if we count whole frauds, not rows?

Most frauds are two rows: a transfer and a cash-out for the same amount in the same hour. The main result charges for each missed row. If one alert is enough to act, that counts some frauds twice. Here a fraud is one hour and amount, and is missed only if none of its rows has an alert. The threshold is chosen again on the validation days. This check was added after seeing the main result, so the main threshold was not changed.

| threshold_chosen_by | threshold | alerts_per_day | frauds | frauds_with_an_alert | false_alerts | cost_per_whole_fraud |
|---|---|---|---|---|---|---|
| Rows (main result) | 0.00913 | 4,494 | 405 | 402 | 12,827 | 13,127 |
| Whole frauds | 0.02262 | 1,590 | 405 | 308 | 4,242 | 13,942 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Transactions lost or repeated | 0 |
| Validation cost that changes when the threshold is applied | 0 |
| Results where caught and missed do not add up | 0 |
| Missing approach, cost or period | 0 |
