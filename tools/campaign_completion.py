#!/usr/bin/env python3
"""Measure completion in one study arm from campaign_progress.py --json reports.

Pass one audit per independent seed, keeping builds and pilot policies separate.
Bounds use all starts. Wilson 95% intervals describe known outcomes only and
cannot correct for unfinished campaigns. Simulated seconds include observed
timeouts, but timeouts and in-flight attempts never consume a decision.
Resumes discard speculative records. Review their original logs separately.
"""
import argparse
import json
import math
from collections import defaultdict
from pathlib import Path

BUDGETS = (80, 120, 160, 240)


def wilson(wins, n):
    if not n:
        return None
    z = 1.959963984540054
    p = wins / n
    center = wins + z*z / 2
    radius = z * math.sqrt(wins * (1-p) + z*z / 4)
    return [max(0., (center-radius)/(n+z*z)), min(1., (center+radius)/(n+z*z))]


def start(name, run):
    complete = run["status"] == "complete"
    if run["status"] not in ("complete", "partial") or run["missing_prefix"] is not False:
        raise ValueError(f"{name} needs a continuous audit from attempt 1")
    ids = run["campaign_ids"]
    players = run["players"]
    if (type(players) is not int or not 1 <= players <= 4 or not isinstance(ids, list)
            or not ids or type(ids[0]) is not int or ids[0] <= 0):
        raise ValueError(f"{name} lacks a valid starting campaign identity")
    wins, losses, timeouts, resets = (run.get(k, 0) for k in ("win", "loss", "timeout", "resets"))
    seconds = run["seconds"]
    if (any(type(n) is not int or n < 0 for n in (wins, losses, timeouts, resets))
            or resets > losses or timeouts > 1 or wins + losses + timeouts != run["attempts"]
            or run["attempts"] != run["last_attempt"] or type(seconds) not in (float, int)
            or not math.isfinite(seconds) or seconds < 0):
        raise ValueError(f"{name} has inconsistent attempts or timing")
    if complete:
        if (run["ending"] != "completed" or timeouts or wins < 64 or run["positions"] != 64
                or run["last_stage"] != 64 or run["retained_wins"] != 64 or run["next_stage"] is not None):
            raise ValueError(f"{name} lacks a verified finish")
    elif run["ending"] not in ("limit", "active", "timeout", "reset"):
        raise ValueError(f"{name} has an invalid partial ending")
    return dict(name=name, players=players, initial_id=ids[0], complete=complete, decisions=wins+losses,
                seconds=seconds, resets=resets, timeouts=timeouts,
                discarded_on_resume=run.get("discarded", 0),
                pending_end=not complete and run["next_stage"] is None)


def measure(starts, budget):
    finished = [r for r in starts if r["complete"] and r["decisions"] <= budget]
    # A final stage win with a missing END exactly at the boundary is still unverified.
    unknown = sum(not r["complete"] and (r["decisions"] < budget or
                  (r["pending_end"] and r["decisions"] == budget)) for r in starts)
    count, n = len(finished), len(starts)
    known = n - unknown
    after_reset = sum(r["resets"] > 0 for r in finished)
    return dict(budget=budget, starts=n, finished=count, without_reset=count-after_reset,
                after_reset=after_reset, missed=known-count, unknown=unknown, known=known,
                bounds=[count/n, (count+unknown)/n], wilson95_known=wilson(count, known),
                small_sample=known < 24)


def summarize(reports):
    groups = defaultdict(list)
    seen = set()
    policies = {}
    for audit in reports:
        if audit["diagnostics"] or not audit["runs"] or audit["counts"].get("skipped", 0):
            raise ValueError("provide nonempty audits without diagnostics or skipped cases")
        for name, run in audit["runs"].items():
            team = start(name, run)
            # Series labels such as full-p3 are reused across independent seeds.
            key = team["players"], team["initial_id"]
            if key in seen:
                raise ValueError(f"repeated campaign start {key}, compare study arms separately")
            policy = (run.get("checkpoint_interval", 4), run.get("budget_armour", False),
                      tuple(s["opening"] for s in run.get("seats", [])))
            if policies.setdefault(key[0], policy) != policy:
                raise ValueError(f"mixed checkpoints, armour policies or starting funds for {key[0]} players")
            seen.add(key)
            groups[key[0]].append(team)
    return {p: dict(starts=teams, budgets=[measure(teams, k) for k in BUDGETS])
            for p, teams in sorted(groups.items())}


def display(groups):
    def interval(pair):
        return "n/a" if pair is None else f"{pair[0]:.1%}–{pair[1]:.1%}"
    print("Players  Decisions  Finished/starts  After reset  Unknown  Bounds  Wilson 95% (known only)")
    for players, group in groups.items():
        for r in group["budgets"]:
            print(f"{players}  {r['budget']}  {r['finished']}/{r['starts']}  {r['after_reset']}  "
                  f"{r['unknown']}  {interval(r['bounds'])}  {interval(r['wilson95_known'])}"
                  + ("  small sample, target unverified" if r["small_sample"] else ""))
        for team in group["starts"]:
            print(f"  {team['name']}  {team['initial_id']}  {'complete' if team['complete'] else 'partial'}  "
                  f"{team['decisions']} decisions  {team['seconds']:.2f}s  {team['timeouts']} timeouts  "
                  f"{team['discarded_on_resume']} discarded on resume")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("audits", type=Path, nargs="+")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    try:
        groups = summarize(json.loads(path.read_text(encoding="utf-8-sig")) for path in args.audits)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, OverflowError) as exc:
        parser.error(str(exc))
    if args.json:
        print(json.dumps(groups, allow_nan=False))
    else:
        display(groups)


if __name__ == "__main__":
    main()
