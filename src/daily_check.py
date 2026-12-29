"""Stage 13: check a folder of new shop files and report the exceptions.

    python src/daily_check.py FOLDER
    python src/daily_check.py FOLDER --output OTHER_FOLDER

FOLDER must hold the six files listed in FILES. They should cover the whole period
so far, not one day, because deposits, refunds and reversals arrive on later days.
opening_balance in branches.csv is the till balance before the first statement row.

Writes report_DATE.md and exceptions_DATE.csv, where DATE is the last day on the
statement. Nothing is written if the files are incomplete or do not add up.
"""

import argparse
import csv
import sys
from pathlib import Path

import duckdb

from common import PROJECT, load_raw, read_sql, run_report_sql

OUTPUT = PROJECT / "data" / "processed" / "daily"

FILES = {
    "branches.csv": ["branch_id", "branch_name", "county", "till_number", "opening_balance"],
    "cashiers.csv": ["cashier_id", "branch_id", "role"],
    "pos_sales.csv": ["receipt_no", "sale_datetime", "branch_id", "cashier_id", "payment_method", "amount", "mpesa_code", "status"],
    "mpesa_statement.csv": ["transaction_code", "completed_at", "till_number", "transaction_type", "paid_in", "withdrawn", "balance", "customer_ref", "original_code"],
    "refunds.csv": ["refund_no", "refund_datetime", "receipt_no", "branch_id", "cashier_id", "approved_by", "amount", "mpesa_code"],
    "bank_deposits.csv": ["date", "till_number", "reference", "amount"],
}
MAY_BE_EMPTY = ["refunds.csv"]

# The same SQL as stages 3 to 6: what to build, what checks it, and the checks table.
STEPS = [
    ("04_clean.sql", "05_cleaning_log.sql", "cleaning_checks"),
    ("06_match.sql", "07_match_report.sql", "matching_checks"),
    ("08_reconcile.sql", "09_reconcile_report.sql", "reconciliation_checks"),
    ("10_exceptions.sql", "11_exceptions_report.sql", "exception_checks"),
]
# Worth knowing, but no reason to hold back the whole report.
WARN_ONLY = ["Cash or card sales that have an M-Pesa code", "Corrected sale times still outside opening hours"]
# What a failed check usually means, for the person running this.
HINTS = {
    "Tills whose balance no longer adds up": "rows are missing from the statement, or opening_balance is not the balance before its first row",
    "Row changes not explained by the log": "a shop or till is missing from branches.csv",
    "Sales with a status we do not know": "status must be Completed or Voided",
}


class CannotCheck(Exception):
    """The files cannot be checked. The message says why."""


def check_files(folder):
    """List every problem with the files, so they can all be fixed at once."""
    problems = []
    for name, columns in FILES.items():
        path = folder / name
        if not path.is_file():
            problems.append(f"{name} is missing")
            continue
        with open(path, newline="", encoding="utf-8-sig") as file:
            reader = csv.reader(file)
            header = next(reader, [])
            missing = [column for column in columns if column not in header]
            has_rows = next(reader, None) is not None
        if missing:
            problems.append(f"{name} has no column called {', '.join(missing)}")
        elif not has_rows and name not in MAY_BE_EMPTY:
            problems.append(f"{name} has no rows")
    if problems:
        raise CannotCheck("\n".join(problems))


def stop_if_failed(connection, table):
    failed = connection.execute(
        f"select check_name, problem_count from {table} where problem_count <> 0"
    ).fetchall()
    messages = [
        f"{name}: {count}" + (f" (likely reason: {HINTS[name]})" if name in HINTS else "")
        for name, count in failed if name not in WARN_ONLY
    ]
    if messages:
        raise CannotCheck("\n".join(messages))


def load_previous(connection, output, date):
    """Load the last list from an earlier date. Running a day twice gives the same answer."""
    earlier = [path for path in sorted(output.glob("exceptions_*.csv")) if path.stem < f"exceptions_{date}"]
    connection.execute(
        "create table previous_exceptions (group_name varchar, exception_type varchar, reference varchar, value_kes varchar)"
    )
    if not earlier:
        return None
    connection.execute(
        """insert into previous_exceptions
        select group_name, exception_type, reference, value_kes
        from read_csv($file, header = true, all_varchar = true)""",
        {"file": str(earlier[-1])},
    )
    return earlier[-1].stem.removeprefix("exceptions_")


def run(folder, output=OUTPUT):
    """Check the files in folder. Returns the paths of the report and the full list."""
    folder, output = Path(folder), Path(output)
    check_files(folder)

    # In memory, so the project's own database is never touched.
    with duckdb.connect() as connection:
        try:
            load_raw(connection, folder)
            for build, checks, table in STEPS:
                connection.execute(read_sql(build))
                connection.execute(read_sql(checks).split("-- title: ")[0])
                stop_if_failed(connection, table)
        except duckdb.Error as error:
            raise CannotCheck(f"A row breaks a rule the check relies on:\n{error}") from error

        date = str(connection.execute("select max(completed_at)::date from statement").fetchone()[0])
        previous = load_previous(connection, output, date)
        sections = run_report_sql(connection, read_sql("16_daily_report.sql"))
        stop_if_failed(connection, "daily_checks")
        new = connection.execute(
            "select count(*) from exceptions_to_save where change = 'New' and group_name = 'Needs investigating'"
        ).fetchone()[0]
        warnings = connection.execute("select count(*) from daily_warnings").fetchone()[0]

        output.mkdir(parents=True, exist_ok=True)
        full_list = output / f"exceptions_{date}.csv"
        connection.execute(f"copy (select * from exceptions_to_save) to '{str(full_list).replace(chr(39), chr(39) * 2)}' (header)")

    compared_with = f"Compared with the check for {previous}." if previous else "This is the first check, so everything counts as new."
    report = output / f"report_{date}.md"
    report.write_text(
        f"# Daily check: {date}\n\n"
        f"{new:,} new items need investigating. Warnings: {warnings}. {compared_with}\n"
        f"All amounts are in KES. The full list is in {full_list.name}.\n\n{sections}",
        encoding="utf-8", newline="\n",
    )
    print(f"{date}: {new:,} new items need investigating. Warnings: {warnings}. {compared_with}")
    return report, full_list


def main():
    parser = argparse.ArgumentParser(description="Check a folder of new shop files.")
    parser.add_argument("folder", help="folder with the six files")
    parser.add_argument("--output", default=OUTPUT, help="where to write the report")
    arguments = parser.parse_args()
    try:
        report, full_list = run(arguments.folder, arguments.output)
    except CannotCheck as problem:
        sys.exit(f"The check stopped and no report was written.\n{problem}")
    print(f"Wrote {report}\nWrote {full_list}")


if __name__ == "__main__":
    main()
