# M-Pesa Reconciliation

A six-shop retailer's shop system, M-Pesa tills and bank account do not agree.
This project finds out why, separates honest mistakes from items that need
investigating, and provides a daily check.

> **Both datasets are simulated.** The shops, staff, customers and transactions
> are invented, and the statement is not Safaricom's real format. Results will
> not transfer directly to real M-Pesa data.

**Status:** in progress. Part A's analysis is complete: profiling, cleaning,
matching, reconciliation, exceptions, patterns, the answer key check, a daily
check with tests, and the files for a Power BI dashboard. Part B
(the fraud model) has compared three approaches and chosen an alert threshold from assumed costs.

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

| Step | Command | Output |
|---|---|---|
| Part A: profile the data and test the till balances | `.venv\Scripts\python.exe src\profile_data.py` | [Data profile](reports/02_data_profile.md) |
| Build the clean tables and log every rule | `.venv\Scripts\python.exe src\clean_data.py` | [Cleaning log](reports/03_cleaning_log.md) |
| Match sales to payments (run the cleaning step first) | `.venv\Scripts\python.exe src\match_sales.py` | [Matching results](reports/04_matching.md) |
| Build the three reconciliation bridges (run the matching step first) | `.venv\Scripts\python.exe src\reconcile.py` | [Reconciliation](reports/05_reconciliation.md) |
| Build the exceptions table (run the reconciliation step first) | `.venv\Scripts\python.exe src\find_exceptions.py` | [Exceptions](reports/06_exceptions.md) and [full list](reports/06_exceptions.csv) |
| Compare rates and test for patterns (run the exceptions step first) | `.venv\Scripts\python.exe src\find_patterns.py` | [Patterns](reports/07_patterns.md) |
| Score the results against the answer key (the key is not in this repository) | `.venv\Scripts\python.exe src\score_answer_key.py` | [Answer key check](reports/08_answer_key.md) |
| Export clean tables for Power BI (run the patterns step first) | `.venv\Scripts\python.exe src\export_power_bi.py` | [Numbers to check](reports/14_power_bi_numbers.md), [dashboard guide](docs/power_bi_guide.md) and [DAX measures](docs/power_bi_measures.dax) |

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
| Build features without leakage and split by time (run the exploring step first) | `.venv\Scripts\python.exe src\build_features.py` | [Features and time split](reports/10_features.md) |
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
| `docs` | Supporting documents |
