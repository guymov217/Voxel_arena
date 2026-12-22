import csv
from pathlib import Path
import tempfile
import unittest

import campaign_replay_cost as replay


class ReplayCostTest(unittest.TestCase):
    def audit(self, rows, extra=()):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "bouts.csv"
            with path.open("w", encoding="utf-8-sig", newline="") as f:
                writer = csv.writer(f)
                writer.writerow(["id", "players", "attempt", "stage", "result", "seconds", *extra])
                writer.writerows(rows)
            return replay.analyse(path)["runs"]

    def route(self, sequence):
        return [["solo", 1, n, stage, result, 1]
                for n, (stage, result) in enumerate(sequence, 1)]

    def wins(self, start=1, end=64):
        return [(s, "win") for s in range(start, end + 1)]

    def test_filter_starts_only_after_first_midpoint_win(self):
        rows = self.route(self.wins(1, 37) + [(38, "loss")] + self.wins(37, 39)
                          + [(40, "loss"), (37, "loss")] + self.wins(37, 58)
                          + [(59, "loss")] + self.wins(57))
        rows[42][-1] = 5  # A replay loss on 37 after the win on 38.
        run = self.audit(rows)["solo"]
        actual, projected = run["observed"], run["after_38_and_58"]
        self.assertEqual(actual["replay_seconds"], 11)
        self.assertEqual(projected["omitted_attempts"], 5)
        self.assertEqual(projected["omitted_seconds"], 9)
        self.assertEqual(projected["losses"], 3)
        self.assertEqual(projected["replay_share"], 2 / 69)
        self.assertEqual(projected, run["every_two_stages"])

    def test_first_segment_reset_and_interleaved_runs(self):
        solo = self.route(self.wins(1, 2) + [(3, "loss")] + self.wins())
        team = [["pair", 2, n, n, "win", 0] for n in range(1, 65)]
        runs = self.audit(team[:2] + solo + team[2:])
        self.assertIsNone(runs["pair"]["observed"]["replay_share"])
        self.assertEqual(runs["solo"]["after_38_and_58"]["replay_share"], 2 / 67)
        self.assertEqual(runs["solo"]["every_two_stages"]["replay_share"], 0)

    def test_reject_incomplete_or_illegal_paths(self):
        for rows in [[], self.route(self.wins()[:-1]), self.route(self.wins() + self.wins()),
                     self.route(self.wins(1, 6) + [(7, "loss")] + self.wins(6))]:
            with self.assertRaises(ValueError):
                self.audit(rows)
        for field, value in [(1, 2), (2, 1), (3, 4), (4, "timeout"), (5, -1), (5, "nan")]:
            rows = self.route(self.wins())
            rows[1][field] = value
            with self.assertRaises(ValueError):
                self.audit(rows)

    def test_check_optional_progress_fields(self):
        rows = [r + [1, 0] for r in self.route(self.wins(1, 4) + [(5, "loss")] + self.wins(5))]
        rows[4][-1], rows[5][-2] = 5, 2
        extra = ("visit", "back")
        self.assertEqual(self.audit(rows, extra)["solo"]["observed"]["replay_seconds"], 0)
        for i, field in [(4, -1), (5, -2)]:
            invalid = [row.copy() for row in rows]
            invalid[i][field] = 1
            with self.assertRaises(ValueError):
                self.audit(invalid, extra)


if __name__ == "__main__":
    unittest.main()
