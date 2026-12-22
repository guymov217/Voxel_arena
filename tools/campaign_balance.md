# Campaign balance v3

Run from the repository root with Python 3.10 or newer. No packages or game engine are required.

```sh
python3 -B tools/campaign_balance.py results/bouts.csv --output report.json
python3 -B tools/campaign_balance.py results/bouts.csv --baseline pilot/bouts.csv \
  --humans teams.csv --ratings ratings.csv --seed 23 --samples 10000 --output study.json
python3 -B tools/test_campaign_balance.py
```

The first command gives an exploratory report. For a confirmation study, freeze the reference mix from a separate pilot before collecting the new sample. Select one build, difficulty, first Legionary lap, natural progression and comparable equipment conditions per input file. Do a separate analysis of mid-campaign starts, fixed loadout tests and experienced or changing groups. Keep original exports. A successful process exit means the analysis ran, regardless of the outcome.

The default checkpoint interval is four stages. For the two-stage solo
Legionary study add `--solo-checkpoint-interval 2`. The option applies to
simulation and human solo retry statistics. Co-op still uses four-stage
segments, and first-exposure rates and pilot weights are independent of
checkpoint spacing. Use separate reports for different solo schedules.
When present, nonempty CSV fields `checkpoint_interval` (2 or 4) and
`midpoint` (true/false or 1/0) must agree with the selected study.

## Combat CSV

Use the UTF-8 header produced by `campaign_journey.py`. One row represents one **team combat** from the moment control opens. Host and guest copies would double count the same event. Rows are chronological within each stable group, including across resets.

```csv
id,players,attempt,stage,visit,bout,card,arena,result,seconds
run-01,2,1,1,1,1,ladder,colosseum,win,26.4
run-01,2,2,2,1,3,other,forest,timeout,150
```

* `id` uniquely identifies a run. `players` is 1–4. `attempt` increases within each run from 1. `stage` is position 1–64. `visit` counts visits to that position from 1. `bout` is actual encounter 1–64. `arena` is a stable map ID.
* `card` identifies ladder, other, boss or crowd. Main, alternate and regular are supported as lowercase aliases. Only ordinary and boss cards enter the primary rate. An optional `centre` or `fixed` flag of 1 or true excludes those tests. Other card labels remain in totals.
* `result` is win, loss, timeout, abandon, disconnect or error. `seconds` is finite nonnegative combat time.
* `group` is a stable pseudonymous roster ID. It is mandatory in the separate `--humans` file and defaults to `id` for independent simulation runs. Supply it for repeated rosters. Sizes must be stable. Optional `skill` defaults to intermediate. Label other groups explicitly. Intermediate means 3–4 wins in six prespecified calibration bouts. Keep mixed groups separate.
* Optional `control_seconds` measures the longest continuous loss of control while active and rescuable. Optional incident flags `unavoidable,double_lift,ghost_limb,save_error,guest_mismatch` use 0 or 1 for confirmed cases. Supply `survival,double_paid` on crowd trials to check missed bonuses. Measurement counts distinguish missing observations from measured zero incidents. Unrecognized columns are ignored.

## Reading the output

All rates are fractions. The simulation and human reports are separate. For each party size, `all` includes every start. `first` takes the first exposure per group and stage, including an unresolved first exposure in the starts denominator. A retry never replaces it. `win_decided` uses only wins and losses. `win_all` divides by all starts. `repeats` includes visits after a reset. Timeouts stay unresolved.

Stage targets start at 96% and fall by 0.4 percentage points through stage 4, 0.5 through 24, 0.4 through 44 and 0.35 through 64. The standardized rate weights each encounter and arena pair by its pooled first-start count in the frozen pilot, normalized per position. A missing or extra cell, or a cell with no decided attempts, leaves the estimate null. Without a pilot, pooled weights from the current file are exploratory. Each chapter gives its eight positions equal weight. A negative linear slope across all eight chapter means produces `declining_trend`.

Within each size, each bootstrap draw samples whole groups with replacement, carrying every stage together. The default is 10,000 draws with independent random streams by size. Chapter differences subtract the second size from the first draw by draw. The 95% percentile interval is withheld for fewer than two groups or fewer than 95% valid draws. Missing cells in a draw invalidate that estimate. Intervals are pointwise. A uniformly winning sample may produce a degenerate bootstrap interval.

* Chapter tolerance is ±6 points around target. All six pairwise differences per chapter use ±8 points. For each metric, a fully contained interval passes, a disjoint interval prompts review and overlap is inconclusive.
* Formal status stays incomplete without locked weights, 10,000 draws, 100 decided teams at **every** position, or with over 5% unresolved in a position or cell. Confirmed incident flags block acceptance. Add independent batches of 50 teams where needed, then validate on a fresh fixed sample.
* A deviation above 10 points from target or the preceding stage, or above 5 points between arenas for the same bout, prompts replication under matched conditions. Loss of control for 8 seconds or longer in over 5% of measured fights merits investigation. For survival cards, at least 15% of wins should miss the double reward.
* Retry metrics use all logged journeys. A segment starts at a checkpoint and spans the selected number of stages. Count attempts at its opening stage, including the successful one. Review a completed-segment median above 2 in chapters 1–6 or above 3 later, more than 25% of known team-segments still stuck after five tries, or median team time spent replaying previously won positions above 35%. Partial sequences are censored. Their unfinished attempts never count as quick wins.

## Optional human responses

Collect one response per consenting participant in the chosen segment survey. Use pseudonyms without names or chats. Supply a UTF-8 CSV with the header `group,respondent,counter,fun,lost,retry`. Use a unique respondent ID within each group, integer enjoyment 1–5, and 0 or 1 for the other responses. Counter means the participant can explain a possible response. Only participants reporting a loss enter the retry denominator.

The pilot needs at least 12 fully responding groups per size with some losing respondents. Check counter understanding ≥80%, median enjoyment ≥4 and retry interest ≥70%. No simulation receives an enjoyment score. These are metric checks. Release approval still requires independent replication and verification of saves, network behavior, physics and combat readability.
