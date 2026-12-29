# Matching sales to payments

The data is simulated. This file is written by `src/match_sales.py`, so do not edit it by hand. All amounts are in KES.

### Step 0: shop clocks that were wrong

Every other shop and day had a median gap under 15 minutes. median_gap_seconds is payment time minus sale time, so a positive number means the shop clock was slow.

| branch_id | branch_name | sale_date | sales_compared | median_gap_seconds | correction_seconds |
|---|---|---|---|---|---|
| B04 | Kisumu | 2025-11-10 | 47 | 3,582 | 3,600 |
| B04 | Kisumu | 2025-11-11 | 60 | 3,560 | 3,600 |
| B04 | Kisumu | 2025-11-12 | 60 | 3,566 | 3,600 |
| B04 | Kisumu | 2025-11-13 | 46 | 3,558 | 3,600 |
| B04 | Kisumu | 2025-11-14 | 64 | 3,557 | 3,600 |
| B04 | Kisumu | 2025-11-15 | 73 | 3,514 | 3,600 |
| B04 | Kisumu | 2025-11-16 | 63 | 3,556 | 3,600 |

### Matches by step

difference_kes is sales minus payments. It is not zero in step 1 because some exact codes have a different amount.

| step | method | confidence | receipts | payments | sales_kes | payments_kes | difference_kes |
|---|---|---|---|---|---|---|---|
| 1 | Exact code | High | 41,170 | 41,170 | 34,913,463.00 | 34,913,463.00 | 0.00 |
| 1 | Exact code | Medium | 64 | 64 | 62,170.00 | 50,176.00 | 11,994.00 |
| 1 | Exact code, one payment for two receipts | High | 80 | 40 | 39,362.00 | 39,362.00 | 0.00 |
| 2 | Repaired code | Medium | 141 | 141 | 131,344.00 | 131,344.00 | 0.00 |
| 3 | Till, amount and time | Medium | 150 | 150 | 123,193.00 | 123,193.00 | 0.00 |

### Matched, but something disagrees

The code shows which payment it is, but the amount or till needs explaining. These become exceptions in stage 6.

| problem | receipts | sales_minus_payments_kes |
|---|---|---|
| Sale is more than the payment | 26 | 13,724.00 |
| Sale is less than the payment | 14 | -1,730.00 |
| Paid into another shop's till | 24 | 0.00 |

### Every M-Pesa sale accounted for

| is_voided | status | detail | receipts | sales_kes |
|---|---|---|---|---|
| no | Matched | Exact code | 41,218 | 34,964,482.00 |
| no | Matched | Till, amount and time | 150 | 123,193.00 |
| no | Matched | Repaired code | 141 | 131,344.00 |
| no | Matched | Exact code, one payment for two receipts | 80 | 39,362.00 |
| no | Review | On the review list | 2 | 1,116.00 |
| no | Unmatched | Code is not on the statement | 42 | 75,344.00 |
| no | Unmatched | Code already used on another receipt | 32 | 31,998.00 |
| yes | Matched | Exact code | 16 | 11,151.00 |
| yes | Unmatched | Voided with no code, no payment expected | 70 | 58,683.00 |

### Every customer payment accounted for

| status | payments | payments_kes |
|---|---|---|
| Matched | 41,565 | 35,257,538.00 |
| Unmatched | 97 | 89,454.00 |
| Review | 1 | 558.00 |

### Review list

| reason | receipt_no | branch_id | cashier_id | sale_amount | transaction_code | paid_in | gap_seconds |
|---|---|---|---|---|---|---|---|
| code is on several receipts and it is unclear which was paid | R051677 | B02 | C006 | 558.00 | TPF32PYG04 | 558.00 | -35 |
| code is on several receipts and it is unclear which was paid | R051678 | B02 | C006 | 558.00 | TPF32PYG04 | 558.00 | -50 |

### How reliable is matching by till, amount and time?

A test on High confidence sales with one receipt, where the code already tells us the right payment. We ignore the code, search all payments with the step 3 rule, and see whether it finds the same payment.

| result | sales | percent |
|---|---|---|
| One candidate, right payment | 41,071 | 99.76 |
| No candidate, so left unmatched | 59 | 0.14 |
| Several candidates, so sent to review | 39 | 0.09 |
| One candidate, wrong payment | 1 | 0.0 |

### Could a repaired code belong to another payment?

For each repaired sale we count how many codes on the whole statement, used or not, are one slip away. One means there was no other choice.

| codes_one_slip_away | repaired_sales |
|---|---|
| 1 | 141 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| M-Pesa sales lost or repeated | 0 |
| KES of M-Pesa sales changed | 0 |
| Payments lost or repeated | 0 |
| KES of payments changed | 0 |
| Matched payments whose shares do not add up to the payment | 0 |
| Receipts or payments both matched and on the review list | 0 |
| Corrected sale times still outside opening hours | 0 |
