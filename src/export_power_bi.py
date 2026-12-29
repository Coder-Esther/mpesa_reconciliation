"""Stage 14: export clean tables for Power BI. Run src/find_patterns.py first.

    python src/export_power_bi.py

Writes one CSV file per table in data/processed/powerbi, and the numbers the
dashboard should show in reports/14_power_bi_numbers.md.
"""

import duckdb

from common import DATABASE, PROJECT, read_sql, run_report_sql, stop_if_checks_failed, write_report

FOLDER = PROJECT / "data" / "processed" / "powerbi"


def main():
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("17_powerbi_tables.sql"))
        results = run_report_sql(connection, read_sql("18_powerbi_checks.sql"))
        stop_if_checks_failed(connection, "powerbi_checks")

        FOLDER.mkdir(exist_ok=True)
        tables = connection.execute(
            "select table_name from information_schema.tables where table_schema = 'powerbi' order by table_name"
        ).fetchall()
        for (table,) in tables:
            path = str(FOLDER / f"{table}.csv").replace("'", "''")
            connection.execute(f"copy powerbi.{table} to '{path}' (header)")
        print(f"Wrote {len(tables)} files to {FOLDER.relative_to(PROJECT)}")

    write_report("14_power_bi_numbers.md", "Numbers for the Power BI dashboard", "export_power_bi.py", results)


if __name__ == "__main__":
    main()
