# Comparing fraud models

The data is simulated. This file is written by `src/train_models.py`, so do not edit it by hand. Amounts are in PaySim's own made-up currency, not KES.

### Main result: test days 15 to 17

PR-AUC sums up precision and recall over every possible threshold. Guessing at random would score 0.0016, the fraud rate. The other columns assume a team can check 300 alerts a day, and picks each day's highest scores. A perfect model would reach 89.1% precision, because some days have fewer than 300 frauds.

| approach | pr_auc | alerts | fraud_caught | precision_percent | recall_percent |
|---|---|---|---|---|---|
| Simple rule | 0.2985 | 900 | 284 | 31.6 | 34.5 |
| Logistic regression | 0.332 | 900 | 288 | 32.0 | 35.0 |
| LightGBM | 0.4618 | 900 | 382 | 42.4 | 46.5 |

### Different numbers of alerts

More alerts catch more fraud, but more of them are false.

| alerts_per_day | approach | fraud_caught | precision_percent | recall_percent |
|---|---|---|---|---|
| 100 | Simple rule | 197 | 65.7 | 24.0 |
| 100 | Logistic regression | 225 | 75.0 | 27.4 |
| 100 | LightGBM | 263 | 87.7 | 32.0 |
| 300 | Simple rule | 284 | 31.6 | 34.5 |
| 300 | Logistic regression | 288 | 32.0 | 35.0 |
| 300 | LightGBM | 382 | 42.4 | 46.5 |
| 1,000 | Simple rule | 376 | 12.5 | 45.7 |
| 1,000 | Logistic regression | 349 | 11.6 | 42.5 |
| 1,000 | LightGBM | 476 | 15.9 | 57.9 |

### Could the difference be luck?

The test hours were redrawn at random 300 times. The range covers 95% of the results. The last column is how often LightGBM beat that approach on the same hours.

| approach | pr_auc_low | pr_auc_high | times_lightgbm_was_better |
|---|---|---|---|
| Simple rule | 0.2082 | 0.4193 | 100% |
| Logistic regression | 0.2279 | 0.4444 | 100% |
| LightGBM | 0.3741 | 0.5653 |  |

### Each test day

With 300 alerts a day.

| approach | day | fraud_that_day | fraud_caught | precision_percent |
|---|---|---|---|---|
| Simple rule | 15 | 250 | 92 | 30.7 |
| Simple rule | 16 | 252 | 89 | 29.7 |
| Simple rule | 17 | 320 | 103 | 34.3 |
| Logistic regression | 15 | 250 | 81 | 27.0 |
| Logistic regression | 16 | 252 | 97 | 32.3 |
| Logistic regression | 17 | 320 | 110 | 36.7 |
| LightGBM | 15 | 250 | 111 | 37.0 |
| LightGBM | 16 | 252 | 112 | 37.3 |
| LightGBM | 17 | 320 | 159 | 53.0 |

### Where does LightGBM find fraud?

With 300 alerts a day.

| time_of_day | transactions | fraud | alerts | fraud_caught | recall_percent |
|---|---|---|---|---|---|
| 00:00 to 08:00 | 1,229 | 288 | 278 | 238 | 82.6 |
| 08:00 to 24:00 | 523,646 | 534 | 622 | 144 | 27.0 |

### How much depends on the time of day?

In PaySim, fraud runs all night while normal customers sleep. Real fraudsters may not behave this way, so results without the time features matter.

| approach | pr_auc | alerts | fraud_caught | precision_percent | recall_percent |
|---|---|---|---|---|---|
| Simple rule | 0.2985 | 900 | 284 | 31.6 | 34.5 |
| Simple rule without the night part | 0.0529 | 900 | 100 | 11.1 | 12.2 |
| LightGBM | 0.4618 | 900 | 382 | 42.4 | 46.5 |
| LightGBM without hour and night | 0.2201 | 900 | 182 | 20.2 | 22.1 |

### Late test: days 18 to 30

There are 93% fewer transactions a day here, so fraud is 14 times less rare (2.2% of transactions). That alone makes fraud easier to find, and 300 alerts cover a much bigger share of the day. So similar or slightly better numbers than the main test do not mean the models did better.

| approach | pr_auc | alerts | fraud_caught | precision_percent | recall_percent |
|---|---|---|---|---|---|
| Simple rule | 0.3595 | 3,900 | 1,389 | 35.6 | 41.4 |
| Logistic regression | 0.3581 | 3,900 | 1,435 | 36.8 | 42.8 |
| LightGBM | 0.4012 | 3,900 | 1,754 | 45.0 | 52.3 |

### What LightGBM relies on

Each feature's share of the improvement in the model's trees. This shows what the model uses, not what causes fraud.

| feature | share_percent |
|---|---|
| amount | 27.1 |
| hour | 24.0 |
| is_transfer | 16.0 |
| amount_vs_receiver_average | 11.9 |
| hours_since_receiver_seen | 8.0 |
| receiver_past_count | 5.6 |
| receiver_past_average | 3.0 |
| receiver_past_total | 2.2 |
| receiver_is_new | 1.0 |
| receiver_count_last_24h | 0.8 |
| is_night | 0.5 |

### What leakage does: the balance columns added once

Same models and settings, plus the four balance columns. These results are not real. In PaySim the balances reveal the outcome, so a score like this should raise suspicion.

| approach | pr_auc | alerts | fraud_caught | precision_percent | recall_percent |
|---|---|---|---|---|---|
| Logistic regression | 0.332 | 900 | 288 | 32.0 | 35.0 |
| Logistic regression with balances (leaky) | 0.7462 | 900 | 582 | 64.7 | 70.8 |
| LightGBM | 0.4618 | 900 | 382 | 42.4 | 46.5 |
| LightGBM with balances (leaky) | 0.9367 | 900 | 722 | 80.2 | 87.8 |

### Settings tried

Chosen by PR-AUC on the validation days 13 and 14. The test days were not used.

| model | settings | validation_pr_auc | chosen |
|---|---|---|---|
| Logistic regression | alpha=100, class_weight=None | 0.2039 |  |
| Logistic regression | alpha=100, class_weight=balanced | 0.2448 |  |
| Logistic regression | alpha=1, class_weight=None | 0.2178 |  |
| Logistic regression | alpha=1, class_weight=balanced | 0.2624 | yes |
| LightGBM | num_leaves=7, min_child_samples=100 | 0.3657 |  |
| LightGBM | num_leaves=7, min_child_samples=500 | 0.3752 |  |
| LightGBM | num_leaves=15, min_child_samples=100 | 0.3646 |  |
| LightGBM | num_leaves=15, min_child_samples=500 | 0.3886 |  |
| LightGBM | num_leaves=31, min_child_samples=100 | 0.3379 |  |
| LightGBM | num_leaves=31, min_child_samples=500 | 0.3896 | yes |
