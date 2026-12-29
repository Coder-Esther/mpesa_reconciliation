# M-Pesa Reconciliation

A six-shop retailer's shop system, M-Pesa tills and bank account do not agree.
This project finds out why, separates likely honest mistakes from items that need
investigating, and provides a check to run every day.

> **Both datasets are simulated.** The shops, staff, customers and transactions
> are invented, and the statement is not Safaricom's real format. Results will
> not transfer directly to real M-Pesa data.

**Start here:** the [one-page summary for the finance manager](docs/summary_for_finance_manager.md).

**Tools:** SQL (DuckDB), Python, scikit-learn, LightGBM, pytest and Power BI (DAX).

## Part A: what the reconciliation found

October to December 2025, 41,665 completed M-Pesa sales.

- **99.8% of sales were matched** to a payment on a till, each with a confidence level.
- **Every shilling of difference is traced to specific items.** Three comparisons (sales
  to tills, tills to bank, opening to closing balance) add up for all six shops, with
  KES 0 left over. Some of those items still need someone to find out why.
- **912 exceptions**, each with its evidence and next step:

| Group | Items | Meaning |
|---|---|---|
| Needs investigating | 132 | The records do not explain it, or it breaks a rule |
| Likely honest error | 604 | The records point to an ordinary mistake |
| Normal event | 176 | Expected, listed so that nobody chases it |

- **The items to investigate are not spread evenly.** Most gather around particular
  shops, cashiers and customers, far more than luck would produce. See
  [the patterns](reports/07_patterns.md).
- **Checked against a hidden answer key.** The rules first found 87.8% of 736 planted
  problems, with no false alarms. The key showed that 89 codes typed in lowercase had
  been fixed in cleaning but never listed. With those added, the result is 99.9%.
  The second figure is less independent, because the key had been seen by then.

A pattern is not proof of fraud. It shows where to ask questions first. The exceptions
are also never added into one "money lost" figure: some money is owed to customers,
some was received but not recorded, and some never arrived.

### How it works

1. **Clean:** remove repeated rows and log every rule. The till balance proves that
   no statement row is missing.
2. **Match:** exact code first, then a code with one typing slip, then till, amount and
   time. Unclear cases go to a review list instead of being guessed.
3. **Reconcile:** each known reason is counted from its own records, never as "whatever
   is left", so an unexplained amount would show.
4. **List exceptions:** one table with evidence, group and next step.
5. **Compare rates:** a busy cashier has more of everything, so rates are used, not counts.

Row counts and KES totals are checked at each step, and a script stops if a check fails.

## Part B: a fraud model on separate data

Part B uses PaySim, a public simulated dataset with 6.4 million transactions, of which
0.13% are fraud. It has nothing to do with the six shops.

Results on later days that the models had not seen, with 300 alerts a day:

| Approach | PR-AUC | Precision | Recall |
|---|---|---|---|
| Simple rule | 0.299 | 31.6% | 34.5% |
| Logistic regression | 0.332 | 32.0% | 35.0% |
| **LightGBM** | **0.462** | **42.4%** | **46.5%** |

- **Accuracy is not used.** A model that never flags fraud would be over 99% accurate.
- **Leakage is kept out.** PaySim's balance columns reveal the answer. Adding them once,
  as a demonstration, raised PR-AUC from 0.462 to 0.937. That score is not real.
- **The time of day matters a lot.** Without it, LightGBM's PR-AUC falls to 0.220. In
  PaySim, fraud continues at night while customers sleep, which may not be true in life.
- **The alert threshold depends on assumed costs.** If a missed fraud costs 100 times one
  check, the cheapest threshold catches 79.8% of fraud but needs about 4,500 alerts a day.

## Limits

- The planted problems are clean and the rules were written on the same data, so real
  data would give lower scores.
- The records show what happened, not why. Receipts, refund forms and customers' M-Pesa
  messages are still needed.
- The Mombasa 17:00 split was noticed in the data, so it needs confirming on new data.
- The daily check has only been run on simulated files.
- The Power BI measures are tested, but the dashboard file is not in this repository.

## Data

| Part | Folder | Description |
|---|---|---|
| A | `data/raw/shop` | Simulated shop sales, till statements, refunds and bank deposits, October to December 2025. See [the data guide](data/DATA_README.md). |
| B | `data/raw/paysim` | PaySim, a separate simulated dataset for the fraud model. Not stored here because of its size. |

The two parts are unrelated and are never joined or compared.

To get PaySim, download `PS_20174392719_1491204439457_log.csv` from
[Kaggle](https://www.kaggle.com/datasets/ealaxi/paysim1) and put it in
`data/raw/paysim`.

## Setup (Windows PowerShell, Python 3.14)

```powershell
python -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements.txt
.venv\Scripts\python.exe src\check_raw_files.py
```

The last command confirms the raw files are unchanged.

## Run

Run the steps in order, from the project folder.

### Part A

| Step | Command | Output |
|---|---|---|
| Profile the data and test the till balances | `.venv\Scripts\python.exe src\profile_data.py` | [Data profile](reports/02_data_profile.md) |
| Build the clean tables and log every rule | `.venv\Scripts\python.exe src\clean_data.py` | [Cleaning log](reports/03_cleaning_log.md) |
| Match sales to payments | `.venv\Scripts\python.exe src\match_sales.py` | [Matching results](reports/04_matching.md) |
| Build the three reconciliation bridges | `.venv\Scripts\python.exe src\reconcile.py` | [Reconciliation](reports/05_reconciliation.md) |
| Build the exceptions table | `.venv\Scripts\python.exe src\find_exceptions.py` | [Exceptions](reports/06_exceptions.md) and [full list](reports/06_exceptions.csv) |
| Compare rates and test for patterns | `.venv\Scripts\python.exe src\find_patterns.py` | [Patterns](reports/07_patterns.md) |
| Score the results against the answer key (the key is not in this repository) | `.venv\Scripts\python.exe src\score_answer_key.py` | [Answer key check](reports/08_answer_key.md) |
| Export clean tables for Power BI | `.venv\Scripts\python.exe src\export_power_bi.py` | [Numbers to check](reports/14_power_bi_numbers.md), [dashboard guide](docs/power_bi_guide.md) and [DAX measures](docs/power_bi_measures.dax) |

### Daily check

```powershell
.venv\Scripts\python.exe src\daily_check.py "C:\path\to\new files"
```

The folder must hold the same six files as `data/raw/shop`, with the same columns.

- **Export the whole period so far, not one day.** Deposits, refunds and
  reversals arrive on later days, and patterns need history.
- `opening_balance` in `branches.csv` must be the till balance before the first
  statement row.
- Results go to `data/processed/daily`: a report and a full list for each day.
  Each run is compared with the previous day's list, so the report shows what is
  new, still open and cleared.
- If a file is missing or a till balance does not add up, the check stops,
  explains why and writes nothing.

To try it on the project's own files, use `data\raw\shop` as the folder. To run
the tests:

```powershell
.venv\Scripts\python.exe -m pytest
```

### Part B

Part B uses PaySim only and keeps it in its own database file.

| Step | Command | Output |
|---|---|---|
| Load and explore PaySim | `.venv\Scripts\python.exe src\explore_paysim.py` | [Exploring PaySim](reports/09_paysim.md) |
| Build features without leakage and split by time | `.venv\Scripts\python.exe src\build_features.py` | [Features and time split](reports/10_features.md) |
| Compare a rule and two models (10 to 20 minutes) | `.venv\Scripts\python.exe src\train_models.py` | [Comparing fraud models](reports/11_models.md) |
| Choose an alert threshold from assumed costs | `.venv\Scripts\python.exe src\choose_threshold.py` | [Choosing an alert threshold](reports/12_threshold.md) |

## Folders

| Folder | Contents |
|---|---|
| `data/raw` | Original files. Never edited. |
| `data/processed` | Files built by the code |
| `sql` | SQL queries, numbered in running order |
| `src` | Python scripts |
| `tests` | Automated tests |
| `reports` | Results |
| `docs` | Summary for the finance manager, Power BI guide and measures |
