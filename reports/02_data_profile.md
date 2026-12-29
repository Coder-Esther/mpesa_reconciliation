# Data profile: shop data

The data is simulated. This file is written by `src/profile_data.py`, so do not edit it by hand. All amounts are in KES.

## Profile

### Row counts and keys

A key should identify one row. extra_rows is how many rows repeat a key already seen.

| file | key | row_count | unique_keys | extra_rows |
|---|---|---|---|---|
| branches | branch_id | 6 | 6 | 0 |
| cashiers | cashier_id | 24 | 24 | 0 |
| pos_sales | receipt_no | 61,480 | 61,480 | 0 |
| mpesa_statement | transaction_code | 42,989 | 42,949 | 40 |
| refunds | refund_no | 158 | 158 | 0 |
| bank_deposits | reference | 544 | 544 | 0 |

### Repeated statement rows

If every column matches, including the balance, the row was exported twice. A real second payment would have its own code and move the balance.

| transaction_type | extra_rows | codes_with_identical_rows | codes_with_different_rows | paid_in_counted_twice_kes |
|---|---|---|---|---|
| Customer payment | 40 | 40 | 0 | 41,197.00 |

### Blank values

Columns not listed have no blanks.

| file | column_name | row_type | row_count | blank |
|---|---|---|---|---|
| pos_sales | mpesa_code | M-Pesa, Completed | 41,665 | 150 |
| pos_sales | mpesa_code | Cash, Completed | 16,607 | 16,607 |
| pos_sales | mpesa_code | Card, Completed | 3,122 | 3,122 |
| pos_sales | mpesa_code | M-Pesa, Voided | 86 | 70 |
| mpesa_statement | customer_ref | Withdrawal to bank | 552 | 552 |
| mpesa_statement | customer_ref | Charge | 552 | 552 |
| mpesa_statement | original_code | Customer payment | 41,703 | 41,703 |
| mpesa_statement | original_code | Withdrawal to bank | 552 | 552 |
| mpesa_statement | original_code | Charge | 552 | 552 |
| mpesa_statement | original_code | Refund | 158 | 158 |

### Time ranges

unreadable counts dates that could not be converted. days counts the different dates in the file.

| file | first | last | days | unreadable |
|---|---|---|---|---|
| pos_sales | 2025-10-01 08:02:03 | 2025-12-31 20:59:40 | 92 | 0 |
| mpesa_statement | 2025-10-01 08:01:37 | 2025-12-31 23:59:50 | 92 | 0 |
| refunds | 2025-10-01 15:42:43 | 2025-12-29 16:26:38 | 74 | 0 |
| bank_deposits | 2025-10-02 | 2025-12-31 | 91 | 0 |

### Coverage by shop

October to December has 92 days. A shop with fewer has missing days.

| branch_id | branch_name | days_with_sales | days_with_payments | withdrawals | bank_deposits |
|---|---|---|---|---|---|
| B01 | Nairobi CBD | 92 | 92 | 92 | 91 |
| B02 | Thika | 92 | 92 | 92 | 91 |
| B03 | Nakuru | 92 | 92 | 92 | 90 |
| B04 | Kisumu | 92 | 92 | 92 | 91 |
| B05 | Mombasa | 92 | 92 | 92 | 91 |
| B06 | Eldoret | 92 | 92 | 92 | 90 |

### Records outside opening hours

Shops open 08:00 to 21:00. Nightly charges and withdrawals are expected at 23:59, so they are left out.

| record | shop_or_till | row_count | earliest | latest |
|---|---|---|---|---|
| Customer payment | TILL-01 | 2 | 07:59:54 | 21:00:06 |
| Customer payment | TILL-02 | 4 | 07:59:33 | 21:12:08 |
| Customer payment | TILL-03 | 6 | 07:58:48 | 22:42:29 |
| Customer payment | TILL-04 | 3 | 07:58:46 | 21:00:24 |
| Customer payment | TILL-05 | 4 | 07:58:35 | 07:59:33 |
| Customer payment | TILL-06 | 5 | 07:58:19 | 21:00:11 |
| Reversal | TILL-01 | 6 | 21:01:09 | 23:34:40 |
| Reversal | TILL-03 | 4 | 00:06:23 | 22:04:40 |
| Sale | B04 | 15 | 07:03:20 | 07:56:19 |

### Sales by payment method and status

| payment_method | status | receipts | amount_kes | smallest | largest |
|---|---|---|---|---|---|
| M-Pesa | Completed | 41,665 | 35,366,839.00 | 20.00 | 27,197.00 |
| Cash | Completed | 16,607 | 14,295,890.00 | 20.00 | 26,095.00 |
| Card | Completed | 3,122 | 2,700,490.00 | 20.00 | 15,979.00 |
| M-Pesa | Voided | 86 | 69,834.00 | 35.00 | 7,128.00 |

### Statement by transaction type

Raw rows, so the repeated rows above are still included.

| transaction_type | row_count | paid_in_kes | withdrawn_kes |
|---|---|---|---|
| Customer payment | 41,703 | 35,388,747.00 | 0.00 |
| Withdrawal to bank | 552 | 0.00 | 34,963,200.00 |
| Charge | 552 | 0.00 | 176,738.09 |
| Refund | 158 | 0.00 | 148,050.00 |
| Reversal | 24 | 0.00 | 61,427.00 |

### Format of M-Pesa codes typed by cashiers

Every code on the statement is 10 characters, in capitals.

| code_format | receipts | amount_kes |
|---|---|---|
| 10 characters, capitals | 41,368 | 35,115,846.00 |
| 10 characters, some lowercase | 89 | 74,035.00 |
| 9 characters | 74 | 64,916.00 |

### Broken links and invalid values

Each count should be 0. Anything else needs explaining before we join tables.

| problem | row_count |
|---|---|
| Sales with an unknown cashier, or a cashier from another shop | 0 |
| Statement rows with an unknown till | 0 |
| Refunds with no matching receipt | 0 |
| Refunds with no matching statement refund | 0 |
| Reversals with no matching customer payment | 0 |
| Bank deposits with no matching withdrawal | 0 |
| Withdrawals to bank with no matching deposit | 8 |
| Sales with an amount of zero, below zero or unreadable | 0 |
| Statement rows that do not move money in exactly one direction | 0 |

## Till balance test

### Balance test with the repeated rows left in

rows_that_fail is the number of rows where the recalculated balance differs from the one shown.

| till_number | rows_tested | rows_that_fail | total_difference_kes |
|---|---|---|---|
| TILL-01 | 9,334 | 5 | -3,870.00 |
| TILL-02 | 6,577 | 8 | -8,280.00 |
| TILL-03 | 7,497 | 9 | -19,372.00 |
| TILL-04 | 6,180 | 9 | -4,536.00 |
| TILL-05 | 8,000 | 7 | -4,070.00 |
| TILL-06 | 5,401 | 2 | -1,069.00 |

### Balance test with the repeated rows removed

The real test. closing_balance is the last balance shown on 31 December.

| till_number | rows_tested | rows_that_fail | opening_balance | paid_in_kes | withdrawn_kes | closing_balance | unexplained_kes |
|---|---|---|---|---|---|---|---|
| TILL-01 | 9,329 | 0 | 5,000.00 | 7,681,396.00 | 7,681,859.02 | 4,536.98 | 0.00 |
| TILL-02 | 6,569 | 0 | 5,000.00 | 5,456,597.00 | 5,456,828.02 | 4,768.98 | 0.00 |
| TILL-03 | 7,488 | 0 | 5,000.00 | 6,160,347.00 | 6,160,758.86 | 4,588.14 | 0.00 |
| TILL-04 | 6,171 | 0 | 5,000.00 | 5,085,611.00 | 5,085,845.11 | 4,765.89 | 0.00 |
| TILL-05 | 7,993 | 0 | 5,000.00 | 6,649,262.00 | 6,649,547.35 | 4,714.65 | 0.00 |
| TILL-06 | 5,399 | 0 | 5,000.00 | 4,314,337.00 | 4,314,576.73 | 4,760.27 | 0.00 |

### Would the test notice a missing payment?

We hide one payment per till (the 1,000th row) and repeat the test. It should fail once per till, by the hidden amount.

| till_number | hidden_amount_kes | rows_that_fail | difference_found_kes |
|---|---|---|---|
| TILL-01 | 41.00 | 1 | 41.00 |
| TILL-02 | 231.00 | 1 | 231.00 |
| TILL-03 | 115.00 | 1 | 115.00 |
| TILL-04 | 204.00 | 1 | 204.00 |
| TILL-05 | 1,423.00 | 1 | 1,423.00 |
| TILL-06 | 1,555.00 | 1 | 1,555.00 |
