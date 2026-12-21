# Under the Arrows opening response probe

The probe compares five responses to the first committed attack in the ordinary solo Evolution bout 43. It uses the real roster, weapons, stamina and 120 Hz contact processing. It never moves a body directly, forces a bot decision or changes damage.

Run from an imported project with a fresh profile. Keep the same Godot build for every comparison.

```sh
tmp=$(mktemp -d)
XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" \
  FIRST_SEED=1 SEEDS=3 STAGE=43 VA_CAMPAIGN_TRIALS= \
  godot --headless --fixed-fps 120 --path . -- --probe campaign_response >response.log
```

The defaults are seed 1, two consecutive seeds and stage 43. The stage can also be 41, 42, 45, 46 or 47 to check the same encounter at another ordinary chapter-six position. This bypasses card selection and does not establish that a specific run offered the card. Set `VA_CAMPAIGN_TRIALS=opening` only for a separately labelled comparison. The opening trial changes eligible heavy swings, so thrusts are negative controls.

## What the player does

The player carries the campaign agent's gladius, round shield, helmet, manica and greaves. All runs walk forward, facing the nearest opponent using the normal player yaw easing. From the first accepted attack start, the player faces that attacker. At exactly 30 ticks (250 ms) after the start, forward movement stops. The neutral control stays still. Left and right hold the corresponding strafe key, back holds retreat, and guard holds a fixed raised shield using the off-hand input. None sprints or attacks. These inputs are ordinary movement and hand targets submitted through the existing test driver.

The first neutral room is an unscored warm-up. Each measured room starts in a fresh physics world with the same random seed. Check `paired` and `complete` before comparing rows. An unmatched or unfinished row is inconclusive. Compare a seed only if all five responses passed both checks. Early losses before a response still deserve separate investigation.

## Reading the log

Each line beginning with `CAMPAIGN_RESPONSE ` is one JSON record. All timings except `starts[].at` are integer ticks. Divide ticks by 120 for seconds. The absent-time sentinel is −1.

* `initial` identifies each opposing actor, initial distance in metres, enemy type and weapon. `starts` contains accepted attacks against the player, including subsequent commitments, their motion, distance and exact game time in seconds. `first` and `actor` identify the first one. A commitment is a measured AI event, not a guarantee that a human saw a clear cue.
* `lock` is the first attacker’s transition out of preparation with a recorded target mark. A missing lock can mean cancellation or a move without a windup. The mark records a decision and does not guarantee that a thrust stops tracking.
* `respond` is the first input tick for the chosen response. The `prefix` compares the first start, attacker, motion and response tick, plus fingerprints of body and weapon poses and velocities, body contact reports and weapon clashes before the response. Fingerprints are for same-build diagnostics, not whole-world replay proofs.
* `contacts` lists body hits, including blocked and zero-damage reports. The solver reports contacts on the following tick. `tick` estimates the contact step as `reported - 1`. `early` flags contact before the response could have taken effect. `premature` requires positive damage. `clashes` records separate weapon contacts with impulse and player hand. Shield contact alone does not prove a successful block.
* `damage` sums reported positive direct body damage over the observation window. `first_damage`, `first_damage_actor`, `falls`, `rises`, final `alive` and `vitality` distinguish first impact, knockdown and outcome. Damage can include follow-ups and is not blood loss. The probe stops 150 ticks after the first commitment by default, on death or match end, or by 10 seconds. Set `RESPONSE_TICKS=300` for a separate extended follow-up window. With `VA_CAMPAIGN_TRIALS=regroup`, `regroup_at` and `regroup_until` record the first attacker’s guard return and earliest allowed repeat against this player, if observed. For delay comparisons use actual entries in `starts`. If a follow-up is absent, the window provides only a lower bound. It cannot measure the later archer wave, full-fight win rates, network latency or human reaction quality.

## Small baseline run

Godot 4.7.2, game revision `7b3aa5b`, stage 43, Colosseum, ordinary solo card, no trial flags. All 15 rows completed and matched their per-seed control at the response tick. There were no damaging contacts before the response and no deaths. Light weapon clashes occurred before the response in every row.

| Response | Damage, seed 1 | Seed 2 | Seed 3 | Falls |
|---|---:|---:|---:|---:|
| Stand | 70.928 | 0 | 12.596 | 1 |
| Left | 85.534 | 68.107 | 14.079 | 2 |
| Right | 0.207 | 16.251 | 5.446 | 0 |
| Back | 0.223 | 0 | 14.079 | 1 |
| Guard | 0 | 67.614 | 0 | 0 |

Actor 3 began a gladius thrust on tick 355 for seeds 1 and 2. Target marks appeared on ticks 408 and 396 respectively. Actor 2 began a mace swing on tick 357 for seed 3 and marked the target on tick 409. Each second commitment in this window came from the first attacker. The three seeds included at least one zero-damage active response apiece. This is a small reproducibility check. Each group of five shares one opening, and the experiment cannot establish a universal response, win rate or balance target.

## Regroup pilot

With only `VA_CAMPAIGN_TRIALS=regroup` enabled, the same three seeds produced 5 second commitments in the first 1.25 seconds versus 15 at baseline. Attack start, first mark, first damage timing and final vitality matched in all 15 cases. Both sets had four falls and no deaths. Average reported contact damage rose from 23.671 to 26.616 because of a larger follow-through contact in one case (seed 2, left). Sample size and physical replay variability limit that comparison.

The extended check used `RESPONSE_TICKS=300` for the regroup variant. All 15 first attackers committed again by 2.5 seconds. None did so during the 60-tick guard interval. Fourteen committed at the first eligible tick. Relative to baseline, the median extra time to a second commitment was **325 ms**, with a range of 233–500 ms. Seven cases still recorded damage from the same actor during the interval. Delaying AI decisions leaves existing physical contacts live.

Pre-response fingerprints matched across all three sets. Two extended replays (seed 2, neutral and left) had different body contacts after the response in their shared 1.25-second window. Restricting the timing comparison to the 13 matching contact histories leaves the median at 325 ms. These are timing diagnostics, not evidence that a fixed guard interval solves the encounter.
