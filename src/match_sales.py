"""Stage 4: match M-Pesa sales to till payments. Run src/clean_data.py first.

    python src/match_sales.py

Writes the match tables in data/processed/shop.duckdb and reports/04_matching.md.
"""

import duckdb

from common import DATABASE, read_sql, run_report_sql, stop_if_checks_failed, write_report


def main():
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("06_match.sql"))
        results = run_report_sql(connection, read_sql("07_match_report.sql"))
        stop_if_checks_failed(connection, "matching_checks")

    write_report("04_matching.md", "Matching sales to payments", "match_sales.py", results)


if __name__ == "__main__":
    main()
