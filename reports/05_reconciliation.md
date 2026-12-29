# Three-way reconciliation

The data is simulated. This file is written by `src/reconcile.py`, so do not edit it by hand. All amounts are in KES.

### Summary

Every unexplained_kes must be 0.

| bridge | start_kes | reasons_kes | end_kes | unexplained_kes | tills_that_add_up |
|---|---|---|---|---|---|
| 1. Sales to till payments | 35,366,839.00 | -19,289.00 | 35,347,550.00 | 0.00 | 6 of 6 |
| 2. Till to bank | 34,963,200.00 | -532,800.00 | 34,430,400.00 | 0.00 | 6 of 6 |
| 3. Opening to closing balance | 30,000.00 | -1,865.09 | 28,134.91 | 0.00 | 6 of 6 |

### Bridge 1: sales to till payments

Read from top to bottom. Money paid into the wrong till moves between shops, so those two lines cancel out in total.

| line | items | total_kes | nairobi_cbd | thika | nakuru | kisumu | mombasa | eldoret |
|---|---|---|---|---|---|---|---|---|
| Completed M-Pesa sales | 41,665 | 35,366,839.00 | 7,674,253.00 | 5,473,073.00 | 6,143,915.00 | 5,068,822.00 | 6,704,847.00 | 4,301,929.00 |
| Less: sales whose code is not on the statement | 42 | -75,344.00 | -1,750.00 | -2,786.00 | -3,250.00 | 0.00 | -67,558.00 | 0.00 |
| Less: sales whose code was already used on another receipt | 32 | -31,998.00 | 0.00 | -31,998.00 | 0.00 | 0.00 | 0.00 | 0.00 |
| Less: sales on the review list | 2 | -1,116.00 | 0.00 | -1,116.00 | 0.00 | 0.00 | 0.00 | 0.00 |
| Add: payments on the review list | 1 | 558.00 | 0.00 | 558.00 | 0.00 | 0.00 | 0.00 | 0.00 |
| Less: sale recorded for more than was paid | 26 | -13,724.00 | -4,032.00 | -6,005.00 | -200.00 | -600.00 | -300.00 | -2,587.00 |
| Add: sale recorded for less than was paid | 14 | 1,730.00 | 760.00 | 550.00 | 0.00 | 210.00 | 110.00 | 100.00 |
| Less: this shop's sales paid into another till | 24 | -17,538.00 | -5,146.00 | -237.00 | -1,136.00 | -2,199.00 | -7,172.00 | -1,648.00 |
| Add: other shops' sales paid into this till | 24 | 17,538.00 | 4,884.00 | 3,829.00 | 3,963.00 | 349.00 | 1,951.00 | 2,562.00 |
| Add: payments for voided sales | 16 | 11,151.00 | 927.00 | 2,968.00 | 1,815.00 | 1,452.00 | 1,839.00 | 2,150.00 |
| Add: payments with no matching sale | 97 | 89,454.00 | 11,500.00 | 17,761.00 | 15,240.00 | 17,577.00 | 15,545.00 | 11,831.00 |
| Customer payments on the till statement | 41,663 | 35,347,550.00 | 7,681,396.00 | 5,456,597.00 | 6,160,347.00 | 5,085,611.00 | 6,649,262.00 | 4,314,337.00 |

### Bridge 2: till to bank

Money in transit left the till on the last night and is due after the bank file ends. It is a normal timing difference, not a loss.

| line | items | total_kes | nairobi_cbd | thika | nakuru | kisumu | mombasa | eldoret |
|---|---|---|---|---|---|---|---|---|
| Withdrawals from the till to the bank | 552 | 34,963,200.00 | 7,570,900.00 | 5,413,600.00 | 6,066,900.00 | 5,040,600.00 | 6,590,500.00 | 4,280,700.00 |
| Less: in transit, due after the bank file ends | 6 | -434,300.00 | -110,600.00 | -54,500.00 | -84,100.00 | -63,400.00 | -73,900.00 | -47,800.00 |
| Less: due at the bank but not received | 2 | -92,500.00 | 0.00 | 0.00 | -55,300.00 | 0.00 | 0.00 | -37,200.00 |
| Less: received short | 3 | -6,000.00 | -2,000.00 | 0.00 | 0.00 | 0.00 | -2,000.00 | -2,000.00 |
| Deposits received by the bank | 544 | 34,430,400.00 | 7,458,300.00 | 5,359,100.00 | 5,927,500.00 | 4,977,200.00 | 6,514,600.00 | 4,193,700.00 |

### Bridge 3: opening to closing till balance

The closing balance is read from the last row of the statement, not calculated from the lines above it.

| line | items | total_kes | nairobi_cbd | thika | nakuru | kisumu | mombasa | eldoret |
|---|---|---|---|---|---|---|---|---|
| Opening balance, 1 October 2025 | 6 | 30,000.00 | 5,000.00 | 5,000.00 | 5,000.00 | 5,000.00 | 5,000.00 | 5,000.00 |
| Add: customer payments | 41,663 | 35,347,550.00 | 7,681,396.00 | 5,456,597.00 | 6,160,347.00 | 5,085,611.00 | 6,649,262.00 | 4,314,337.00 |
| Less: refunds to customers | 158 | -148,050.00 | -26,523.00 | -15,945.00 | -47,659.00 | -19,817.00 | -25,801.00 | -12,305.00 |
| Less: payments reversed | 24 | -61,427.00 | -46,029.00 | 0.00 | -15,398.00 | 0.00 | 0.00 | 0.00 |
| Less: charges | 552 | -176,738.09 | -38,407.02 | -27,283.02 | -30,801.86 | -25,428.11 | -33,246.35 | -21,571.73 |
| Less: withdrawals to the bank | 552 | -34,963,200.00 | -7,570,900.00 | -5,413,600.00 | -6,066,900.00 | -5,040,600.00 | -6,590,500.00 | -4,280,700.00 |
| Closing balance shown on the statement | 6 | 28,134.91 | 4,536.98 | 4,768.98 | 4,588.14 | 4,765.89 | 4,714.65 | 4,760.27 |

### Withdrawals that did not arrive in full

| status | withdrawn_on | branch_name | transaction_code | withdrawn | deposited | difference_kes |
|---|---|---|---|---|---|---|
| In transit | 2025-12-31 | Eldoret | T0V55R2816 | 47,800.00 | 0.00 | 47,800.00 |
| In transit | 2025-12-31 | Kisumu | TV87OIROWJ | 63,400.00 | 0.00 | 63,400.00 |
| In transit | 2025-12-31 | Mombasa | T0D61NA3FU | 73,900.00 | 0.00 | 73,900.00 |
| In transit | 2025-12-31 | Nairobi CBD | T8INTBOUM7 | 110,600.00 | 0.00 | 110,600.00 |
| In transit | 2025-12-31 | Nakuru | T4VH0O04IZ | 84,100.00 | 0.00 | 84,100.00 |
| In transit | 2025-12-31 | Thika | TSDHDTWFNT | 54,500.00 | 0.00 | 54,500.00 |
| Not received | 2025-11-05 | Nakuru | T3XKQOYV1N | 55,300.00 | 0.00 | 55,300.00 |
| Not received | 2025-11-19 | Eldoret | TSZY4E1JHK | 37,200.00 | 0.00 | 37,200.00 |
| Received short | 2025-10-12 | Mombasa | TMG0USD0HG | 77,600.00 | 75,600.00 | 2,000.00 |
| Received short | 2025-10-30 | Eldoret | T5PW73YQW6 | 35,300.00 | 33,300.00 | 2,000.00 |
| Received short | 2025-12-16 | Nairobi CBD | TZA57HJWPS | 88,100.00 | 86,100.00 | 2,000.00 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Bridges with an unexplained amount | 0 |
| Sales or payments marked Matched with no match record, or the reverse | 0 |
| Tills missing from a bridge | 0 |
| Payments in the wrong till that do not cancel out between shops | 0 |
| Bridge 1 payments that differ from bridge 3 payments | 0 |
| Bridge 2 withdrawals that differ from bridge 3 withdrawals | 0 |
| Bank matches lost or repeated | 0 |
