#!/usr/bin/env python3
"""Measure replay time in complete Legionary journeys and compare extra checkpoints.

Provide one CSV with id, players, attempt, stage, result and seconds per team
fight. Order each journey chronologically from attempt 1 to its first stage 64
win. Stage is the campaign position, even when a different encounter was chosen.
The projections filter logged fights only. They freeze all later outcomes,
times and purchases despite potential changes to gear, wounds and tactics.
"""
import argparse
import csv
import json
import math
from collections import Counter, defaultdict

from campaign_balance import DECIDED, SIZES, STAGES, read_csv


def measure(fights, saves=()):
    """After a midpoint win, omit later fights at either of its first two positions."""
    cleared = set()
    kept, replay, removed = [], [], []
    losses = 0
    for stage, result, seconds in fights:
        midpoint = (stage - 1) // 4 * 4 + 2
        if stage <= midpoint and midpoint in saves and midpoint in cleared:
            removed.append(seconds)
            continue
        kept.append(seconds)
        # Retrying an initial loss is not replaying a cleared stage.
        if stage in cleared:
            replay.append(seconds)
        if result == "win":
            cleared.add(stage)
        else:
            losses += 1
    total, repeated = math.fsum(kept), math.fsum(replay)
    return dict(attempts=len(kept), losses=losses, seconds=total,
                replay_seconds=repeated, replay_share=repeated / total if total else None,
                omitted_attempts=len(removed), omitted_seconds=math.fsum(removed))


def analyse(path):
    runs, sizes, visits = defaultdict(list), {}, Counter()
    expected = defaultdict(lambda: 1)
    for row in read_csv(path, "id players attempt stage result seconds"):
        run, result = row["id"], row["result"]
        players, stage, attempt = (int(row[k]) for k in ("players", "stage", "attempt"))
        seconds = float(row["seconds"])
        visits[run, stage] += 1
        start = (stage - 1) // 4 * 4 + 1
        back = start if result == "loss" and start > 1 else 0
        if (players not in SIZES or sizes.setdefault(run, players) != players
                or stage not in STAGES or stage != expected[run]
                or attempt != len(runs[run]) + 1 or result not in DECIDED
                or not math.isfinite(seconds) or seconds < 0
                or ("visit" in row and int(row["visit"]) != visits[run, stage])
                or ("back" in row and int(row["back"]) != back)):
            raise ValueError(f"invalid Legionary journey {run} at attempt {attempt}")
        runs[run].append((stage, result, seconds))
        expected[run] = stage + 1 if result == "win" else start
    if not runs:
        raise ValueError("empty journey CSV")
    report = {}
    for run, fights in runs.items():
        if expected[run] != 65:
            raise ValueError(f"incomplete journey {run}")
        report[run] = dict(players=sizes[run], observed=measure(fights),
                           after_38_and_58=measure(fights, (38, 58)),
                           every_two_stages=measure(fights, range(2, 65, 4)))
    return dict(caveat="Log filtering only. Later fights and spending are held fixed. "
                       "No additional campaigns were simulated.", runs=report)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv")
    args = parser.parse_args()
    try:
        print(json.dumps(analyse(args.csv), indent=2, allow_nan=False))
    except (ValueError, OSError, csv.Error, OverflowError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
