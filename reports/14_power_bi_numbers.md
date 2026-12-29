# Numbers for the Power BI dashboard

The data is simulated. This file is written by `src/export_power_bi.py`, so do not edit it by hand. All amounts are in KES.

### The links are safe

rows_after must equal rows_before. If a lookup key were missing or repeated, Power BI's totals would be wrong.

| link | rows_before | rows_after |
|---|---|---|
| exceptions to exception_types | 912 | 912 |
| exceptions to dates | 912 | 912 |
| exceptions to shops | 912 | 912 |
| exceptions to cashiers | 912 | 912 |
| sales to dates | 61,480 | 61,480 |
| sales to shops | 61,480 | 61,480 |
| sales to cashiers | 61,480 | 61,480 |
| till_movements to dates | 1,814 | 1,814 |
| till_movements to shops | 1,814 | 1,814 |
| reconciliation to shops | 115 | 115 |
| rates to shops | 253 | 253 |
| rates to cashiers | 253 | 253 |
| findings to shops | 516 | 516 |

### Numbers to check: summary and exceptions

With no slicers selected. These come from SQL on the stage 3 to 6 tables, not from the exported files.

| measure | expected |
|---|---|
| M-Pesa sales KES | 35,366,839.0 |
| M-Pesa sales | 41,665.0 |
| Matched % | 99.82 |
| Till payments KES | 35,347,550.0 |
| Sales minus payments KES | 19,289.0 |
| Sent to bank KES | 34,963,200.0 |
| Received by bank KES | 34,430,400.0 |
| Unexplained KES | 0.0 |
| Exceptions | 912.0 |
| Items to investigate | 132.0 |
| No payment received KES | 107,900.0 |
| Taken back KES | 61,427.0 |
| Refunds to check KES | 40,676.0 |
| Not in the bank KES | 98,500.0 |
| May be owed to customers KES | 28,434.0 |
| Received, not recorded KES | 28,465.0 |

### Numbers to check: shops

Use a table with the shop column.

| shop | items_to_investigate | m_pesa_sales | items_per_1000_sales |
|---|---|---|---|
| Nairobi CBD | 18 | 9,086 | 1.98 |
| Thika | 34 | 6,384 | 5.33 |
| Nakuru | 38 | 7,242 | 5.25 |
| Kisumu |  | 5,953 |  |
| Mombasa | 40 | 7,811 | 5.12 |
| Eldoret | 2 | 5,189 | 0.39 |

### Numbers to check: cashiers

Choose one problem in the slicer. These cashiers are listed because the stage 7 test found them unusual on that problem. An unusual rate is a reason to ask questions, not proof of wrongdoing.

| problem | cashier_id | items | chances | rate_per_1000 | rate_of_colleagues | rate_of_all_others |
|---|---|---|---|---|---|---|
| Code already used on another receipt | C006 | 32 | 2,159 | 14.82 | 0.0 | 0.0 |
| Code not on the statement | C017 | 13 | 2,569 | 5.06 | 4.96 | 0.74 |
| Code not on the statement | C018 | 13 | 2,614 | 4.97 | 5.0 | 0.74 |
| Code not on the statement | C019 | 13 | 2,628 | 4.95 | 5.02 | 0.74 |
| Refund broke the refund rules | C010 | 28 | 28 | 1,000.0 | 0.0 | 0.0 |
| Refund given | C010 | 28 | 2,358 | 11.87 | 2.87 | 3.31 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Links that lose or repeat rows | 0 |
| Lookup keys that are not unique | 0 |
| Sales rows or KES that differ from the clean table | 0 |
| Exception types whose rows or KES differ | 0 |
| Till movements that differ from the statement | 0 |
| Bridge lines lost or changed | 0 |
| Rates that differ from the pattern items | 0 |
