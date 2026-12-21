#!/usr/bin/env python3
"""Run or validate a matrix of campaign bouts. See campaign_agent.md."""
import argparse
import csv
import itertools
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PILOTS = ("novice", "aggressive", "guard", "fast", "standard")
RULES = ("classic", "evolution")
MARK = "CAMPAIGN_AGENT "


def run(args, bouts):
    if not (ROOT / ".godot/global_script_class_cache.cfg").is_file():
        raise ValueError("Import the project first with godot --headless --import")
    with tempfile.TemporaryDirectory() as tmp, args.run.open("x", encoding="utf8") as log:
        env = dict(os.environ, VA_COMBAT_CRITIC="1" if args.critic else "0", SEEDS=str(args.seeds), FIRST_SEED=str(args.first_seed),
                   PILOTS=",".join(args.pilots), RULES=",".join(args.rules),
                   BOUTS=",".join(map(str, bouts)), LIMIT_SECONDS=str(args.seconds))
        for name in ("COURT", "VA_EVOLUTION_OFF", "VA_MODEL_ART"):
            env.pop(name, None)
        if args.court:
            env["COURT"] = args.court
        for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            env[key] = str(Path(tmp) / key)
        command = [args.godot, "--headless", "--fixed-fps", "120", "--path", str(ROOT),
                   "--", "--probe", "campaign_agent"]
        with subprocess.Popen(command, env=env, cwd=ROOT, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, encoding="utf8", errors="replace") as proc:
            try:
                for line in proc.stdout:
                    log.write(line)
                    if line.startswith(MARK):
                        log.flush()
                        print(line.rstrip(), file=sys.stderr)
                    if "SCRIPT ERROR:" in line or line.startswith("ERROR:"):
                        # Godot prints the responsible script and line on the next line.
                        source = next(proc.stdout, "")
                        log.write(source)
                        raise ValueError(f"{line.strip()} {source.strip()} (see {args.run})")
            finally:
                if proc.poll() is None and sys.exc_info()[0] is not None:
                    proc.terminate()
            if proc.wait():
                raise ValueError(f"Godot exited with {proc.returncode} (see {args.run})")


def read(path, expected, seconds, court):
    rows = []
    with path.open(encoding="utf8") as stream:
        for line in stream:
            if "SCRIPT ERROR:" in line or line.startswith("ERROR:"):
                raise ValueError(f"Engine error in {path}: {line.strip()}")
            if not line.startswith(MARK):
                continue
            row = json.loads(line[len(MARK):])
            key = (row["seed"], row["bout"], row["pilot"], row["rules"])
            if key != next(expected, None) or row["limit"] != seconds or (court and row["arena"] != court):
                raise ValueError(f"Unexpected order, time limit or court at {key}")
            if row["result"] not in ("win", "loss", "timeout"):
                raise ValueError(f"Unresolved result at {key}")
            if "incoming" in row:
                groups = row["incoming"]
                if sum(len(g["contacts"]) for g in groups) != row["taken"]:
                    raise ValueError(f"Missing or duplicated incoming contacts at {key}")
                if any(len(g["contacts"]) != 1 and not g["verified_release"] for g in groups):
                    raise ValueError(f"Contacts grouped without a verified strike at {key}")
            rows.append(row)
    missing = next(expected, None)
    if missing:
        raise ValueError(f"Incomplete matrix. First missing row is {missing}")
    return rows


def main():
    p = argparse.ArgumentParser(description=__doc__)
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--run", type=Path)
    mode.add_argument("--read", type=Path)
    p.add_argument("--csv", type=Path)
    p.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    p.add_argument("--pilots", choices=PILOTS, nargs="+", default=PILOTS[:-1])
    p.add_argument("--rules", choices=RULES, nargs="+", default=RULES)
    p.add_argument("--bouts", default="29,37,43", help="bosses, or comma-separated encounter ids")
    p.add_argument("--first-seed", type=int, default=1)
    p.add_argument("--seeds", type=int, default=1)
    p.add_argument("--seconds", type=int, default=150)
    p.add_argument("--court")
    p.add_argument("--critic", action="store_true", help="record actions, disarmament and long pauses per enemy")
    a = p.parse_args()
    bouts = list(range(4, 65, 4)) if a.bouts == "bosses" else list(map(int, a.bouts.split(",")))
    if not all(1 <= bout <= 64 for bout in bouts) or min(a.first_seed, a.seeds, a.seconds) <= 0:
        p.error("Choose bouts 1..64 and positive seed counts, seeds, and seconds")
    if any(len(set(items)) != len(items) for items in [bouts, a.pilots, a.rules]):
        p.error("Each axis must have unique entries")
    if a.run:
        run(a, bouts)
    seeds = range(a.first_seed, a.first_seed + a.seeds)
    records = read(a.run or a.read, itertools.product(seeds, bouts, a.pilots, a.rules), a.seconds, a.court)
    print("bout pilot rules wins losses capped median_observed_s max_down_s")
    for bout, pilot, rules in itertools.product(bouts, a.pilots, a.rules):
        group = [r for r in records if (r["bout"], r["pilot"], r["rules"]) == (bout, pilot, rules)]
        counts = [sum(r["result"] == result for r in group) for result in ("win", "loss", "timeout")]
        print(bout, pilot, rules, *counts, round(median(r["seconds"] for r in group), 2),
              max(r["longest_down"] for r in group))
    if a.critic:
        print("bout seed pilot rules result death defeat vitality_left vitality_lost contacts weapon_contacts verified_hits ungrouped sources")
        for r in records:
            groups = r.get("incoming")
            verified = sum(g["verified_release"] for g in groups) if groups is not None else "-"
            ungrouped = len(groups) - verified if groups is not None else r["taken"]
            print(r["bout"], r["seed"], r["pilot"], r["rules"], r["result"], r.get("death_cause", r.get("cause")) or "-",
                  r.get("defeat_cause") or "-", r.get("player_vitality", "-"), r.get("vitality_lost", "-"), r["taken"], r.get("weapon_contacts", "-"),
                  verified, ungrouped, ",".join(r.get("damage_source", [])) or "-")
        print("bout seed pilot rules bot close_s longest_pause_s unarmed_close_s unarmed_pause_s actions")
        for r in records:
            for actor in r.get("actors", []):
                print(r["bout"], r["seed"], r["pilot"], r["rules"], actor["name"], actor["near_s"],
                      actor["longest_s"], actor["unarmed_s"], actor["unarmed_max_s"], actor["actions"])
            for flag in r.get("review", []):
                print("REVIEW", r["bout"], r["seed"], r["pilot"], r["rules"], flag)
    if a.csv:
        with a.csv.open("x", newline="", encoding="utf8") as output:
            writer = csv.DictWriter(output, sorted(set().union(*(r.keys() for r in records))))
            writer.writeheader()
            for r in records:
                writer.writerow({k: json.dumps(v) if isinstance(v, (list, dict)) else v for k, v in r.items()})


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError) as exc:
        sys.exit(str(exc))
