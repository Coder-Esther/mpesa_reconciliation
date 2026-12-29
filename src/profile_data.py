"""Stage 2: load the raw shop files, profile them and test the till balances.

    python src/profile_data.py

Writes data/processed/shop.duckdb and reports/02_data_profile.md.
"""

import os
from pathlib import Path

import duckdb

PROJECT = Path(__file__).resolve().parent.parent
DATABASE = PROJECT / "data" / "processed" / "shop.duckdb"
REPORT = PROJECT / "reports" / "02_data_profile.md"


def read_sql(name):
    return (PROJECT / "sql" / name).read_text(encoding="utf-8")


def format_value(value):
    if value is None:
        return ""
    if isinstance(value, str):
        return value
    return f"{value:,}"


def to_markdown(result):
    """Turn a query result into a Markdown table."""
    columns = [column[0] for column in result.description]
    lines = ["| " + " | ".join(columns) + " |", "|" + "---|" * len(columns)]
    for row in result.fetchall():
        lines.append("| " + " | ".join(format_value(value) for value in row) + " |")
    return "\n".join(lines)


def run_report_sql(connection, sql):
    """Run a SQL file. Each "-- title:" block becomes a report section."""
    setup, *blocks = sql.split("-- title: ")
    connection.execute(setup)

    sections = []
    for block in blocks:
        title, query = block.split("\n", 1)
        note = ""
        if query.startswith("-- note: "):
            note, query = query.removeprefix("-- note: ").split("\n", 1)
            note += "\n\n"
        table = to_markdown(connection.execute(query))
        sections.append(f"### {title}\n\n{note}{table}\n")
    return "\n".join(sections)


def main():
    os.chdir(PROJECT)  # the SQL files use paths that start at the project folder
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("01_load_raw.sql"))
        profile = run_report_sql(connection, read_sql("02_profile.sql"))
        balance = run_report_sql(connection, read_sql("03_balance_test.sql"))

    REPORT.write_text(
        "# Data profile: shop data\n\n"
        "The data is simulated. This file is written by `src/profile_data.py`, "
        "so do not edit it by hand. All amounts are in KES.\n\n"
        f"## Profile\n\n{profile}\n"
        f"## Till balance test\n\n{balance}",
        encoding="utf-8",
        newline="\n",
    )
    print(f"Wrote {REPORT.relative_to(PROJECT)}")


if __name__ == "__main__":
    main()
