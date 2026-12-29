# Building the Power BI dashboard

The data is simulated. Say so on every page.

You need the files made by `src/export_power_bi.py`, the measures in
[power_bi_measures.dax](power_bi_measures.dax), and the numbers to check against
in [14_power_bi_numbers.md](../reports/14_power_bi_numbers.md).

## 1. Settings first

In a new file, open **File > Options and settings > Options > Current file > Data
load** and turn off:

- **Auto date/time.** We have our own `dates` table.
- **Autodetect new relationships after data is loaded.** We add the right ones by
  hand. Power BI could otherwise link tables on columns that only look related.

## 2. Load the ten files

**Get data > Text/CSV**, once for each file in `data/processed/powerbi`. Choose
**Transform data** the first time and check the types:

| Columns | Type |
|---|---|
| `date`, `month_start` | Date |
| `amount_kes`, `value_kes`, `expected_items` | Decimal number |
| `items`, `chances`, `hour`, `type_no`, `group_order`, `weekday_no`, `bridge_no`, `line_order` | Whole number |
| Everything else | Text |

## 3. Link the tables

In **Model view**, drag each column on the left onto the matching column in the
lookup table. Every link is many-to-one (`*` to `1`) with **Single** cross-filter
direction.

| From | dates | shops | cashiers | exception_types |
|---|---|---|---|---|
| `exceptions` | `date` | `branch_id` | `cashier_id` | `type_no` |
| `sales` | `date` | `branch_id` | `cashier_id` | |
| `till_movements` | `date` | `branch_id` | | |
| `reconciliation` | | `branch_id` | | |
| `rates` | | `branch_id` | `cashier_id` | |
| `findings` | | `branch_id` | | |

That is 13 links. Do **not** link `cashiers` to `shops`: there would be two routes
from a shop to a sale.

Then:

- Select `dates` and choose **Mark as date table**, using `date`.
- **Sort by column:** `exception_types[group_name]` by `group_order`,
  `reconciliation[line]` by `line_order`, `dates[weekday]` by `weekday_no`.
- Format `dates[month_start]` as `mmm yyyy`.

## 4. Add the measures

1. **Home > Enter data**, name the table `Key measures` and load it. It only holds
   the measures.
2. Open **DAX query view**, paste all of `power_bi_measures.dax` and press **Run**.
3. Compare the 16 results with the numbers report. If one differs, check the links
   and types before going on.
4. Choose **Update model with changes** to save the measures.
5. Format `Matched %` as a percentage with two decimals, and the KES measures as
   whole numbers with a thousands separator.

## 5. The pages

Use 1280 x 720 for each page. Put the title at the top left, slicers along the top,
and this footer on every page:

> Simulated data, October to December 2025. A pattern is a reason to ask questions,
> not proof of wrongdoing.

Use one colour for "Needs investigating" everywhere (for example dark orange), a
calm blue for "Likely honest error" and grey for "Normal event". Do not rely on
colour alone: keep the labels on.

### Page 1: Summary

*Question: do the three records agree, and what needs attention?*

```
+--------------------------------------------------------------------+
| Title                                                              |
| [M-Pesa sales] [Till payments] [Difference] [Matched %] [Unexplained]
| [Items to investigate: large]   | Items to investigate per 1,000   |
|                                 | sales, by shop (bar)             |
| Kinds of money (do not add): 6 cards                               |
| Items to investigate by month (column) | Exceptions by group (bar)  |
+--------------------------------------------------------------------+
```

| Visual | Fields |
|---|---|
| Cards | `M-Pesa sales KES`, `Till payments KES`, `Sales minus payments KES`, `Matched %`, `Unexplained KES`, `Items to investigate` |
| Bar chart | `shops[shop]`, `Items to investigate per 1,000 sales` |
| Six cards | `No payment received KES`, `Taken back KES`, `Refunds to check KES`, `Not in the bank KES`, `May be owed to customers KES`, `Received, not recorded KES` |
| Column chart | `dates[month_start]` (categorical axis), `Items to investigate` |
| Bar chart | `exception_types[group_name]`, `Exceptions` |

Title the six cards **"Different kinds of money: do not add these together"**. Some
is owed to customers, some was received but not recorded, and some never arrived.

The difference between sales and payments looks small because larger differences
cancel out. Keep it next to `Items to investigate`, so it does not reassure anyone.

No date slicer here: `Unexplained KES` always covers the whole period.

### Page 2: Reconciliation

*Question: what explains each gap?*

```
+--------------------------------------------------------------------+
| Title                    Slicers: bridge (single select), shop     |
| [Sent to bank] [Received by bank] [Unexplained]                    |
| Reasons for the gap (waterfall)                                    |
| Every line, by shop (matrix)                                       |
+--------------------------------------------------------------------+
```

| Visual | Fields |
|---|---|
| Slicers | `reconciliation[bridge]` with **Single select** on, `shops[shop]` |
| Cards | `Sent to bank KES`, `Received by bank KES`, `Unexplained KES` |
| Waterfall | Category `reconciliation[line]`, values `Bridge reasons KES` |
| Matrix | Rows `reconciliation[line]`, columns `shops[shop]`, values `Bridge KES` |

- Sort the waterfall by `line`, ascending.
- The waterfall shows only the reasons. The start and end are about 35 million, so
  the reasons would be too small to see beside them.
- In the matrix, turn **row subtotals off**. Adding the start, reasons and end
  together means nothing. Keep the column totals for all shops.
- No date slicer: the bridges cover the whole period.

### Page 3: Exceptions

*Question: which items should someone look at, and what should they do?*

```
+--------------------------------------------------------------------+
| Title      Slicers: group, type, shop, date                        |
| Items and value by type (matrix)   | Items by shop (stacked bar)   |
| The list, with evidence and next step (table)                      |
+--------------------------------------------------------------------+
```

| Visual | Fields |
|---|---|
| Slicers | `exception_types[group_name]` (start on "Needs investigating"), `exception_types[exception_type]`, `shops[shop]`, `dates[date]` |
| Matrix | Rows `group_name` then `exception_type`, values `Exceptions`, `Exception value KES` |
| Stacked bar | `shops[shop]`, `Exceptions`, legend `exception_types[group_name]` |
| Table | `exceptions[date]`, `shops[shop]`, `exception_type`, `reference`, `cashier_id`, `value_kes`, `pattern`, `evidence`, `next_step` |

- `Exception value KES` is blank on the total rows on purpose. It only shows when
  one kind of money is selected.
- In the table, set `value_kes` to **Don't summarize** and turn totals off.

### Page 4: Shops and cashiers

*Question: is a problem spread out, or does it gather in one place?*

```
+--------------------------------------------------------------------+
| Title                 Slicers: problem (single select), shop       |
| Cashier compared with colleagues (bar) | Every cashier (matrix)     |
| Results of the luck test (table)                                   |
| Reminder text box                                                  |
+--------------------------------------------------------------------+
```

| Visual | Fields |
|---|---|
| Slicers | `rates[problem]` with **Single select** on, `shops[shop]` |
| Clustered bar | `cashiers[cashier_id]`, `Rate per 1,000`, `Rate of colleagues` |
| Matrix | Rows `cashiers[home_shop]` then `cashiers[cashier_id]`, values `rates[items]`, `rates[chances]`, `Rate per 1,000`, `Rate of colleagues`, `Rate of all others` |
| Table | `findings[problem]`, `compared`, `who`, `compared_with`, `items`, `expected_items`, `finding` |

- Filter the table to `finding` = Strong. The problem slicer does not change it, so
  title it "All strong patterns, all problems".
- Filter out `cashier_id` = Not known on the bar chart and matrix.
- Use rates, not counts. A busy cashier has more of everything.
- No date slicer: the rates and the luck test cover the whole period.

Put this text on the page:

> An unusual rate shows where to look first. It does not show why it happened.
> Before any conclusion, get the receipts, the signed refund forms and the
> customers' M-Pesa messages, and hear the cashier's explanation.

Compare two problems to see why colleagues matter. For "Code not on the statement",
the three Mombasa cashiers stand out from other shops but not from each other, so
the question is about the shop. For "Code already used on another receipt", C006
stands out from colleagues doing the same job.

## 6. Before you publish

- Clear the slicers and compare every page with the numbers report.
- After running the Python steps again, press **Refresh**.
- If you move the project folder, change the path in **Transform data > Data source
  settings**.
