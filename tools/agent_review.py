#!/usr/bin/env python3
"""Run the automated evidence checks supporting the twelve Voxel Arena review roles."""
from __future__ import annotations

import argparse
from collections import Counter
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import tomllib

ROOT = Path(__file__).resolve().parents[1]
CHECKS = {
    "lead": ("campaign_journey", "campaign_recovery", "arena_handshake"),
    "core": ("campaign_tactics", "combat_critic", "giant_damage", "giant_recovery", "disarmed_giants",
             "tactical_injuries", "contact_lifetime", "throw_flight", "throw_angle",
             "throw_weight", "thrown_depth", "prop_throw"),
    "content": ("campaign_evolution", "evolution_skills", "loc"),
    "view": ("pause_controls", "controls", "gate_screen", "story_wall", "evolution_coach", "campaign_rules_indicator",
             "training_layout", "campaign_report_layout"),
    "art": ("campaign_scenery", "monster_art_variants", "campaign_model_art", "campaign_wear"),
    "audio": ("campaign_audio", "campaign_music_transition", "clash_sounds", "campaign_hazard_cues"),
    "optimizer": ("map_warmup", "monster_staging", "training_staging", "training_launch",
                  "guest_staged", "start_hold", "fps_meter"),
    "tester": ("campaign_receipt_report", "map_party", "campaign_recovery", "gate_choice",
               "court_interactions", "court_safety", "lava_impact", "forest_fall", "tree_props", "tree_items",
               "timber_network", "map_spawns"),
    "playtester": ("tutorial", "campaign_story", "campaign_journey", "gate_choice", "evolution_maps"),
    "reviewer": ("campaign_receipt_report", "contact_lifetime", "campaign_recovery", "lobby"),
    "art_director": ("arena_look", "campaign_scenery", "campaign_audio", "campaign_wear",
                     "marsh_fx", "lava_fx", "lair_fx", "temple_air", "circus_air", "wilderness_fx"),
    "animation_reviewer": ("boss_cues", "gate_screen", "campaign_hazard_cues", "giant_down_man"),
}


def verify_roles():
    descriptions = {}
    for role, suites in CHECKS.items():
        path = ROOT / ".codex" / "agents" / (role + ".toml")
        with path.open("rb") as stream:
            card = tomllib.load(stream)
        if card["name"] != role or not all(card[k].strip() for k in ("description", "developer_instructions")):
            raise ValueError(f"Missing or mismatched agent brief in {path}")
        descriptions[role] = card["description"]
        for suite in suites:
            if not (ROOT / "tests" / f"test_{suite}.gd").is_file():
                raise FileNotFoundError(f"Missing test_{suite}.gd for {role}")
    return descriptions


def summarize(log, suites):
    # tests/runner.gd runs each top-level test_* method once. Godot can skip a
    # method or file on a script error and still print a successful total.
    expected = set()
    for suite in suites:
        source = (ROOT / "tests" / f"{suite}.gd").read_text(encoding="utf-8")
        methods = re.findall(r"^func[ \t]+(test_\w+)[ \t]*\(", source, re.M)
        expected.update(f"{suite}.{method}" for method in methods)
    rows = list(re.finditer(r"^ok[ \t]+(test_\w+\.test_\w+) \(\d+ ms\)$", log, re.M))
    passed = Counter(row[1] for row in rows)
    failed = re.findall(r"^FAIL[ \t]+(\S+)", log, re.M)
    summaries = list(re.finditer(r"^(\d+) passed, (\d+) failed$", log, re.M))
    totals = [line.groups() for line in summaries]
    missing = sorted(set(suites) - {name.split(".")[0] for name in passed})
    errors = re.findall(r"^[ \t]*((?:SCRIPT ERROR|SHADER ERROR|ERROR):.*)", log, re.M)
    # The save rollback test deliberately triggers a write error. Preserve it
    # and shutdown diagnostics for review, but always reject broken scripts.
    fatal = ("SCRIPT ERROR:", "SHADER ERROR:", "ERROR: Failed to load script",
             "ERROR: Parse Error", "ERROR: Compile Error")
    complete = (bool(rows) and not missing and not failed and passed == Counter(expected)
                and totals == [(str(len(rows)), "0")] and rows[-1].end() < summaries[0].start()
                and not any(e.startswith(fatal) for e in errors))
    return {"complete": complete, "passed": len(rows), "failed": failed, "missing": missing,
            "missing_tests": sorted(expected - passed.keys() - set(failed)),
            "unexpected_tests": sorted(passed.keys() - expected),
            "duplicate_tests": sorted(name for name, count in passed.items() if count > 1),
            "totals": totals, "diagnostics": errors}


def source_revision():
    # An archive can be unpacked inside an unrelated repository. A linked
    # worktree has a .git file instead of a directory.
    if not (ROOT / ".git").exists():
        return "source archive", []
    run = subprocess.run(["git", "rev-parse", "--show-toplevel", "HEAD"], cwd=ROOT,
                         capture_output=True, text=True)
    lines = run.stdout.splitlines()
    if run.returncode or len(lines) != 2 or Path(lines[0]).resolve() != ROOT:
        return "unknown", []
    status = subprocess.run(["git", "status", "--porcelain", "--untracked-files=no"],
                            cwd=ROOT, capture_output=True, text=True, check=True)
    return lines[1], status.stdout.splitlines()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--role", action="append", choices=CHECKS, help="Repeat to combine roles")
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--output", type=Path, help="Directory for a new review.json and Godot log")
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    args = parser.parse_args()
    descriptions = verify_roles()
    roles = list(dict.fromkeys(args.role or CHECKS))
    if args.list:
        for role in roles:
            print(role, descriptions[role], ", ".join(CHECKS[role]), sep=" | ")
        return 0
    if not args.output:
        parser.error("Supply --output or use --list")
    if not (ROOT / ".godot/global_script_class_cache.cfg").exists():
        parser.error("Import the project with godot --headless --import first")
    suites = sorted({"test_" + test for role in roles for test in CHECKS[role]})
    args.output.mkdir(parents=True, exist_ok=True)
    dest = args.output / "review.json"
    log = args.output / "godot.log"
    if dest.exists() or log.exists():
        parser.error("Choose a fresh output location to keep earlier evidence")
    cli = [args.godot, "--headless", "--fixed-fps", "120", "--path", str(ROOT), "--",
           "--test", ",".join(s + ".gd" for s in suites)]
    head, edits = source_revision()
    with tempfile.TemporaryDirectory(prefix="voxel-review-") as tmp, log.open("x") as stream:
        env = dict(os.environ, XDG_DATA_HOME=tmp + "/data", XDG_CONFIG_HOME=tmp + "/config",
                   XDG_CACHE_HOME=tmp + "/cache")
        proc = subprocess.run(cli, env=env, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT)
    data = summarize(log.read_text(errors="replace"), suites)
    data.update(revision=head, tracked_edits=edits, command=cli,
                exit_code=proc.returncode, checks_by_role={key: CHECKS[key] for key in roles},
                evidence="automated tests only", complete=data["complete"] and proc.returncode == 0)
    dest.write_text(json.dumps(data, indent=2) + "\n")
    print(f"{data['passed']} passed, {len(data['failed'])} failed, {len(data['missing'])} missing suites")
    if not data["complete"]:
        print(f"Incomplete review (engine exit {proc.returncode}). Test methods missing "
              f"{len(data['missing_tests'])}, unexpected {len(data['unexpected_tests'])}, "
              f"duplicated {len(data['duplicate_tests'])}.")
    print(f"{len(data['diagnostics'])} diagnostics. Review {dest} and {log}")
    return 0 if data["complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
