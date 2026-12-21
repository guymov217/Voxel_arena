# Tutorial, controls and campaign verification through 11ea625

The baseline is `95eb294`. The tested build is `11ea625` on `codex/campaign-evolution`. Godot 4.7.2 ran under Linux with the native combat core, Jolt, 120 Hz physics and isolated player profiles. The game keeps its normal graphics, contact ordering and physics settings. The performance work was deferred.

## What a player can do

* Retry just the current tutorial step from Pause. Swapping counts when the same two items really change hands and return. A lost item or a replacement cannot complete the step by mistake.
* Open and close Pause with Esc or Start. In a room only the local input is suspended. Back plus X swaps hands, Back plus Y changes grip, Back plus the right stick looks around and Back plus the shoulders turns the blade. Releasing Back alone taunts.
* Read a single personal explanation of a campaign defeat and a confirmed checkpoint outcome. Training can reprise the opening or the point of defeat when available. The report does not display numbered boss phases.

## Direct checks

| Check | Before | After |
| --- | --- | --- |
| Tutorial after an early throw and recovery | Stuck on step 10 after four swaps | Reached step 11 after two |
| Single-action pause and resume | 100/160 | 160/160 |
| Pending action fired after resume, per opened menu | 120/120 | 0/160 |
| Cyclops, guard pilot, seed 3 | Unexplained defeat at 8.86 s, 86.2% vitality | Living knockout at the same time and vitality. Three contacts in two swings |
| Dragon, fast pilot, seed 3 | No direct weapon contact, 63.5% vitality at 37.87 s | Fire observed during vitality loss. Same time, vitality and outcome |
| Menu parity per size | 1,064 checks | 1,205 checks |

Each menu pass visited 91 views and 70 groups of choices at 1067×600 and 1600×900. No parity check failed. The rendered tutorial on software OpenGL covered the first 11 steps with simulated input. The full 21-step test and 42 retries use scripted events for some contacts. The pause matrix covers 20 repetitions each of Esc/Esc, Start/Start, Esc/B and Esc/A locally and in a simulated room. A separate host and guest also confirmed neutral guest input during pause while the match continued. No physical gamepad or Steam Input test was available.

## Combat comparisons

Each result cell gives wins / losses / time limits and median elapsed time. Each pair uses the same seed, matchup and pilot. The last column compares outcome, time and the available measurements for vitality, contacts, longest down interval, body loss and recorded death cause. The training tool and campaign tool collect different fields.

| Scenario | Before | After | Matched pairs |
| --- | --- | --- | --- |
| Training against six giants | 34 / 57 / 29 · 88.38 s | 34 / 57 / 29 · 88.38 s | 120/120 |
| Sixteen campaign boss slots | 143 / 153 / 24 · 38.02 s | 143 / 153 / 24 · 38.02 s | 320/320 |
| Campaign bouts 4, 8 and 43 | 59 / 164 / 17 · 36.97 s | 59 / 164 / 17 · 36.97 s | 240/240 |

The runs use one physics worker, a 150-second ceiling, fixed equipment and the agents' ordered contact processing. Training uses the six opponents in the default order. The campaign uses Evolution, the standard pilot on every fourth bout and four styles on 4, 8 and 43. The baseline was instrumented with passive observers for the pressure comparison. Expanded evidence fields such as the boss key and contact groups are excluded from comparisons. These automated bouts do not measure enjoyment or simulate all campaign equipment choices.

In four separate 10-second replays with 6, 16 and two rosters of 24 combatants, all 40 ordered snapshots agreed on body transforms, health, hits and occupied voxel cells. Default live ordering matched 37/40. The final three samples of one crowded encounter also diverged across repeated runs of the original game. This does not establish bit-for-bit determinism in ordinary play.

## Rejected change

A separate trial delayed a repeat shove by the same giant until 2.5 seconds after that target stood, while keeping the existing 3.6-second minimum. Of the 240 attempts per version, 80 involved the Cyclops. Chains of three falls in 15 seconds including two confirmed shoves fell from 65 to 61. The 6.2% relative reduction missed the 20% target. Two-second opportunities after rising increased from 441/830 to 600/636, while wins rose from 13 to 24. The fast pilot accounted for seven of the eleven additional wins. The shipping build retains the original timing.

In bout 43 the four fixed-loadout pilots lost 80/80, including 41 losses before the first scheduled archer arrival. No run showed a distant designated attacker blocking a nearby one for over two seconds. The attack selection and archer schedule remain unchanged. See the [combat follow-up](README.md) for the additional paid equipment trial and the separate shove geometry test.

## Coverage and limitations

* All 316 Godot test files were attempted in batches. The first pass had 2,234 passing methods, seven failures and one stalled method. Two timing-sensitive checks passed in isolation on each build. The final tally by unique method is 2,236 passed, five failed and one stalled out of 2,242. The 41 focused checks all passed.
* The same five failures and assertion details occurred on the unmodified baseline. They concern axe impact, giant fist contacts, Talos's heel colour, Nemean lion colours and repeated slow sword contacts on the forearm. Both runs left 214/504 forearm cells and a detached limb. The related tests remain in place.
* The optional worker-thread controller test stalled on both builds, with one worker and with automatic worker selection. The quick diagnostic's threaded experiment also timed out on the updated build. This experiment is disabled by default. Headless diagnostics skip windowed parts.
* Python passed 110 checks. One packaging check requires an unavailable Linux export template. The editor import found no script parse errors.
* Localhost checks covered eight arenas, reconnection, timing and a Steam transport simulation. The three-process end-to-end test passed 155/155. Initial friend tests under competing load showed dropped packets and stale menu navigation. After fixing the test navigation and checking actual room lineups, isolated friends and mode runs passed 18/18 and 44/44 with no reported transport errors. This does not verify poor-network performance or a live Steam session.
* Software OpenGL logged two leaked textures at shutdown on both builds. Hardware rendering and GPU performance were not assessed.

## Reproduction

Use separate profiles and a single physics worker for the paired agent runs. Compare builds with the same observation tools and no trial gameplay patch. Run the networking probes without competing simulations.

```sh
python3 -B -m unittest discover -s tools -p 'test_*.py'
E2E=full FRIENDS=full sh run_tests.sh
REPLAY_ORDERED=1 sh tools/replay_check.sh
python3 tools/giant_agent.py --run giants.log --recovery --csv giants.csv
python3 tools/campaign_agent.py --run bosses.log --critic --rules evolution --bouts bosses --seeds 20 --pilots standard
python3 tools/campaign_agent.py --run groups.log --critic --rules evolution --bouts 4,8,43 --seeds 20
python3 tools/campaign_pressure.py --before before/groups.log --after after/groups.log
```

The standard test runner includes the optional controller experiment and can stall there. On memory-constrained machines, individual groups can be run via `godot --headless --fixed-fps 120 --path . -- --test test_tutorial.gd,test_pause_controls.gd` with additional file names as needed.
