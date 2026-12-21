import json
import unittest

from campaign_journal import report


def ledger(*events):
    return [json.dumps(dict(run=5, party=False, role="local", party_size=1, lap=1, stage=1,
                            receipt=f"rec-{index}", **event)) for index, event in enumerate(events)]


def cash(before, after, category, charge=0, credit=0, restore=0, income=0, item=""):
    return dict(event="cash", before=before, after=after, category=category, delta=after-before,
                income=income, credit=credit, restore=restore, charge=charge, item=item)


class TestLedger(unittest.TestCase):
    def test_credit_restore_and_an_unpaid_quote(self):
        yard = dict(event="yard", balance=300, stock={}, quote=dict(care=8, repair=20),
                    minimum=dict(cost=0, reason="ready"))
        rows = ledger(yard, dict(event="checkpoint", balance=300), cash(300, 150, "armour", 200, 50),
                      cash(150, 300, "restore", restore=150), yard, cash(300, 325, "missions", income=25))
        run, = report(rows)
        self.assertEqual(run["closing"], 325)
        self.assertEqual(run["income"], {"missions": 25})
        self.assertEqual(run["net_spent"], 150)
        self.assertEqual(run["retained_net_spent"], 0)
        self.assertEqual(run["voided_receipts"], ["rec-2"])
        self.assertEqual(len(run["first_visits"]), 1)
        self.assertEqual(len(run["observed_quotes"]), 2)

    def test_partial_order_requires_stock_and_cash_to_match(self):
        rows = ledger(dict(event="inventory", balance=60, stock={}),
                      cash(60, 10, "market", 50, item="pot"),
                      dict(event="order", item="pot", received=1, requested=3, reason="cash"),
                      dict(event="inventory", balance=10, stock=dict(pot=1)))
        run, = report(rows)
        self.assertEqual(run["order_shortfall"], {"cash": 2})
        for bad in (rows[:-1], rows[:-1] + [rows[-1].replace('"pot": 1','"pot": 2')]):
            with self.assertRaises(ValueError):
                report(bad)

    def test_incomplete_evidence_stops_analysis(self):
        rows = ledger(cash(50, 0, "training", 50))
        for bad in (rows + rows, ledger(dict(event="write_failed")), ledger(cash(100, 79, "care", 20)),
                    ledger(cash(50, 0, "training", 50), cash(1, 0, "training", 1))):
            with self.assertRaises(ValueError):
                report(bad)

    def test_first_visits_partial_coverage_and_zero_pay(self):
        visit = dict(event="yard", balance=60, stock={}, quote=dict(care=95, repair=20),
                     minimum=dict(cost=74, reason="care"))
        rows = ledger(visit, visit, dict(visit, minimum=dict(cost=None, reason="unmeasured")))
        rows[-1] = rows[-1].replace('"stage": 1', '"stage": 2')
        run, = report(rows)
        segment, = run["chapters"]
        self.assertEqual(segment["valid"], 1)
        self.assertEqual(segment["missing"], 1)
        self.assertEqual(segment["shortage_rate"], 1.0)
        self.assertIsNone(segment["burden"])
        self.assertEqual(run["first_visits"][0]["shortfall"], 14)

    def test_unknowns_never_count_as_a_zero_quote(self):
        rows = ledger(dict(event="yard", balance=60, stock={}, quote=dict(care=38, repair=18),
                           minimum=dict(cost=None, reason="unmeasured")), cash(60, 40, "restore", restore=-20))
        run, = report(rows)
        self.assertIsNone(run["first_visits"][0]["shortfall"])
        self.assertIsNone(run["retained_net_spent"])
