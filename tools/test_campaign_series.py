import json
from pathlib import Path
import tempfile
import unittest

import campaign_series as series


class SeriesTest(unittest.TestCase):
    def test_process_boundaries_are_attempts(self):
        for p, expected in [(1, [32, 37, 132, 142, 400]), (2, [16, 26, 400]),
                            (3, [13, 16, 400]), (4, [10, 13, 400])]:
            parts = list(series.segments(p, 5, 480, 400))
            self.assertEqual([end for _, _, end in parts], expected)
            self.assertEqual(sum(spec["budget"] for spec, _, _ in parts), 400)
            self.assertEqual(parts[0][1], {})
            for prev, (_, settings, _) in zip(expected, parts[1:]):
                self.assertEqual(list(settings.values()), [str(prev + 1)])

    def test_budget_armour_keeps_distinct_solo_schedules(self):
        for midpoint, default_id, budget_id in [(False, "full-p1", "budget-armour-p1"),
                                                (True, "midpoint-p1", "midpoint-budget-armour-p1")]:
            control = list(series.segments(1, 5, 480, 400, midpoint=midpoint))
            trial = list(series.segments(1, 5, 480, 400, midpoint=midpoint, budget_armour=True))
            self.assertEqual(len(control), len(trial))
            for (a, settings, end), (b, opts, until) in zip(control, trial):
                self.assertNotIn("budget_armour", a)
                self.assertEqual(a["id"], default_id)
                self.assertEqual(b, dict(a, id=budget_id, budget_armour=True))
                self.assertEqual((settings, end), (opts, until))
        with self.assertRaises(ValueError):
            list(series.segments(2, 5, 480, 400, budget_armour=True))

    def test_short_plan_has_no_unearned_settings(self):
        parts = list(series.segments(4, 5, 480, 11))
        self.assertEqual(len(parts), 2)
        self.assertEqual(parts[1][0]["budget"], 1)
        self.assertEqual(parts[1][1], {"VA_JOURNEY_RECOVERY_FROM": "11"})
        self.assertEqual(len(list(series.segments(4, 5, 480, 10))), 1)

    def test_only_complete_and_expected_limits_accepted(self):
        case = {"players": 1, "id": "full-p1"}
        with tempfile.TemporaryDirectory() as path:
            log = Path(path)/"run.log"
            def write(reason, n, stage):
                log.write_text("JOURNEY_END " + json.dumps(dict(case, reason=reason, bouts=n, stage=stage)))
            write("completed", 100, 64)
            self.assertTrue(series.read_end(log, case, 400))
            write("limit", 32, 9)
            self.assertFalse(series.read_end(log, case, 32))
            with self.assertRaises(ValueError):
                series.read_end(log, dict(case, budget_armour=True), 32)
            for args in [("limit", 30, 9), ("completed", 24, 14), ("timeout", 32, 9)]:
                write(*args)
                with self.assertRaises(ValueError):
                    series.read_end(log, case, 32)
