"""Run with python3 tools/test_campaign_pressure.py."""
import csv
import itertools
import json
from pathlib import Path
import tempfile
import unittest

if __package__:
    from . import campaign_pressure as pressure
else:
    import campaign_pressure as pressure


def sample(chains, windows):
    rows = {}
    for seed, bout, pilot in itertools.product(range(1, 21), pressure.BOUTS, pressure.STYLES):
        cyclops = bout == (4 if seed % 2 else 8)
        rows[seed, bout, pilot] = dict(
            seed=seed, bout=bout, stage=bout, arena="colosseum", pilot=pilot, rules="evolution", result="loss",
            limit=150, seconds=40, falls=[], rises=[dict(outcome="stand"), dict(outcome="stand")],
            arrivals=[], longest_remote_front_s=0, actionable_windows=windows,
            actors=[dict(name="The Cyclops" if cyclops else "Other", inactive_s=1, near_s=20)],
            shove_chain=cyclops and seed <= chains)
    return rows


class Pressure(unittest.TestCase):
    def test_trial_gates_and_boundaries(self):
        before, after = sample(5, 1), sample(4, 2)
        keys = set(before)
        result = pressure.evaluate(before, after, keys)
        self.assertTrue(result["trial_eligible"])
        self.assertTrue(result["meets_numeric_gates"])
        self.assertEqual(result["baseline_cyclops"]["fights"], 80)
        self.assertFalse(pressure.evaluate(sample(3, 1), {}, keys)["trial_eligible"])
        self.assertFalse(pressure.evaluate(before, sample(4, 1), keys)["meets_numeric_gates"])
        self.assertFalse(pressure.evaluate(before, sample(5, 2), keys)["meets_numeric_gates"])
        for row in after.values():
            row["actors"][0]["inactive_s"] = 2.1
        self.assertFalse(pressure.evaluate(before, after, keys)["meets_numeric_gates"])

    def test_review_and_cap_checks_are_separate(self):
        before, after = sample(8, 1), sample(4, 2)
        for row in after.values():
            if row["pilot"] == "fast":
                row["shove_chain"] = True
            if row["pilot"] == "guard":
                row["result"] = "win"
            if row["pilot"] == "novice":
                row["result"] = "timeout"
        result = pressure.evaluate(before, after, set(before))
        self.assertTrue(result["repeat_20_seeds"])
        self.assertTrue(result["review_win_shift"])
        self.assertFalse(result["meets_numeric_gates"])

    def test_partial_log_and_csv_are_matched_but_never_qualify(self):
        before, after = sample(5, 1), sample(4, 2)
        key = (1, 4, "novice")
        with tempfile.TemporaryDirectory() as tmp:
            log, csv_path = Path(tmp) / "a.log", Path(tmp) / "b.csv"
            log.write_text(pressure.MARK + json.dumps(before[key]) + "\n", encoding="utf8")
            with csv_path.open("w", newline="", encoding="utf8") as stream:
                writer = csv.DictWriter(stream, after[key])
                writer.writeheader()
                writer.writerow({k: json.dumps(v) if isinstance(v, list) else v for k, v in after[key].items()})
            a = pressure.load([log], set(before))
            b = pressure.load([csv_path], set(before))
            result = pressure.evaluate(a, b, set(before))
            self.assertIsNone(result["trial_eligible"])
            self.assertIsNone(result["meets_numeric_gates"])
            self.assertEqual(result["paired_cyclops"]["all"]["after"]["window_rate"], 1)
            with self.assertRaises(ValueError):
                pressure.load([log, log], set(before))
            b[key]["arena"] = "wrong"
            with self.assertRaises(ValueError):
                pressure.compare(a, b)


if __name__ == "__main__":
    unittest.main()
