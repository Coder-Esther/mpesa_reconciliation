# Cleaning log: shop data

The data is simulated. This file is written by `src/clean_data.py`, so do not edit it by hand. All amounts are in KES.

### Cleaning rules

value_of_rows_kes is the value of the rows a rule touched. change_to_total_kes is how much the rule changed the table's total. Rows can fall under more than one rule, so do not add the values together.

| rule_no | table_name | rule | reason | rows_affected | value_of_rows_kes | change_to_total_kes |
|---|---|---|---|---|---|---|
| 1 | statement | Remove repeated export rows, keeping the first copy | Every column matches, including the balance, so the money moved once | 40 | 41,197.00 | -41,197.00 |
| 2 | sales | Trim M-Pesa codes and put them in capitals | Every code on the statement is in capitals. The typed code is kept in typed_code | 89 | 74,035.00 | 0.00 |
| 3 | sales | Label M-Pesa sales that have no code as missing | Filling in a code would be a guess. Matching will look for the payment | 220 | 181,876.00 | 0.00 |
| 4 | sales | Label codes that are not 10 characters as wrong length | A character was missed or added. Any repair happens in matching, with a confidence level | 74 | 64,916.00 | 0.00 |
| 5 | sales | Flag voided sales and keep them | A voided sale is not income, but a payment against one needs to be seen | 86 | 69,834.00 | 0.00 |

### Before and after

For the statement, KES is money in plus money out.

| table_name | raw_rows | clean_rows | row_change | raw_kes | clean_kes | kes_change |
|---|---|---|---|---|---|---|
| sales | 61,480 | 61,480 | 0 | 52,433,053.00 | 52,433,053.00 | 0.00 |
| statement | 42,989 | 42,949 | -40 | 70,738,162.09 | 70,696,965.09 | -41,197.00 |
| refunds | 158 | 158 | 0 | 148,050.00 | 148,050.00 | 0.00 |
| bank_deposits | 544 | 544 | 0 | 34,430,400.00 | 34,430,400.00 | 0.00 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Row changes not explained by the log | 0 |
| KES changes not explained by the log | 0 |
| Amounts rounded when converted from text | 0 |
| Tills whose balance no longer adds up | 0 |
| Cash or card sales that have an M-Pesa code | 0 |
| Sales with a status we do not know | 0 |

### M-Pesa sales after cleaning

This is where matching starts in stage 4.

| code_status | completed_sales | completed_kes | voided_sales | voided_kes |
|---|---|---|---|---|
| valid format | 41,441 | 35,178,730.00 | 16 | 11,151.00 |
| missing | 150 | 123,193.00 | 70 | 58,683.00 |
| wrong length | 74 | 64,916.00 | 0 | 0.00 |
