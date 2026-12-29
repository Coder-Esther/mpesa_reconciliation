"""Stage 6: build one table of exceptions. Run src/reconcile.py first.

    python src/find_exceptions.py

Writes the exceptions table in data/processed/shop.duckdb,
reports/06_exceptions.md and the full list in reports/06_exceptions.csv.
"""

import duckdb

from common import DATABASE, PROJECT, read_sql, run_report_sql, stop_if_checks_failed, write_report

FULL_LIST = PROJECT / "reports" / "06_exceptions.csv"


def main():
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("10_exceptions.sql"))
        results = run_report_sql(connection, read_sql("11_exceptions_report.sql"))
        stop_if_checks_failed(connection, "exception_checks")
        connection.execute(
            f"copy (select * from exceptions order by exception_id) to '{FULL_LIST.as_posix()}' (header)"
        )

    body = f"The full list is in [06_exceptions.csv](06_exceptions.csv).\n\n{results}"
    write_report("06_exceptions.md", "Exceptions", "find_exceptions.py", body)


if __name__ == "__main__":
    main()
