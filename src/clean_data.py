"""Stage 3: build the clean tables and log what each rule changed.

    python src/clean_data.py

Writes the clean tables in data/processed/shop.duckdb and reports/03_cleaning_log.md.
"""

import os
import sys

import duckdb

from common import DATABASE, PROJECT, read_sql, run_report_sql

REPORT = PROJECT / "reports" / "03_cleaning_log.md"


def main():
    os.chdir(PROJECT)  # the SQL files use paths that start at the project folder
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("01_load_raw.sql"))
        connection.execute(read_sql("04_clean.sql"))
        log = run_report_sql(connection, read_sql("05_cleaning_log.sql"))
        failed = connection.execute(
            "select check_name, problem_count from cleaning_checks where problem_count <> 0"
        ).fetchall()

    if failed:
        sys.exit(f"Cleaning checks failed, so no report was written: {failed}")

    REPORT.write_text(
        "# Cleaning log: shop data\n\n"
        "The data is simulated. This file is written by `src/clean_data.py`, "
        "so do not edit it by hand. All amounts are in KES.\n\n"
        f"{log}",
        encoding="utf-8",
        newline="\n",
    )
    print(f"All checks passed. Wrote {REPORT.relative_to(PROJECT)}")


if __name__ == "__main__":
    main()
