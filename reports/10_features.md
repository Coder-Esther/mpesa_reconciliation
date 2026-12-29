# Features and time split

The data is simulated. This file is written by `src/build_features.py`, so do not edit it by hand. Amounts are in PaySim's own made-up currency, not KES.

### Why the balance columns are left out

Simple yes/no rules made from the excluded columns, on all transfers and cash-outs. PaySim cancels fraudulent transactions, so the balances show the outcome. The [dataset page](https://www.kaggle.com/datasets/ealaxi/paysim1) says these columns must not be used for fraud detection. A rule this perfect is a warning sign, not a success.

| rule | alerts | fraud_caught | precision_percent | recall_percent |
|---|---|---|---|---|
| Amount equals the sender's old balance | 8,034 | 8,034 | 100.0 | 97.8 |
| Receiver's balance is 0 before and after | 5,782 | 4,076 | 70.5 | 49.6 |
| isFlaggedFraud is 1 | 16 | 16 | 100.0 | 0.2 |

### What is left out, and why

| left_out | reason |
|---|---|
| oldbalanceOrg, newbalanceOrig, oldbalanceDest, newbalanceDest | They reveal the outcome, because fraud is cancelled in the simulation. |
| isFlaggedFraud | It is another system's answer, not information about the transaction. It is also true for only 16 rows. |
| nameOrig, nameDest | A model could memorise accounts instead of learning behaviour. The receiver is used only to look up its past. |
| step, day | They would teach the model which days had less traffic, and future days never repeat. Used only to split the data. |
| Another transaction for the same amount in the same hour | It marks almost every fraud, but the matching row may come later in the hour, so it may not be known in time. |
| Earlier fraud on the receiver | Fraud is usually confirmed days or weeks later. We do not know when, so using it could leak. |

### What the models can use

| feature | known_from | meaning |
|---|---|---|
| is_transfer | Transaction | 1 for a transfer, 0 for a cash-out |
| amount | Transaction | Amount |
| hour | Transaction | Hour of the day, 0 to 23 |
| is_night | Transaction | 1 from 00:00 to 08:00 |
| receiver_is_new | Earlier hours | 1 if the receiver has not been seen before |
| receiver_past_count | Earlier hours | Times the receiver has been seen, any type |
| receiver_count_last_24h | Earlier hours | The same, in the last 24 hours only |
| receiver_past_total | Earlier hours | Total amount of those transactions |
| receiver_past_average | Earlier hours | Average amount of those transactions |
| amount_vs_receiver_average | Both | Amount divided by that average |
| hours_since_receiver_seen | Earlier hours | Hours since the receiver was last seen |

### The time split

Each period comes after the one before it, and nothing is rebalanced. fraud_percent is the natural rate among transfers and cash-outs. It is higher than 0.13% because the types with no fraud are left out. One limit: the exploration in stage 9 looked at all 31 days, so the ideas for features were not completely blind to the test days. No model or threshold has been fitted to them.

| split | first_day | last_day | transactions | fraud | fraud_percent | purpose |
|---|---|---|---|---|---|---|
| train | 1 | 12 | 1,729,766 | 3,279 | 0.19 | Fit the models |
| validation | 13 | 14 | 361,181 | 488 | 0.135 | Choose settings and the alert threshold |
| test | 15 | 17 | 524,875 | 822 | 0.157 | Main result, used once |
| late test | 18 | 30 | 154,315 | 3,352 | 2.172 | Does the model cope when traffic changes? |
| left out | 31 | 31 | 272 | 272 | 100.0 | Day 31 has no normal transactions |

### Do the features separate fraud from normal? (training days only)

Looked at in the training days only, so the test days cannot influence our choices. Averages are for transactions where the value is known.

| kind | transactions | transfer_percent | middle_amount | night_percent | new_receiver_percent | average_past_count | middle_amount_vs_average |
|---|---|---|---|---|---|---|---|
| Fraud | 3,279 | 49.7 | 411,566.70 | 30.3 | 63.6 | 2.5 | 2.46 |
| Normal | 1,726,487 | 18.8 | 169,125.90 | 0.9 | 15.5 | 7.4 | 0.84 |

### Is history fair on early days?

On day 1 there is little past to look at, so more normal receivers seem new. From day 2 the share stays close to its long-run level, so the effect on training is small.

| period | new_receiver_percent_normal | average_past_count_normal |
|---|---|---|
| Day 1 | 22.3 | 5.8 |
| Day 2 | 14.8 | 7.4 |
| Days 3 to 12 | 14.3 | 7.8 |
| Days 13 to 14 | 14.4 | 8.1 |
| Days 15 to 17 | 14.1 | 8.0 |
| Days 18 to 30 | 15.3 | 7.7 |

### Safety checks

Every problem_count must be 0, or the script stops with an error. The history of 5,000 random transactions is worked out a second way and compared.

| check_name | problem_count |
|---|---|
| Transfers and cash-outs lost or repeated | 0 |
| Fraud lost | 0 |
| Balance, flag or account columns in the model table | 0 |
| Splits that overlap in time | 0 |
| Rechecked transactions whose history differs | 0 |
| History that is not from an earlier hour | 0 |
