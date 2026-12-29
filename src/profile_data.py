"""Stage 2: load the raw shop files, profile them and test the till balances.

    python src/profile_data.py

Writes the raw tables in data/processed/shop.duckdb and reports/02_data_profile.md.
"""

import os

import duckdb

from common import DATABASE, PROJECT, read_sql, run_report_sql, write_report


def main():
    os.chdir(PROJECT)  # the SQL files use paths that start at the project folder
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("01_load_raw.sql"))
        profile = run_report_sql(connection, read_sql("02_profile.sql"))
        balance = run_report_sql(connection, read_sql("03_balance_test.sql"))

    body = f"## Profile\n\n{profile}\n## Till balance test\n\n{balance}"
    write_report("02_data_profile.md", "Data profile: shop data", "profile_data.py", body)


if __name__ == "__main__":
    main()
