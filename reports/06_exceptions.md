# Exceptions

The data is simulated. This file is written by `src/find_exceptions.py`, so do not edit it by hand. All amounts are in KES.

The full list is in [06_exceptions.csv](06_exceptions.csv).

### Exceptions by type

Do not add the KES values into one total. money_effect shows why: they are different kinds of money, and one sale can appear under two types.

| group_name | exception_type | items | value_kes | money_effect |
|---|---|---|---|---|
| Needs investigating | Code not on the statement | 42 | 75,344.00 | No payment received |
| Needs investigating | Code already used on another receipt | 32 | 31,998.00 | No payment received |
| Needs investigating | Same code on two receipts, unclear which was paid | 1 | 558.00 | No payment received |
| Needs investigating | Payment reversed after a completed sale | 24 | 61,427.00 | Received, then taken back |
| Needs investigating | Refund broke the refund rules | 28 | 40,676.00 | Paid out |
| Needs investigating | Withdrawal not received by the bank | 2 | 92,500.00 | Left the till, not in the bank |
| Needs investigating | Bank received less than was withdrawn | 3 | 6,000.00 | Left the till, not in the bank |
| Likely honest error | Sale amount is more than the payment | 26 | 13,724.00 | Sale and payment differ |
| Likely honest error | Sale amount is less than the payment | 14 | 1,730.00 | Sale and payment differ |
| Likely honest error | Paid into another shop's till | 24 | 17,538.00 | Received in the wrong till |
| Likely honest error | Payment for a voided sale | 16 | 11,151.00 | May be owed to a customer |
| Likely honest error | Possible double payment | 20 | 17,283.00 | May be owed to a customer |
| Likely honest error | M-Pesa sale recorded as cash | 45 | 43,706.00 | Received, recorded wrongly |
| Likely honest error | Payment with no sale recorded | 32 | 28,465.00 | Received, not recorded |
| Likely honest error | M-Pesa code mistyped | 141 | 131,344.00 | Received in full |
| Likely honest error | M-Pesa code typed in lowercase | 89 | 74,035.00 | Received in full |
| Likely honest error | M-Pesa code left blank | 150 | 123,193.00 | Received in full |
| Likely honest error | Shop clock wrong | 7 | 0.00 | No money involved |
| Likely honest error | Statement row exported twice | 40 | 41,197.00 | Counted twice, moved once |
| Normal event | Money in transit to the bank | 6 | 434,300.00 | Timing only |
| Normal event | Payment confirmation delayed | 60 | 37,801.00 | Received in full |
| Normal event | One payment for two receipts | 40 | 39,362.00 | Received in full |
| Normal event | Voided sale with no payment | 70 | 58,683.00 | No money involved |

### Needs investigating: patterns and one-offs

A pattern is a reason to ask questions. It is not proof of wrongdoing by any cashier or customer.

| exception_type | pattern | shops | items | value_kes | first_date | last_date |
|---|---|---|---|---|---|---|
| Code not on the statement | Repeated: 39 for shop B05 | Mombasa | 39 | 67,558.00 | 2025-10-01 | 2025-12-28 |
| Code already used on another receipt | Repeated: 32 for cashier C006 | Thika | 32 | 31,998.00 | 2025-10-02 | 2025-12-29 |
| Refund broke the refund rules | Repeated: 28 for cashier C010 | Nakuru | 28 | 40,676.00 | 2025-10-01 | 2025-12-29 |
| Payment reversed after a completed sale | One-off | Nairobi CBD, Nakuru | 9 | 17,099.00 | 2025-10-09 | 2025-12-25 |
| Payment reversed after a completed sale | Repeated: 7 for customer CUST-00069 | Nairobi CBD | 7 | 20,232.00 | 2025-10-29 | 2025-12-28 |
| Payment reversed after a completed sale | Repeated: 5 for customer CUST-00362 | Nairobi CBD | 5 | 9,097.00 | 2025-10-08 | 2025-12-08 |
| Payment reversed after a completed sale | Repeated: 3 for customer CUST-00781 | Nairobi CBD | 3 | 14,999.00 | 2025-10-10 | 2025-12-27 |
| Code not on the statement | One-off | Nairobi CBD, Nakuru, Thika | 3 | 7,786.00 | 2025-10-11 | 2025-11-18 |
| Bank received less than was withdrawn | Repeated: 3 for shortfall of KES 2,000.00 | Eldoret, Mombasa, Nairobi CBD | 3 | 6,000.00 | 2025-10-12 | 2025-12-16 |
| Withdrawal not received by the bank | One-off | Eldoret, Nakuru | 2 | 92,500.00 | 2025-11-05 | 2025-11-19 |
| Same code on two receipts, unclear which was paid | One-off | Thika | 1 | 558.00 | 2025-12-20 | 2025-12-20 |

### What to do next

| group_name | exception_type | next_step |
|---|---|---|
| Needs investigating | Code not on the statement | Ask for the customer's M-Pesa message and the receipt copy. Ask the shop how the payment was confirmed. |
| Needs investigating | Code already used on another receipt | Compare both receipts and ask the cashier how the second payment was confirmed. Check whether the goods left the shop. |
| Needs investigating | Same code on two receipts, unclear which was paid | Check both receipts and ask the customer whether they bought twice or the sale was entered twice. |
| Needs investigating | Payment reversed after a completed sale | Ask the provider who requested the reversal and why. Check whether the goods came back. |
| Needs investigating | Refund broke the refund rules | Get the signed refund form, find out who owns the number that was paid, and ask the original customer if they had a refund. |
| Needs investigating | Withdrawal not received by the bank | Send the withdrawal code to the provider and the bank and ask them to trace it. |
| Needs investigating | Bank received less than was withdrawn | Ask the bank for the deposit advice and whether a fee was taken. |
| Likely honest error | Sale amount is more than the payment | Check the till roll. Correct the sale if it was mistyped, or ask for the balance if the customer underpaid. |
| Likely honest error | Sale amount is less than the payment | Check the till roll. Correct the sale if it was mistyped, or refund the customer if they overpaid. |
| Likely honest error | Paid into another shop's till | Move the amount between the two shops in the accounts. Check the till number shown to customers. |
| Likely honest error | Payment for a voided sale | Find out whether the customer took the goods. Reinstate the sale or refund the customer. |
| Likely honest error | Possible double payment | Contact the customer and refund the second payment if they paid twice by mistake. |
| Likely honest error | M-Pesa sale recorded as cash | Change the payment method to M-Pesa. Check that the cash count for that day was short by this amount. |
| Likely honest error | Payment with no sale recorded | Check stock and the shop's notes for that time, then record the sale or refund the customer. |
| Likely honest error | M-Pesa code mistyped | Correct the code on the sale. |
| Likely honest error | M-Pesa code left blank | Add the matched code to the sale. |
| Likely honest error | Shop clock wrong | Set the shop computer to update its time automatically. |
| Likely honest error | Statement row exported twice | Remove the repeat, as cleaning does, and find out why the export repeats rows. |
| Normal event | Money in transit to the bank | Confirm that it arrives in the next bank file. |
| Needs investigating | No code and no payment found | Ask the cashier how the payment was confirmed and look for the customer's M-Pesa message. |
| Needs investigating | Match needs a person to decide | Compare the receipt with the possible payment and decide whether they belong together. |
| Needs investigating | Reversal with no completed sale | Ask the provider what was reversed and why, and look for the sale. |
| Needs investigating | Refund records and statement disagree | Compare the refund form with the till statement and find the missing or different record. |
| Needs investigating | Bank received more than was withdrawn | Ask the bank for the deposit advice. |
| Needs investigating | Bank deposit with no withdrawal | Ask the bank who paid it in and check the reference and till number. |

### How strong is the evidence for "recorded as cash"?

Is it just chance that a payment sits beside a cash sale with the same till and amount within three minutes? We compare payments with no M-Pesa sale (double payments left out) with payments that already have one, where any such cash sale is a coincidence.

| payments | tested | beside_a_cash_sale | percent |
|---|---|---|---|
| Payments that have an M-Pesa sale | 41,565 | 11 | 0.03 |
| Payments with no M-Pesa sale | 77 | 45 | 58.44 |

### Exceptions agree with the bridges

These two totals come from different queries. They are compared shop by shop, and shown here in total.

| exception_type | bridge | exception_items | bridge_items | exceptions_kes | bridge_kes |
|---|---|---|---|---|---|
| Code already used on another receipt | 1 | 32 | 32 | 31,998.00 | 31,998.00 |
| Code not on the statement | 1 | 42 | 42 | 75,344.00 | 75,344.00 |
| No code and no payment found | 1 | 0 | 0 | 0.00 | 0.00 |
| Paid into another shop's till | 1 | 24 | 24 | 17,538.00 | 17,538.00 |
| Payments for voided sales (two types) | 1 | 16 | 16 | 11,151.00 | 11,151.00 |
| Payments with no M-Pesa sale (three types) | 1 | 97 | 97 | 89,454.00 | 89,454.00 |
| Sale amount is less than the payment | 1 | 14 | 14 | 1,730.00 | 1,730.00 |
| Sale amount is more than the payment | 1 | 26 | 26 | 13,724.00 | 13,724.00 |
| Bank deposit with no withdrawal | 2 | 0 | 0 | 0.00 | 0.00 |
| Bank received less than was withdrawn | 2 | 3 | 3 | 6,000.00 | 6,000.00 |
| Bank received more than was withdrawn | 2 | 0 | 0 | 0.00 | 0.00 |
| Money in transit to the bank | 2 | 6 | 6 | 434,300.00 | 434,300.00 |
| Withdrawal not received by the bank | 2 | 2 | 2 | 92,500.00 | 92,500.00 |
| Payments reversed (all types) | 3 | 24 | 24 | 61,427.00 | 61,427.00 |

### Safety checks

Every problem_count must be 0, or the script stops with an error.

| check_name | problem_count |
|---|---|
| Shops where exceptions and bridges disagree | 0 |
| Unmatched or review sales with no exception | 0 |
| Unmatched or review payments with no exception | 0 |
| Exceptions with no evidence or a negative value | 0 |
| Exceptions lost or repeated when the final table was built | 0 |
