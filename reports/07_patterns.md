# Patterns

The data is simulated. This file is written by `src/find_patterns.py`, so do not edit it by hand. All amounts are in KES.

### Strong patterns

rate_per_1000 is items per 1,000 chances. expected_items is what the group would have if the problem struck at random. "Strong" means luck would almost never produce this many, even allowing for how many groups we tested. It does not say why it happened, and it is not proof of wrongdoing.

| measure | dimension | group_name | compared_with | items | chances | expected_items | rate_per_1000 | rate_of_others |
|---|---|---|---|---|---|---|---|---|
| Code already used on another receipt | cashier | C006 | all other cashiers | 32 | 2,159 | 1.7 | 14.82 | 0.0 |
| Code already used on another receipt | cashier | C006 | colleagues in the same shop | 32 | 2,159 | 10.8 | 14.82 | 0.0 |
| Code already used on another receipt | shop | B02 | all other shops | 32 | 6,384 | 4.9 | 5.01 | 0.0 |
| Code not on the statement | cashier | C017 | all other cashiers | 13 | 2,569 | 2.6 | 5.06 | 0.74 |
| Code not on the statement | cashier | C018 | all other cashiers | 13 | 2,614 | 2.6 | 4.97 | 0.74 |
| Code not on the statement | cashier | C019 | all other cashiers | 13 | 2,628 | 2.6 | 4.95 | 0.74 |
| Code not on the statement | shop | B05 | all other shops | 39 | 7,811 | 7.9 | 4.99 | 0.09 |
| Payment reversed after a completed sale | customer | CUST-00069 | all other customers | 7 | 13 | 0.0 | 538.46 | 0.41 |
| Payment reversed after a completed sale | customer | CUST-00362 | all other customers | 5 | 9 | 0.0 | 555.56 | 0.46 |
| Payment reversed after a completed sale | customer | CUST-00781 | all other customers | 3 | 13 | 0.0 | 230.77 | 0.5 |
| Payment reversed after a completed sale | shop | B01 | all other shops | 16 | 9,098 | 5.2 | 1.76 | 0.25 |
| Refund broke the refund rules | cashier | C010 | all other cashiers | 28 | 28 | 5.0 | 1,000.0 | 0.0 |
| Refund broke the refund rules | cashier | C010 | colleagues in the same shop | 28 | 28 | 18.7 | 1,000.0 | 0.0 |
| Refund broke the refund rules | customer | CUST-90001 | all other customers | 28 | 28 | 5.0 | 1,000.0 | 0.0 |
| Refund broke the refund rules | shop | B03 | all other shops | 28 | 42 | 7.4 | 666.67 | 0.0 |
| Refund given | cashier | C010 | all other cashiers | 28 | 2,358 | 8.9 | 11.87 | 3.31 |
| Refund given | cashier | C010 | colleagues in the same shop | 28 | 2,358 | 13.7 | 11.87 | 2.87 |

### Person or shop? Cashiers compared twice

A cashier who stands out against everyone but not against colleagues works in a shop where the problem is general. A cashier who stands out both times is different from people doing the same job in the same place.

| measure | cashier | items | rate_per_1000 | rate_all_others | rate_colleagues | against_everyone | against_colleagues |
|---|---|---|---|---|---|---|---|
| Code already used on another receipt | C006 | 32 | 14.82 | 0.0 | 0.0 | Strong | Strong |
| Code not on the statement | C017 | 13 | 5.06 | 0.74 | 4.96 | Strong | Not unusual |
| Code not on the statement | C018 | 13 | 4.97 | 0.74 | 5.0 | Strong | Not unusual |
| Code not on the statement | C019 | 13 | 4.95 | 0.74 | 5.02 | Strong | Not unusual |
| Payment reversed after a completed sale | C001 | 6 | 1.93 | 0.47 | 1.67 | Weak | Not unusual |
| Refund broke the refund rules | C010 | 28 | 1,000.0 | 0.0 | 0.0 | Strong | Strong |
| Refund given | C010 | 28 | 11.87 | 3.31 | 2.87 | Strong | Strong |

### Why counts mislead: voided sales

The five cashiers with the most voided sales. A high count can go with an ordinary rate.

| cashier | voided_sales | mpesa_sales | rate_per_1000 | rate_of_others | finding |
|---|---|---|---|---|---|
| C006 | 9 | 2,168 | 4.15 | 1.95 | Not unusual |
| C003 | 8 | 2,966 | 2.7 | 2.01 | Not unusual |
| C010 | 8 | 2,366 | 3.38 | 1.98 | Not unusual |
| C019 | 8 | 2,636 | 3.03 | 1.99 | Not unusual |
| C001 | 7 | 3,116 | 2.25 | 2.04 | Not unusual |

### Mombasa: unknown codes by time of day

The 17:00 split was chosen after seeing the data, so confirm it on new data before relying on it.

| time_of_day | completed_mpesa_sales | unknown_codes | by_c017 | by_c018 | by_c019 | rate_per_1000 |
|---|---|---|---|---|---|---|
| 08:00 to 17:00 | 4,404 | 0 | 0 | 0 | 0 | 0.0 |
| 17:00 to 21:00 | 3,407 | 39 | 13 | 13 | 13 | 11.45 |

### Customers with repeated reversals

Every payment these customers made in the three months.

| customer_ref | branch_id | payments | reversed | percent_reversed | reversed_kes | cashiers_who_served_them |
|---|---|---|---|---|---|---|
| CUST-00069 | B01 | 13 | 7 | 53.8 | 20,232.00 | 3 |
| CUST-00362 | B01 | 9 | 5 | 55.6 | 9,097.00 | 3 |
| CUST-00781 | B01 | 13 | 3 | 23.1 | 14,999.00 | 3 |

### C006: whose code was used again?

Reused codes at Thika, by the cashier who made the first sale.

| first_sale_by | codes_used_again | shortest_gap_minutes | longest_gap_minutes |
|---|---|---|---|
| C006 | 13 | 7 | 271 |
| C005 | 12 | 7 | 285 |
| C007 | 7 | 5 | 233 |

### C010 and colleagues: refunds

| cashier_id | completed_mpesa_sales | refunds | broke_the_rules | followed_the_rules | refunds_per_1000 |
|---|---|---|---|---|---|
| C009 | 2,457 | 8 | 0 | 8 | 3.26 |
| C010 | 2,358 | 28 | 28 | 0 | 11.87 |
| C011 | 2,427 | 6 | 0 | 6 | 2.47 |

### Are the items unusually large?

The value of each item, compared with everything in its base.

| measure | items | smallest | middle_value | middle_value_of_base |
|---|---|---|---|---|
| Payment reversed after a completed sale | 24 | 1,575.00 | 1,999.50 | 534.00 |
| Code not on the statement | 42 | 804.00 | 1,620.00 | 534.00 |
| Refund broke the refund rules | 28 | 705.00 | 1,049.00 | 657.00 |
| Code already used on another receipt | 32 | 332.00 | 607.50 | 534.00 |
| Possible double payment | 20 | 122.00 | 594.50 | 534.00 |
| M-Pesa code mistyped | 141 | 47.00 | 541.00 | 534.00 |
| M-Pesa code left blank | 150 | 59.00 | 460.00 | 534.00 |

### Problems that are spread out

No strong pattern by cashier, shop, customer or hour. This is what ordinary mistakes tend to look like, and it supports the "likely honest error" label.

| measure | items | cashiers_involved | shops_involved | weak_signals |
|---|---|---|---|---|
| M-Pesa code left blank | 150 | 18 | 6 | 1 |
| M-Pesa code mistyped | 141 | 18 | 6 | 0 |
| M-Pesa code typed in lowercase | 89 | 18 | 6 | 1 |
| Sale voided | 86 | 18 | 6 | 0 |
| M-Pesa sale recorded as cash | 45 | 18 | 6 | 0 |
| Sale and payment amounts differ | 40 | 15 | 6 | 0 |
| Payment with no sale recorded | 32 | not known | 6 | 0 |
| Paid into another shop's till | 24 | 13 | 6 | 0 |
| Possible double payment | 20 | not known | 6 | 0 |

### Weak signals

Fewer than 1 in 100 by luck when looked at alone, but not after allowing for the number of groups tested. Watch these. Do not act on them.

| measure | dimension | group_name | compared_with | items | expected_items | rate_per_1000 | rate_of_others |
|---|---|---|---|---|---|---|---|
| Code not on the statement | hour | 18:00 | all other hours | 15 | 5.7 | 2.65 | 0.75 |
| Code not on the statement | hour | 19:00 | all other hours | 11 | 4.9 | 2.25 | 0.84 |
| Code not on the statement | hour | 20:00 | all other hours | 9 | 3.2 | 2.87 | 0.86 |
| Code not on the statement | hour | B05 18:00 | other hours in the same shop | 15 | 5.2 | 14.33 | 3.55 |
| Code not on the statement | hour | B05 20:00 | other hours in the same shop | 9 | 2.9 | 15.54 | 4.15 |
| M-Pesa code left blank | hour | B04 20:00 | other hours in the same shop | 5 | 1.3 | 11.29 | 2.18 |
| M-Pesa code typed in lowercase | hour | B06 09:00 | other hours in the same shop | 3 | 0.3 | 12.77 | 0.81 |
| Payment reversed after a completed sale | cashier | C001 | all other cashiers | 6 | 1.8 | 1.93 | 0.47 |
| Refund given | hour | 14:00 | all other hours | 22 | 11.7 | 7.12 | 3.53 |
| Refund given | hour | B01 14:00 | other hours in the same shop | 7 | 2.2 | 10.89 | 2.84 |
| Refund given | shop | B03 | all other shops | 42 | 27.5 | 5.8 | 3.37 |

### How many groups were tested

| dimension | compared_with | groups_tested | strong | weak |
|---|---|---|---|---|
| cashier | all other cashiers | 216 | 6 | 1 |
| cashier | colleagues in the same shop | 216 | 3 | 0 |
| customer | all other customers | 26,768 | 4 | 0 |
| hour | all other hours | 190 | 0 | 4 |
| hour | other hours in the same shop | 1,106 | 0 | 5 |
| shop | all other shops | 84 | 4 | 1 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Measures that disagree with the exceptions table | 0 |
| Refunds or voids that disagree with the clean tables | 0 |
| Shop or hour groups that do not add up to the total | 0 |
| Groups that appear twice in one comparison | 0 |
