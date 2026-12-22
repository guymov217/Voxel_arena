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

Use `KIT_SPEAR_AIM=1` for a separate spear control. This supplies the
pilot's chosen crosshair point on the first frame of each thrust and
keeps it in world coordinates until release. It never follows a moving
target mid-thrust. Compare `spacing.aim_presses` with the unassisted run
using the same seed, order, armour, shield and lessons. This option does
not change opponents or the input path of a live player.

For outgoing damage, set `KIT_SPEAR_TRACE=1` on both arms. The
`spear_output` object separates the paid spear's melee hits from all other
attacks. `dealt` and `taken` count damaging contacts. Use `spear.damage`
for summed direct impact damage, `clean_points` for damaging point contacts
that were neither stopped by armour nor blocked, and `by_part` and `by_target`
to locate the hits. A shield interception is inferred from a blocked
contact on a non-stone, non-invulnerable fighter in this encounter.

With `KIT_SPEAR_AIM=1`, add `KIT_SPEAR_LEGS=1` on the second arm to
sample the nearer usable thigh on a low thrust against a standing target.
`spear_output.marks` and `redirected` count decisions at button press.
A pilot that never picked the legs did not test this change.

Add `KIT_SPEAR_RANGE=1` in a separate run with the spear to use its normal
weapon spacing while it remains in the right hand. This overrides any
personality-specific preferred distance on the player pilot only. Other
pilots, the roster and damage rules are unchanged. Compare the same pilot,
seed and gear. Under `spacing`, `without_spear` counts ticks without a right
hand weapon classified as a spear, including broken or dropped weapons.
`standing_pair` counts ticks when the pilot has a spear and the pilot and
nearest target are standing. `inside_thrust` counts the subset closer than
70% of current spear reach. This measures positioning. A committed thrust
can continue at closer range.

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

## Matched archer comparison

Leave `KIT_ARCHERS` unset for the ordinary probe. Set it to `2` for the
instrumented full fight, `1` to keep just the first scheduled archer, or
`0` to finish against the two opening gladiators alone. These are diagnostic
rosters. They affect only this probe. All four opponent specifications are
drawn normally. Only the unused entries in the two pending queues are
removed, before the first simulation step. No actor is rerolled, moved,
killed or disarmed.

For a paired comparison, run each pilot and seed in a fresh process per
condition. This prevents a previous fight with fewer bodies from changing
the ordering of a later physics world.

```sh
out=$(mktemp -d)
for pilot in novice aggressive guard fast; do
  for n in 2 1 0; do
    trial="$out/$pilot-$n"
    mkdir -p "$trial"
    XDG_DATA_HOME="$trial/data" XDG_CONFIG_HOME="$trial/config" XDG_CACHE_HOME="$trial/cache" \
      KIT_ARCHERS="$n" KIT_CUISSES=1 FIRST_SEED=1 SEEDS=1 PILOTS="$pilot" \
      LIMIT_SECONDS=150 VA_COMBAT_CRITIC=1 VA_GROUND_TRACE=1 \
      godot --headless --fixed-fps 120 --path . -- --probe campaign_kit >"$trial/run.log" 2>&1 || exit 1
  done
done
```

Compare `CAMPAIGN_AGENT.archer_trial.drawn` and `rng_state` within each
pilot and seed. The roster records names, positions, armour and a checksum
of each entire loadout, including the bows omitted from play. Check the
existing `arrivals` field for actual entries. A defeated first wave may
advance the first entry. A fight that ends early may see fewer arrivals.

`opening` covers the fixed interval before 12 seconds or the end of the
fight, whichever comes first. It reports the last sampled time, blood,
vitality and stance, positive damage contacts in both directions, and ticks
with both opening enemies standing within two metres of the player's torso
at 120 Hz. In fights with no early entry the opening should match. Flag
diverging openings before interpreting results. `contacts_by_id` counts
contacts with each actor and the time of first damage in each direction
across the whole fight. Times of `-1` indicate no such contact. Names can
repeat, so use the actor ID with the critic's roster. A contact count
cannot establish a share of blood loss. Removing an archer also changes
movement, target choice and later random draws. This comparison measures
the effect of including that enemy, not a change to arrow damage.

## Second gladiator through the gate

Use `KIT_SECOND_MELEE=0` as the simultaneous control and `KIT_SECOND_MELEE=6`
as the gate trial. The other supported delays are 5 and 7 seconds. Run each
condition in a fresh process with the same pilot, seed and equipment.
Both keep the two archers unless `KIT_ARCHERS` explicitly overrides their
count. Omit both options to retain the original probe.

The headless setup rolls all four original specifications. Before any
simulation the test takes the second melee fighter out of the active roster
and hands his spec, ID and bot seed to the game's existing reserve queue.
That queue announces the gate, checks the space, and brings him in through
the actual spawn path. It can advance his entry after an early clear or
choose nearby open ground if the player occupies the gate. The independent
archer clock still starts at 12 seconds. It normally brings the first
archer in at 12 and the second at 14, with the original early-clear rule.

Check `archer_trial.second_melee.entered_s`, `position` and `verified`.
Verification checks the returning fighter's role, complete loadout, modifiers
and bot seed. A value of -1 means entry was not observed during the opening
window. Check `arrivals` separately for the scheduled archers. The drawn
roster and RNG state should match across conditions. Here the opening
contacts and time under pressure are intended to vary.

## Shield fighter first

Use `KIT_FIRST_MELEE=6` to bring the first rolled gladiator through the gate
after six seconds. `KIT_FIRST_MELEE=0` checks the same composition with a
simultaneous opening. Both require a two-handed weapon gripped in both hands
on the first gladiator and an equipped shield on the second. A seed that
fails this check is outside the comparison. Never defer both gladiators in
the same run. Leave `KIT_SECOND_MELEE` unset for this test.

Run both conditions with identical seeds, pilot order, `KIT_ARCHERS=2`,
`KIT_CUISSES=1`, and the same equipment. Each condition needs its own Godot
process and disposable profile. Check `archer_trial.first_melee` for the
actual time, position and verification. `verified` covers the returned
fighter's ID, original loadout, occupied hands, modifiers, slot and bot seed.
`on_time` requires arrival within one simulation tick of the target. Separate
early finishes, accelerated entry after a clear, blocked gates and any
unverified entries before comparing the six-second interval. The original
archer slots are preserved. Confirm the times in `arrivals`.

The four opponents, equipment and stats stay the same, while the first
target and the timing of pressure change. The result tests an entry order.
It cannot establish how much life a particular weapon removed. With
`VA_COMBAT_CRITIC=1`, the sum of `incoming[].contacts[].dmg` describes
recorded direct contact damage, separately from bleed, loss of control and
the visible vitality bar. Group duplicate archer names together for this
measure.
