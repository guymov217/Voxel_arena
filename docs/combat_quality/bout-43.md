# Bout 43 · Under the Arrows

The twelve additional fights ran in a project mirror using Godot 4.7.2 headless, 120 Hz, a 150 s limit, combat critic enabled and a single worker. Seeds 1, 2 and 3 each ran once with novice, aggressive, guard and fast. The arena was the Colosseum with the evolution rules, no hazards or decrees. The controls are the same four pilots and seeds in the archived post-groups run. The gameplay scripts of both mirrors compared byte for byte.

## Results

| Measure | Fixed kit | Paid equipment and training |
|---|---:|---:|
| Wins | 0/12 | 0/12 |
| Defeats before 12 s | 4/12 | 2/12 |
| A fall before 12 s | 7/12 | 6/12 |
| Both reinforcements arrived | 8/12 | 10/12 |
| Median observed duration | 16.505 s | 18.435 s |
| Median longest time down | 1.500 s | 1.575 s |
| Median damaging contacts taken | 19.5 | 43 |
| Median damaging contacts delivered | 21.5 | 25 |

The paid build lasted longer in 6 of 12 pairs. The median within-pair time difference was +0.62 s. Several damaging contacts can belong to one attack. Longer survival can include time spent down.

| Seed | Pilot | Fixed seconds | Lorica only seconds | Paid build seconds | Paid result | Cause |
|---|---|---:|---:|---:|---|---|
| 1 | novice | 48.15 | 37.95 | 29.57 | loss | unfit |
| 1 | aggressive | 14.32 | 15.60 | 19.06 | loss | ko |
| 1 | guard | 9.41 | 37.84 | 25.42 | loss | bleed |
| 1 | fast | 17.39 | 19.99 | 32.65 | loss | wounds |
| 2 | novice | 15.62 | — | 14.65 | loss | ko |
| 2 | aggressive | 7.66 | — | 22.66 | loss | ko |
| 2 | guard | 6.93 | — | 28.87 | loss | ko |
| 2 | fast | 20.57 | — | 17.69 | loss | ko |
| 3 | novice | 9.36 | — | 10.66 | loss | ko |
| 3 | aggressive | 19.22 | — | 11.28 | loss | ko |
| 3 | guard | 17.86 | — | 17.81 | loss | ko |
| 3 | fast | 18.41 | — | 15.61 | loss | ko |

The first two seeds put a greatsword and gladius in the opposing hands. Seed 3 paired a mace with a gladius. The fixed control lost 8 to wounds, 2 to bleeding and 2 to knockout. The paid build lost 1 to wounds, 1 to bleeding, 1 to incapacity and 9 to knockout. Five of those nine knockouts coincided with a death event and ended on a head contact. Four concluded with positive vitality. In seed 3 the guard took three logged head contacts during one verified release at 17.667, 17.675 and 17.800 seconds. This warrants a replay with attacker and weapon IDs, shield pose and concussion change per physics step. Contact timing alone cannot assign the knockout to a single blow.

The fixed control uses a gladius, round shield, helmet, manica and greaves. The paid build adds a lorica **and** training. The separate previously logged lorica-only arm covers seed 1 alone. In that subset, training increased duration in 2/4 pairs. Median duration went from 28.915 s with lorica alone to 27.495 s with lessons. A causal estimate of training alone across all three seeds is unavailable.

## Money and fighter checks

The script credited 42 wins through the campaign settlement code and reloaded the save at every step. Only the twelve bouts at stage 43 were fought. An all-win route omits treatment, battle wear, repairs and other optional spending. Boss rewards, consumables and active skills were excluded from the isolated combat setup.

| Budget | Denarii |
|---|---:|
| Starting purse | 60 |
| Total pay from 42 settlements | +18,566 |
| Stage 4 gladius, round shield, helmet | −260 |
| Stage 43 manica, greaves and lorica | −260 |
| Available for training | 18,106 |
| 48 sessions | −10,320 |
| Remaining | 7,786 |

Each of the six ordinary abilities used the actual trainer purchase function, spending 40, 70, 110, 160, 220, 290, 370 and 460 denarii. The sale raised each ability to 24 points, at 1,720 denarii per ability. The probe passed the campaign modifiers to Match.setup and asserted all six on the resulting fighter each time. Armour weighed 17.496 kg.

| Multiplier | Paid hero | Opening Murmillos |
|---|---:|---:|
| Strength | 1.3130 | 1.45 |
| Blow | 1.3130 | 1.36 |
| Wind | 1.3130 | 1.40 |
| Toughness | 1.3130 | 2.26 |
| Footing | 1.3130 | 1.45 |
| Bleed | 0.4122 | 0.55 |

The hero bleed modifier includes the normal 0.6 player factor. Enemy parameters refer to the two initial combatants.

## Scope

These are automated fights on three seeds. Different pilots on the same seed encounter the same opening equipment. The bot auto-faces its nearest target and bases defence on that target's right-hand weapon. A human can manage both threats differently. This test measures feasibility for these builds and pilots. A follow-up should hold the lorica fixed and compare the current and multi-threat defensive pilots with and without paid training.

## Follow-up on campaign-evolution after 7b3aa5b

Keep the earlier table as a separate cohort. A fresh control on the current branch
reproduced all twelve JSON fight records of the preceding balance run. Each run
used one worker, 120 Hz headless, the Colosseum and the same four solo styles.
The production defaults have no new combat modifiers.

| Opening test, seeds 1–3 | Wins | Defeats before 12 s | Median observed seconds |
|---|---:|---:|---:|
| Fixed kit | 0/12 | 5 | 14.97 |
| First return to guard, 500 ms | 0/12 | 7 | 11.18 |

The optional debug switch `VA_CAMPAIGN_TRIALS=regroup` delays the same
attacker's next decision against the same target. In the separate [response
probe](../../tools/campaign_response.md), the next commitment moved outside
the first 1.25 seconds in ten of fifteen openings. Existing blade motion can
still cause contact. Leave the trial off. These results provide no evidence
that it resolves the early losses.

| Purchased spear and scutum, seed 1 | Without cuisses, seconds down | With cuisses, seconds down | With cuisses, outcome |
|---|---:|---:|---|
| Novice | 29.66 | 6.38 | Bleeding |
| Aggressive | 33.17 | 5.00 | Unfit |
| Guard | 13.98 | 0.61 | Knockout |
| Fast | 25.41 | 90.06 | Unresolved at 150 s |

These are longest consecutive periods on the ground, including time still
able to attack. The [loadout probe](../../tools/campaign_kit.md) verifies
the actual armament and six training modifiers on the first tick. It uses
a hypothetical budget. The extra bronze thigh plates cost 55 and increase
armour mass from 35.11 to 42.17 kg. Three styles spent less time down. The
fourth lost leg function at 59.95 s and was still on the ground at cutoff.
The two archers released 110 arrows over the full fight. A follow-up should
measure how often an injured player can close to melee and land a strike
against surviving archers. Do not infer a general equipment recommendation
or the human win rate from just one seed.
