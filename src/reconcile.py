"""Stage 5: build the three reconciliation bridges. Run src/match_sales.py first.

    python src/reconcile.py

Writes the bridge tables in data/processed/shop.duckdb and reports/05_reconciliation.md.
"""

import duckdb

from common import DATABASE, read_sql, run_report_sql, stop_if_checks_failed, write_report


def main():
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("08_reconcile.sql"))
        results = run_report_sql(connection, read_sql("09_reconcile_report.sql"))
        stop_if_checks_failed(connection, "reconciliation_checks")

    write_report("05_reconciliation.md", "Three-way reconciliation", "reconcile.py", results)


if __name__ == "__main__":
    main()
