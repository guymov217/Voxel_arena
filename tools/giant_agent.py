#!/usr/bin/env python3
"""Run the Godot giant probe or compare its saved logs. See giant_agent.md."""
import argparse
import csv
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FOES = ("cyclops", "giant", "troll", "minotaur", "titan", "talos")
MARK = "GIANT_AGENT "
OVERRIDE = "[threading]\nworker_pool/max_threads=1\n"


def run(args):
    # Match run_tests.sh. Leave any existing local overrides unchanged.
    cfg = ROOT / "override.cfg"
    created = False
    if not (ROOT / ".godot/global_script_class_cache.cfg").is_file():
        raise ValueError("Import the project first with godot --headless --import")
    try:
        if cfg.exists():
            if cfg.read_text().strip() != OVERRIDE.strip():
                print("Using existing override.cfg. Check the worker count before comparing.", file=sys.stderr)
        else:
            with cfg.open("x") as stream:
                stream.write(OVERRIDE)
            created = True
        with tempfile.TemporaryDirectory() as tmp, args.run.open("x", encoding="utf8") as out:
            env = dict(os.environ, FIRST_SEED=str(args.first_seed), SEEDS=str(args.seeds), FOES=",".join(args.foes))
            env["GIANT_RECOVERY"] = "1" if args.recovery else "0"
            for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
                env[key] = str(Path(tmp) / key)
            cmd = [args.godot, "--headless", "--fixed-fps", "120", "--path", str(ROOT),
                   "--", "--probe", "giant_agent"]
            # Save a complete diagnostic log, and show progress without the engine backtraces.
            with subprocess.Popen(cmd, env=env, cwd=ROOT, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, encoding="utf8", errors="replace") as proc:
                try:
                    for line in proc.stdout:
                        out.write(line)
                        if line.startswith(MARK):
                            out.flush()
                            print(line.rstrip(), file=sys.stderr)
                        if "SCRIPT ERROR:" in line:
                            raise ValueError(f"{line.strip()} (see {args.run})")
                finally:
                    if proc.poll() is None and sys.exc_info()[0] is not None:
                        proc.terminate()
                if proc.wait():
                    raise ValueError(f"Godot exited with {proc.returncode} (see {args.run})")
    finally:
        if created and cfg.is_file() and cfg.read_text() == OVERRIDE:
            cfg.unlink()


def load(path, expected):
    rows = {}
    with path.open(encoding="utf8", errors="replace") as stream:
        for line in stream:
            if "SCRIPT ERROR:" in line:
                raise ValueError(f"{path} contains a script error")
            if not line.startswith(MARK):
                continue
            row = json.loads(line[len(MARK):])
            key = (row["foe"], row["seed"])
            if key in rows or key not in expected or row["result"] not in ("win", "loss", "draw"):
                raise ValueError(f"{path} has a duplicate, unexpected or invalid result for {key}")
            rows[key] = row
    if rows.keys() != expected:
        raise ValueError(f"{path} is missing {len(expected - rows.keys())} trials. Check --foes, --seeds and --first-seed.")
    return list(rows.values())


def summary(label, foe, rows):
    wins = [r for r in rows if r["result"] == "win"]
    losses = sum(r["result"] == "loss" for r in rows)
    near = sum(r["near_ticks"] for r in rows)
    idle = 100 * sum(r["idle_ticks"] for r in rows) / near if near else None

    def mid(group, field):
        return median(r[field] for r in group) if group else None

    metrics = [mid(rows, "seconds"), mid(wins, "seconds"), mid(wins, "body_pct"), idle,
               max(r["idle_max"] for r in rows), min(r["min_stamina"] for r in rows)]
    values = [f"{x:.2f}" if x is not None else "-" for x in metrics]
    counts = [sum(r[key] > 12 for r in rows) for key in ("down_max", "recoverable_max")]
    print("|", label, "|", foe, "|", f"{len(wins)}/{losses}/{len(rows)-len(wins)-losses}",
          "|", " | ".join(values), "|", counts[0], "|", counts[1], "|")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--run", type=Path, help="Run Godot and write a new log (will not overwrite)")
    action.add_argument("--read", type=Path, help="Summarize a previously recorded log")
    parser.add_argument("--before", type=Path, help="Include this matched baseline log")
    parser.add_argument("--csv", type=Path, help="Export all per-bout measurements into a new CSV")
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--recovery", action="store_true", help="Track interrupted rises and reasons for staying down")
    parser.add_argument("--foes", nargs="+", choices=FOES, default=FOES)
    parser.add_argument("--first-seed", type=int, default=1)
    parser.add_argument("--seeds", type=int, default=20)
    args = parser.parse_args()
    if min(args.seeds, args.first_seed) < 1 or len(args.foes) != len(set(args.foes)):
        parser.error("use positive seed counts and unique foes")
    expected = {(f, s) for f in args.foes for s in range(args.first_seed, args.first_seed + args.seeds)}
    groups = {}
    if args.before:
        groups["before"] = load(args.before, expected)
    if args.run:
        run(args)
    current = load(args.read or args.run, expected)
    if args.before:
        for before, after in zip(groups["before"], current):
            if (before["foe"], before["seed"]) != (after["foe"], after["seed"]):
                raise ValueError("The two logs use different trial orders. Run both builds in the same order.")
    groups["after" if args.before else "run"] = current
    print("| Build | Foe | W/L/D | Time | Win time | Body % on win | Idle % | Max pause | Min stamina | Down >12s | Able >12s |")
    print("|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|")
    for foe in [*args.foes, "all"]:
        for label, rows in groups.items():
            summary(label, foe, [r for r in rows if foe == "all" or r["foe"] == foe])
    if args.recovery:
        print("\n| Build | Foe | Completed rises | Interrupted rises | Off feet >12s |")
        print("|---|---|---:|---:|---:|")
        for foe in [*args.foes, "all"]:
            for label, rows in groups.items():
                bouts = [r for r in rows if foe == "all" or r["foe"] == foe]
                if any("off_max" not in r for r in bouts):
                    raise ValueError("Run both builds with --recovery for the extra metrics")
                print("|", label, "|", foe, "|", sum(r["stood"] for r in bouts), "|",
                      sum(r["interruptions"] for r in bouts), "|", sum(r["off_max"] > 12 for r in bouts), "|")
    if args.csv:
        with args.csv.open("x", newline="", encoding="utf8") as out:
            fields = ["build", *dict.fromkeys(key for rows in groups.values() for row in rows for key in row)]
            writer = csv.DictWriter(out, fieldnames=fields, lineterminator="\n")
            writer.writeheader()
            for label, rows in groups.items():
                for row in rows:
                    writer.writerow(dict(row, build=label))


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError) as exc:
        sys.exit(str(exc))
