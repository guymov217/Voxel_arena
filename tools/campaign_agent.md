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

The yard and skill save boundary has a separate scripted test. Run `--test test_campaign_journey,test_campaign_evolution` to check progression. The six-giant training reference in [giant_agent.md](giant_agent.md) keeps the previous roster including the Troll. It does not enable the campaign-only systems.

## Reproducing pictures

With a display, launch once with `SHOT_DIR=/tmp/actors ONLY=nemean ON_SAND=1 godot --path . -- --probe campaign_model_shots` for matched before/after game renders. Omit `ON_SAND` for neutral lighting and four views. Use `ONLY=talos` for the heel, or `CLASSIC=1` for the low-detail renderer. `SHOT_DIR=/tmp/ui godot --path . -- --probe campaign_ui_shots` checks text layout without live gate actors.
