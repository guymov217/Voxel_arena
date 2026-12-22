#!/usr/bin/env python3
"""Compare ordered fixed campaign_lineup logs. Pass --expected N to detect a shared missing tail."""
import argparse
import csv
import json
import math
from pathlib import Path
import re
import statistics
import sys


def check(ok, message):
    if not ok:
        raise ValueError(message)


def number(row, key):
    n = row[key]
    check(type(n) in (int, float) and math.isfinite(n) and n >= 0, f"invalid {key}")
    return n


def bout(row, seats, end):
    stage, players, bows, seed = (row[k] for k in ("stage", "players", "bows", "seed"))
    check(all(type(n) is int for n in (stage, players, bows, seed)) and
          (stage == 24 or 33 <= stage <= 64) and 1 <= players <= 4 and 0 <= bows <= players and seed > 0,
          "invalid fixed lineup")
    key = f"fixed-{stage}-{players}-{bows}-{seed}"
    check(row["id"] == key and row["fixed"] is True and row["bout"] == stage
          and type(row["sample_head"]) is bool, f"wrong case or aim mode for {key}")
    check(row["result"] in ("win", "loss") and number(row, "seconds") > 0, f"unresolved bout {key}")
    check(end["id"] == key and end["players"] == players and end["stage"] == stage
          and end["bouts"] == 1 and end["reason"] == "fixed", f"bad JOURNEY_END for {key}")
    check(len(seats) == len(row["seats"]) == players, f"missing or extra seats for {key}")
    taken = damage = drop = 0.0
    for i, (kit, actor) in enumerate(zip(seats, row["seats"]), 1):
        check(kit["id"] == key and kit["seat"] == actor["id"] == i and
              re.fullmatch("[0-9a-f]{64}", kit["fingerprint"]), f"wrong seat {i} for {key}")
        taken += number(actor, "taken")
        damage += number(actor, "damage")
        loss = number(actor, "start_blood") - number(actor, "min_blood")
        check(loss >= 0, f"invalid blood range for {key}")
        drop += loss
    # The ID includes stage, party size, bow count and seed. Preserve both run and seat order.
    delay = row.get("mark_delay_ticks", 0)
    check(type(delay) is int and 0 <= delay <= 120, f"invalid mark delay for {key}")
    signature = key, row["sample_head"], row.get("arena"), seats, delay
    return signature, dict(id=key, stage=stage, players=players, bows=bows, seed=seed,
                           result=row["result"], seconds=row["seconds"], taken=taken, damage=damage,
                           blood_drop=drop, matching_seats=len(seats))


def read(path):
    version, signatures, rows, seen = None, [], [], set()
    seats, row = [], None
    with path.open(encoding="utf-8-sig") as source:
        for line_no, line in enumerate(source, 1):
            try:
                line = line.strip()
                check("ERROR:" not in line and "FATAL:" not in line, line)
                if line.startswith("Godot Engine v"):
                    check(not version and re.match(r"Godot Engine v\d", line), "repeated or invalid engine banner")
                    version = line.split()[2]
                    continue
                if not line.startswith(("LINEUP_", "JOURNEY_")):
                    continue
                tag, _, payload = line.partition(" ")
                data = json.loads(payload)
                check(version and isinstance(data, dict), "missing engine banner or invalid record")
                if tag == "LINEUP_SEAT" and row is None:
                    seats.append(data)
                elif tag == "JOURNEY_BOSS" and seats and row is None:
                    check(data["id"] == seats[0]["id"] and data["result"] in ("win", "loss"), "bad boss trace")
                elif tag == "JOURNEY_BOUT" and seats and row is None:
                    row = data
                elif tag == "JOURNEY_END" and row is not None:
                    sig, result = bout(row, seats, data)
                    check(result["id"] not in seen, "duplicate case")
                    check(not signatures or (sig[1], sig[4]) == (signatures[0][1], signatures[0][4]), "mixed aim modes")
                    seen.add(result["id"])
                    signatures.append(sig)
                    rows.append(result)
                    seats, row = [], None
                else:
                    raise ValueError(f"unexpected {tag}")
            except (KeyError, TypeError, ValueError, OverflowError) as exc:
                raise ValueError(f"{path}:{line_no}: {exc}") from exc
    check(rows and not seats and row is None, f"{path}: empty or partial run")
    return (version, signatures), rows


def compare(paths, expected=None):
    check(len(paths) >= 2, "provide two or more build logs")
    builds = []
    for path in paths:
        signature, rows = read(path)
        check(expected is None or len(rows) == expected, f"{path}: expected {expected} cases, got {len(rows)}")
        if not builds:
            reference = signature
        check(signature == reference, f"{path}: Godot version, case order, aim mode or seats differ")
        builds.append(rows)
    return builds


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected", type=int, help="required number of cases per build")
    parser.add_argument("logs", type=Path, nargs="+")
    args = parser.parse_args(argv)
    try:
        builds = compare(args.logs, args.expected)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    writer = csv.DictWriter(sys.stdout, fieldnames=["build", *builds[0][0]], lineterminator="\n")
    writer.writeheader()
    for i, rows in enumerate(builds):
        writer.writerows(dict(build=i, **r) for r in rows)
        wins = sum(r["result"] == "win" for r in rows)
        median = statistics.median(r["seconds"] for r in rows)
        print(f"build {i}  wins {wins}/{len(rows)}  median {median:.2f}s  seats {sum(r['matching_seats'] for r in rows)}",
              file=sys.stderr)


if __name__ == "__main__":
    main()
