#!/usr/bin/env python3
"""Compare two archers aiming at current and 150 ms old marks. Timeouts are censored.
The 24 s cap counts physics ticks. The match clock can show less time.
Control is the longest continuous recoverable knockdown. Arrivals count late waves only.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

if __package__:
    from .campaign_archery import check, number
    from .campaign_journey import ROOT, build_id
else:
    from campaign_archery import check, number
    from campaign_journey import ROOT, build_id

SETS = (("reference", 0), ("delayed", 18))
CASES = [dict(fixed=b, players=2, bows=2, seed=s, seconds=24)
         for s in (5, 6) for b in (38, 58, 63)]


def expect(record, **fields):
    for k, value in fields.items():
        check(type(record.get(k)) is type(value) and record[k] == value, f"unexpected {k}, expected {value}")


def read(path, delay):
    engine, events = None, []
    with path.open(encoding="utf-8-sig") as source:
        for line in source:
            line = line.strip()
            check("ERROR:" not in line and "FATAL:" not in line, f"{path}: {line}")
            if line.startswith("Godot Engine"):
                check(not engine and re.match(r"Godot Engine v4\.\d", line), f"{path}: invalid engine")
                engine = line.split()[2]
            elif line.startswith(("LINEUP_", "JOURNEY_")):
                tag, _, raw = line.partition(" ")
                data = json.loads(raw)
                check(engine and isinstance(data, dict), f"{path}: missing header or bad record")
                events.append((tag, data))
    check(len(events) == len(CASES)*4, f"{path}: missing or extra records")
    kits, rows = [], []
    for i, spec in enumerate(CASES):
        stage, seed = spec["fixed"], spec["seed"]
        key = f"fixed-{stage}-2-2-{seed}"
        tags, records = zip(*events[i*4:i*4+4])
        check(tags == ("LINEUP_SEAT", "LINEUP_SEAT", "JOURNEY_BOUT", "JOURNEY_END"), f"{path}: bad order")
        a, b, row, end = records
        expect(row, id=key, fixed=True, attempt=1, visit=1, card="fixed", stage=stage, bout=stage,
               seed=seed, players=2, bows=2, arena="colosseum", sample_head=False,
               mark_delay_ticks=delay, limit_s=spec["seconds"])
        result = row["result"]
        check(result in ("timeout", "win", "loss"), f"{key}: invalid result")
        censored = result == "timeout"
        expect(end, id=key, stage=stage, players=2, bouts=1, reason="timeout" if censored else "fixed")
        actors = row["seats"]
        check(isinstance(actors, list) and len(actors) == 2, f"{key}: need two seats")
        for j, (kit, actor) in enumerate(zip((a, b), actors), 1):
            expect(kit, id=key, seat=j)
            expect(actor, id=j)
            check(re.fullmatch(r"[0-9a-f]{64}", kit["fingerprint"]), f"{key}: invalid fingerprint")
            kits.append((kit, actor["style"]))
        seconds = number(row, "seconds")
        control = number(row, "control_seconds")
        arrivals = row["arrivals"]
        check(0 < seconds <= spec["seconds"] and control <= spec["seconds"], f"{key}: bad time")
        check(isinstance(arrivals, list) and len(arrivals) <= (1 if stage == 38 else 2)
              and all(0 <= number(arrivals, j) <= seconds for j in range(len(arrivals)))
              and sorted(arrivals) == arrivals, f"{key}: invalid arrivals")
        rows.append(dict(stage=stage, seed=seed, mark_delay_ticks=delay, result=result, censored=int(censored),
                         seconds=seconds, direct_taken=round(sum(number(s, "taken") for s in actors), 3),
                         direct_damage=round(sum(number(s, "damage") for s in actors), 3),
                         control_s=round(control, 3), arrivals_s="|".join(map(str, arrivals))))
    return (engine, kits), rows


def run(out, project, godot, workers=1):
    check((project/"tools/campaign_lineup.gd").is_file(), "missing campaign_lineup probe")
    conflict = [k for k in os.environ if k.startswith(("VA_JOURNEY", "VA_LINEUP_", "VA_CAPTURE_", "VA_REPLAY_"))
                or (k in ("VA_EVOLUTION_OFF", "VA_CAMPAIGN_TRIALS", "VA_RELIEF_CHAPTERS") and os.environ[k])]
    check(not conflict, f"clear conflicting inputs: {', '.join(conflict)}")
    out.mkdir(parents=True, exist_ok=True)
    check(not any(out.iterdir()), "use a new or empty directory")
    build = build_id(project)
    command = [godot, "--headless", "--fixed-fps", "120", "--path", str(project.resolve()),
               "--", "--probe", "campaign_lineup"]

    def one(setting):
        label, delay = setting
        log = out/f"{label}.log"
        with tempfile.TemporaryDirectory() as tmp, log.open("x") as stream:
            env = dict(os.environ, XDG_DATA_HOME=tmp+"/data", XDG_CONFIG_HOME=tmp+"/config",
                       XDG_CACHE_HOME=tmp+"/cache", GODOT_SILENCE_ROOT_WARNING="1", WRECKSMITH_LEDGER="0",
                       VA_JOURNEY_BUILD="1", VA_JOURNEY_SUPPLIES="1", VA_LINEUP_MARK_TICKS=str(delay),
                       VA_LINEUP_SAMPLE_HEAD="0", VA_JOURNEYS=json.dumps(CASES))
            subprocess.run(command, env=env, stdout=stream, stderr=subprocess.STDOUT, check=True)
        check(build_id(project) == build, "project changed during comparison")

    with ThreadPoolExecutor(max_workers=workers) as pool:
        list(pool.map(one, SETS))


def compare(out):
    (version, kits), reference = read(out/"reference.log", 0)
    signature, delayed = read(out/"delayed.log", 18)
    check(signature == (version, kits), "engine, fingerprints or player styles differ")
    return [row for pair in zip(reference, delayed) for row in pair]


def write(stream, rows):
    writer = csv.DictWriter(stream, fieldnames=rows[0], lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--workers", type=int, choices=(1, 2), default=1,
                        help="use 2 for parallel runs with independent temporary profiles")
    parser.add_argument("--project", type=Path, default=ROOT)
    parser.add_argument("--read", action="store_true", help="verify existing reference.log and delayed.log only")
    args = parser.parse_args(argv)
    try:
        if not args.read:
            run(args.out, args.project, args.godot, args.workers)
        rows = compare(args.out)
        if not args.read:
            with (args.out/"openings.csv").open("x", encoding="utf-8", newline="") as stream:
                write(stream, rows)
        write(sys.stdout, rows)
    except (OSError, KeyError, ValueError, TypeError, AttributeError, OverflowError, subprocess.CalledProcessError) as exc:
        parser.error(f"{args.out}: {exc}")


if __name__ == "__main__":
    main()
