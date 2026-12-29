"""Stage 12: choose an alert threshold from assumed costs. Run src/train_models.py first.

    python src/choose_threshold.py

Writes the threshold tables in data/processed/paysim.duckdb and reports/12_threshold.md.
"""

import duckdb

from common import PAYSIM_DATABASE, read_sql, run_report_sql, stop_if_checks_failed, write_report


def main():
    with duckdb.connect(PAYSIM_DATABASE) as connection:
        connection.execute(read_sql("24_threshold.sql"))
        results = run_report_sql(connection, read_sql("25_threshold_report.sql"))
        stop_if_checks_failed(connection, "threshold_checks")

    write_report(
        "12_threshold.md",
        "Choosing an alert threshold",
        "choose_threshold.py",
        results,
        amounts="Costs are assumptions, counted in checks, not money.",
    )


if __name__ == "__main__":
    main()
