# Paid loadout probe for Under the Arrows

Run this separate probe for solo Evolution stage and bout 43. The ordinary
`campaign_agent` keeps its fixed equipment. Use Godot 4.7.2, an imported
checkout, and the same worker count for both runs.

```sh
VA_COMBAT_CRITIC=1 FIRST_SEED=1 SEEDS=1 godot --headless --fixed-fps 120 --path . -- --probe campaign_kit > spear.log 2>&1
KIT_MAIN=gladius VA_COMBAT_CRITIC=1 FIRST_SEED=1 SEEDS=1 godot --headless --fixed-fps 120 --path . -- --probe campaign_kit > gladius.log 2>&1
```

The first command buys a spear and scutum, tempers the shield and hones the
point twice. The second changes the main weapon to a gladius. Both equip a
Murmillo helm, steel lorica, two manica guards and steel greaves. The offhand
shield leaves the spear in one hand. Set `KIT_LESSONS=0` to compare with the
same equipment without training. The default is eight purchases for each of
the six ordinary abilities. `PILOTS`, `LIMIT_SECONDS` and `COURT` work as in
[campaign_agent.md](campaign_agent.md).

The budget starts at the campaign reset purse and adds ordinary base pay for
42 wins. Each purchase uses the prices, trade rules and training caps in the
game. Only bout 43 is simulated. The budget omits earlier repairs, medical
care, bonuses, skills and consumables. Use [campaign_journey.md](campaign_journey.md)
for full journeys with spending and injuries.

Check for a clean exit, no engine errors, one `CAMPAIGN_KIT` receipt list
and one `CAMPAIGN_AGENT` row per pilot and seed. The first physics tick
checks the purchased weapons, armour weight, party size and six training
modifiers on the actual fighter. Each fight's `kit` records costs, remaining
funds, starting reach, sharpness and armour mass. The agent reports contact
counts, not total damage. Treat timeouts separately from defeats.


## Leg coverage comparison

Run the same seed and pilot list with only `KIT_CUISSES=1` added to buy
bronze thigh plates at the ordinary smith price. The steel greaves cover the
shins. The additional plates cover the front of both thighs and add their
usual mass. Keep all other upgrades and lessons identical. Report time
down, ability to stand and wins separately. Statistically independent
evidence requires new seeds and independent player sessions.

## Ground combat regression

Use the same worker setting as for [journeys](campaign_journey.md), including
a clean disposable profile on each build. Keep the pilot order fixed.
Starting only the last pilot in a new process can change the initial
physics ordering and give a different fight.

```sh
trial=$(mktemp -d)
XDG_DATA_HOME="$trial/data" XDG_CONFIG_HOME="$trial/config" XDG_CACHE_HOME="$trial/cache" \
  VA_GROUND_TRACE=1 VA_COMBAT_CRITIC=1 FIRST_SEED=1 SEEDS=1 KIT_CUISSES=1 \
  PILOTS=novice,aggressive,guard,fast \
  godot --headless --fixed-fps 120 --path . -- --probe campaign_kit >"$trial/kit.log" 2>&1
godot --headless --fixed-fps 120 --path . -- --test test_ground_
```

Check the console for engine errors in addition to the test summary.
The trace is passive. Each `GROUND_TRACE` seat counts simulation steps in the
previous interval and positive damage events. A powered order is not a hit.
The full-bout bot fights use their own controls. The `GROUND_MOTION` test
acts through the manual command path and observes the arm's thrust for
60 physics steps, then 30 steps of renewed movement. The separate
`GROUND_BOW` scenario puts two bowmen opposite a conscious crawler for
12 seconds. It counts steps inside 1.6 metres, overlap and kick requests.
It does not assume that a kick lands.
