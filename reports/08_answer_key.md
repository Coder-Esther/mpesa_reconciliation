# Answer key check

The data is simulated. This file is written by `src/score_answer_key.py`, so do not edit it by hand. All amounts are in KES.

### Overall, before and after

precision is how many of our flags were right. recall is how many planted problems we found. "Before" was saved before anything was changed. These scores are for simulated data, where each problem was planted cleanly and the rules were written on the same data. Real M-Pesa data would score lower.

| version | in_key | flagged | correct | missed | wrongly_flagged | precision_percent | recall_percent |
|---|---|---|---|---|---|---|---|
| Before | 736 | 646 | 646 | 90 | 0 | 100.0 | 87.8 |
| After | 736 | 735 | 735 | 1 | 0 | 100.0 | 99.9 |

### By problem type

Weakest first. A slow clock is counted once per day.

| problem | in_key | found_before | found_after | wrongly_flagged_before | wrongly_flagged_after | precision_before | precision_after | recall_before | recall_after |
|---|---|---|---|---|---|---|---|---|---|
| Code typed wrongly | 230 | 141 | 230 | 0 | 0 | 100.0 | 100.0 | 61.3 | 100.0 |
| Code reused on another sale | 33 | 32 | 32 | 0 | 0 | 100.0 | 100.0 | 97.0 | 97.0 |
| Bank received less than withdrawn | 3 | 3 | 3 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Code left blank | 150 | 150 | 150 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Code not on statement | 42 | 42 | 42 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Customer overpaid | 14 | 14 | 14 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Customer paid twice | 20 | 20 | 20 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Customer underpaid | 26 | 26 | 26 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| M-Pesa sale recorded as cash | 45 | 45 | 45 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Paid to another branch till | 24 | 24 | 24 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Payment reversed after sale | 24 | 24 | 24 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Payment with no sale recorded | 32 | 32 | 32 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Refund sent to a different customer | 28 | 28 | 28 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Sale voided but payment kept | 16 | 16 | 16 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Shop clock one hour slow | 7 | 7 | 7 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Statement row exported twice | 40 | 40 | 40 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |
| Withdrawal never reached the bank | 2 | 2 | 2 | 0 | 0 | 100.0 | 100.0 | 100.0 | 100.0 |

### Still missed after the fix

Not fixed on purpose. Both receipts fit the payment, so the data does not show which one was paid. The pair is on the review list as one exception. Picking the answer because we have now seen the key would be fitting to the key.

| problem | receipt_no | kes_value | how_we_reported_it | evidence |
|---|---|---|---|---|
| Code reused on another sale | R051678 | 558.00 | Same code on two receipts, unclear which was paid | Receipts R051677 and R051678 total KES 1,116.00 but share one payment of KES 558.00. |

### Did we call things by the right group?

The key has two groups of planted problems. The rows show where we placed the ones we found, after the fix. Before it, the 40 repeated statement rows were under Normal event.

| group_in_key | our_group | items |
|---|---|---|
| Error | Likely honest error | 604 |
| Suspicious pattern | Needs investigating | 131 |

### Did repaired and blank codes go to the right payment?

The key gives the correct code for each of these sales, so this tests the matching itself.

| problem | method | sales | right_payment |
|---|---|---|---|
| Code left blank | Till, amount and time | 150 | 150 |
| Code typed wrongly | Exact code | 89 | 89 |
| Code typed wrongly | Repaired code | 141 | 141 |

### Did we raise false alarms on normal events?

The key says these are normal and should not be reported as problems. in_key comes from the notes that came with the key.

| normal_event | in_key | we_called_normal |
|---|---|---|
| One payment for two receipts | 40 | 40 |
| Delayed confirmation | 60 | 60 |
| Ordinary voided sale | 70 | 70 |
| Ordinary refund | 130 | 130 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Problem types in the key that we do not score | 0 |
| Key rows whose reference could not be read | 0 |
| Key rows lost or repeated (the clock row becomes 7) | 0 |
| Correct items whose KES value differs from the key | 0 |
