# Exploring PaySim

The data is simulated. This file is written by `src/explore_paysim.py`, so do not edit it by hand. Amounts are in PaySim's own made-up currency, not KES.

PaySim is unrelated to the shop data in Part A.

### The full dataset

| transactions | fraud | fraud_percent | hours | days | smallest_amount | largest_amount |
|---|---|---|---|---|---|---|
| 6,362,620 | 8,213 | 0.1291 | 743 | 31 | 0.00 | 92,445,516.64 |

### Does the 10% sample keep the true fraud rate?

standard_error is how far a random 10% sample would usually land from the full rate.

| data | transactions | fraud | fraud_percent | standard_error | middle_amount |
|---|---|---|---|---|---|
| Full data | 6,362,620 | 8,213 | 0.1291 | 0.0014 | 74,871.94 |
| Random 10% sample | 637,698 | 889 | 0.1394 | 0.0047 | 75,223.04 |

### Is the sampling method fair?

Our sample's fraud rate is a little high, so we checked all ten possible 10% samples. They centre on the true rate, and ours (sample 0) is the highest by luck. We kept it, because choosing a nicer-looking sample would be cherry-picking. It is only for exploring.

| sample | transactions | fraud | fraud_percent |
|---|---|---|---|
| 0 | 637,698 | 889 | 0.1394 |
| 1 | 635,777 | 798 | 0.1255 |
| 2 | 636,148 | 835 | 0.1313 |
| 3 | 634,851 | 800 | 0.126 |
| 4 | 636,547 | 832 | 0.1307 |
| 5 | 637,020 | 789 | 0.1239 |
| 6 | 635,856 | 841 | 0.1323 |
| 7 | 636,327 | 835 | 0.1312 |
| 8 | 636,928 | 779 | 0.1223 |
| 9 | 635,468 | 815 | 0.1283 |

### Why evaluation data must keep the true rate

One simple rule, "a transfer or cash-out over 200,000", scored on two versions of the same data. The balanced version keeps every fraud and an equal number of random normal rows. The rule is identical, and it catches the same fraud, but its precision looks far better than it would be in real use.

| evaluation_data | fraud_percent | alerts | fraud_caught | recall_percent | precision_percent |
|---|---|---|---|---|---|
| True rate | 0.13 | 1,197,669 | 5,471 | 66.6 | 0.46 |
| Balanced 50/50 | 50.0 | 7,062 | 5,471 | 66.6 | 77.47 |

### Fraud by transaction type

All fraud is in two types. The model only needs to look at those.

| type | transactions | fraud | fraud_percent |
|---|---|---|---|
| CASH_OUT | 2,237,500 | 4,116 | 0.184 |
| PAYMENT | 2,151,495 | 0 | 0.0 |
| CASH_IN | 1,399,284 | 0 | 0.0 |
| TRANSFER | 532,909 | 4,097 | 0.769 |
| DEBIT | 41,432 | 0 | 0.0 |

### Fraud by day

Fraud is steady, but normal traffic collapses after day 17. So the fraud rate jumps because the simulation runs out of normal customers, not because there is more fraud. On day 31 every transaction is fraud.

| day | transactions | fraud | fraud_percent |
|---|---|---|---|
| 1 | 574,255 | 271 | 0.047 |
| 2 | 455,238 | 309 | 0.068 |
| 3 | 1,070 | 310 | 28.972 |
| 4 | 28,240 | 262 | 0.928 |
| 5 | 9,789 | 252 | 2.574 |
| 6 | 441,005 | 228 | 0.052 |
| 7 | 420,583 | 272 | 0.065 |
| 8 | 449,637 | 278 | 0.062 |
| 9 | 417,919 | 255 | 0.061 |
| 10 | 392,945 | 282 | 0.072 |
| 11 | 417,859 | 262 | 0.063 |
| 12 | 349,776 | 298 | 0.085 |
| 13 | 428,583 | 242 | 0.056 |
| 14 | 397,876 | 246 | 0.062 |
| 15 | 401,282 | 250 | 0.062 |
| 16 | 375,594 | 252 | 0.067 |
| 17 | 425,766 | 320 | 0.075 |
| 18 | 20,999 | 268 | 1.276 |
| 19 | 11,300 | 256 | 2.265 |
| 20 | 19,727 | 236 | 1.196 |
| 21 | 24,593 | 272 | 1.106 |
| 22 | 53,437 | 256 | 0.479 |
| 23 | 51,012 | 216 | 0.423 |
| 24 | 32,709 | 280 | 0.856 |
| 25 | 57,853 | 240 | 0.415 |
| 26 | 13,885 | 272 | 1.959 |
| 27 | 8,578 | 280 | 3.264 |
| 28 | 14,661 | 248 | 1.692 |
| 29 | 54,890 | 260 | 0.474 |
| 30 | 11,287 | 268 | 2.374 |
| 31 | 272 | 272 | 100.0 |

### Busy and quiet periods

| period | transactions | fraud | fraud_percent | transactions_per_day | fraud_per_day |
|---|---|---|---|---|---|
| Days 1 to 17 | 5,987,417 | 4,589 | 0.077 | 352,201 | 269 |
| Days 18 to 30 | 374,931 | 3,352 | 0.894 | 28,840 | 257 |
| Day 31 | 272 | 272 | 100.0 | 272 | 272 |

### Fraud by hour of the day (10% sample)

Fraud happens evenly around the clock, but normal customers sleep. Hour will look like a powerful signal. In real life fraudsters may not behave this way, so treat it with care.

| time_of_day | transactions | fraud | fraud_percent |
|---|---|---|---|
| 00:00 to 08:00 | 7,989 | 299 | 3.743 |
| 08:00 to 20:00 | 563,815 | 444 | 0.079 |
| 20:00 to 24:00 | 65,894 | 146 | 0.222 |

### Amounts of transfers and cash-outs (10% sample)

| type | kind | transactions | lowest_tenth_below | middle_amount | highest_tenth_above | largest |
|---|---|---|---|---|---|---|
| CASH_OUT | Fraud | 439 | 37,657.45 | 442,290.23 | 3,243,287.75 | 10,000,000.00 |
| CASH_OUT | Normal | 223,803 | 29,841.82 | 147,159.39 | 354,558.73 | 2,623,051.23 |
| TRANSFER | Fraud | 450 | 38,139.51 | 449,761.12 | 5,086,319.01 | 10,000,000.00 |
| TRANSFER | Normal | 53,107 | 85,390.78 | 487,883.71 | 1,765,845.83 | 64,234,448.19 |

### Odd fraud amounts

| item | transactions |
|---|---|
| Fraud of exactly 10,000,000 | 287 |
| Normal transactions of exactly 10,000,000 | 2,920 |
| Fraud with an amount of 0 | 16 |
| Normal transactions with an amount of 0 | 0 |

### One fraud, two rows

Almost every fraud transfer has a fraud cash-out for the same amount in the same hour. So most fraud rows look like pairs, not separate events. The account names do not link them, so we cannot follow the money from account to account.

| fraud_transfers | with_a_matching_cash_out | cash_out_by_the_same_account |
|---|---|---|
| 4,097 | 4,078 | 3 |

### How often accounts appear again

A sender almost never appears twice, so there is no sender history to learn from. Receivers do repeat, so features can use a receiver's past.

| account | accounts | seen_once | seen_once_percent | most_times |
|---|---|---|---|---|
| Sender | 6,353,307 | 6,344,009 | 99.85 | 3 |
| Receiver of a transfer or cash-out | 509,565 | 128,331 | 25.18 | 75 |

### Is the receiver new? (transfers and cash-outs)

"New" means the receiver had no transaction of any type in an earlier hour. Transactions in the same hour do not count, because we do not know their order.

| kind | transactions | new_receiver | new_receiver_percent |
|---|---|---|---|
| Fraud | 8,213 | 5,196 | 63.3 |
| Normal | 2,762,196 | 417,450 | 15.1 |

### The built-in flag

isFlaggedFraud is the simulation's own alert. It catches almost nothing.

| flagged | flagged_and_fraud | all_fraud | recall_percent |
|---|---|---|---|
| 16 | 16 | 8,213 | 0.19 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Rows different from the 6,362,620 in the file | 0 |
| Rows with a blank value | 0 |
| Repeated rows | 0 |
| Fraud outside TRANSFER and CASH_OUT | 0 |
| Rows out of step order | 0 |
