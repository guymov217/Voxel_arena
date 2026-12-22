"""Run with python3 -B tools/test_campaign_archery.py."""
from contextlib import redirect_stderr, redirect_stdout
import csv
import io
import json
from pathlib import Path
import tempfile
import unittest

if __package__:
    from . import campaign_archery
else:
    import campaign_archery


HEADER = "Godot Engine v4.7.2.stable - https://godotengine.org\n"


def case(seed=1, result="win"):
    key = f"fixed-43-2-1-{seed}"
    events = [("LINEUP_SEAT", dict(id=key, seat=i, fingerprint=str(i) * 64)) for i in (1, 2)]
    actors = [dict(id=i, taken=i, damage=2*i, start_blood=90, min_blood=90-3*i) for i in (1, 2)]
    events.append(("JOURNEY_BOUT", dict(id=key, players=2, stage=43, bout=43, bows=1, seed=seed,
                  fixed=True, sample_head=False, seats=actors, result=result, seconds=10*seed)))
    events.append(("JOURNEY_END", dict(id=key, players=2, stage=43, bouts=1, reason="fixed")))
    return "".join(f"{tag} {json.dumps(data)}\n" for tag, data in events)


class Archery(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.paths = [Path(directory.name) / str(i) for i in range(3)]
        for path in self.paths:
            path.write_text(HEADER + case() + case(2), encoding="utf-8")

    def test_three_builds_and_totals(self):
        self.paths[1].write_text(HEADER + case(result="loss") + case(2), encoding="utf-8")
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            campaign_archery.main(["--expected", "2", *map(str, self.paths)])
        rows = list(csv.DictReader(io.StringIO(out.getvalue())))
        self.assertEqual([r["build"] for r in rows], list("001122"))
        self.assertEqual([float(rows[0][k]) for k in ("taken", "damage", "blood_drop", "matching_seats")],
                         [3, 6, 9, 2])
        self.assertIn("build 1  wins 1/2  median 15.00s  seats 4", err.getvalue())

    def test_unpaired_incomplete_or_corrupt_logs(self):
        original = HEADER + case() + case(2)
        for bad in (case() + case(2), HEADER + case(), HEADER + case(2) + case(), HEADER + case() * 2,
                    original + "SCRIPT ERROR: crash\n", original + "LINEUP_SEAT {\n",
                    original.rsplit("JOURNEY_END", 1)[0], original.replace("4.7.2", "4.6"),
                    original.replace("1"*64, "2"*64), original.replace("false", "true"),
                    original.replace('"seat": 2', '"seat": 1'), original.replace('"id": 1', '"id": 2'),
                    original.replace('"stage": 43', '"stage": 44'), original.replace('"seed": 1', '"seed": 9'),
                    original.replace('"bows": 1', '"bows": 0'), original.replace('"players": 2', '"players": 1'),
                    original.replace('"fixed": true', '"fixed": true, "mark_delay_ticks": 18'),
                    original.replace('"reason": "fixed"', '"reason": "error"'),
                    original.replace('"win"', '"timeout"'), original.replace('"damage": 2', '"damage": NaN')):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                self.paths[-1].write_text(bad, encoding="utf-8")
                campaign_archery.compare(self.paths)

    def test_shared_truncation_and_no_partial_csv(self):
        with self.assertRaises(ValueError):
            campaign_archery.compare(self.paths, expected=3)
        with self.assertRaises(ValueError):
            campaign_archery.compare(self.paths[:1])
        self.paths[-1].write_text(HEADER + case(), encoding="utf-8")
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            campaign_archery.main(list(map(str, self.paths)))
        self.assertEqual(out.getvalue(), "")


if __name__ == "__main__":
    unittest.main()
