"""Tests for the daily check.

    python -m pytest

Most tests start from small files with nothing wrong, plant one problem and
check that the daily check finds that problem and nothing else.
"""

import csv

import pytest

import daily_check
from common import PROJECT, RAW_SHOP
from conftest import later

NOON = "2026-01-06 12:30:00"


def read(path):
    with open(path, newline="", encoding="utf-8") as file:
        return list(csv.DictReader(file))


def check(shop, output, last_day="2026-01-07"):
    """Run the check. Returns the rows of the exceptions list."""
    _, full_list = daily_check.run(shop.write(last_day), output)
    return read(full_list)


def found(rows):
    """The exception types, without the last night's withdrawals, which are always in transit."""
    return sorted(row["exception_type"] for row in rows if row["exception_type"] != "Money in transit to the bank")


# ---- One planted problem at a time ------------------------------------------

def nothing(shop):
    pass

def repeated_row(shop):
    _, code = shop.sale(NOON, 777)
    shop.repeated_codes.append(code)

def unknown_code(shop):
    shop.record(NOON, 777, "TZZZZZZZZZ")

def reused_code(shop):
    _, code = shop.sale(NOON, 777)
    shop.record(later(NOON, 3600), 777, code)

def no_code_no_payment(shop):
    shop.record(NOON, 777, "")

def blank_code(shop):
    shop.pay(later(NOON, 20), 777)
    shop.record(NOON, 777, "")

def lowercase_code(shop):
    shop.record(NOON, 777, shop.pay(later(NOON, 20), 777).lower())

def mistyped_code(shop):
    code = shop.pay(later(NOON, 20), 777)
    shop.record(NOON, 777, code[:-1] + "X")

def late_payment_without_code(shop):
    shop.pay(later(NOON, 3600), 777)
    shop.record(NOON, 777, "")

def sale_too_high(shop):
    shop.record(NOON, 7770, shop.pay(later(NOON, 20), 777))

def wrong_till(shop):
    shop.record(NOON, 777, shop.pay(later(NOON, 20), 777, shop="B02"))

def paid_twice(shop):
    shop.sale(NOON, 777)
    shop.pay(later(NOON, 60), 777)

def recorded_as_cash(shop):
    shop.pay(later(NOON, 20), 777)
    shop.record(NOON, 777, "", method="Cash")

def payment_without_sale(shop):
    shop.pay(NOON, 777)

def voided_but_paid(shop):
    shop.sale(NOON, 777, status="Voided")

def voided_and_refunded(shop):
    receipt, _ = shop.sale(NOON, 777, status="Voided")
    shop.refund(later(NOON, 600), receipt, 777)

def voided_and_reversed(shop):
    _, code = shop.sale(NOON, 777, status="Voided")
    shop.pay(later(NOON, 600), 777, kind="Reversal", original=code)

def reversed_after_sale(shop):
    _, code = shop.sale(NOON, 777)
    shop.pay(later(NOON, 600), 777, kind="Reversal", original=code)

def normal_refund(shop):
    receipt, _ = shop.sale(NOON, 777)
    shop.refund(later(NOON, 600), receipt, 777)

def refund_to_someone_else(shop):
    receipt, _ = shop.sale(NOON, 777)
    shop.refund(later(NOON, 600), receipt, 777, customer="CUST-2")

def refund_approved_by_unknown_person(shop):
    receipt, _ = shop.sale(NOON, 777)
    shop.refund(later(NOON, 600), receipt, 777, approved_by="NOBODY")

def refund_without_record(shop):
    shop.pay(NOON, 300, kind="Refund")

def deposit_missing(shop):
    del shop.tables["bank_deposits"][0]

def deposit_short(shop):
    shop.tables["bank_deposits"][0][3] -= 50

def deposit_over(shop):
    shop.tables["bank_deposits"][0][3] += 50

def deposit_from_nowhere(shop):
    shop.tables["bank_deposits"].append(["2026-01-06", "TILL-01", "TQQQQQQQQQ", 400])


@pytest.mark.parametrize("plant, expected", [
    (nothing, []),
    (repeated_row, ["Statement row exported twice"]),
    (unknown_code, ["Code not on the statement"]),
    (reused_code, ["Code already used on another receipt"]),
    (no_code_no_payment, ["No code and no payment found"]),
    (blank_code, ["M-Pesa code left blank"]),
    (lowercase_code, ["M-Pesa code typed in lowercase"]),
    (mistyped_code, ["M-Pesa code mistyped"]),
    (late_payment_without_code, ["Match needs a person to decide"]),
    (sale_too_high, ["Sale amount is more than the payment"]),
    (wrong_till, ["Paid into another shop's till"]),
    (paid_twice, ["Possible double payment"]),
    (recorded_as_cash, ["M-Pesa sale recorded as cash"]),
    (payment_without_sale, ["Payment with no sale recorded"]),
    (voided_but_paid, ["Payment for a voided sale"]),
    (voided_and_refunded, ["Voided sale, payment returned"]),
    (voided_and_reversed, ["Voided sale, payment returned"]),
    (reversed_after_sale, ["Payment reversed after a completed sale"]),
    (normal_refund, []),
    (refund_to_someone_else, ["Refund broke the refund rules"]),
    (refund_approved_by_unknown_person, ["Refund broke the refund rules"]),
    (refund_without_record, ["Refund records and statement disagree"]),
    (deposit_missing, ["Withdrawal not received by the bank"]),
    (deposit_short, ["Bank received less than was withdrawn"]),
    (deposit_over, ["Bank received more than was withdrawn"]),
    (deposit_from_nowhere, ["Bank deposit with no withdrawal"]),
], ids=lambda value: getattr(value, "__name__", ""))
def test_finds_exactly_what_was_planted(shop, tmp_path, plant, expected):
    plant(shop)
    assert found(check(shop, tmp_path / "out")) == expected


# ---- New since the last check -----------------------------------------------

def changes(rows, exception_type):
    return [row["change"] for row in rows if row["exception_type"] == exception_type]


def test_missing_deposit_is_new_on_the_day_it_becomes_known(shop, tmp_path):
    """It is dated the 5th, when it left the till, but was only due on the 6th."""
    deposit_missing(shop)
    out = tmp_path / "out"
    second = check(shop, out, "2026-01-06")
    assert changes(second, "Withdrawal not received by the bank") == ["New"]
    third = check(shop, out, "2026-01-07")
    assert changes(third, "Withdrawal not received by the bank") == ["Still open"]


def test_old_exceptions_stay_open_as_the_files_grow(shop, tmp_path):
    repeated_row(shop)
    unknown_code(shop)
    out = tmp_path / "out"
    assert {row["change"] for row in check(shop, out, "2026-01-06")} == {"New"}
    second = check(shop, out, "2026-01-07")
    assert changes(second, "Statement row exported twice") == ["Still open"]
    assert changes(second, "Code not on the statement") == ["Still open"]


def test_running_the_same_day_twice_gives_the_same_answer(shop, tmp_path):
    unknown_code(shop)
    out = tmp_path / "out"
    check(shop, out, "2026-01-06")
    assert check(shop, out) == check(shop, out)


# ---- Files that cannot be trusted -------------------------------------------

def assert_stops(folder, output, message):
    with pytest.raises(daily_check.CannotCheck, match=message):
        daily_check.run(folder, output)
    assert not output.exists(), "nothing should be written"


def test_stops_if_a_file_is_missing(shop, tmp_path):
    folder = shop.write()
    (folder / "refunds.csv").unlink()
    assert_stops(folder, tmp_path / "out", "refunds.csv is missing")


def test_stops_if_a_column_is_missing(shop, tmp_path):
    folder = shop.write()
    path = folder / "pos_sales.csv"
    path.write_text(path.read_text().replace("mpesa_code", "code", 1))
    assert_stops(folder, tmp_path / "out", "pos_sales.csv has no column called mpesa_code")


def test_stops_if_a_statement_row_is_missing(shop, tmp_path):
    """The till balance shows that a row is gone, even though no other file mentions it."""
    folder = shop.write()
    path = folder / "mpesa_statement.csv"
    lines = path.read_text().splitlines(keepends=True)
    path.write_text("".join(lines[:10] + lines[11:]))
    assert_stops(folder, tmp_path / "out", "Tills whose balance no longer adds up")


def test_stops_if_an_amount_is_not_a_number(shop, tmp_path):
    shop.tables["pos_sales"][0][5] = "abc"
    assert_stops(shop.write(), tmp_path / "out", "breaks a rule")


def test_stops_if_a_shop_is_unknown(shop, tmp_path):
    shop.tables["pos_sales"][0][2] = "B99"
    assert_stops(shop.write(), tmp_path / "out", "missing from branches.csv")


def test_warns_if_a_shop_sent_no_sales(shop, tmp_path):
    shop.tables["pos_sales"] = [
        row for row in shop.tables["pos_sales"] if not (row[2] == "B02" and row[1] >= "2026-01-07")]
    report, _ = daily_check.run(shop.write(), tmp_path / "out")
    assert "Shop B02 has customer payments on 2026-01-07 but no sales" in report.read_text(encoding="utf-8")


# ---- The real project data --------------------------------------------------

def test_same_answer_as_stage_6(tmp_path):
    """On the October to December files, the daily check must give the stage 6 list."""
    _, full_list = daily_check.run(RAW_SHOP, tmp_path / "out")
    daily = [{key: value for key, value in row.items() if key != "change"} for row in read(full_list)]
    assert daily == read(PROJECT / "reports" / "06_exceptions.csv")
