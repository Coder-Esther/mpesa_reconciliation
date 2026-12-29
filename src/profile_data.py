"""Stage 2: load the raw shop files, profile them and test the till balances.

    python src/profile_data.py

Writes the raw tables in data/processed/shop.duckdb and reports/02_data_profile.md.
"""

import duckdb

from common import DATABASE, load_raw, read_sql, run_report_sql, write_report


def main():
    with duckdb.connect(DATABASE) as connection:
        load_raw(connection)
        profile = run_report_sql(connection, read_sql("02_profile.sql"))
        balance = run_report_sql(connection, read_sql("03_balance_test.sql"))

    body = f"## Profile\n\n{profile}\n## Till balance test\n\n{balance}"
    write_report("02_data_profile.md", "Data profile: shop data", "profile_data.py", body)


if __name__ == "__main__":
    main()
