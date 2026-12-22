#!/usr/bin/env python3
"""Reproduce the continuous first-lap reference routes with explicit pilot changes."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

import campaign_journey as journey
import campaign_progress as progress

# Activation attempt, never a stage. Resume from the previous settlement to
# keep process boundaries comparable to the exploratory runs.
BOUNDARIES = {1: (33, 38, 133, 143), 2: (17, 27), 3: (14, 17), 4: (11, 14)}
TACTICS = ("RECOVERY", "ADAPT", "SPACE", "VOLLEY")


def segments(players, seed, seconds, budget):
    first = 1
    setting = {}
    for key, at in [*zip(TACTICS, BOUNDARIES[players]), (None, budget + 1)]:
        end = min(at - 1, budget)
        spec = dict(id=f"full-p{players}", seed=seed, players=players, opening=150, policy=0,
                    route="ladder", host=False, budget=end - first + 1, seconds=seconds)
        yield spec, setting, end
        if end == budget:
            return
        first = at
        setting = {f"VA_JOURNEY_{key}_FROM": str(at)}


def read_end(log, case, end):
    last = None
    with log.open(encoding="utf-8") as f:
        for line in f:
            journey.check(not line.startswith(("SCRIPT ERROR:", "ERROR:", "SHADER ERROR:")), line)
            if line.startswith("JOURNEY_END "):
                journey.check(last is None, f"duplicate end in {log}")
                last = json.loads(line.split(" ", 1)[1])
    journey.check(last and last["id"] == case["id"] and last["players"] == case["players"],
                  f"wrong or missing end in {log}")
    if last["reason"] == "completed":
        journey.check(last["stage"] == 64 and last["bouts"] <= end, f"invalid finish in {log}")
        return True
    journey.check(last["reason"] == "limit" and last["bouts"] == end,
                  f"unfinished segment in {log}: {last}")
    return False


def run(args):
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    executable = [args.godot, "--headless", "--fixed-fps", "120", "--path",
                  str(project), "--", "--probe", "campaign_journey"]
    base = dict(journey.matrix_environment(os.environ), VA_JOURNEY_CONTINUE="1",
                VA_JOURNEY_SUPPLIES="1", VA_JOURNEY_BUILD="1", VA_JOURNEY_BOSS_TRACE="1",
                GODOT_SILENCE_ROOT_WARNING="1", VA_EVOLUTION_OFF="", VA_CAMPAIGN_TRIALS="",
                VA_RELIEF_CHAPTERS="", WRECKSMITH_LEDGER="0")
    build = journey.build_id(project)
    plan = {p: list(segments(p, args.seed, args.seconds, args.budget)) for p in args.players}
    if args.midpoint:
        for case, _, _ in plan[1]:
            case.update(midpoint=True, id="midpoint-p1")
    (out/"schedule.json").write_text(json.dumps(dict(build=build, segments=plan), indent=2))
    logs = []
    for p, parts in plan.items():
        for i, (case, setting, end) in enumerate(parts):
            journey.check(journey.build_id(project) == build, "build changed during study")
            log = out/f"p{p}-{i:02}.log"
            logs.append(log)
            with tempfile.TemporaryDirectory(prefix="series-") as tmp, log.open("x") as stream:
                env = dict(base, **setting, VA_JOURNEYS=json.dumps([case]),
                           VA_JOURNEY_STATE=str(out/f"state-{p}"), XDG_DATA_HOME=tmp+"/data",
                           XDG_CONFIG_HOME=tmp+"/config", XDG_CACHE_HOME=tmp+"/cache")
                subprocess.run(executable, env=env, stdout=stream, stderr=subprocess.STDOUT, check=True)
            complete = read_end(log, case, end)
            print(log, "completed" if complete else "limit", flush=True)
            if complete:
                break
    result = progress.read(logs)
    (out/"audit.json").write_text(json.dumps(result, indent=2))
    journey.check(len(result["runs"]) == len(plan) and not result["counts"]["invalid"],
                  "inconsistent campaign records, see audit.json")
    return all(r["status"] == "complete" for r in result["runs"].values())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="new directory for state, logs and audit")
    parser.add_argument("--project", type=Path, default=journey.ROOT)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--players", type=int, nargs="+", choices=BOUNDARIES, default=list(BOUNDARIES))
    parser.add_argument("--seed", type=int, default=5)
    parser.add_argument("--seconds", type=int, default=480)
    parser.add_argument("--budget", type=int, default=400)
    parser.add_argument("--midpoint", action="store_true", help="test solo Legionary saves after every second win")
    options = parser.parse_args()
    if options.midpoint and options.players != [1]:
        parser.error("--midpoint requires --players 1")
    if min(options.seed, options.seconds, options.budget) <= 0 or len(set(options.players)) != len(options.players):
        parser.error("use positive settings and unique group sizes")
    raise SystemExit(0 if run(options) else 1)
