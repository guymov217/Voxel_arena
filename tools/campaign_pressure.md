# Campaign pressure and recovery

Use the same Godot executable, native extension, physics settings, order, starting equipment and 150-second cap on both builds. Both builds need this version of the [campaign critic](campaign_agent.md). A single run covers 240 fights.

```sh
python3 tools/campaign_agent.py --run baseline.log --rules evolution --critic --bouts 4,8,43 --seeds 20
python3 tools/campaign_pressure.py --before baseline.log
# On the trial build
python3 tools/campaign_agent.py --run trial.log --rules evolution --critic --bouts 4,8,43 --seeds 20
python3 tools/campaign_pressure.py --before baseline.log --after trial.log
```

CSV output from the same agent works too. For split runs, supply files in matching order after each flag. Use `--first-seed 21` to review a second block of 20 seeds. The report includes whatever matched pairs have finished. A missing matrix produces `null` for the corresponding gate. The program rejects duplicate keys, mismatched stages, mismatched arenas, reordered pairs, other rules and changed limits. Check the executable, equipment and machine settings separately.

## What the observer counts

* A fall starts on entry to the down state. `falls` identifies an attacker by entity ID. A `clinch` requires a targeted brace that actually knocked down this player. A `recent_contact` is a possible source within two physics ticks. Unknown attribution stays `other`. The current impediment to standing is separate. Voluntary limp time, held time and time able to fight from the ground can overlap other counters.
* A chain requires three falls within 15 seconds, including two confirmed clinches from the same opponent. Each fight contributes at most one to `chains`. The Cyclops is identified from the observed actor in either opening boss slot.
* `window_rate` uses rises that ended standing. It measures the fraction followed by 240 consecutive standing ticks free of a grab or net. This is an opportunity to act. There is no inference about which input a player would choose. `up_s` stops at two seconds. A match ending earlier contributes no completed window.
* `idle_share` divides the Cyclops's total nearby inactive seconds by total nearby seconds across the sample. Win and timeout rates include every fight.
* `attack_starts` samples successful coordinated starts against the hero. `protected_denials` counts requests denied for spacing, a protected rise or a single designated attacker. These are requests, which can repeat every tick. `remote_over_2s` flags sustained denials with the designated attacker farther than three times its scale and a waiting attacker within 1.5 times its scale. Check actual reach, line of sight and movement in the flagged fights before changing target selection.
* For bout 43, check early first-wave clearances before treating a dispatch before 12 seconds as a defect. The planned entries are 12 and 14 seconds. A loss before the first arrow merits a review of opening melee attacks and the hero's legs.

## Interpreting the gates

The baseline qualifies for a trial at a chain incidence of at least 20%. A numerical pass needs a relative reduction of at least 20%, more completed windows per rise and increases of at most five percentage points in idle share and timeout rate. Review win shifts above ten percentage points. If chain changes point in opposite directions across styles, rerun with 20 new seeds. The report never enables an AI change. Also check the first shove against a charging player, continued attacks during recovery, weapon impacts, injury and disarmament in the game.
