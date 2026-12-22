import json
import tempfile
import unittest
from collections import Counter, defaultdict
from pathlib import Path

from campaign_progress import Track, read, read_lines, summarize


def lines(rows):
    return [f"JOURNEY_{tag} {json.dumps(row)}\n" for tag,row in rows]


def simulate(outcomes, seats=1, ending="limit", interval=4):
    rows = []
    wallets = [100]*seats
    visits = Counter()
    stage, run, resets = 1, 15, 0
    for index, outcome in enumerate(outcomes, 1):
        visits[stage] += 1
        common = dict(id="study", attempt=index, stage=stage, bout=stage, visit=visits[stage])
        for i in range(seats):
            cash = wallets[i]
            price = 5+i
            rows.append(("VISIT",dict(**common, player=i+1, before=cash, after=cash-price,
                minimum=dict(cost=0, reason="ready"), receipts=[
                    dict(category="weapon", price=price, paid=True, before=cash, after=cash-price),
                    dict(category="armour", price=5000, paid=False, before=cash-price, after=cash-price)])))
            wallets[i] -= price
        if stage%interval == 1 and stage > 1:
            saved = wallets.copy()
        bout = dict(**common, seed=1, run_id=run, players=seats, fixed=False, result=outcome,
                    card="ladder", seconds=10., seats=[{"id":i+1} for i in range(seats)], back=0)
        if interval == 2:
            bout["midpoint"] = True
        previous = wallets.copy()
        last_stage = stage
        if outcome == "win":
            wallets = [x+10 for x in wallets]
            stage = stage+1 if stage != 64 else 1
        elif outcome == "loss":
            if stage > interval:
                wallets = saved.copy()
                stage = bout["back"] = 1 + (stage-1)//interval*interval
            else:
                run += 1
                resets += 1
                wallets = [60]*seats
                stage = 1
        if outcome != "timeout":
            bout["accounts"] = [dict(player=i+1, before=x, after=wallets[i], delta=wallets[i]-x)
                                for i,x in enumerate(previous)]
        event = "completed" if last_stage == 64 and outcome == "win" else outcome
        rows.append(("PROGRESS",dict(**common, event=event, elapsed_ms=250, next_stage=stage, resets=resets)))
        rows.append(("BOUT",bout))
    if ending:
        rows.append(("END",dict(id="study",reason=ending,bouts=len(outcomes),stage=last_stage,players=seats)))
    return rows


def report(rows):
    tracks = defaultdict(Track)
    warnings = []
    read_lines(lines(rows), tracks, warnings)
    return summarize(tracks, warnings)["runs"]["study"]


class ProgressTests(unittest.TestCase):
    def test_complete_requires_a_full_prefix_verified_end_and_dragon_win(self):
        rows = simulate(["win"]*64, 4, "completed")
        self.assertEqual(report(rows)["status"], "complete")
        self.assertEqual(report(rows[:-1])["status"], "partial")
        self.assertEqual(report(rows[:-4]+rows[-1:])["status"], "invalid")
        self.assertEqual(report(simulate(["win"],1,"completed"))["status"], "invalid")
        row = report(rows)
        self.assertEqual(row["first_regular"]["decided"], 64)
        self.assertEqual(row["net_spent"], 64*26)
        self.assertEqual(row["chapters"][8]["attempts"], 8)
        self.assertEqual(row["pre_dragon"], [dict(attempt=64, balances=[410,346,282,218])])
        self.assertEqual(row["seats"][3]["net_spent"], 64*8)
        self.assertEqual((row["retained_wins"], row["retained_win_credit"]), (64,64*4*10))
        self.assertEqual(row["retained_win_attempts"], list(range(1,65)))

    def test_repeated_checkpoint_keeps_each_restock_only_once(self):
        run = report(simulate(["win"] * 5 + ["loss", "win", "loss", "win", "win"]))
        self.assertEqual(run["retained_purchase_attempts"], [1,2,3,4,5,7,9,10])
        self.assertEqual(run["retained_win_attempts"], [1,2,3,4,9,10])
        self.assertEqual(run["retained_spent"], 40)
        self.assertEqual(run["repeat_seconds"], 40)
        self.assertEqual(run["replayed_seconds"], 20)
        self.assertEqual(run["replay_share"], .2)
        self.assertEqual(run["seats"][0]["closing"], 120)

    def test_midpoint_audits_real_purchases_and_rollback(self):
        rows = simulate(["win"] * 3 + ["loss"] + ["win"] * 62, ending="completed", interval=2)
        run = report(rows)
        self.assertEqual((run["status"], run["checkpoint_interval"]), ("complete", 2))
        self.assertEqual(run["changes"][0]["back"], 3)
        self.assertEqual(run["retained_win_attempts"], [1, 2, *range(5, 67)])
        self.assertEqual(run["retained_spent"], 65 * 5)
        self.assertEqual(run["seats"][0]["closing"], 100 + 640 - 325)
        self.assertEqual(report(simulate(["win"] * 3, seats=2, interval=2))["status"], "invalid")
        next(row for kind, row in rows if kind == "BOUT" and row["attempt"] == 4).pop("midpoint")
        self.assertEqual(report(rows)["status"], "invalid")

    def test_budget_armour_checks_the_arrival_retry_and_receipts(self):
        rows = simulate(["win"] * 4 + ["loss", "win"])
        for tag, row in rows:
            if tag in ("VISIT", "BOUT", "END"):
                row["budget_armour"] = True
            if tag == "VISIT":
                row.update(unarmoured_on_arrival=True, ranged=False)
        v = next(row for kind, row in rows if kind == "VISIT" and row["attempt"] == 6)
        b = next(row for kind, row in rows if kind == "BOUT" and row["attempt"] == 6)
        v.update(armor=["skullPlate", "leatherJerkin"], receipts=[], after=v["before"])
        for item, price, paid in [("murmilloHelm", 120, False), ("skullPlate", 45, True),
                                  ("leatherJerkin", 45, True)]:
            before = v["after"]
            v["after"] -= price if paid else 0
            v["receipts"].append(dict(category="armour", item=item, price=price, paid=paid,
                                      before=before, after=v["after"]))
        b["accounts"][0].update(before=v["after"], after=v["after"]+10)
        run = report(rows)
        self.assertEqual(run["budget_armour_attempts"], [6])
        self.assertEqual(run["retained_spent"], 115)
        for obj, key, wrong in [(v, "unarmoured_on_arrival", False), (v, "ranged", True),
                                (v, "budget_armour", False), (b, "budget_armour", False),
                                (rows[-1][1], "budget_armour", False), (v, "armor", ["skullPlate"]),
                                (v["receipts"][0], "price", 100)]:
            saved = obj[key]
            obj[key] = wrong
            self.assertEqual(report(rows)["status"], "invalid")
            obj[key] = saved
        for tag, row in rows:
            if tag == "VISIT" and row["attempt"] == 5:
                row["receipts"][0].update(category="armour", item="skullPlate")
        self.assertEqual(report(rows)["status"], "invalid")

    def test_full_defeat_resets_cash_and_repeats_are_separate(self):
        run = report(simulate(["win","loss","win","win"], 2))
        self.assertEqual(run["resets"], 1)
        self.assertEqual(run["retained_spent"], 22)
        self.assertEqual(run["reverted_spent"], 22)
        self.assertEqual(run["repeat_spent"], 22)
        self.assertEqual(run["win_credit"], 60)
        self.assertEqual(run["repeat_bouts"], 2)
        self.assertEqual(run["first_regular"]["decided"], 2)
        self.assertEqual(run["seats"][0]["closing"], 70)
        self.assertEqual(run["retained_win_attempts"], [3,4])
        self.assertEqual(run["retained_win_credit"], 40)
        self.assertEqual(run["reverted_win_credit"], 20)
        self.assertEqual(run["seats"][0]["retained_opening"], 60)
        self.assertEqual(run["seats"][1]["retained_credit_by_source"]["unexplained"], 20)

    def test_checkpoint_keeps_entry_shopping_but_reverts_first_win_even_after_resume(self):
        rows = simulate(["win"]*6 + ["loss","win","win","timeout"], ending="timeout")
        resume = ("PROGRESS",dict(id="study", event="resume", attempt=7, next_stage=5))
        run = report(rows[:21]+[resume]+rows[21:])
        self.assertEqual(run["retained_win_attempts"], [1,2,3,4,8,9])
        self.assertEqual((run["retained_wins"],run["retained_win_credit"]), (6,60))
        self.assertEqual((run["retained_spent"],run["reverted_spent"],run["unsettled_spent"]), (35,10,5))
        self.assertEqual(run["seats"][0]["closing"], 125)
        self.assertEqual(run["stages"][5]["retained_spent"], 10)
        self.assertEqual(run["stages"][5]["retained_win_credit"], 10)
        self.assertEqual(run["stages"][5]["reverted_win_credit"], 10)

    def test_partial_history_can_restore_a_checkpoint_from_the_missing_prefix(self):
        rows = simulate(["win"]*6 + ["loss","win","win"])
        resume = ("PROGRESS",dict(id="study",event="resume",attempt=5,next_stage=6))
        run = report([resume]+rows[15:])
        self.assertTrue(run["missing_prefix"])
        self.assertEqual(run["retained_win_attempts"], [8,9])
        seat = run["seats"][0]
        self.assertEqual((seat["opening"],seat["retained_opening"],seat["closing"]), (125,115,125))
        self.assertEqual((seat["retained_win_credit"],seat["retained_spent"]), (20,10))

    def test_credit_sources_respect_guest_eligibility_and_unidentified_income(self):
        rows = simulate(["win","loss","win"], 2)
        for tag, bout in rows:
            if tag == "BOUT" and bout["result"] == "win":
                bout.update(pay=9,purse=dict(base=4,rounds=1,crowd=1,fav=1,ring=2,each=9))
        tracks = defaultdict(Track)
        read_lines(lines(rows), tracks, [])
        data = summarize(tracks)
        run = data["runs"]["study"]
        self.assertEqual(run["seats"][0]["credit_by_source"],
                         dict(base=8,rounds=2,crowd=2,fav=2,ring=4,unexplained=2))
        self.assertEqual(run["seats"][1]["retained_credit_by_source"],
                         dict(base=4,rounds=1,crowd=1,fav=1,ring=0,unexplained=3))
        self.assertEqual(data["by_size"][2]["retained_credit_by_source"],
                         dict(base=8,rounds=2,crowd=2,fav=2,ring=2,unexplained=4))
        self.assertEqual(sum(run["credit_by_source"].values()), run["win_credit"])
        self.assertEqual(sum(run["retained_credit_by_source"].values()), run["retained_win_credit"])
        rows[-2][1]["pay"] = 10
        self.assertIn("purse payout mismatch", report(rows)["error"])

    def test_checkpoint_restores_walk_in_purchases_and_catches_one_coin_leak(self):
        rows = simulate(["win"]*6+["loss"], 3)
        run = report(rows)
        self.assertEqual(run["next_stage"], 5)
        self.assertEqual(run["reverted_spent"], 36)
        self.assertEqual(run["retained_spent"], 90)
        account = rows[-2][1]["accounts"][1]
        account["after"] += 1
        account["delta"] += 1
        self.assertIn("checkpoint wallet leak", report(rows)["error"])

    def test_declines_are_separate_from_minimum_shortfall(self):
        rows = simulate(["win"], 4)
        rows[0][1]["minimum"] = {"cost":123,"reason":"care"}
        rows[1][1]["minimum"] = {"cost":None,"reason":"blocked"}
        rows[2][1].pop("minimum")
        run = report(rows)
        self.assertEqual(run["shortage_rate"], 0.5)
        self.assertEqual((run["shortfall"],run["declined"],run["blocked"],run["unknown_minimum"]), (23,4,1,1))
        self.assertEqual(run["declined_while_fit"], 1)

    def test_skip_duplication_mismatch_and_wrong_price_are_rejected(self):
        rows = simulate(["win","win"])
        self.assertEqual(report(rows+rows)["status"], "invalid")
        self.assertEqual(report(rows[3:])["status"], "invalid")
        missing = simulate(["win"])
        for _, row in missing:
            row["stage"] = 2
        missing[1][1]["next_stage"] = 3
        resume = ("PROGRESS",dict(id="study",event="resume",attempt=0,next_stage=2))
        self.assertIn("retained victories skip a stage", report([resume]+missing)["error"])
        rows[0][1]["receipts"][0]["price"] += 1
        self.assertIn("charge mismatch", report(rows)["error"])
        rows = simulate(["win","win"])
        rows[3][1]["before"] += 1
        self.assertIn("wallet discontinuity", report(rows)["error"])

    def test_resume_discards_unsettled_attempt_and_rejects_unexplained_gap(self):
        prefix = simulate(["win","timeout"], ending="timeout")
        resume = ("PROGRESS",dict(id="study",event="resume",attempt=1,next_stage=2))
        suffix = simulate(["win","win"])[3:]
        run = report(prefix+[resume]+suffix)
        self.assertEqual((run["discarded"],run["attempts"],run["net_spent"]), (1,2,10))
        self.assertEqual(report([resume]+suffix)["missing_prefix"], True)
        self.assertEqual(report(prefix+[resume]+suffix[1:])["status"], "invalid")
        run = report(simulate(["win","win"], ending=None)[:-2])
        self.assertEqual((run["inflight"],run["attempts"],run["net_spent"]), (1,1,5))

    def test_files_classify_absent_fixed_timeout_and_invalid(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)
            (path/"manifest.json").write_text(json.dumps({"cases":[{"id":"study"},{"id":"unstarted"}]}))
            p = path/"a.log"
            p.write_text("".join(lines(simulate(["timeout"], ending="timeout"))))
            data = read([path])
            self.assertEqual(data["counts"]["skipped"], 1)
            self.assertEqual(data["by_size"][1]["endings"], {"timeout":1})
            self.assertIsNone(data["runs"]["study"]["first_regular"]["win_rate"])
            p.write_text(p.read_text() + "SCRIPT ERROR: unexpected\n")
            self.assertEqual(read([p])["counts"]["invalid"],1)
        rows = simulate(["win"], ending="fixed")
        rows[-2][1]["fixed"] = True
        self.assertEqual(report(rows)["status"], "fixed")


    def test_credited_purse_and_inventory_are_verified(self):
        rows = simulate(["win"])
        rows[-2][1]["purse"] = dict(base=9,rounds=2,crowd=0,fav=0,each=11)
        self.assertIn("missing win credit",report(rows)["error"])
        rows[-2][1]["purse"]["base"] = 8
        self.assertIn("purse breakdown",report(rows)["error"])
        rows[-2][1]["purse"]["each"] = 10
        visit = rows[0][1]
        visit["receipts"][0].update(category="supply",item="bandage")
        visit["kit"] = {}
        self.assertIn("paid supply missing",report(rows)["error"])
        visit["kit"]["bandage"] = 1
        self.assertEqual(report(rows)["net_by_category"],{"supply":5})

    def test_first_exposure_special_card_excluded_and_timeout_unsettled(self):
        rows = simulate(["win","timeout"],ending="timeout")
        rows[2][1]["card"] = "crowd"
        run = report(rows)
        self.assertEqual(run["first_regular"]["decided"],0)
        self.assertEqual(run["first_regular"]["timeout"],1)
        self.assertEqual(run["retained_spent"],5)
        self.assertEqual(run["unsettled_spent"],5)
        self.assertEqual(run["reverted_spent"],0)
        self.assertEqual(run["seats"][0]["closing"],105)
