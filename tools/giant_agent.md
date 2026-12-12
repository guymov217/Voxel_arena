# Giant combat benchmark

This probe runs the game's standard autopilot through mortal training bouts against six campaign opponents. It does not refill either fighter's blood or stamina, force an attack, move a fighter back into range, or alter the outcome. The small script in `tests/giant_agent.gd` exposes the tool through the game's existing `--probe` entry point.

## Run

Use the same Godot 4.7.2 build and native voxel extension for both builds. From the project root, import once after a clean checkout, then run the Python 3 wrapper. Set `GODOT` or pass `--godot` to use a different executable.

```sh
godot --headless --import
python3 tools/giant_agent.py --run before.log
# On the other build, with the same probe files
python3 tools/giant_agent.py --run after.log --before before.log --csv trials.csv
```

The wrapper keeps existing logs and CSVs intact. It uses a temporary one-worker `override.cfg` like `run_tests.sh` when there is no local override. Check existing overrides before comparing. Avoid simultaneous runs in one checkout. On Linux the wrapper gives each process separate XDG directories. A full run simulates up to five hours of combat and can take many minutes. Each completed bout writes one `GIANT_AGENT` JSON line.

For a quick check or a specific seed, select the desired opponents and seed range. To re-read a smaller run, supply the same options. The reader rejects missing, duplicate and unexpected trials, different orders across builds, and logs with script errors. A particular foe and seed run alone can give a different outcome than the same trial in a longer sequence.

```sh
python3 tools/giant_agent.py --run quick.log --foes troll giant --first-seed 5 --seeds 1
python3 tools/giant_agent.py --read quick.log --foes troll giant --first-seed 5 --seeds 1
python3 tools/giant_agent.py --read after.log --before before.log
python3 tools/giant_agent.py --run recovery.log --foes giant talos --seeds 6 --recovery
```

Godot can also run the probe directly. Its optional environment variables are `FIRST_SEED`, `SEEDS`, and `FOES` (a comma-separated list). Set one worker in the project override for consistent comparisons.

```sh
godot --headless --fixed-fps 120 --path . -- --probe giant_agent > trials.log
```

## Conditions and interpretation

* Each seed from 1 through 20 runs Cyclops, Polyphemus (`giant`), Troll, Minotaur, Titan and Talos, in that order. Each fight has a fresh physics world. The random generator and match receive the same seed. Compare complete runs with the same order, engine, platform and settings. Physics can diverge after a small timing change.
* Standard bot at 0.9 in the local player slot, light stance, gladius, round shield, helmet, manica and greaves. Training enemy difficulty 0.8 with the game's normal equipment and boss flags. The Troll is a giant but has no boss flag in training. No decrees, hazards, immortality or respawns.
* Physics runs at 120 Hz with canonical contact ordering enabled for this probe. Normal gameplay can resolve contacts in a different order. A trial ends at death, match end or 150 simulated seconds. W/L/D counts player wins, player losses and unresolved or simultaneous outcomes. A downed fighter who is still alive can keep fighting.
* **Time** is median duration across all bouts, including draws. **Win time** and **Body % on win** are medians only among player wins. Body loss compares attached live body voxels at start and finish. Severed parts count as lost. Armor, blood, bruising and broken bones alone do not count.
* **Idle %** counts pauses beyond the first second as a share of all in-range ticks. Range here means a standing giant with horizontal torso distance at most 1.5 times its size scale, in meters. Attacking, a colossus move, reaching for a grab, carrying someone, shoving or kicking interrupts a pause. Guarding, repositioning, waiting and standalone jabs outside those actions can count. This proximity radius is not a measurement of weapon reach. **Max pause** includes the first second. These are behavioral proxies, not proof that a pause was caused by exhaustion. **Min stamina** is the lowest observed giant stamina on the normalized meter.
* **Down >12s** counts bouts with a continuous stretch of more than 12 seconds in the player's `down` state. **Able >12s** requires `can_stand()` throughout that stretch. This distinguishes repeated delays from injury or blood loss. Neither measure includes the separate `rising` animation. A failed rise starts a fresh interval.
* The summary uses seconds and percentages from 0 to 100. A dash means there was no observation. The CSV includes seed, outcome, recorded death causes, ticks, range and pause counts, longest down durations, stamina and body loss for every bout.

For a closer look at knockdowns, use `--recovery` on both builds (or `GIANT_RECOVERY=1` for the direct Godot command). This counts transitions from rising to standing or back down. `off_max` measures the longest combined stretch of `down` and `rising`, in seconds. The additional CSV fields `able`, `blood`, `concussion` and `legs` count down ticks by reason in that priority order. The last category is inferred by elimination for the standard human fighter. `rising` counts ticks spent in the recovery animation. Divide ticks by 120 to get seconds.

This is an automated balance check. It cannot judge enjoyment, visual framing or sound quality, and twenty bouts per foe give a noisy estimate of win rate.
