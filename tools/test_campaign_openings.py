"""Run with python3 -B tools/test_campaign_openings.py. No Godot needed."""
import csv
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from threading import Barrier

if __package__:
    from . import campaign_openings as probe
else:
    import campaign_openings as probe


def log(delay):
    lines = ["Godot Engine v4.7.2.stable - https://godotengine.org"]
    for i, case in enumerate(probe.CASES):
        stage, seed = case["fixed"], case["seed"]
        key = f"fixed-{stage}-2-2-{seed}"
        for seat in (1, 2):
            lines.append("LINEUP_SEAT " + json.dumps(dict(id=key, seat=seat, fingerprint=str(seat)*64)))
        result = ("timeout", "win", "loss")[i % 3]
        actors = [dict(id=n, style="guard", taken=n, damage=n*3) for n in (1, 2)]
        row = dict(fixed=True, attempt=1, visit=1, card="fixed", arena="colosseum", sample_head=False,
                   stage=stage, bout=stage, id=key, players=2, bows=2, seed=seed, seats=actors,
                   limit_s=24, mark_delay_ticks=delay, result=result, seconds=19.7,
                   control_seconds=0.25, arrivals=[8.5])
        lines.append("JOURNEY_BOUT " + json.dumps(row))
        lines.append("JOURNEY_END " + json.dumps(dict(id=key, stage=stage, players=2, bouts=1,
                     reason="timeout" if result == "timeout" else "fixed")))
    return "\n".join(lines) + "\n"


class Openings(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.out = Path(tmp.name)

    def test_process_settings_and_censoring(self):
        roots = []
        def fake(cmd, *, env, stdout, stderr, check):
            self.assertEqual(cmd, ["binary", "--headless", "--fixed-fps", "120", "--path",
                                   str(probe.ROOT), "--", "--probe", "campaign_lineup"])
            self.assertTrue(check)
            cases = json.loads(env["VA_JOURNEYS"])
            self.assertEqual([(c["seed"], c["fixed"]) for c in cases],
                             [(s, b) for s in (5, 6) for b in (38, 58, 63)])
            self.assertTrue(all(c["players"] == c["bows"] == 2 and c["seconds"] == 24 for c in cases))
            roots.append(env["XDG_DATA_HOME"])
            stdout.write(log(int(env["VA_LINEUP_MARK_TICKS"])))
        with patch.dict(os.environ, {}, clear=True), patch.object(probe.subprocess, "run", fake), \
                patch("sys.stdout", new_callable=io.StringIO) as output:
            probe.main([str(self.out), "--godot", "binary", "--project", str(probe.ROOT)])
        self.assertEqual(len(roots), 2)
        self.assertNotEqual(*roots)
        self.assertEqual((self.out/"openings.csv").read_text(), output.getvalue())
        rows = list(csv.DictReader(io.StringIO(output.getvalue())))
        self.assertEqual(len(rows), 12)
        self.assertEqual([rows[i]["result"] for i in (0, 2, 4)], ["timeout", "win", "loss"])
        self.assertEqual([rows[0][key] for key in ("censored", "seconds", "direct_taken", "direct_damage",
                         "control_s", "arrivals_s")], ["1", "19.7", "3", "9", "0.25", "8.5"])

    def test_parallel_policies_use_distinct_profiles_and_keep_pair_order(self):
        waiting = Barrier(2, timeout=5)
        def fake(cmd, *, env, stdout, stderr, check):
            delay = int(env["VA_LINEUP_MARK_TICKS"])
            root = Path(env["XDG_DATA_HOME"])
            root.mkdir()
            waiting.wait()
            stdout.write(log(delay))
        with patch.dict(os.environ, {}, clear=True), patch.object(probe.subprocess, "run", fake):
            probe.run(self.out, probe.ROOT, "binary", workers=2)
        rows = probe.compare(self.out)
        self.assertEqual([row["mark_delay_ticks"] for row in rows], [0, 18] * 6)

    def test_reject_partial_mislabeled_or_corrupt(self):
        (self.out/"reference.log").write_text(log(0))
        full = log(18)
        for bad in (log(0), full.rsplit("JOURNEY_END", 1)[0], full + "SCRIPT ERROR: crash",
                    full.replace("4.7", "4.6"), full.replace("1"*64, "a"*64), full.replace("false", "true"),
                    full.replace('"seed": 6', '"seed": 5'), full.replace('"seat": 2', '"seat": 1'),
                    full.replace('"limit_s": 24', '"limit_s": 25'), full.replace("colosseum", "marsh"),
                    full.replace('"reason": "timeout"', '"reason": "fixed"'), full.replace("[8.5]", "[25]"),
                    full.replace('"taken": 1', '"taken": NaN'), full.replace('"control_seconds": 0.25', '"control_seconds": -1')):
            with self.subTest(case=bad[:80]), self.assertRaises(ValueError):
                (self.out/"delayed.log").write_text(bad)
                probe.compare(self.out)

    def test_environment_cannot_switch_aim(self):
        with patch.dict(os.environ, {"VA_LINEUP_SAMPLE_HEAD":"1"}), self.assertRaises(ValueError):
            probe.run(self.out, probe.ROOT, "binary")


if __name__ == "__main__":
    unittest.main()
