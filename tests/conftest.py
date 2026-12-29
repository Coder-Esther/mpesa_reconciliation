"""Small made-up shop files for the tests.

The files describe two shops over three quiet days with nothing wrong. Each test
adds one problem, so we know exactly what the daily check should find.
"""

import csv
import sys
from datetime import datetime, timedelta
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "src"))

DAYS = ["2026-01-05", "2026-01-06", "2026-01-07"]
SHOPS = {"B01": "TILL-01", "B02": "TILL-02"}
COLUMNS = {
    "branches": "branch_id,branch_name,county,till_number,opening_balance",
    "cashiers": "cashier_id,branch_id,role",
    "pos_sales": "receipt_no,sale_datetime,branch_id,cashier_id,payment_method,amount,mpesa_code,status",
    "mpesa_statement": "transaction_code,completed_at,till_number,transaction_type,paid_in,withdrawn,balance,customer_ref,original_code",
    "refunds": "refund_no,refund_datetime,receipt_no,branch_id,cashier_id,approved_by,amount,mpesa_code",
    "bank_deposits": "date,till_number,reference,amount",
}


def later(time, seconds):
    return str(datetime.fromisoformat(time) + timedelta(seconds=seconds))


class ShopFiles:
    """The six files as lists of rows. Change them, then call write()."""

    def __init__(self, folder):
        self.folder = folder
        self.tables = {name: [] for name in COLUMNS}
        self.next_number = 1
        self.repeated_codes = []  # statement rows to export a second time, at the end of the file
        for shop, till in SHOPS.items():
            self.tables["branches"].append([shop, f"Shop {shop}", "Nairobi", till, 1000])
            self.tables["cashiers"].append([f"{shop}-cashier", shop, "Cashier"])
            self.tables["cashiers"].append([f"{shop}-boss", shop, "Supervisor"])
        for day in DAYS:
            for shop in SHOPS:
                for hour in range(9, 21):
                    self.sale(f"{day} {hour:02}:00:00", shop=shop, amount=100 + hour)
                self.withdraw(day, shop)

    def code(self):
        """A new 10-character code. The digits are spread out so that no two codes are one slip apart."""
        self.next_number += 1
        return "T" + f"{self.next_number:03}" * 3

    def pay(self, time, amount, shop="B01", customer="CUST-1", kind="Customer payment", original=""):
        code = self.code()
        paid_in, withdrawn = (amount, 0) if kind == "Customer payment" else (0, amount)
        self.tables["mpesa_statement"].append(
            [code, time, SHOPS[shop], kind, paid_in, withdrawn, None, customer, original])
        return code

    def record(self, time, amount, code, shop="B01", method="M-Pesa", status="Completed"):
        receipt = f"R{len(self.tables['pos_sales']) + 1:04}"
        self.tables["pos_sales"].append([receipt, time, shop, f"{shop}-cashier", method, amount, code, status])
        return receipt

    def sale(self, time, amount=500, shop="B01", **sale_details):
        """An ordinary sale: the payment arrives 20 seconds after the receipt."""
        code = self.pay(later(time, 20), amount, shop)
        return self.record(time, amount, code, shop, **sale_details), code

    def withdraw(self, day, shop, amount=500):
        code = self.pay(f"{day} 22:00:00", amount, shop, customer="", kind="Withdrawal to bank")
        if day != DAYS[-1]:  # the last night's money is still on its way
            next_day = later(f"{day} 00:00:00", 24 * 60 * 60)[:10]
            self.tables["bank_deposits"].append([next_day, SHOPS[shop], code, amount])

    def refund(self, time, receipt, amount, customer="CUST-1", approved_by="B01-boss"):
        code = self.pay(time, amount, customer=customer, kind="Refund")
        self.tables["refunds"].append(
            [f"RF{len(self.tables['refunds']) + 1:03}", time, receipt, "B01", "B01-cashier", approved_by, amount, code])
        return code

    def write(self, last_day=DAYS[-1]):
        """Write the files as they would look at the end of last_day, with correct till balances."""
        balances = {row[3]: row[4] for row in self.tables["branches"]}
        self.tables["mpesa_statement"].sort(key=lambda row: row[1])
        for row in self.tables["mpesa_statement"]:
            balances[row[2]] += row[4] - row[5]
            row[6] = balances[row[2]]

        date_column = {"pos_sales": 1, "mpesa_statement": 1, "refunds": 1, "bank_deposits": 0}
        self.folder.mkdir(exist_ok=True)
        for name, rows in self.tables.items():
            if name in date_column:
                rows = [row for row in rows if row[date_column[name]][:10] <= last_day]
            if name == "mpesa_statement":
                rows = rows + [row for row in rows if row[0] in self.repeated_codes]
            with open(self.folder / f"{name}.csv", "w", newline="", encoding="utf-8") as file:
                writer = csv.writer(file)
                writer.writerow(COLUMNS[name].split(","))
                writer.writerows(rows)
        return self.folder


@pytest.fixture
def shop(tmp_path):
    return ShopFiles(tmp_path / "new files")
