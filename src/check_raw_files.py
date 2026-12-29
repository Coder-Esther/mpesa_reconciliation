"""Check that the raw data files have not changed.

A checksum is a fingerprint of a file: change one character and it is different.

    python src/check_raw_files.py --save   record the fingerprints (once, at setup)
    python src/check_raw_files.py          compare the files with the record
"""

import csv
import hashlib
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
RAW = PROJECT / "data" / "raw"
RECORD = PROJECT / "data" / "raw_checksums.csv"


def fingerprint(path):
    """Return the SHA-256 checksum of a file, without loading it all into memory."""
    with open(path, "rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def current_fingerprints():
    """Return {relative path: checksum} for every raw CSV file."""
    return {
        path.relative_to(RAW).as_posix(): fingerprint(path)
        for path in sorted(RAW.rglob("*.csv"))
    }


def save():
    if RECORD.exists():
        sys.exit(f"{RECORD.name} already exists. Delete it first if you mean to replace it.")
    with open(RECORD, "w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file, lineterminator="\n")
        writer.writerow(["file", "sha256"])
        writer.writerows(current_fingerprints().items())
    print(f"Saved {RECORD.name}")


def check():
    with open(RECORD, newline="", encoding="utf-8") as file:
        expected = {row["file"]: row["sha256"] for row in csv.DictReader(file)}
    actual = current_fingerprints()

    problems = 0
    for name in sorted(expected.keys() | actual.keys()):
        if name not in actual:
            # PaySim is downloaded separately, so it may be absent in a fresh copy.
            optional = name.startswith("paysim/")
            status = "not downloaded" if optional else "MISSING"
            problems += not optional
        elif name not in expected:
            status = "NEW FILE"
            problems += 1
        elif actual[name] != expected[name]:
            status = "CHANGED"
            problems += 1
        else:
            status = "ok"
        print(f"{status:<15}{name}")

    if problems:
        sys.exit(f"\n{problems} problem(s) found in data/raw.")
    print("\nNo problems found.")


if __name__ == "__main__":
    if sys.argv[1:] == ["--save"]:
        save()
    elif not sys.argv[1:]:
        check()
    else:
        sys.exit(__doc__)
