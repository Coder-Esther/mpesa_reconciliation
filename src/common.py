"""Helpers shared by the stage scripts."""

from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
DATABASE = PROJECT / "data" / "processed" / "shop.duckdb"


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
