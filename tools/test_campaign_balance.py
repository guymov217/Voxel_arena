"""Run with python3 -B tools/test_campaign_balance.py."""
import json
import sys
import tempfile
from unittest.mock import patch
import unittest
from pathlib import Path

if __package__:
    from . import campaign_balance as cb
else:
    import campaign_balance as cb


def row(group, stage, result="win", players=1, **changes):
    r = dict(group=group, id=group, players=players, stage=stage, visit=1, card="ladder",
             result=result, arena="forest", bout=stage, seconds=10)
    r.update(changes)
    r["cell"] = r["bout"], r["arena"]
    return r


class Study(unittest.TestCase):
    def test_target_and_ci_boundaries(self):
        self.assertEqual([cb.target(s) for s in (1,4,24,43,44,64)], [.96,.948,.848,.772,.768,.698])
        self.assertEqual(cb.decision([.84,.96], .9-.06, .9+.06), "pass")
        self.assertEqual(cb.decision([-.1,-.09], -.08,.08), "review")
        self.assertEqual(cb.decision([-.081,0], -.08,.08), "inconclusive")
        self.assertEqual(cb.decision(None, -.08,.08), "incomplete")
        self.assertIsNone(cb.interval([1]*94+[None]*6))

    def test_research_targets(self):
        self.assertEqual([cb.research_target(s) for s in (1,8,16,24,32,40,48,56,64)],
                         [.96,.92,.88,.84,.80,.76,.71,.65,.58])
        self.assertAlmostEqual(cb.research_target(2), .96-.04/7)
        self.assertEqual([cb.research_target(s) for s in (12,44,52,60)], [.90,.735,.68,.615])
        for s in (0,65):
            with self.assertRaises(ValueError):
                cb.research_target(s)
        with self.assertRaises(ValueError):
            cb.analyse([], curve="unknown")

    def test_research_keeps_position_targets_and_boss_results_separate(self):
        rows = [row("a",s) for s in (1,2,3,5,6,7)] + [row("b",1)]
        rows += [row("a",4,"loss",bout=8), row("a",4,visit=2,bout=8), row("a",8,bout=4)]
        rows += [row(str(i),64,"win" if i < 7 else "loss") for i in range(10)]
        default = cb.analyse(rows, samples=10)
        self.assertEqual(default, cb.analyse(rows, samples=10, curve="baseline"))
        self.assertNotIn("curve", default)
        self.assertNotIn("bosses", default["teams"][1])
        self.assertFalse(default["teams"][1]["stages"][64]["investigate"])
        study = cb.analyse(rows, samples=10, curve="research")
        self.assertEqual(study["curve"], "research")
        p = study["teams"][1]
        self.assertTrue(p["stages"][64]["investigate"])
        self.assertEqual(p["stages"][4]["target"], cb.research_target(4))
        self.assertAlmostEqual(p["chapters"][1]["target"], .94)
        self.assertAlmostEqual(p["chapters"][8]["target"], .610625)
        self.assertEqual(p["chapters"][1]["mean"], 7/8)
        self.assertEqual(p["bosses"][4]["results"], {"win": 1})
        self.assertEqual(p["bosses"][8]["results"], {"loss": 1})
        self.assertEqual(p["bosses"][64]["win_decided"], .7)
        self.assertIsNone(study["teams"][2]["bosses"][64]["win_decided"])

    def test_first_exposure_is_once_per_team_across_resets(self):
        rows = [row("a",1,"timeout"), row("a",1,id="reset"), row("b",1,"loss"),
                row("c",1,card="crowd"), row("c",1,visit=2), row("d",1,fixed="True")]
        report = cb.analyse(rows, samples=10)
        p = report["teams"][1]
        self.assertEqual(p["all"]["win_all"], 4/6)
        self.assertEqual(p["first"]["starts"], 2)
        self.assertEqual(p["first"]["decided"], 1)
        self.assertEqual(p["first"]["win_decided"], 0)
        self.assertTrue(p["first"]["quality_review"])
        self.assertEqual(p["repeats"]["starts"], 2)
        self.assertEqual(report["teams"][2]["chapters"][1]["status"], "incomplete")
        self.assertIsNone(p["chapters"][1]["mean"])
        self.assertNotIn("ratings", report)

    def test_shared_cell_weights_missing_support_and_equal_positions(self):
        base = [row("a",1), row("b",1), row("c",1), row("d",1,arena="lava")]
        base += [row("a",s) for s in range(2,9)]
        rows = [row("a",1), row("b",1,"loss",arena="lava")]
        rows += [row("a",s) for s in range(2,9)]
        report = cb.analyse(rows, base, samples=50)
        stage = report["teams"][1]["stages"][1]
        self.assertEqual(stage["win_decided"], .5)
        self.assertEqual(stage["standardized"], .75)
        self.assertEqual(stage["arena_review"], [1])
        self.assertEqual(report["teams"][1]["chapters"][1]["mean"], 7.75/8)
        missing = cb.analyse(rows[1:], base, samples=50)["teams"][1]
        self.assertIsNone(missing["stages"][1]["standardized"])
        self.assertEqual(missing["chapters"][1]["status"], "incomplete")

    def test_correlated_draws_resample_teams_not_stages(self):
        rows = [row(g,s,"win" if (g=="a") == (s%2==1) else "loss")
                for g in ("a","b") for s in range(1,9)]
        report = cb.analyse(rows, samples=200)
        self.assertEqual(report["teams"][1]["stages"][1]["ci95"], [0.,1.])
        self.assertEqual(report["teams"][1]["chapters"][1]["ci95"], [.5,.5])
        self.assertEqual(len(report["comparisons"]), 48)
        self.assertTrue(all(c["status"]=="incomplete" for c in report["comparisons"]))

    def test_retries_and_censoring(self):
        rows = [row("a",1), row("a",2,"loss")] + [row("a",s,visit=2) for s in range(1,5)]
        d = cb.retry_stats(rows,1)
        self.assertEqual(d["median_attempts"], 2)
        self.assertEqual(d["median_replayed_time_share"], 1/6)
        self.assertEqual(d["status"], "within_limits")
        d = cb.retry_stats([row("a",1,"loss",visit=i+1) for i in range(5)],1)
        self.assertEqual(d["censored"],1)
        self.assertEqual(d["stuck_after_five"],1.)
        self.assertEqual(d["status"],"review")

    def test_solo_midpoints_do_not_change_party_retries_or_first_exposures(self):
        rows = [row("a", s) for s in (57, 58)] + [row("a", 59, "loss")]
        rows += [row("a", 59, visit=2)] + [row("a", s) for s in range(60, 65)]
        rows += [row("b", s, players=2) for s in range(57, 65)]
        reference = cb.analyse(rows, samples=2)["teams"]
        trial = cb.analyse(rows, samples=2, solo_checkpoint_interval=2)["teams"]
        self.assertEqual(reference[1]["checkpoint_interval"], 4)
        self.assertEqual(trial[1]["checkpoint_interval"], 2)
        self.assertEqual(reference[1]["first"], trial[1]["first"])
        self.assertEqual(reference[2], trial[2])
        self.assertEqual(trial[2]["chapters"][8]["retries"]["completed"], 2)
        ordinary = reference[1]["chapters"][8]["retries"]
        measured = trial[1]["chapters"][8]["retries"]
        self.assertEqual((ordinary["completed"], ordinary["censored"]), (1, 1))
        self.assertEqual((measured["completed"], measured["censored"]), (4, 0))
        self.assertEqual(measured["median_replayed_time_share"], ordinary["median_replayed_time_share"])
        self.assertEqual(cb.retry_stats(rows[:5], 8, 2)["median_attempts"], 1.5)
        self.assertEqual(cb.retry_stats(rows[:4], 8, 2)["censored"], 1)
        with self.assertRaises(ValueError):
            cb.analyse(rows, solo_checkpoint_interval=3)
        with self.assertRaises(ValueError):
            cb.analyse([row("a", 1, midpoint="true")])
        with self.assertRaises(ValueError):
            cb.analyse([row("a", 1, players=2, checkpoint_interval="2")], solo_checkpoint_interval=2)

    def test_invalid_log_and_human_ratings(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp)/"log.csv"
            header = "id,players,attempt,stage,visit,bout,card,arena,result,seconds\n"
            line = "a,2,1,1,1,1,ladder,marsh,win,4.5\n"
            p.write_text(header+line)
            self.assertEqual(list(cb.bouts(p))[0]["group"], "a")
            with self.assertRaises(ValueError):
                list(cb.bouts(p, True))
            p.write_text(header+line*2)
            with self.assertRaises(ValueError):
                list(cb.bouts(p))
            teams = [row(str(i),1) for i in range(12)]
            p.write_text("group,respondent,counter,fun,lost,retry\n" +
                         "".join(f"{i},one,1,4,1,{int(i<9)}\n" for i in range(12)))
            ratings = cb.ratings(p, teams)
            self.assertEqual(ratings[1]["status"], "pass")
            self.assertEqual(ratings[1]["retry"], .75)
            self.assertEqual(ratings[2]["status"], "incomplete")

    def test_cli_journey_header_and_separate_humans(self):
        with tempfile.TemporaryDirectory() as tmp:
            sim, teams, result = (Path(tmp)/f for f in ("bouts.csv", "teams.csv", "report.json"))
            keys = "id,players,attempt,stage,visit,bout,card,arena,result,seconds,seed,fixed,pay,back"
            sim.write_text(keys+"\na,1,1,1,1,1,ladder,colosseum,win,18,5,False,80,0\n")
            teams.write_text(keys+",group\na,1,1,1,1,1,ladder,colosseum,loss,23,5,False,0,0,abc\n")
            with patch.object(sys, "argv", ["study", str(sim), "--humans", str(teams), "--output", str(result)]):
                cb.main()
            out = json.loads(result.read_text())
            self.assertEqual(out["simulation"]["teams"]["1"]["first"]["win_decided"], 1)
            self.assertEqual(out["human"]["teams"]["1"]["first"]["win_decided"], 0)

            args = ["study", str(sim), "--humans", str(teams), "--output", str(result),
                    "--solo-checkpoint-interval", "2", "--curve", "research"]
            with patch.object(sys, "argv", args):
                cb.main()
            for study in json.loads(result.read_text()).values():
                self.assertEqual(study["teams"]["1"]["stages"]["64"]["target"], .58)
                self.assertEqual(study["teams"]["1"]["checkpoint_interval"], 2)
                self.assertEqual(study["teams"]["2"]["checkpoint_interval"], 4)

    def test_diagnostics(self):
        rows = [row(str(i),1,card="crowd",survival="1",double_paid="1",control_seconds="0") for i in range(20)]
        rows[0].update(control_seconds="8",ghost_limb="1")
        d = cb.diagnostics(rows)
        self.assertTrue(d["stop"])
        self.assertTrue(d["survival_review"])
        self.assertFalse(d["control_review"])
        self.assertIsNone(cb.diagnostics([])["control_review"])


if __name__ == "__main__":
    unittest.main()
