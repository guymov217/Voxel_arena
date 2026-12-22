# Campaign balance runs for 1–4 seats

Use Godot 4.7.2 with the project's native extension and imported assets. Run commands from the project root. The automated agent needs a Linux environment and Python 3.10+. Use separate output directories outside the project for each revision, experiment and shard. No external Python modules are required.

## Reproduction

```sh
godot --headless --fixed-fps 120 --path . -- --probe campaign_structure
python3 tools/campaign_journey.py --plan /tmp/plan
python3 tools/campaign_journey.py --run /tmp/solo --players 1 --routes ladder --policies 0 --openings 150 --budget 4
python3 tools/campaign_journey.py --run /tmp/journeys --jobs 1
python3 tools/campaign_journey.py --read /tmp/journeys
python3 tools/campaign_balance.py /tmp/journeys/bouts.csv --output /tmp/journeys/analysis.json
```

The structural probe verifies all 64 positions, four team sizes, legal crowd alternatives, map assignment and physician prices. Each route in this probe advances by marking the selected card. It contains no played fights.

A journey launches a headless authoritative Match with real campaign opponents, damage, inventory, 120 Hz physics and canonical contact ordering. All participants run on one computer. Peer seats use independent saved characters, skill records, guest result handling and checkpoint restores. The agent chooses cards directly, omits manual centre challenges and goes to the clinic between fights. Nearby helpers compete by distance to the patient with ties broken by seat. One holds revive, the rest keep fighting. The agents do not reproduce human tactics, a live transport or the rendered client.

Each fresh process starts with a disposable user data folder. For strict reproduction lock the same Godot version, extension binaries, CPU, OS, build settings, motion defaults and worker count on both builds. The measured comparison used a local override.cfg with the following content.

```ini
[threading]
worker_pool/max_threads=1
```

The manifest fingerprints project scripts, data, probe and settings. Retain exact binaries separately. Run the same command after interruption to skip completed cases. A failed case restarts from the beginning. A clean exit at the budget is censored. Do not append data to a different build's directory. Use `--shard 1/4` through `--shard 4/4` to split a matrix. Each shard requires its own output directory. Run a small pilot to estimate machine time before scheduling all journeys.

## Continuous Legionary runs

See [the four completed journeys](campaign_field_notes.md) for measured costs, retry time, encounter 43 and exact pilot settings.

To keep playing after a loss before the first checkpoint, use the probe directly. Run from the project root in a clean shell with no campaign trials selected. The example plays one four-seat team in two processes. For other sizes set `seats` to 1, 2 or 3 and use a new directory. These runs use the same combat and settlement code as the game.

```sh
work=$(mktemp -d)
seats=4
export VA_JOURNEYS=$(printf '[{"id":"full-p%s","seed":5,"players":%s,"opening":150,"policy":0,"route":"ladder","host":false,"budget":16,"seconds":150}]' "$seats" "$seats")
export VA_JOURNEY_CONTINUE=1 VA_JOURNEY_STATE="$work/state"
export VA_JOURNEY_BUILD=1 VA_JOURNEY_SUPPLIES=1
for part in 1 2; do
    XDG_DATA_HOME="$work/data-$part" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" \
      godot --headless --fixed-fps 120 --path . -- --probe campaign_journey >"$work/$part.log" 2>&1 || break
    grep '^JOURNEY_END ' "$work/$part.log"
    grep -q '"reason":"limit"' "$work/$part.log" || break
done
python3 tools/campaign_progress.py "$work"/*.log
```

Use `1` to enable a switch. Keep the selected pilot consistent within a journey.

* `VA_JOURNEY_CONTINUE` keeps attempt and visit counts across deaths and process restarts. A complete loss starts again at stage 1 with the actual reset purse (normally 60). A defeat after a checkpoint restores each participant's equipment, skills and balance from the walk into its first fight, including purchases. Only a won stage 64 and a saved second lap complete the run.
* `VA_JOURNEY_BUILD` replaces default equipment, training and skill choices with the pilot's shopping policy and enables coaching on movement and rescues. It keeps the clinic and legal prices. Set to 0 for the original choices.
* `VA_JOURNEY_SUPPLIES` buys and uses consumables when available after shopping. The supplies are charged separately to each character. Set to 0 for the original bag policy.

* `VA_JOURNEY_HUNTER=1` with `VA_JOURNEY_BUILD=1` and supplies disabled uses an independent bow policy. It tries to order a forge bow with poison arrows at the actual design price, stocks medicine and special arrows as money allows, and controls movement, draw and release. It uses an eye-level aim ray and synthetic aim drift. Use `VA_JOURNEY_HUNTER=plain` in a separate directory to remove only the built-in poison effect. The hunter and adaptive seats try a plain bow if the venom bow exceeds the purse after trade-ins. A successful fallback logs `item: bow` and `fallback: poisonArrows` on the receipt. They keep that bow while it remains usable. The plain control never requests the venom bow. Both can order special ammunition at the market. Report both separately from the melee pilot.
* `VA_JOURNEY_RECOVERY_FROM=1` on a continuous build run checks for lost limbs or prostheses before buying partial care. The pilot pays the current physician offer for full restoration when affordable and reclaims eligible gear via the rack. Otherwise it defers optional gear and lessons. A later positive attempt number schedules the change for that visit. For an existing run this can only be added prospectively. The chosen boundary is logged on visits and persisted in the next snapshot. Report the change and any earlier visits with impaired fighters.

* `VA_JOURNEY_ADAPT_FROM=1` lets the continuous melee pilot change tactics after repeated losses. On the fourth visit to the segment's first position, the last seat tries to trade equipment for a bow. Two more returns let another seat try. This is based on actual prior visits, including ones before a later activation. It keeps the largest number of ranged seats reached. Each seat uses its own funds, the normal smith credits, the real bow order and its own saved armour. There is no enemy adjustment. An attempted switch can be unaffordable. Use the visit's `main` as well as `ranged` when grouping results. A strategy change is not a controlled comparison of weapons.

* `VA_JOURNEY_SPACE_FROM=1` enables a second ranged tactic. The shopper stocks up to three frost arrows, at the posted market price. The archer can select frost against people too and turns into a clear sprint lane between shots. As with recovery, a later attempt must be set prospectively and stays recorded. This tests a combined player strategy. It does not isolate the contribution of each change.

* `VA_JOURNEY_VOLLEY_FROM` accepts a positive attempt in continuous solo runs. The archer aims higher and orders up to five explosive arrows at normal prices while leaving at least 80 coins at the time of ordering. It selects them for distant targets and checks again before release. The probe rejects this policy in co-op.

* `VA_JOURNEY_KITE_FROM` selects a running draw against ordinary human opponents. It keeps the built-in projectile, turns back to face the opponent before release and leaves boss and beast tactics unchanged.

The JSON audit lists `retained_purchase_attempts` separately from `retained_win_attempts`. If a team stocks up at the start of a segment several times, each saved restock still counts, even when an earlier victory was rolled back. Use `replay_share` for time fighting stages already won. `repeat_seconds` also includes new attempts at stages the team has yet to win.

The melee build buys a gladius (a dagger when short), scutum and heavy armour, then alternates spear and sword by seat. A rejected premium purchase is a decision by this shopper. The separate minimum quote measures whether any attack and movement are feasible. Keep unknown quotes out of that denominator. Report the gross transactions separately from payments retained after resets and returns to the yard. A victory credit may include amounts beyond the shown purse.

Use an absolute disposable `VA_JOURNEY_STATE` directory and one process per case ID. Without a directory, state lives in the current Godot user folder. The initial gate and each settlement are saved in two alternating files. A damaged latest file falls back to the previous intact settlement. Keep the same build, settings, ID and strategy on resume. The probe rejects a configuration mismatch. Only `budget` and `seconds` may change. Budget counts **additional attempts per invocation**. To continue, retain the state directory and record the next process in a new log. Pass every log to `campaign_progress.py` in chronological order.

A timeout stops the invocation without a settlement. Retry from the preceding save with more seconds if needed. An interrupted fight has no credited victory or extra purse. `JOURNEY_PROGRESS` records each transition, cumulative attempt, next stage, full resets, simulated seconds, elapsed wall milliseconds and a failure reason when available. The resume event identifies the last committed attempt. Single-fight capture and replay require a separate run without the three options above. The primary matrix runner still ends each case at its first complete loss.

## Capture and diagnose a single encounter

Run a single case in disposable XDG folders. To check the archived four-seat bout 11 timeout, start at the beginning of the ladder. Keep the same build, native physics, worker setting and campaign switches. These direct probe commands bypass the Python matrix runner.

```sh
capture=$(mktemp -d)
case11='[{"id":"run-ladder-0-150-p4-s5","seed":5,"players":4,"opening":150,"policy":0,"route":"ladder","host":false,"budget":12,"seconds":150}]'
XDG_DATA_HOME="$capture/data" XDG_CONFIG_HOME="$capture/config" XDG_CACHE_HOME="$capture/cache" \
  VA_JOURNEYS="$case11" VA_JOURNEY_HOST_ID=179 VA_CAPTURE_BOUT=11 VA_GROUND_TRACE=1 \
  godot --headless --fixed-fps 120 --path . -- --probe campaign_journey >"$capture/run.log" 2>&1
snapshot=$(find "$capture/data" -name journey_bout_11_11.bin -print -quit)
test -n "$snapshot" || { echo "Check the capture log for the bout and attempt reached."; exit 1; }
replay=$(mktemp -d)
XDG_DATA_HOME="$replay/data" XDG_CONFIG_HOME="$replay/config" XDG_CACHE_HOME="$replay/cache" \
  VA_REPLAY_BOUT="$snapshot" VA_GROUND_TRACE=1 \
  godot --headless --fixed-fps 120 --path . -- --probe campaign_journey >"$replay/run.log" 2>&1
```

Co-op reward draws depend on the participant as well as the campaign seed. The synthetic host now uses slot 1 in the active co-op profile. Guests use slots 2–4. Older runs initialized only the single-player profile and drew a random co-op host identity. Slot 179 reproduces the archived host's first two selected rewards, Resolve and Shield breath. It is a synthetic choice for this one comparison and does not recover the old identity. For ordinary new runs omit the override. Use identical values in paired runs.

`VA_CAPTURE_BOUT` selects an encounter number, which can differ from the campaign position. Each reached visit writes a new `user://journey_bout_<bout>_<attempt>.bin` immediately before Match setup. It contains only probe-generated profiles and fight inputs, including the card, participant styles, equipment, wear, wounds, kits, training, skills and seed. Existing files are never replaced. A missing file can mean the run ended early or followed another route. Use a fresh output directory and one case per process. Load only your own probe files with matching settings.

`VA_REPLAY_BOUT` runs the isolated fight with those inputs and reports `JOURNEY_REPLAY` without settlement. **Use the full journey for outcome comparisons.** An isolated replay starts a new physics world and process without the preceding ten fights. In the archived case the host's horizontal position at 4.99 s was (5.79, −3.08) in the journey and (5.84, −3.18) in the standalone replay. The snapshot reproduces setup, with no guarantee of identical trajectories. Compare `JOURNEY_VISIT` and `JOURNEY_BOUT` rows up to the first divergence before attributing an outcome to a change.

`VA_GROUND_TRACE=1` adds `GROUND_TRACE` every 600 physics ticks and a final partial sample for the captured or replayed fight. Seat counters report actual positive damage events, ground hits and ticks spent down, crawling, giving movement input or holding power. Inputs alone cannot establish that a body moved or a strike landed. `JOURNEY_POSITIONS` gives surviving actors' final torso coordinates and horizontal distance in metres to their nearest living, non-harmless opponent. Surrendered actors can remain visible.

## Conditions

* 96 starts per seed cross 1–4 seats, two openings (new, reset), three route preferences (ladder, other, crowd) and four shopping policies. Unavailable cards fall back to the first gate choice. Actual balances are observed even when an experiment changes the reset amount. A mixed opening signals a protocol error.
* In Evolution the smith charges two list-price arrows for a permanent special shot, including on reshapes. A venom bow costs 146 compared with 56 for a plain bow. Direct same-effect exchanges carry the fitting over. Selling or removing it returns no fee.
* Policy 0 buys gladius, shield and armour. Policy 1 buys a mace and lighter armour, then trains. Policy 2 buys a dagger and light gear, reserving 100 for expenses before training. Policy 3 uses the forge pricing and grip validation path on a personal short blade. All prioritize medical care and repairs, then take an available combat skill. A rejected shopping item does not by itself indicate a blocked campaign.
* The lead agent uses turtle, berserker, duelist or standard respectively. Subsequent seats rotate through the same list. Fixed scenarios rotate the lead style each seed. Specify `--host` to model a lone host as well as local play. Agents are neither human participants nor estimates of enjoyment.
* Initial seed 5, 150 simulated seconds per fight, up to 320 attempts per first-lap Legionary journey. A defeat before the first checkpoint ends a start. A later loss restores the checkpoint, advances the receipt revision and counts retries. Only a won 64th stage counts as a completion. An unresolved fight ends that run without assigning a winner.
* The runner checks rollout sequence, billing, settlement, guests, wallet continuity and normalized reload state. Invalid cases leave logs and are omitted from analysis. Count failed and missing starts separately. Inspect the unfiltered log before rerunning.

```sh
# 512 and 5,120 diagnostic combats per revision, respectively
python3 tools/campaign_journey.py --run /tmp/quick --fixed all --seeds 2
python3 tools/campaign_journey.py --run /tmp/deep --fixed all --seeds 20
# Specific pilot with a disjoint seed range
python3 tools/campaign_journey.py --run /tmp/opening --fixed 43 --seeds 20 --seed 101 --trials opening
```

Fixed combats use gladius, round shield, helmet, manica and greaves at the selected bout and position. They always use the Colosseum, skip shopping and settlement and stay outside primary journey rates. For the four historical single-player agents and more contact diagnostics, use [campaign_agent.md](campaign_agent.md) and [campaign_pressure.md](campaign_pressure.md).

## Experiments

A debug build reads `VA_CAMPAIGN_TRIALS` once at startup. The runner sets it with `--trials`. Empty is production behavior. Use one treatment per matched comparison. The structural check may combine treatments to verify independent arithmetic. A trial uses a separate save. Use identical switches and chapter settings on the host and guests. The roster loan needs a late arrival and a known participant, exercised by test_party_lifts. A fixed full team cannot probe joining late.

| Switch | Question |
| --- | --- |
| tactics | Does a smooth 0.80–0.45 s spacing change across stages 9–32 help? |
| opening | Does another 150 ms of preparation on the first direct heavy swing in bout 43 provide an exit? |
| counter | Can a partner give a target 650 ms to counter after the initial miss in 43? |
| regroup | Does a single 500 ms return to guard after each Murmillo’s first completed weapon attack per target in bout 43 prevent immediate follow-ups? |
| volleys | Does spacing two archers' releases against the same target by 250 ms help? |
| flank | Can the last party addition start 25 degrees to one side in a trio? |
| reserve | Can four players read a reinforcement warned at 2 s and requested at 3 s? |
| bosses | Test elephant contacts, Polyphemus follow-ups, griffin gust and dragon flank response on their respective bouts. |
| loan | Can an identified late guest with no suitable arms use a temporary gladius and shield? |
| crowd | Can a four-seat group earn double pay on capped offers 43, 49, 50, 58 and 59 by surviving together? |
| purse | Compare 150 on fresh reset with 60. Keep checkpoint wallets unchanged. |
| care | Price care before bosses from neighboring ordinary stages. |
| repairs | Legacy flag. Evolution now caps stock armour repair at net replacement cost by default. |
| favourite | Compare 15% with the normal 20% team bonus. |
| relief | Add 5% to ordinary winnings only in named chapters, e.g. `--chapters 2,3`. |

## Matched spending

Run `python3 tools/campaign_journey.py --read /tmp/trial --compare /tmp/baseline` on two natural journey folders with identical plans. Check the reported number of missing or unmatched starts. Each paired.csv row covers one team at the same attempt, stage, visit, bout, card and arena. The first different outcome is included, then the comparison stops for that team. A change of card or arena ends matching before the changed fight. This prevents a team playing more fights from appearing to spend more on the same route. Totals cover the entire team. The short columns count seats that could not afford at least one requested purchase, including optional items. A blocked route has a separate measure in chapters.csv. For full outcomes and spending after paths diverge, use each folder’s own reports.

## Outputs and decisions

Each case JSON includes visits, actual purchases, failed requests, player seats, fight results, restoration adjustments and a termination reason. Read runs.csv for reached stages, bouts.csv for one row per encounter, wallets.csv for one row per visit and receipts.csv for the separate offers. A loss adjustment is the net wallet difference after reset or checkpoint restoration. It must never count as a purse. The spending.csv report groups paid and declined requests by participant, chapter and category. It distinguishes all net charges from charges still on the saved route. A full reset removes that start’s purchases from the saved route. A checkpoint preserves purchases through the most recent walk-in at that stage, including that visit’s shopping. The report verifies each restored wallet against the balance after shopping. Retained spending describes the observed end of a run, including runs stopped at the attempt limit. It does not measure the current resale value of items. Refusals count actual unaffordable requests only. Skipped upgrades and deliberate saving do not count. Use the [opt-in journal](campaign_journal.md) for human purchases. The journal requires participant consent.

The chapters.csv file separates party size, requested opening, route and policy. Costs marked blocked or unavailable remain outside the known denominator. The burden distribution uses actual spending divided by positive credits on wins per participant. Participants without a win credit have no burden ratio. Repeat spending is retained in those cash flows. The control_seconds proxy is the longest time in the down state while able to stand and outside terminal bleeding. Review replays before classifying incidents.

See [campaign_balance.md](campaign_balance.md) for independent human samples, calibration, confidence intervals and release thresholds. Compare equipment, map, roster and prior exposure before interpreting any change. Do not enable price or difficulty changes from a handful of starts. A shortage over 10% triggers review. Isolate opening, pre-boss care and repair costs before testing pay increases across two consecutive chapters. Check the 64-stage completion rate separately from conditional win rates.

```sh
python3 -B -m unittest discover -s tools -p 'test_campaign*.py'
godot --headless --fixed-fps 120 --path . -- --test test_party_lifts,test_campaign_guest_credit,test_campaign_journal,test_campaign_economy_trials,test_campaign_boss_trials,test_trial_tactics,test_trial_formation
```

## Related probes

* [Guest gate and payment over localhost](loopback_campaign.md)
* [Five opening responses in bout 43](campaign_response.md)
* [Legally purchased loadout in bout 43](campaign_kit.md)

## Repeat the reference journeys

From an imported development build, use an empty output location for each build.
The first command runs four complete routes in sequence. To run them in parallel,
use a separate output path and a single `--players` value for each process.

```sh
python3 -B tools/campaign_series.py /tmp/series --players 1 2 3 4
python3 -B tools/campaign_progress.py /tmp/series
```

The runner reproduces the attempt boundaries in [the field notes](campaign_field_notes.md).
It uses seed 5, a fresh purse of 150, policy 0 and the regular ladder. Each resume
starts with the last settled save. Changes to tactics happen at absolute attempts,
including retries. The defaults allow 480 simulated seconds per fight and 400 starts.
An incomplete run exits nonzero. Keep its logs and state. Do not combine a fresh run
with an unfinished journey under the same identifier. Every `JOURNEY_BOSS` line
reports the first named boss's death signal or state at match end. A beast's
`wounds` can cover multiple causes. The `pursuit_ordered` field marks at least one
order to close on a bow user. It cannot establish contact or damage.

`VA_JOURNEY_BOSS_TRACE=1` also prints one `FIGHT_TRACE` line for each bout, boss
or not, from [campaign_fight_trace.gd](campaign_fight_trace.gd). It only reads
the state left by each physics step. For every fighter it lists damaging contacts
and their source, damage by body region, severed parts, and the blood taken by
fire, acid, the burning pool under the body and bleeding. A seat adds falls, time
off its feet, the longest spell with no possible answer (`helpless_s`, flagged as
`no_answer` from 8 seconds), rescues given and received, and time beside the boss
or as its target. A boss adds phase times, warnings by kind, time to its first
warning and first damaging contact, its longest spell without either
(`quiet_max_s`), time in the air and time exposed after an attack. A warning
never counts as a hit. The burning pool is recognized by its own 0.4 ticks. The
other parts of the split can be off by one step.

## Fixed late-game lineup

Use this for isolated comparisons without purchases, injuries from previous bouts
or campaign skills. It does not estimate the cost of reaching a stage. The last
`bows` seats use a permanent poison bow. Other seats alternate upgraded spear and
gladius with scutum. Use 1–4 seats, 0–players bows and bouts 24 or 33–64. Keep the same
ordered cases, Godot version and physics settings on both builds.

```sh
tmp=$(mktemp -d)
XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" \
  VA_JOURNEY_BUILD=1 VA_JOURNEY_SUPPLIES=1 VA_JOURNEY_BOSS_TRACE=1 \
  VA_JOURNEYS='[{"fixed":46,"players":1,"bows":1,"seed":1,"seconds":360},{"fixed":58,"players":1,"bows":1,"seed":1,"seconds":360}]' \
  godot --headless --fixed-fps 120 --path . -- --probe campaign_lineup >"$tmp/lineup.log"
```

For multi-headed bosses, `VA_JOURNEY_BOSS_TRACE=1` includes the health and severance of each head, the number still functional, blood and the cause of death. A beast can bleed out with intact heads.

Match `LINEUP_SEAT` by ID, seat and fingerprint before interpreting results.
`arrivals` samples the late-wave count on the next pilot tick. An empty list means
no entry was observed before the decision. Fixed probes use the Colosseum except
for the final dragon. Keep them separate from the first-visit curve.

For a direct comparison, keep the banner and all seat, bout and end records.
Pass the expected number of cases to detect shared truncation. For example, with
the two cases above on both revisions, run

```sh
python3 tools/campaign_archery.py --expected 2 before.log after.log > archery.csv
```

The CSV follows the order of the supplied files, starting with build 0. The
tool rejects unmatched lineups and unresolved encounters. Read the original
log to diagnose a timeout before comparing completed fights. Damage and
blood drop are team sums. Each seat's drop is measured from entry to its
lowest recorded blood level, so healing can hide part of the total loss.

Use `VA_LINEUP_SAMPLE_HEAD=1` only on a separate lineup run. This samples the
head offset when acquiring the target and with the torso at intervals of at
least 120 ms. The reference pilot applies a live head correction to the same
torso samples. Compare `sample_head`, `taken` (positive direct contact damage),
and the drop from `start_blood` to `min_blood` on each seat. Blood can be
replenished, so that drop is a lower bound on cumulative loss. Neither metric
captures all status effects. This switch has no effect on continuous runs.

### Short two-archer check

From an imported project, run both aim policies in isolated profiles. Drop
`--workers 2` to run them sequentially on a constrained machine.

```sh
python3 -B tools/campaign_openings.py results/openings --workers 2
python3 -B tools/campaign_openings.py results/openings --read
```

The first command needs a new or empty output directory and writes
`reference.log`, `delayed.log` and `openings.csv`. The second rechecks both
logs and prints the CSV without starting Godot. Both use bouts 38, 58 and 63,
seeds 5 and 6, two archers and up to 2,880 physics steps each. The CSV
reports late-wave arrivals, team contact damage in each direction and the
longest continuous recoverable knockdown. The opening group's third
fighter is separate from the late wave. A timeout means the observation
ended without a decision. Include the actual duration when reporting damage.

The reference uses the regular pilot. With `VA_LINEUP_MARK_TICKS=18` the
pilot aims at its estimate from 18 active aim samples earlier, typically
150 ms at 120 Hz. On target acquisition it holds the first estimate until
it has enough history. Movement, target selection, the draw timer and the
origin of the aim ray still use the current state. This measures sensitivity
to aim information alone. For player difficulty, use the separate
[human records](campaign_balance.md#combat-csv) and compare first attempts
and retries by skill and party size.

To test a purchase after an adaptive seat had to take a plain bow, copy the
settled state to an isolated directory. Keep the same case ID and set
`VA_JOURNEY_REFIT_FROM` to a future attempt in the new process. This requires
adaptation to have started. The pilot can exchange a plain bow at the smith
for a venom bow if at least 50 coins would remain, using the real trade-in.
The new boundary persists across resumes. Keep the comparison in another
log series. The fork and its control share a history and do not count as
independent campaigns.

## Diagnosing a stalled recovery

Set `VA_GROUND_TRACE=1` and `VA_GROUND_ATTEMPT=195` together on a continuous
journey to trace just attempt 195. Change the number to the next uncommitted
attempt when reproducing a timeout from a copy of its checkpoint. Keep all
other settings and the original logs. Use a new output file.

Each five-second sample records time in ticks spent down and rising.
`stalled` counts ticks after a non-voluntary rise has reached its final pose
without getting upright. `new_falls` counts transitions from rising to down
within the sample. `down_count` is the referee's clock and may pause during
exchanges. For each seat, divide `longest` by 120 for the longest continuous
period down or rising. This can include rescue, crawling or bleeding out.
The separate `control_seconds` field measures the narrower case of lying
down while able to stand. Neither is a measure of how much input a human
could give. Preserve timeouts separately from the scored attempts on resume.

## How much time is spent repeating won stages?

For a complete ordinary four-bout-checkpoint journey, compare observed time
against two ways of filtering the existing log. The input may be the team
combat CSV or the corresponding detailed bouts CSV.

```sh
python3 -B tools/campaign_replay_cost.py primary.csv > replay_cost.json
```

A loss before the first win at a position is a new attempt. After that win,
all later visits there count as replay time. The filter drops visits to the
first two positions of a four-bout block once both have been won. It does
this either for the blocks ending at 40 and 60 or for every block. The
filtered time assumes unchanged downstream outcomes, purchases and tactics.
It cannot predict which wounds or equipment a player would actually carry.

The pilot defaults to the historical four-stage schedule for reproducibility.
To use the two-stage checkpoints of a new solo Evolution Legionary campaign
in the full game, pass `--midpoint` and use a **new** directory.

```sh
python3 -B tools/campaign_series.py /tmp/saves-every-two --players 1 --midpoint
python3 -B tools/campaign_progress.py /tmp/saves-every-two
```

The game saves on winning positions 2, 6, …, 62 in addition to the usual
four-bout checkpoints. Boss rewards stay on the four-bout schedule.
Retries for weapon adaptation count from the new segment start. Each
combat logs `midpoint: true`. The audit checks the matching two-position
rollback rule, the retained wallet and the absence of duplicate win credit.
The rule is part of the persisted run configuration. Do not combine
these rows with standard journeys or the four-position replay projection.

## A cheaper pair on solo checkpoint retries

Use a fresh directory for each run and change only the armour option.
This compares the usual melee shopper with a pilot who sometimes buys
two lighter pieces after the full helm is refused.

```sh
python3 -B tools/campaign_series.py /tmp/control --players 1 --midpoint
python3 -B tools/campaign_series.py /tmp/budget --players 1 --midpoint --budget-armour
python3 -B tools/campaign_progress.py /tmp/budget --json
```

Omit `--midpoint` from **both** runs for the historical four-stage schedule.
The budget option sets `budget_armour` to true in every continuous case
and uses `midpoint-budget-armour-p1` or `budget-armour-p1` as its ID. The
same flag must be present on every resume. The probe rejects co-op, host,
fixed loadout and dedicated hunter configurations.

The pilot keeps its usual care, weapon and shield priorities. It considers
the pair only on a repeat visit to the opening fight of a saved segment,
while wearing no armour, after failing to afford a Murmillo helm. It skips
boss stages. Both pieces must fit the remaining purse at the smith's current
prices. With 95 denarii the skull plate and leather jerkin cost 45 each,
leaving 5 before supplies. The usual walk-in save retains both purchases.
Normal upgrades, adaptation to archery and actual trade-in credits still
apply. Compare replay time, supplies and later upgrades as well as wins.

Visits log `budget_armour`, `unarmoured_on_arrival`, receipts and the
departure loadout. The audit checks policy consistency, the refused helm,
both payments and the checkpoint retry. Its `budget_armour_attempts`
lists visits that bought the pair. Historical runs omit these fields.
The experiment changes only the disposable shopper.

## Did the runner reach the archer?

Add `VA_JOURNEY_PURSUIT_TRACE=1` to a continuous multi-seat probe
or to a fixed lineup. Every team fight reports a `pursuits` array. Each
record identifies the original runner and target, first observed order time
and planned end in simulated seconds, ordered physics ticks, smallest
horizontal torso distance in metres while alive, and positive direct
contact damage by that runner to that target. Observe the original pair
through two seconds after the planned sprint end to allow for the attack
after closing. A new order cannot begin during that window. A null distance
means there was no live sample. Being within three metres by itself does
not prove weapon contact. An empty list and a positive `pursuit_ordered`
indicate that the probe missed the order. Review such cases separately.

## First-lap balance checks

Use a separate directory for each build and seed. Call the series runner once
per starting seed. To inspect finished or interrupted series, regenerate an
audit with `campaign_progress.py --json` from that series' ordered segments.
Keep the logs of any discarded timeouts alongside the audit.

```sh
python3 -B tools/campaign_completion.py --json /tmp/arm-a/seed-*/audit.json
python3 -B tools/campaign_balance.py /tmp/arm-a/bouts.csv --curve research --output /tmp/arm-a/targets.json
```

The completion report counts victories through stage 64 by 80, 120, 160 and
240 decided bouts, including retries. A complete audit requires a saved
second lap. The bounds include all starts. The Wilson interval describes
only known outcomes. Never pool different builds, pilot strategies, or
branches of a shared history as independent seeds.

The optional research curve follows the [balance plan](../docs/CAMPAIGN_BALANCE_PLAN_HE.md).
It interpolates first-visit goals by position and reports boss encounters
by their actual ladder IDs, including reordered gate choices. Keep the
default curve for historical comparisons. Neither curve affects gameplay.
