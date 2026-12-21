# Campaign playtest agent

Use Godot 4.7.2 with the same native extension, worker count and physics settings for every comparison. Import the checkout before the first run. The Python 3 wrapper rejects missing, duplicate, misordered, unresolved or engine-error records. It creates new outputs exclusively and gives each engine invocation temporary Linux XDG directories.

```sh
godot --headless --path . --import
python3 tools/campaign_agent.py --run first.log --bouts 43,29 --seconds 22 --csv first.csv
python3 tools/campaign_agent.py --read first.log --bouts 43,29 --seconds 22
python3 tools/campaign_agent.py --run groups.log --bouts 10,29,37,43,47,49,55,59,63
python3 tools/campaign_agent.py --run bosses.log --pilots standard --bouts bosses --seeds 20 --csv bosses.csv
python3 tools/campaign_agent.py --run lair.log --pilots fast --rules evolution --bouts 64 --court dragon_lair
```

Use a separate output path per invocation. Reading a log requires the original matrix options. `--first-seed` and `--seeds` split long campaigns into smaller runs. Compare the same run order and splits on both builds. The standard limit is 150 simulated seconds per fight. The four default pilots are novice, aggressive, guard and fast. Each uses the normal game bot with the skill and style in `campaign_agent.gd`. The optional standard pilot uses difficulty 0.90.

## Reading results

Each `CAMPAIGN_AGENT` line holds one real simulation at 120 physics ticks per second. The pilot uses fixed starting equipment, a fresh arena and unmodified health. A seed controls the draw, but physics and spawning can diverge between process runs. The first seven chapters exchange the two boss slots on even seeds. The last always ends with the Hydra at 60 and Dragon at 64. The 20-seed boss matrix has 320 fights **per rule set**. The fixed setup bypasses the yard and reward collection. The classic row uses the original campaign rules on this branch, including its shared boss foundation. An independent checkout is necessary to compare against an older revision.

Times are in game seconds. Arrivals record when the host dispatches an entry from the queue. A contact counts a hit with positive damage, not total damage. `down_ticks` breaks down the reason for incapacitation. `longest_able` counts only consecutive time in the down state while physically able to stand. Off-feet time also includes rising. A capped fight is censored. The observed median includes these limits and can underestimate duration. For a balance study, inspect wins, losses, caps and stage position separately, and repeat large differences across more seeds. A bot cannot rate the art, audio or enjoyment.

`result` is the bout outcome. `death_cause` mirrors the original `cause` field from the death signal and stays empty for a living knockout. `defeat_cause` uses the authoritative verdict on a loss. `player_vitality` and `vitality_lost` are the final fraction and net loss from entry. `damage_source` lists evidence observed when vitality dropped. Several effects can coincide, so it does not allocate damage to individual sources. A drop without evidence is marked `unknown`.

`taken` counts all scored incoming contacts. `weapon_contacts` counts those with an actual weapon. Under `--critic`, `incoming` keeps each contact's time, damage and body part. Multiple contacts share an entry only for the same attacker and weapon or body part during a single observed release. Unverified contacts stay separate. The reader accepts older logs and displays a dash for unavailable fields.

The yard and skill save boundary has a separate scripted test. Run `--test test_campaign_journey,test_campaign_evolution` to check progression. The six-giant training reference in [giant_agent.md](giant_agent.md) keeps the previous roster including the Troll. It does not enable the campaign-only systems.

## Reproducing pictures

With a display, launch once with `SHOT_DIR=/tmp/actors ONLY=nemean ON_SAND=1 godot --path . -- --probe campaign_model_shots` for matched before/after game renders. Omit `ON_SAND` for neutral lighting and four views. Use `ONLY=talos` for the heel, or `CLASSIC=1` for the low-detail renderer. `SHOT_DIR=/tmp/ui godot --path . -- --probe campaign_ui_shots` checks text layout without live gate actors.

## Reviewing combat with `--critic`

```sh
python3 tools/campaign_agent.py --critic --bouts 26,37 --seconds 16 --pilots guard --rules evolution --first-seed 3 --run review.log --csv review.csv
```

The console prints a short summary. The JSON log and CSV include the following observations at 120 Hz.

* `rises` lists each observed attempt to get up, its start and end in seconds and the next state. A return to `down` includes `can_stand` at that instant. Death, petrification, kneeling and going limp end observation with `excluded`. An attempt still in progress at the cutoff is `censored`. `rising_s` totals time spent getting up.
* `damage_contacts` counts positive-damage `Combat.hit` events from opposing fighters during each rise. The state at the start of the physics step includes the contact that interrupts a rise. Several contacts can come from one attack. Hazards and other damage paths can go unrecorded.
* `actors` uses entity IDs to distinguish enemies with identical names. It samples standing opponents. `actions` counts entries into observed phases. A single pounce can include `crouch`, `charge` and a `strike` that remains active as the beast recovers. Charges in response to damage and active strikes or rams also break a pause. Earlier reports could classify these as pauses. `first_action_s` is −1 if no action was observed. `role_s` tracks assignment time only.
* `actions.draw` counts bow draws. `arrows_fired` counts newly spawned bow projectiles attributed to that actor. A draw may be cancelled and a shot may miss. `hero_contacts` counts positive-damage `Combat.hit` events against the player attributed to that opponent across the fight, excluding friendly fire. The count covers all attack types reported through that signal.
* `near_s` measures time within 1.5 times enemy scale in horizontal metres. `moving_s` counts nearby time at horizontal torso speeds of at least 0.5 m/s, including movement from impacts. `near_rise_s` counts nearby time while the player gets up. `inactive_s` counts nearby time without a recorded action, boss warning or boss opening. `longest_s` gives the longest continuous such pause, and `longest_still_s` requires speed below 0.5 m/s throughout. Guarding, repositioning or allowing the player to get up can explain a pause.
* `unarmed_s` and `unarmed_max_s` track nearby time and longest pause without a usable non-shield weapon. `low_stamina_s` counts nearby time below five stamina.

`review` flags three-second close pauses, twelve consecutive seconds down while able to stand, six continuous seconds down or rising, and two returns from rising to down while still able to stand before regaining footing. A separate `pressure during rise` flag requires damaging contacts at least 0.30 seconds apart in a single attempt. These thresholds identify fights worth watching. They cannot establish whether an interruption was avoidable, whether an enemy was stuck or whether a fight felt fair.
