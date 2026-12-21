import json
import tempfile
import unittest
from pathlib import Path

from campaign_journey import matrix_environment, cases, chapter_report, compare, paired_spending, parse, report, retained_visits, selection, spending_report


def fixture():
    spec = next(cases(budget=1))
    common = dict(id=spec["id"], attempt=1, stage=1, bout=1, visit=1)
    visit = dict(**common, player=1, before=150, after=20,
                 receipts=[dict(category="weapon", price=130, paid=True, before=150, after=20)])
    bout = dict(**common, players=1, seconds=12, arena="colosseum", card="ladder",
                seed=spec["seed"], seats=[dict(id=1)], result="loss", fixed=False, back=0,
                accounts=[dict(player=1, before=20, after=60, delta=40)])
    end = dict(id=spec["id"], players=1, reason="reset", bouts=1, stage=1)
    return spec, visit, bout, end


def output(*rows):
    return "\n".join("JOURNEY_"+k+" "+json.dumps(v) for k,v in zip(("VISIT","BOUT","END"),rows))


class JourneyTests(unittest.TestCase):
    def test_matrix_does_not_inherit_interactive_pilots_or_resume_paths(self):
        source = {"VA_JOURNEY_CONTINUE":"1", "VA_JOURNEY_STATE":"/other",
                  "VA_JOURNEY_HUNTER":"plain", "VA_JOURNEY_BUILD":"1",
                  "VA_JOURNEY_HOST_ID":"15", "VA_CAPTURE_BOUT":"43",
                  "VA_REPLAY_BOUT":"somewhere", "PATH":"/usr/bin"}
        self.assertEqual(matrix_environment(source), {"PATH":"/usr/bin"})
        self.assertIn("VA_JOURNEY_STATE", source)

    def test_plans(self):
        for stages,seeds,n in [((),1,96),(range(1,65),2,512),(range(1,65),20,5120)]:
            plan=list(cases(stages=stages,seeds=seeds))
            self.assertEqual(len(plan),n)
            self.assertEqual(len({p["id"] for p in plan}),n)
            self.assertEqual(set(p["players"] for p in plan),{1,2,3,4})
            if n==5120:
                self.assertEqual([sum(p["style"]==s and p["fixed"]==43 and p["players"]==3
                                      for p in plan) for s in range(4)],[5]*4)

    def test_openings(self):
        self.assertEqual(len(list(cases(players=[2]))),24)
        self.assertEqual(selection("2,3",range(1,5)),[2,3])
        for bad in ("1,1","0","5"):
            with self.assertRaises(ValueError):
                selection(bad,range(1,5))

    def test_incomplete_and_duplicate(self):
        spec,v,b,e=fixture()
        for sample in (output(v,b),output(v,b,e)+"\n"+output(v,b,e),"ERROR: broken\n"+output(v,b,e)):
            with self.assertRaises(ValueError):
                parse(sample,spec)

    def test_one_coin(self):
        spec,v,b,e=fixture()
        v["receipts"][0]["price"]+=1
        with self.assertRaisesRegex(ValueError,"charge"):
            parse(output(v,b,e),spec)

    def test_reset_not_income(self):
        spec,v,b,e=fixture()
        record=parse(output(v,b,e),spec)
        with tempfile.TemporaryDirectory() as d:
            folder=Path(d)
            (folder/"manifest.json").write_text(json.dumps(dict(cases=[spec])))
            self.assertEqual(report(folder)["missing"],1)
            (folder/(spec["id"]+".json")).write_text(json.dumps(record))
            self.assertEqual(report(folder)["exits"],{"reset":1})
            self.assertIn(",130,,unavailable,,,40",(folder/"wallets.csv").read_text())

    def test_checkpoint_keeps_walk_in_and_discards_only_later_shopping(self):
        # Lose 6, shop again on 5, lose 5 itself, then buy again on 5.
        data = dict(case={"players":2},visits=[],bouts=[])
        for attempt,stage in enumerate((1,2,3,4,5,6,5,5),1):
            wallets=[attempt,attempt+1]
            data["visits"].extend({"after":cash} for cash in wallets)
            b=dict(stage=stage,attempt=attempt,result="win")
            if attempt in (6,7):
                b.update(result="loss",back=5,accounts=[{"after":n} for n in
                         ((5,6) if attempt==6 else (7,8))])
            data["bouts"].append(b)
        self.assertEqual(retained_visits(data),{1,2,3,4,5,7,8})
        data["bouts"][6]["accounts"][1]["after"]=7
        with self.assertRaisesRegex(ValueError, "restored wallets"):
            retained_visits(data)

    def test_reset_and_rejected_requests(self):
        spec,v,b,e=fixture()
        self.assertEqual(retained_visits(parse(output(v,b,e),spec)),set())
        key=dict(id=spec["id"],stage=1,player=1,category="weapon")
        rows=[dict(key,paid=True,price=130,retained=False),
              dict(key,paid=True,price=90,retained=True),
              dict(key,paid=False,price=70,before=20),
              dict(key,category="repair_quote",quote=70)]
        self.assertEqual(spending_report(rows),[dict(id=spec["id"],player=1,chapter=1,
            category="weapon",accepted=2,spent=220,retained=90,rolled_back=130,
            unaffordable=1,largest_gap=50)])
        v["receipts"][0].update(paid=False,after=150)
        with self.assertRaisesRegex(ValueError,"affordability"):
            parse(output(v,b,e),spec)

    def test_unresolved_is_neither_win_nor_loss(self):
        spec,v,b,e=fixture()
        b["result"]="timeout"
        b.pop("accounts")
        e["reason"]="timeout"
        self.assertEqual(parse(output(v,b,e),spec)["end"]["reason"],"timeout")

    def test_shortage_is_distinct_from_blocked_or_missing(self):
        sample = dict(players=4, opening=150, policy=1, route="ladder", stage=1, visit=1,
                      id="party", spent=10, win_credit=None)
        data = [dict(sample, player=i+1, minimum=c, quote=q, shortfall=s)
                for i,(c,q,s) in enumerate(((0,"ready",0),(175,"care",25),
                                             (None,"blocked",None),(None,"unavailable",None)))]
        data.append(dict(data[0],visit=2,win_credit=80))
        r = chapter_report(data)[0]
        self.assertEqual((r["participants"],r["teams"],r["repeat_visits"]),(4,1,1))
        self.assertEqual((r["known_costs"],r["blocked"],r["missing"],r["shortfalls"]),(2,1,1,1))
        self.assertEqual((r["without_win_credit"],r["burden_p50"]),(3,0.25))

    def test_paired_comparison_stops_after_first_different_outcome(self):
        spec,v,b,e=fixture()
        original=parse(output(v,b,e),spec)
        trial=json.loads(json.dumps(original))
        trial["visits"][0].update(before=60,after=60,receipts=[dict(paid=False)]*2)
        trial["bouts"][0]["result"]="win"
        for run in (original,trial):
            run["bouts"].append(dict(b,attempt=2,stage=2))
            run["visits"].append(dict(v,attempt=2,stage=2))
        rows=paired_spending(original,trial)
        self.assertEqual(len(rows),1)
        self.assertEqual((rows[0]["baseline_spent"],rows[0]["trial_spent"],rows[0]["trial_short"]),(130,0,1))
        trial["bouts"][0]["arena"]="forest"
        self.assertEqual(paired_spending(original,trial),[])

    def test_compare_requires_same_plan_and_counts_missing(self):
        spec,v,b,e=fixture()
        with tempfile.TemporaryDirectory() as x, tempfile.TemporaryDirectory() as y:
            for root in map(Path,(x,y)):
                (root/"manifest.json").write_text(json.dumps(dict(cases=[spec])))
            self.assertEqual(compare(Path(x),Path(y))["unpaired"],1)
            (Path(y)/"manifest.json").write_text(json.dumps(dict(cases=[dict(spec,seed=2)])))
            with self.assertRaisesRegex(ValueError,"mismatched"):
                compare(Path(x),Path(y))

    def test_wrong_seat(self):
        spec,v,b,e=fixture()
        b["accounts"][0]["player"]=2
        with self.assertRaisesRegex(ValueError,"settlement"):
            parse(output(v,b,e),spec)


if __name__=="__main__":
    unittest.main()
