"""Stage 3: build the clean tables and log what each rule changed.

    python src/clean_data.py

Writes the clean tables in data/processed/shop.duckdb and reports/03_cleaning_log.md.
"""

import os

import duckdb

from common import DATABASE, PROJECT, read_sql, run_report_sql, stop_if_checks_failed, write_report


def main():
    os.chdir(PROJECT)  # the SQL files use paths that start at the project folder
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("01_load_raw.sql"))
        connection.execute(read_sql("04_clean.sql"))
        log = run_report_sql(connection, read_sql("05_cleaning_log.sql"))
        stop_if_checks_failed(connection, "cleaning_checks")

    write_report("03_cleaning_log.md", "Cleaning log: shop data", "clean_data.py", log)


if __name__ == "__main__":
    main()
