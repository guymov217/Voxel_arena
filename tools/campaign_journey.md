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

## Conditions

* 96 starts per seed cross 1–4 seats, two openings (new, reset), three route preferences (ladder, other, crowd) and four shopping policies. Unavailable cards fall back to the first gate choice. Actual balances are observed even when an experiment changes the reset amount. A mixed opening signals a protocol error.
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
| repairs | Cap stock armour repair at net replacement cost. |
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
