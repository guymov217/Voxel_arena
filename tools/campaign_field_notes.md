# Legionary campaign field notes

These four exploratory runs used the game rules at `59091ef`. The tools added in this branch change the study pilots and accounting. They leave the shipped encounters, pricing, graphics and damage unchanged. A single group per size does not calibrate human win rates or represent all 96 planned starting conditions.

## Continuous journeys

| Seats | First-visit wins | Total fights | Losses | Time replaying cleared stages | First encounter 43 | Final wallets |
| --- | --- | ---: | ---: | ---: | --- | --- |
| 1 | 54/64 | 159 | 43 | 39.8% | win, 59.18 s | 4365 |
| 2 | 63/64 | 74 | 5 | 1.8% | win, 37.17 s | 16749, 11879 |
| 3 | 62/64 | 71 | 4 | 2.6% | win, 66.44 s | 7056, 9904, 16816 |
| 4 | 63/64 | 67 | 3 | 0.0% | win, 77.53 s | 8984, 7323, 11146, 8546 |

Each group completed all 64 stages in order on its retained route and returned to stage 1 on lap 2. The first attempt at each stage still counts after a full reset. Solo restarted four times before reaching the first checkpoint. Stage 58 accounted for 18 solo defeats and forced 18 additional plays of 57. The pair and trio had five and three losses at 18 respectively. The four-seat group lost three attempts at 21, the opening of a checkpoint segment. Its 0% replay share therefore coexists with three defeats. It won stages 37, 38 and 63 in 295.77, 192.83 and 225.92 simulated seconds respectively. Audit long victories separately from losses.

Use the [continuous journey instructions](campaign_journey.md) and a separate directory per group. Use seed 5, policy 0, the ladder route, opening 150, Evolution, first lap, build and supplies enabled, and no campaign trial toggles. Use 300 seconds per fight to accommodate long wins. Individual processes resumed from the latest settlement. Non-settled, interrupted inputs have no outcome. A rerun in a different process can change physics ordering.

| Seats | Recovery from attempt | Adaptation from attempt | First bow purchase at attempt | Space from | Volley from |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 33 | 38 | 38 | 133 | 143 |
| 2 | 17 | 27 | 27 | — | — |
| 3 | 14 | 17 | 24 | — | — |
| 4 | 11 | 14 | 24 | — | — |

These were prospective changes to how the pilots played. All weapons, medical treatment, arrows and lessons used the real prices and individual wallets. Timing and loadout changes are confounded. The teams ran in one headless Match with guest credit and restoration, without network transport, loose arena props or rendered clients. The ladder in these runs used the Colosseum and Dragon Lair. The melee input tracks the nearest enemy automatically. The ranged pilot uses an eye-level aim ray. Other maps, player skill, human enjoyment and latency remain unmeasured.

## Isolated encounter 43

The [paid kit](campaign_kit.md) used a spear, scutum, six armour pieces including cuisses and eight lessons in each of six abilities. The loadout cost 11,345. Test the four pilots in order (novice, aggressive, guard, fast) in a separate process per condition and seed. Leave campaign skills and consumables out of these controls.

| Change | Seeds | Wins | Mean recorded incoming damage before 12 s |
| --- | --- | ---: | ---: |
| Ordinary roster | 1, 2 | 0/8 | 89.70 |
| Keep one archer | 1 | 0/4 | 90.00 |
| Remove both archers | 1 | 1/4 | 90.00 |
| Shield enters at 6 s | 1 | 0/4 | 97.93 |
| Greatsword enters at 6 s | 1, 2 | 0/8 | 42.48 |

The last row uses one longer replay for the seed 2 aggressive pilot. The incoming contacts matched through 150 seconds and the pilot bled out at 157 seconds. The timed-out attempt and the repeat of the first pilot count only once. In the ordinary roster the two melee fighters accounted for 79.6% of recorded direct damage. This includes kicks and excludes ongoing blood loss. Delaying the greatsword reduced early damage by 52.6% without producing a victory. All four continuous groups reached the encounter with at least one archer and earned skills. Do not attribute the difference to the bow alone.

## Economic checks

The retained solo wallet reconciles to 60 opening plus 49,586 credited less 45,281 net spending. Another 40,136 in net purchases reverted after losses. In the trio the respective clinical expenses were 11,824, 8,106 and 1,163. Retained income includes the difference between displayed pay and actual credits, reported separately where the source is unknown.

Arm guard repair bills were 80, 87 and 91 for the left arm and 69 for the right. The net repurchase price was 35 in each case. Across five paid repairs the difference was 232. The opt-in repair experiment now has a regression test for these bills. A fixed-shopping calculation lowering the favourite bonus from 20% to 15% at the start makes at least one purchase infeasible by stage 5 for both the pair and the trio and by stage 4 for four seats. This is an affordability calculation, not a new playthrough. Keep the default purse pending independent validation. A missing minimum cost stays outside the denominator. Free unarmed attacks may satisfy a minimum quote even for an injured character unable to hold a weapon.
