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
