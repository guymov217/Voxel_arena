"""Run with python3 -B tools/test_campaign_completion.py."""
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import tempfile
import unittest

if __package__:
    from . import campaign_completion as study
else:
    import campaign_completion as study


def audit(seed, decisions, players=3, *, complete=True, timeout=0, resets=0):
    wins = 64 if complete else min(decisions, 50)
    run = dict(players=players, status="complete" if complete else "partial",
               ending="completed" if complete else ("timeout" if timeout else "limit"),
               missing_prefix=False, campaign_ids=[100000+seed], next_stage=None if complete else wins+1,
               positions=wins, last_stage=wins, retained_wins=wins, win=wins, loss=decisions-wins,
               attempts=decisions+timeout, last_attempt=decisions+timeout, timeout=timeout,
               seconds=decisions*10.0+timeout*480.0, resets=resets)
    return dict(diagnostics=[], counts={"skipped":0}, runs={f"full-p{players}":run})


class CompletionTests(unittest.TestCase):
    def test_same_display_name_distinct_seeds_and_reset_finish(self):
        groups = study.summarize([audit(5, 80), audit(6, 120, resets=2), audit(7, 121),
                                  audit(8, 240), audit(9, 241), audit(5, 64, players=4)])
        rows = groups[3]["budgets"]
        self.assertEqual([r["budget"] for r in rows], [80, 120, 160, 240])
        self.assertEqual([r["finished"] for r in rows], [1, 2, 3, 4])
        self.assertEqual((rows[1]["starts"], rows[1]["without_reset"], rows[1]["after_reset"]), (5, 1, 1))
        self.assertEqual(rows[1]["bounds"], [0.4, 0.4])
        self.assertEqual(groups[4]["budgets"][0]["finished"], 1)

    def test_censored_bounds_use_all_starts_and_wilson_only_known(self):
        group = study.summarize([audit(5, 80), audit(6, 119, complete=False, timeout=1),
                                 audit(7, 120, complete=False)])[3]
        row = group["budgets"][1]
        self.assertEqual((row["known"], row["missed"], row["unknown"]), (2, 1, 1))
        self.assertEqual(row["bounds"], [1/3, 2/3])
        self.assertAlmostEqual(row["wilson95_known"][0], 0.0945312)
        self.assertAlmostEqual(row["wilson95_known"][1], 0.9054688)
        self.assertEqual(group["starts"][1]["decisions"], 119)
        self.assertEqual(group["starts"][1]["seconds"], 1670)
        self.assertTrue(row["small_sample"])

    def test_missing_end_is_unverified_even_on_the_budget_boundary(self):
        report = audit(5, 120)
        report["runs"]["full-p3"].update(status="partial", ending="active")
        rows = study.summarize([report])[3]["budgets"]
        self.assertEqual(rows[0]["missed"], 1)
        self.assertEqual(rows[1]["bounds"], [0, 1])
        self.assertIsNone(rows[1]["wilson95_known"])

    def test_duplicate_starts_are_rejected_even_under_new_names(self):
        another = audit(5, 121)
        another["runs"]["branch"] = another["runs"].pop("full-p3")
        with self.assertRaisesRegex(ValueError, "repeated campaign"):
            study.summarize([audit(5, 90), another])

    def test_keep_solo_checkpoint_policies_separate(self):
        other = audit(6, 90, players=1)
        other["runs"]["full-p1"]["checkpoint_interval"] = 2
        with self.assertRaisesRegex(ValueError, "mixed checkpoints"):
            study.summarize([audit(5, 90, players=1), other])

    def test_reject_unaudited_or_inconsistent_starts(self):
        for fields in (dict(status="fixed"), dict(status="invalid"), dict(status="pending"),
                       dict(missing_prefix=True), dict(ending="limit"), dict(positions=63),
                       dict(attempts=99), dict(win=True), dict(campaign_ids=[]), dict(seconds=float("nan"))):
            data = audit(5, 90)
            data["runs"]["full-p3"].update(fields)
            with self.subTest(fields=fields), self.assertRaises(ValueError):
                study.summarize([data])
        for field in (dict(diagnostics=["incomplete trailing record"]), dict(counts={"skipped":1})):
            with self.assertRaises(ValueError):
                study.summarize([dict(audit(5, 90), **field)])

    def test_json_cli(self):
        with tempfile.TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()) as out:
            path = Path(tmp)/"audit.json"
            path.write_text(json.dumps(audit(5, 154, players=1)))
            study.main(["--json", str(path)])
        self.assertEqual([r["finished"] for r in json.loads(out.getvalue())["1"]["budgets"]], [0, 0, 1, 1])


if __name__ == "__main__":
    unittest.main()
