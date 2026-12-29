"""Stage 10: build the model table without leakage. Run src/explore_paysim.py first.

    python src/build_features.py

Writes model_data in data/processed/paysim.duckdb and reports/10_features.md.
"""

import duckdb

from common import PAYSIM_DATABASE, read_sql, run_report_sql, stop_if_checks_failed, write_report


def main():
    with duckdb.connect(PAYSIM_DATABASE) as connection:
        connection.execute(read_sql("22_paysim_features.sql"))
        results = run_report_sql(connection, read_sql("23_paysim_features_report.sql"))
        stop_if_checks_failed(connection, "feature_checks")

    write_report(
        "10_features.md",
        "Features and time split",
        "build_features.py",
        results,
        amounts="Amounts are in PaySim's own made-up currency, not KES.",
    )


if __name__ == "__main__":
    main()
