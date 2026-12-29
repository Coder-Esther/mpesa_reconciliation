"""Helpers shared by the stage scripts."""

import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
RAW_SHOP = PROJECT / "data" / "raw" / "shop"
DATABASE = PROJECT / "data" / "processed" / "shop.duckdb"
# Part B has its own database, so the two datasets can never be joined by accident.
PAYSIM_DATABASE = PROJECT / "data" / "processed" / "paysim.duckdb"


def read_sql(name):
    return (PROJECT / "sql" / name).read_text(encoding="utf-8")


def load_raw(connection, folder=RAW_SHOP):
    """Load the six shop files from a folder, exactly as they are."""
    connection.execute("set variable shop_folder = $folder", {"folder": Path(folder).as_posix()})
    connection.execute(read_sql("01_load_raw.sql"))


def format_value(value):
    if value is None:
        return ""
    if isinstance(value, bool):
        return "yes" if value else "no"
    if isinstance(value, str):
        return value
    return f"{value:,}"


def to_markdown(result):
    """Turn a query result into a Markdown table."""
    columns = [column[0] for column in result.description]
    lines = ["| " + " | ".join(columns) + " |", "|" + "---|" * len(columns)]
    rows = result.fetchall()
    if not rows:
        return "None."
    for row in rows:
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


def stop_if_checks_failed(connection, checks_table):
    """Stop the script if any safety check found a problem."""
    failed = connection.execute(
        f"select check_name, problem_count from {checks_table} where problem_count <> 0"
    ).fetchall()
    if failed:
        sys.exit(f"Safety checks failed, so no report was written: {failed}")


def write_report(file_name, title, script, body, amounts="All amounts are in KES."):
    path = PROJECT / "reports" / file_name
    path.write_text(
        f"# {title}\n\n"
        f"The data is simulated. This file is written by `src/{script}`, "
        f"so do not edit it by hand. {amounts}\n\n"
        f"{body}",
        encoding="utf-8",
        newline="\n",
    )
    print(f"Wrote {path.relative_to(PROJECT)}")
