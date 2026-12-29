# Simulated shop sales and mobile money data, October to December 2025

**This data is simulated.** The shops, staff, customers and transactions are invented, and this is not Safaricom's real statement format. Say so wherever you publish the project. All amounts are in Kenya shillings.

| File | One row is | Notes |
|---|---|---|
| branches.csv | a shop | each shop has one till; opening_balance is for 1 October 2025 |
| cashiers.csv | a staff member | |
| pos_sales.csv | a receipt from the shop system | mpesa_code is typed by the cashier |
| mpesa_statement.csv | a movement on a till | balance is the till balance after the movement |
| refunds.csv | a refund given by a shop | mpesa_code is the code of the refund payment |
| bank_deposits.csv | a deposit received by the bank | reference is the withdrawal's transaction code |

Business rules
- Shops open from 08:00 to 21:00.
- Statement times come from the payment provider. Sale times come from each shop's own clock.
- One payment may cover two receipts.
- Payment confirmations are sometimes delayed.
- A refund must go back to the customer who paid, and a supervisor must approve it.
- Till balances are sent to the bank every night and arrive the next day. The bank file ends on 31 December 2025.
- The charge is a simplified 0.5% of the day's payments, not a real tariff.
