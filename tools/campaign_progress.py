#!/usr/bin/env python3
"""Audit active or finished journey logs. Pass successive log segments in chronological order.

Only a continuous journey from attempt 1 through the stage 64 win and END counts as
complete. In-flight visits never enter the accounting. A resume discards speculative
attempts beyond the saved serial. Targets are descriptive comparisons for simulated
teams on their first regular exposure. No inference about human players is made.

Credits are reported both gross and on the surviving route. Base and rounds
are ordinary pay. Crowd, favourite and any confirmed ring bonus are separate.
The wallet delta may also include missions or other income. Anything without
a source in the log is left unexplained. Closing balances exclude timeouts.
"""
import argparse
import json
import math
import re
from collections import Counter, defaultdict
from pathlib import Path

from campaign_balance import NORMAL, target

PURSE_FIELDS = ("base", "rounds", "crowd", "fav")
CREDIT_FIELDS = (*PURSE_FIELDS, "ring", "unexplained")


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def integer(value, label, minimum=0):
    require(type(value) is int and (minimum is None or value >= minimum), f"invalid {label}")
    return value


class Track:
    """Keep at most the relevant fields for each settled attempt, not game snapshots."""
    def __init__(self):
        self.fights = []
        self.pending = []
        self.end = None
        self.start = self.resumes = self.discarded = 0
        self.errors = []
        self.next_stage = None
        self.first_stage = 1
        self.progress = None

    def add(self, kind, row):
        if kind == "PROGRESS" and row.get("event") == "resume":
            n = integer(row["attempt"], "resume serial")
            if not self.fights and not self.resumes:
                self.start = n
                self.first_stage = row.get("next_stage")
            require(self.start <= n <= self.start + len(self.fights), "missing resume history")
            keep = n - self.start
            self.discarded += len(self.fights) - keep + bool(self.pending)
            del self.fights[keep:]
            self.pending.clear()
            self.progress = self.end = None
            self.next_stage = row.get("next_stage")
            self.resumes += 1
            return
        require(not self.end, "duplicate or continued END without resume")
        if kind == "VISIT":
            if self.next_stage is not None:
                require(row["stage"] == self.next_stage, "stage skip after resume")
            self.pending.append(row)
        elif kind == "BOUT":
            if self.progress:
                row["_progress"] = self.progress
            self.fights.append((row, self.pending))
            self.pending = []
            self.next_stage = self.progress.get("next_stage") if self.progress else None
            self.progress = None
        elif kind == "PROGRESS":
            require(not self.progress, "duplicate progress")
            self.progress = row
        elif kind == "END":
            self.end = row


class Metrics:
    def __init__(self):
        self.n = Counter({k:0 for k in ("resets","rollbacks","win_credit","retained_wins","rollback_change",
                                          "reset_change","short","priced","blocked","unknown_minimum")})
        self.income = Counter(dict.fromkeys(CREDIT_FIELDS, 0))
        self.retained_income = self.income.copy()
        self.spent = Counter()
        self.declined = Counter()
        self.kept = Counter()
        self.credits = Counter()
        self.cards = Counter()
        self.primary = Counter()
        self.cleared = set()
        self.targets = 0.

    def bout(self, b, retained_win):
        self.n["attempts"] += 1
        self.n[b["result"]] += 1
        self.n["retained_wins"] += int(retained_win)
        self.cards[b["card"]] += 1
        self.n["seconds"] += b["seconds"]
        # A second attempt at a lost fight is a retry. Only fighting
        # through already won stages again counts towards replay time.
        if b["stage"] in self.cleared:
            self.n["replayed_seconds"] += b["seconds"]
        if b["result"] == "win":
            self.cleared.add(b["stage"])
        if b["visit"] > 1:
            self.n["repeat_bouts"] += 1
            self.n["repeat_seconds"] += b["seconds"]
        if b["result"] == "loss":
            self.n["rollbacks" if b["back"] else "resets"] += 1
        if b["visit"] == 1 and b["card"] in NORMAL and not b.get("centre"):
            self.primary[b["result"]] += 1
            if b["result"] in ("win", "loss"):
                self.targets += target(b["stage"])

    def participant(self, visit, bout, delta, retained, retained_win):
        outcome = bout["result"]
        n = self.n
        before = visit["before"]
        quote = visit.get("minimum", {})
        minimum = quote.get("cost")
        n["participant_visits"] += 1
        if visit["visit"] == 1:
            n["first_visits"] += 1
            if minimum is None:
                n["blocked" if quote.get("reason") == "blocked" else "unknown_minimum"] += 1
            else:
                integer(minimum, "minimum")
                n["priced"] += 1
                n["short"] += int(minimum > before)
                n["shortfall"] += max(0, minimum - before)
        else:
            n["repeat_spent"] += before - visit["after"]
        if outcome == "win":
            n["win_credit"] += delta
            purse = bout.get("purse", {})
            sources = {key:purse.get(key, 0) for key in PURSE_FIELDS}
            # _settlement_packet can exclude an ineligible guest from the
            # ring bonus. The shared purse alone cannot prove a guest got it.
            if visit["player"] == 1:
                sources["ring"] = purse.get("ring", 0)
            sources["unexplained"] = delta - sum(sources.values())
            require(sources["unexplained"] >= 0,
                    f"missing win credit at {bout['attempt']}/{visit['player']}")
            self.income.update(sources)
            if retained_win:
                self.retained_income.update(sources)
        elif outcome == "timeout":
            n["unsettled_spent"] += before - visit["after"]
        elif outcome == "loss":
            n["rollback_change" if bout["back"] else "reset_change"] += delta
        for r in visit["receipts"]:
            category = r["category"]
            if category == "repair_quote":
                n["repair_above_replacement"] += int(r["quote"] > r["replace"])
            elif r["paid"]:
                n["paid"] += 1
                self.spent[category] += r["price"]
                if retained:
                    self.kept[category] += r["price"]
                if r["price"] < 0:
                    self.credits[category] -= r["price"]
            else:
                self.declined[category] += 1
                n["max_gap"] = max(n["max_gap"], r["price"] - r["before"])
                if minimum == 0:
                    n["declined_while_fit"] += 1

    def result(self):
        n = self.n
        d = self.primary["win"] + self.primary["loss"]
        actual = self.primary["win"] / d if d else None
        expected = self.targets / d if d else None
        total = sum(self.spent.values())
        retained = sum(self.kept.values())
        retained_credit = sum(self.retained_income.values())
        return dict(**n, replay_share=(n["replayed_seconds"]/n["seconds"] if n["seconds"] else None),
                    cards=dict(self.cards), net_by_category=dict(self.spent), retained_by_category=dict(self.kept),
                    credit_by_source=dict(self.income), retained_credit_by_source=dict(self.retained_income),
                    retained_win_credit=retained_credit, reverted_win_credit=n["win_credit"]-retained_credit,
                    refund_by_category=dict(self.credits), net_spent=total, retained_spent=retained,
                    reverted_spent=total-retained-n.get("unsettled_spent",0), declined=sum(self.declined.values()),
                    declined_by_category=dict(self.declined),
                    shortage_rate=n["short"]/n["priced"] if n["priced"] else None,
                    burden=total/n["win_credit"] if n["win_credit"] else None,
                    first_regular=dict(decided=d, wins=self.primary["win"], timeout=self.primary["timeout"],
                                       win_rate=actual, target=expected,
                                       gap_pp=round(100*(actual-expected), 3) if d else None))


def wallet(v, previous):
    cash = integer(v["before"], "opening balance")
    require(previous is None or previous == cash, "wallet discontinuity")
    ordered = Counter()
    for r in v["receipts"]:
        require(isinstance(r["category"], str) and r["category"], "category")
        if r["category"] == "repair_quote":
            integer(r["quote"], "repair quote")
            integer(r["replace"], "replacement")
            continue
        price = integer(r["price"], "price", None)
        require(integer(r["before"], "receipt opening") == cash, "receipt discontinuity")
        require(r["paid"] is (price <= cash), "unexplained decline or overspend")
        if r["paid"]:
            cash -= price
            if r["category"] in {"supply","market"}:
                ordered[r["item"]] += 1
        require(integer(r["after"], "receipt closing") == cash, "charge mismatch")
    for item, count in ordered.items():
        require(v["kit"].get(item,0) >= count, "paid supply missing at gate")
    require(integer(v["after"], "departure") == cash, "visit total mismatch")
    return cash


def audit(track):
    require(not track.errors, "; ".join(track.errors[:2]))
    if track.progress and track.progress.get("event") == "error":
        raise ValueError(f"simulation stopped: {track.progress.get('detail','unknown')}")
    if not track.fights:
        require(not track.end or track.start > 0, "END without fights")
        pos = track.pending[0]["stage"] if track.pending else track.next_stage
        return dict(status="pending", inflight=len(track.pending), attempts=0,
                    next_stage=pos, saved_attempt=track.start, missing_prefix=track.start > 0)
    first = track.fights[0][0]
    budget_armour = first.get("budget_armour", False)
    require(type(budget_armour) is bool and
            (not budget_armour or (first.get("players") == 1 and "run_id" in first and not first.get("fixed"))),
            "invalid solo armour trial")
    pair_attempts = []
    if first.get("fixed") is True:
        require(all(b.get("fixed") is True for b, _ in track.fights), "mixed fixed and campaign")
        require(len(track.fights) == 1, "duplicate fixed fight")
        return dict(status="fixed", players=first["players"], attempts=1)
    size = integer(first["players"], "party size", 1)
    require(size <= 4, "party outside 1-4")
    midpoint = first.get("midpoint", False)
    require(type(midpoint) is bool and (not midpoint or size == 1), "invalid solo save trial")
    interval = 2 if midpoint else 4
    serial = track.start
    pos = track.first_stage
    previous = [None]*size
    opening = []
    visits = Counter()
    checkpoint = None
    partial = track.start > 0
    resets = 0
    run_ids = []
    changed = False
    elapsed_ms = 0
    terminal = None
    # A walk-in checkpoint retains purchases for its opening fight. Its win
    # credit is earned later, so a rollback must discard that credit too.
    segment = []
    wins = []
    retained_opening = []
    pre_dragon = []
    changes = []
    for b, rows in track.fights:
        serial += 1
        stage = integer(b["stage"], "stage", 1)
        require(not terminal, "combat after terminal outcome")
        require(b["attempt"] == serial and b["players"] == size and not b.get("fixed")
                and b.get("seed") == first.get("seed"), f"attempt {serial} identity")
        require(b.get("midpoint", False) is midpoint, f"checkpoint rule changed at {serial}")
        require(b.get("budget_armour", False) is budget_armour and (not budget_armour or "run_id" in b),
                f"armour policy changed at {serial}")
        require(stage <= 64 and (pos is None or pos == stage), f"stage skip at {serial}, expected {pos}, got {stage}")
        require(1 <= integer(b["bout"], "bout") <= 64, "invalid bout")
        require(isinstance(b.get("card"), str) and math.isfinite(b["seconds"]) and b["seconds"] >= 0, "bout metadata")
        require(len(rows) == len(b["seats"]) == len({s["id"] for s in b["seats"]}) == size, f"missing seat at {serial}")
        visit = integer(b["visit"], "visit", 1)
        require((partial and stage not in visits) or visit == visits[stage]+1, f"visit mismatch at {serial}")
        visits[stage] = visit
        cash = []
        for i, v in enumerate(rows):
            require(v["player"] == i+1 and all(v[k] == b[k] for k in ("attempt", "stage", "visit", "bout")),
                    f"seat or stage mismatch at {serial}")
            require(v.get("budget_armour", False) is budget_armour, f"armour visit mismatch at {serial}")
            cash.append(wallet(v, previous[i]))
            if budget_armour:
                require(type(v.get("unarmoured_on_arrival")) is bool, f"missing armour state at {serial}")
                orders = [(r.get("item"), r["paid"]) for r in v["receipts"] if r["category"] == "armour"]
                if ("skullPlate", True) in orders:
                    require(visit > 1 and stage > 1 and stage % interval == 1 and v.get("ranged") is False
                            and v["unarmoured_on_arrival"] and v.get("armor") == ["skullPlate", "leatherJerkin"]
                            and orders == [("murmilloHelm", False), ("skullPlate", True), ("leatherJerkin", True)],
                            f"invalid budget armour purchase at {serial}")
                    pair_attempts.append(serial)
        if not opening:
            opening = [v["before"] for v in rows]
            retained_opening = opening.copy()
        if stage == 64:
            pre_dragon.append(dict(attempt=serial, balances=cash))
        segment.append(serial)
        if stage > 1 and stage % interval == 1:
            checkpoint = (stage, cash, len(segment), len(wins))
        outcome = b["result"]
        require(outcome in ("win", "loss", "timeout"), f"invalid result at {serial}: {b.get('detail','')}")
        if "run_id" in b:
            run_id = integer(b["run_id"], "run ID", 1)
            if run_ids:
                require((run_id != run_ids[-1]) == changed, "unexpected campaign change")
            if not run_ids or changed:
                run_ids.append(run_id)
        changed = outcome == "loss" and b["back"] == 0
        if "_progress" in b:
            progress = b["_progress"]
            elapsed_ms += integer(progress["elapsed_ms"], "elapsed time")
            event = "completed" if outcome == "win" and stage == 64 else outcome
            require((progress["attempt"], progress["stage"], progress["event"]) == (serial, stage, event),
                    "progress record mismatch")
            expected = (1 if stage == 64 else stage+1) if outcome == "win" else (max(1,b["back"]) if outcome == "loss" else stage)
            require(progress["next_stage"] == expected, "invalid reported next stage")
            require(partial or progress["resets"] == resets+int(changed), "reset count mismatch")
        if outcome == "timeout":
            require(not b.get("accounts"), "timeout credited")
            terminal, pos = "timeout", stage
            segment.pop()
            previous = [v["before"] for v in rows]
            continue
        require(len(b["accounts"]) == size, f"missing settlement at {serial}")
        purse = b.get("purse",{})
        if purse:
            shared = sum(integer(purse[k],k) for k in PURSE_FIELDS)
            each = integer(purse["each"], "each")
            require(shared + integer(purse.get("ring",0),"ring") == each, "purse breakdown mismatch")
            require(outcome == "win" and b.get("pay",each) == each, "purse payout mismatch")
        for i, a in enumerate(b["accounts"]):
            end = integer(a["after"], "settled balance")
            delta = integer(a["delta"], "settlement delta", None)
            require(a["player"] == i+1 and a["before"] == cash[i] and cash[i]+delta == end,
                    f"wallet mismatch at {serial}/{i+1}")
            previous[i] = end
        if outcome == "win":
            wins.append(serial)
            terminal = "completed" if stage == 64 else None
            pos = None if terminal else stage+1
            continue
        back = integer(b["back"], "restore point")
        require(back == (1 + (stage-1)//interval*interval if stage > interval else 0), f"wrong checkpoint at {serial}")
        changes.append(dict(attempt=serial, stage=stage, back=back, before=cash, after=previous.copy(),
                            change=[v-w for v,w in zip(previous,cash)]))
        if back:
            if not checkpoint:
                require(partial, "no recorded checkpoint")
                # A suffix can first roll back to an unseen checkpoint.
                # Only its restored balances are available as a new baseline.
                segment.clear()
                wins.clear()
                retained_opening = previous.copy()
            else:
                require(checkpoint[:2] == (back, previous), f"checkpoint wallet leak at {serial}")
                del segment[checkpoint[2]:]
                del wins[checkpoint[3]:]
            pos = back
        else:
            segment.clear()
            wins.clear()
            retained_opening = previous.copy()
            checkpoint = None
            resets += 1
            pos = 1
    kept = set(segment)
    retained_wins = set(wins)
    if not partial:
        expected_wins = 64 if terminal == "completed" else pos - 1
        kept_stages = [b["stage"] for b, _ in track.fights if b["attempt"] in retained_wins]
        require(kept_stages == list(range(1,expected_wins+1)), "retained victories skip a stage")
    end = track.end
    if end:
        require(end.get("budget_armour", False) is budget_armour, "armour policy mismatch at END")
        require(not track.pending and (end["bouts"],end["stage"],end["players"]) == (serial,stage,size), "END mismatch")
        allowed = {terminal} if terminal else ({"reset","limit"} if outcome == "loss" and not b["back"] else {"limit"})
        require(end["reason"] in allowed, "unverified ending")
    if track.pending:
        require(len(track.pending) <= size and not terminal, "invalid unfinished attempt")
        for i, v in enumerate(track.pending):
            require(v.get("budget_armour", False) is budget_armour, "pending armour policy mismatch")
            require(v["attempt"] == serial+1 and v["stage"] == pos and v["player"] == i+1, "invalid pending visit")
    metrics = Metrics()
    seats = [Metrics() for _ in range(size)]
    chapters = defaultdict(Metrics)
    stages = defaultdict(Metrics)
    for b, rows in track.fights:
        groups = (metrics, chapters[(b["stage"]-1)//8+1], stages[b["stage"]])
        retained_win = b["attempt"] in retained_wins
        for group in groups:
            group.bout(b, retained_win)
        for i, v in enumerate(rows):
            seats[i].bout(b, retained_win)
            delta = b["accounts"][i]["delta"] if b["result"] != "timeout" else 0
            for group in (*groups, seats[i]):
                group.participant(v, b, delta, b["attempt"] in kept, retained_win)
    balances = []
    for i, seat in enumerate(seats):
        n = seat.n
        paid = sum(seat.spent.values()) - n["unsettled_spent"]
        require(opening[i]-paid+n["win_credit"]+n["rollback_change"]+n["reset_change"] == previous[i],
                f"balance drift for seat {i+1}")
        require(retained_opening[i]+sum(seat.retained_income.values())-sum(seat.kept.values()) == previous[i],
                f"retained balance drift for seat {i+1}")
        balances.append(dict(player=i+1, opening=opening[i], retained_opening=retained_opening[i],
                             closing=previous[i], **seat.result()))
    complete = bool(end and end["reason"] == "completed" and not partial and len(visits) == 64)
    policy = dict(budget_armour=True, budget_armour_attempts=pair_attempts) if budget_armour else {}
    return dict(status="complete" if complete else "partial", ending=end["reason"] if end else "active", **policy,
                players=size, checkpoint_interval=interval, resumed=track.resumes, missing_prefix=partial, discarded=track.discarded,
                last_attempt=serial, last_stage=stage, next_stage=pos, reached=max(visits), positions=len(visits),
                real_starts=len(run_ids) if run_ids else 1 + sum(1 for c in changes if c["back"] == 0 and c["attempt"] < serial),
                campaign_ids=run_ids, measured_wall_ms=elapsed_ms or None, pre_dragon=pre_dragon,
                retained_win_attempts=wins, retained_purchase_attempts=segment,
                inflight=len(track.pending), changes=changes, seats=balances, **metrics.result(),
                chapters={k:v.result() for k,v in chapters.items()}, stages={k:v.result() for k,v in stages.items()})


def summarize(tracks, diagnostics=None):
    result = {"runs": {}, "by_size": {}, "diagnostics": diagnostics or []}
    counts = Counter({k:0 for k in ("complete","partial","invalid","fixed","pending","skipped")})
    for name, track in tracks.items():
        try:
            row = audit(track)
        except (ValueError, KeyError, TypeError, IndexError, AttributeError) as err:
            row = dict(status="invalid", error=str(err), excluded_bouts=len(track.fights))
        result["runs"][name] = row
        counts[row["status"]] += 1
    for size in range(1,5):
        runs = [r for r in result["runs"].values() if r.get("players")==size and r["status"] in ("complete","partial")]
        totals = Counter()
        keys = ("attempts","win","loss","timeout","resets","rollbacks","paid","net_spent","retained_spent",
                "declined","win_credit","retained_wins","retained_win_credit","reverted_win_credit",
                "priced","short","blocked","unknown_minimum")
        for key in keys:
            totals[key] = sum(r.get(key,0) for r in runs)
        for key in ("credit_by_source", "retained_credit_by_source"):
            totals[key] = {k:sum(r[key][k] for r in runs) for k in CREDIT_FIELDS}
        first = [r["first_regular"] for r in runs if r["first_regular"]["decided"]]
        decided = sum(r["decided"] for r in first)
        wins = sum(r["wins"] for r in first)
        expected = sum(r["decided"]*r["target"] for r in first)
        result["by_size"][size] = dict(teams=len(runs), complete=sum(r["status"]=="complete" for r in runs),
                                        first_regular=dict(decided=decided,wins=wins,
                                                           win_rate=wins/decided if decided else None,
                                                           target=expected/decided if decided else None),
                                        reached=max((r["reached"] for r in runs), default=None),
                                        endings=dict(Counter(r["ending"] for r in runs)), **totals)
    result["counts"] = dict(counts)
    result["endings"] = dict(Counter(r["ending"] for r in result["runs"].values() if "ending" in r))
    return result


def read_lines(lines, tracks, diagnostics, label="log"):
    names = set()
    bad = []
    for n, line in enumerate(lines,1):
        if line.startswith(("SCRIPT ERROR:", "SHADER ERROR:", "ERROR:")):
            bad.append(f"{label}:{n} engine error")
        match = re.match(r"^JOURNEY_(VISIT|BOUT|END|PROGRESS) ",line)
        if not match:
            continue
        try:
            row = json.loads(line[match.end():])
            name = row["id"]
            require(isinstance(name, str) and name, "invalid identifier")
        except (ValueError, KeyError, TypeError):
            if not line.endswith("\n"):
                diagnostics.append(f"{label}:{n} incomplete trailing record")
            else:
                bad.append(f"{label}:{n} unreadable record")
            continue
        names.add(name)
        try:
            if not tracks[name].errors:
                tracks[name].add(match[1],row)
        except (ValueError, KeyError, TypeError) as err:
            tracks[name].errors.append(f"{label}:{n} {err}")
    if bad:
        diagnostics.extend(bad)
        for name in names:
            tracks[name].errors.extend(bad)


def read(paths):
    tracks = defaultdict(Track)
    diagnostics = []
    missing = set()
    for path in paths:
        path = Path(path)
        if path.is_dir():
            manifest = path/"manifest.json"
            if manifest.exists():
                planned = json.loads(manifest.read_text(encoding="utf-8"))["cases"]
                missing.update(r["id"] for r in planned)
            files = sorted(path.glob("*.log")) + sorted(f for f in path.glob("*.json") if f != manifest)
        else:
            files = [path]
        for f in files:
            with f.open(encoding="utf-8", errors="replace") as stream:
                if f.suffix != ".json":
                    read_lines(stream, tracks, diagnostics, f.name)
                    continue
                data = json.load(stream)
                if not isinstance(data,dict) or not {"case","visits","bouts","end"} <= data.keys():
                    continue
                name = data["case"]["id"]
                track = tracks[name]
                try:
                    visits = iter(data["visits"])
                    for b in data["bouts"]:
                        for _ in range(data["case"]["players"]):
                            v = next(visits)
                            require(v["id"] == b["id"] == name, "mixed journey files")
                            track.add("VISIT",v)
                        track.add("BOUT",b)
                    require(next(visits,None) is None, "extra visits")
                    track.add("END",data["end"])
                except (ValueError, StopIteration, KeyError, TypeError) as err:
                    track.errors.append(f"{f.name} malformed case {err}")
    output = summarize(tracks, diagnostics)
    output["skipped"] = sorted(missing - set(tracks))
    output["counts"]["skipped"] = len(output["skipped"])
    return output


def display(data):
    print(" ".join(f"{k}={v}" for k,v in data["counts"].items()))
    for name, run in data["runs"].items():
        if run["status"] not in ("complete","partial"):
            print(name,run["status"],run.get("error",""))
            continue
        p = run["first_regular"]
        ratio = (f"{p['win_rate']:.1%} vs {p['target']:.1%} target, n={p['decided']}"
                 if p["decided"] else "no decided regular first visits")
        print(f"{name} p{run['players']} {run['status']}/{run['ending']} "
              f"last={run['last_stage']} next={run['next_stage']} high={run['reached']} "
              f"attempts={run['attempts']} inflight_seats={run['inflight']} W/L={run.get('win',0)}/{run.get('loss',0)} "
              f"resets={run.get('resets',0)} restores={run.get('rollbacks',0)} "
              f"spent={run['net_spent']} retained={run['retained_spent']} "
              f"kept_wins={run['retained_wins']} kept_credit={run['retained_win_credit']} "
              f"short={run.get('short',0)}/{run.get('priced',0)} declined={run['declined']} {ratio}")
    for warning in data["diagnostics"]:
        print(warning)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="+", type=Path, help="ordered log segments or campaign_journey output folders")
    parser.add_argument("--json", action="store_true", help="include each wallet, chapter and team position")
    args = parser.parse_args()
    try:
        data = read(args.paths)
    except (OSError, KeyError, TypeError, ValueError) as err:
        parser.error(str(err))
    if args.json:
        print(json.dumps(data, allow_nan=False))
    else:
        display(data)
    return int(bool(data["counts"]["invalid"] or not data["runs"] or
                    any("incomplete trailing" not in d for d in data["diagnostics"])))


if __name__ == "__main__":
    raise SystemExit(main())
