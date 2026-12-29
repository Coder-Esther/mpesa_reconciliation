"""Stage 7: find unusual concentrations. Run src/find_exceptions.py first.

    python src/find_patterns.py

Writes the pattern tables in data/processed/shop.duckdb and reports/07_patterns.md.
"""

import duckdb
from scipy.stats import hypergeom

from common import DATABASE, read_sql, run_report_sql, stop_if_checks_failed, write_report

SMALLEST_CLUSTER = 3  # fewer items than this is never called a pattern
UNLIKELY = 0.01  # a 1 in 100 chance


def add_chance(groups):
    """Work out how likely each count is if the problem struck at random.

    Imagine shuffling the problem items among all the chances in the pool, like
    dealing cards. `chance` is how often this group would be dealt at least as
    many items as it really has.
    """
    groups["expected_items"] = groups.pool_items * groups.chances / groups.pool_chances
    groups["chance"] = hypergeom.sf(
        groups["items"] - 1, groups.pool_chances, groups.pool_items, groups.chances
    )

    # Test enough groups and some will look odd by luck alone. Multiplying by the
    # number of groups tested (the Bonferroni correction) allows for that. Each
    # kind of comparison is counted separately, so thousands of customers do not
    # hide a result among 18 cashiers.
    tests = groups.groupby(["dimension", "compared_with"])["chance"].transform("size")
    groups["adjusted_chance"] = (groups.chance * tests).clip(upper=1)

    groups["finding"] = "Not unusual"
    big_enough = groups["items"] >= SMALLEST_CLUSTER
    groups.loc[big_enough & (groups.chance < UNLIKELY), "finding"] = "Weak: could be luck"
    groups.loc[big_enough & (groups.adjusted_chance < UNLIKELY), "finding"] = "Strong: very unlikely to be luck"
    return groups


def main():
    with duckdb.connect(DATABASE) as connection:
        connection.execute(read_sql("12_patterns.sql"))
        groups = connection.execute("select * from pattern_groups").df()
        tested = add_chance(groups.astype({"pool_chances": int, "pool_items": int, "value_kes": float}))
        connection.register("tested", tested)
        connection.execute("create or replace table pattern_tests as select * from tested")
        connection.unregister("tested")

        results = run_report_sql(connection, read_sql("13_patterns_report.sql"))
        stop_if_checks_failed(connection, "pattern_checks")

    write_report("07_patterns.md", "Patterns", "find_patterns.py", results)


if __name__ == "__main__":
    main()
