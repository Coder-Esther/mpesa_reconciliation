"""Stage 9: load PaySim and explore it.

    python src/explore_paysim.py

Writes data/processed/paysim.duckdb and reports/09_paysim.md.
"""

import os

import duckdb

from common import PAYSIM_DATABASE, PROJECT, read_sql, run_report_sql, stop_if_checks_failed, write_report


def main():
    os.chdir(PROJECT)  # the SQL files use paths that start at the project folder
    with duckdb.connect(PAYSIM_DATABASE) as connection:
        connection.execute(read_sql("20_paysim_load.sql"))
        results = run_report_sql(connection, read_sql("21_paysim_explore.sql"))
        stop_if_checks_failed(connection, "paysim_checks")

    write_report(
        "09_paysim.md",
        "Exploring PaySim",
        "explore_paysim.py",
        "PaySim is unrelated to the shop data in Part A.\n\n" + results,
        amounts="Amounts are in PaySim's own made-up currency, not KES.",
    )


if __name__ == "__main__":
    main()
