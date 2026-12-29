"""Stage 8: score the exceptions against the answer key.

    python src/score_answer_key.py --save-before   save the scores before any fix (once)
    python src/score_answer_key.py                 score again and write the report

Needs data/answer_key/planted_problems.csv, which is not stored in Git.
Run src/find_exceptions.py first. Writes reports/08_answer_key.md.
"""

import os
import sys

import duckdb

from common import DATABASE, PROJECT, read_sql, run_report_sql, stop_if_checks_failed, write_report

KEY = PROJECT / "data" / "answer_key" / "planted_problems.csv"
BEFORE = PROJECT / "reports" / "08_scores_before.csv"


def main():
    if not KEY.exists():
        sys.exit("The answer key is not here, so there is nothing to score.")
    os.chdir(PROJECT)  # the SQL files use paths that start at the project folder

    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("14_score_key.sql"))

        if sys.argv[1:] == ["--save-before"]:
            if BEFORE.exists():
                sys.exit(f"{BEFORE.name} already exists. The first scores are never replaced.")
            connection.execute(
                f"copy (select * from key_scores order by problem) to '{BEFORE.as_posix()}' (header)"
            )
            print(f"Saved {BEFORE.name}")
            return

        results = run_report_sql(connection, read_sql("15_score_report.sql"))
        stop_if_checks_failed(connection, "score_checks")

    write_report("08_answer_key.md", "Answer key check", "score_answer_key.py", results)


if __name__ == "__main__":
    main()
