#!/usr/bin/env python3
"""Compare matched campaign_agent --critic logs or CSVs. Incomplete runs are descriptive only."""
import argparse
import csv
import itertools
import json
from pathlib import Path
import sys

if __package__:
    from .campaign_agent import MARK, PILOTS
else:
    from campaign_agent import MARK, PILOTS

STYLES = PILOTS[:4]
BOUTS = (4, 8, 43)
SEEDS = 20


def records(path):
    with path.open(encoding="utf8", newline="") as source:
        if path.suffix.lower() == ".csv":
            for row in csv.DictReader(source):
                for key in ("actors", "rises", "falls", "arrivals"):
                    row[key] = json.loads(row[key])
                yield row
        else:
            for line in source:
                if "SCRIPT ERROR:" in line or line.startswith("ERROR:"):
                    raise ValueError(f"Engine error in {path}: {line.strip()}")
                if line.startswith(MARK):
                    yield json.loads(line[len(MARK):])


def load(paths, expected):
    rows = {}
    for path in paths:
        for row in records(path):
            key = (int(row["seed"]), int(row["bout"]), row["pilot"])
            if key in rows or key not in expected or row["rules"] != "evolution":
                raise ValueError(f"Unexpected or repeated Evolution row {key} in {path}")
            if row["result"] not in ("win", "loss", "timeout") or int(row["limit"]) != 150:
                raise ValueError(f"Expected a resolved fight or a 150-second cap at {key}")
            if not row.get("actors") or "falls" not in row or str(row.get("shove_chain")) not in ("True", "False"):
                raise ValueError(f"Missing pressure observations at {key}. Use --critic on both builds")
            rows[key] = row
    return rows


def cyclops(row):
    return any(a.get("boss_key") == "cyclops" or a["name"] == "The Cyclops" for a in row["actors"])


def ratio(n, d):
    return n / d if d else None


def summary(rows):
    n = len(rows)
    actors = [a for r in rows for a in r["actors"] if a.get("boss_key") == "cyclops" or a["name"] == "The Cyclops"]
    rises = sum(t["outcome"] == "stand" for r in rows for t in r["rises"])
    windows = sum(int(r["actionable_windows"]) for r in rows)
    chains = sum(str(r["shove_chain"]).lower() == "true" for r in rows)
    wins = sum(r["result"] == "win" for r in rows)
    caps = sum(r["result"] == "timeout" for r in rows)
    return dict(fights=n, wins=wins, losses=n - wins - caps, caps=caps, chains=chains,
                rises=rises, windows=windows, chain_rate=ratio(chains, n), window_rate=ratio(windows, rises),
                win_rate=ratio(wins, n), cap_rate=ratio(caps, n),
                idle_share=ratio(sum(a["inactive_s"] for a in actors), sum(a["near_s"] for a in actors)))


def compare(before, after):
    common = [k for k in before if k in after]
    if common != [k for k in after if k in before]:
        raise ValueError("Run order changed between builds")
    for k in common:
        a, b = before[k], after[k]
        if int(a["stage"]) != int(b["stage"]) or a["arena"] != b["arena"] or cyclops(a) != cyclops(b):
            raise ValueError(f"Unmatched stage, arena or boss at {k}")
    pairs = [k for k in common if cyclops(before[k])]
    by_style = {}
    for style in ("all", *STYLES):
        keys = [k for k in pairs if style == "all" or k[2] == style]
        by_style[style] = dict(before=summary([before[k] for k in keys]), after=summary([after[k] for k in keys]))
    return by_style


def evaluate(before, after, expected):
    base = summary([r for r in before.values() if cyclops(r)])
    full = before.keys() == expected
    same_roster = all(sum(cyclops(before[seed, b, p]) for b in (4, 8)) == 1
                      for seed, bout, p in expected if bout == 4) if full else False
    complete = full and same_roster and base["fights"] == SEEDS * len(STYLES)
    eligible = complete and base["chain_rate"] >= .20
    report = dict(expected=len(expected), before_rows=len(before), after_rows=len(after),
                  baseline_cyclops=base, trial_eligible=eligible if complete else None)
    for tag, rows in (("before", before), ("after", after)):
        group = [r for k, r in rows.items() if k[1] == 43]
        report[tag + "_43"] = dict(fights=len(group),
            losses_before_12s=sum(r["result"] == "loss" and float(r["seconds"]) < 12 for r in group),
            remote_over_2s=sum(float(r["longest_remote_front_s"]) > 2 for r in group),
            review_early_entry=sum(bool(r["arrivals"]) and r["arrivals"][0] < 11.99 for r in group))
    if not after:
        return report
    paired = report["paired_cyclops"] = compare(before, after)
    old, new = paired["all"]["before"], paired["all"]["after"]
    if not eligible or after.keys() != expected or any(
            s[k] is None for s in (old, new) for k in ("window_rate", "idle_share")):
        report["meets_numeric_gates"] = None
        return report
    reduction = 1 - new["chains"] / old["chains"]
    deltas = [paired[p]["after"]["chain_rate"] - paired[p]["before"]["chain_rate"] for p in STYLES]
    report["relative_chain_reduction"] = reduction
    report["review_win_shift"] = 10 * abs(new["wins"] - old["wins"]) > old["fights"]
    report["repeat_20_seeds"] = min(deltas) < 0 < max(deltas)
    report["meets_numeric_gates"] = (
        5 * new["chains"] <= 4 * old["chains"] and new["window_rate"] > old["window_rate"]
        and new["idle_share"] - old["idle_share"] <= .05 + 1e-12
        and 20 * (new["caps"] - old["caps"]) <= old["fights"])
    return report


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--before", nargs="+", type=Path, required=True)
    p.add_argument("--after", nargs="+", type=Path)
    p.add_argument("--first-seed", type=int, default=1)
    args = p.parse_args()
    seeds = range(args.first_seed, args.first_seed + SEEDS)
    expected = set(itertools.product(seeds, BOUTS, STYLES))
    report = evaluate(load(args.before, expected), load(args.after or [], expected), expected)
    print(json.dumps(report, indent=2, allow_nan=False))


if __name__ == "__main__":
    try:
        main()
    except (KeyError, TypeError, ValueError, OSError) as exc:
        sys.exit(f"Invalid campaign data: {exc}")
