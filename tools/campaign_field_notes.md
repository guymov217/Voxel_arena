# Legionary campaign field notes

## Duo opening checks after 326f44a

Two Venom Hunting Bow pilots, fixed seeds 5 and 6, Colosseum, Godot 4.7.2 headless at 120 steps per second. All 12 seat fingerprints matched. The table sums incoming direct damage over two openings per encounter. Each observation stops at the decision or 2,880 physics steps. One baseline 58 ended in a loss at 20.30 seconds. All other baseline and final openings reached the cap without a decision. These totals include unequal exposure at 58 and exclude ongoing bleeding.

| Selected bout | Before | Final | Entry rule for a regular pair |
| --- | ---: | ---: | --- |
| 38 | 730 | 443 | Two opponents first, third scheduled at 6 s. A wound can bring the berserker at 12 s or later. |
| 58 | 574 | 426 | Two executioners first, third scheduled at 6 s. A wound can call the first brute from 10 s. The next normally follows 5 s later. |
| 63 | 202 | 202 | Original two-second spacing retained. |

Clearing the gate early can speed up arrivals. Blocked entries wait for space. For the pair at 58 the second brute has a two-second minimum gap and a separate warning. The authored rosters, rewards and bow mechanics are unchanged. The experimental five-second gap at 63 raised the total to 316, with damage lower in one case and higher in the other. In a separate continuation of attempt 141 it rose from 171 to 182. We dropped that change.

On the same synthetic campaign save at attempt 128, simply spacing the late wave still produced a loss at 13.70 seconds. Delaying the third opening opponent as well kept the encounter undecided through 23.99 seconds. Outgoing direct damage rose from 14 to 95 during those different observation windows. This is one replay with prior skills, purchases and injuries. It cannot establish a change in the chance of winning.

The [short paired check](campaign_journey.md#short-two-archer-check) also compared the final archer policy against an older aim estimate. Outgoing direct damage totaled 484 with the reference policy and 355 with an 18-sample delay. Damage fell in 5 of six cases. No human players participated. Experienced players can coordinate targets and tactics while newcomers may struggle with aiming and movement. Test those hypotheses separately by skill and team size.

## Sustained archery in Evolution

Tested on one headless Godot 4.7.2 host, 120 fixed steps per second. Each seat used its normal input path. This covers local and guest seats on the host. It does not test real network jitter, human aim or rendered clients.

The first comparison holds starting equipment constant. All 24 seat fingerprints, the order of the ten cases, arenas, aim mode and seeds matched on all three runs. Each archer had a Venom Hunting Bow, one frost arrow and one bodkin. Read these as encounters with a selected set of enemies. A campaign includes progression, purchases, skills, injuries and retries, all absent here.

| Setup | Wins | Median duration | Direct damage taken by all parties | No direct hit or blood drop |
| --- | ---: | ---: | ---: | ---: |
| Before this pass, 5912039 | 10/10 | 31.58 s | 1,377 | 4/10 |
| Intermediate experiment | 10/10 | 59.42 s | 3,197 | 3/10 |
| Final bow rules, 5488889 | 8/10 | 76.78 s | 3,886 | 2/10 |

The intermediate run added draw interruptions, corrected missed contacts and duplicate shots, charged stamina and shared free venom. The final run also changed movement with a taut string, scaled secondary effects with string travel and cancelled held shots on disconnect, stow or drop. Duration rose in nine cases and direct damage taken rose in six compared with the control. The two losses were the pairs at 43 and 55. At 59 the pair won faster and took less direct damage. The three Hydra encounters were still wins in under 22 seconds. One solo matchup cannot establish the solo win rate.

For replication, use [the fixed lineup](campaign_journey.md#fixed-late-game-lineup), the same case list and a single worker in both builds. This produces the ordered VA_JOURNEYS value.

```python
import json
pairs = [(60,2),(24,2),(60,4),(43,2),(38,3),(59,2),(49,4),(60,1),(55,2),(37,2)]
print(json.dumps([dict(fixed=s, players=p, bows=p, seed=5, seconds=360) for s,p in pairs]))
```

Use `python3 tools/campaign_archery.py --expected 10 before.log after.log` to check the complete logs. The blood column sums each seat's entry value minus its observed minimum. It can miss blood lost after healing. The contact column excludes ongoing bleeding.

### Separate controls before the final bow rules

* Trained shield users reacted to a visible draw in regular group bouts. In six paired two-seat encounters the number of intercepted contacts rose from 10 to 34. The parties won 5/6 in each build. At 55 with seed 5 the pair took 90.22 seconds instead of 59.73 and blocked contacts rose from 4 to 19.
* Five of eight paired multi-head boss cases ended in a knockout of the main head while another head was active. With the head and wound changes there were zero such knockouts. The eight revised encounters ended in death from wounds. Mean duration rose from 13.07 to 17.49 seconds.
* At 43, the solo spear controls lost 8/8 with each aim policy. The deliberate low aim trial logged 118 point contacts in each set. Redirecting toward the nearer thigh increased clean point contacts from 69 to 73 and recorded spear damage from 1,410 to 1,993. The trial changes only the optional test pilot.

### Continuous routes

One reference group per row. Seed 5, 150 opening coins per player, normal shopping and settlement, starting with the default tactic switches in `campaign_series.py`. The solo save experiment used the earlier gameplay build with two-stage saves. The second solo and untuned parties used the shield, wound and head corrections in 5912039. The last pair started a new campaign under the final bow rules. All earned the stage 64 win. The first-win column counts one settled decision per stage. Replay time is the share of active fighting spent on previously won stages.

| Group | First wins / 64 | Fights | Losses | Replay time | Closing balances |
| --- | --- | ---: | ---: | ---: | --- |
| Solo, extra saves (base) | 49/64 | 163 | 71 | 43.7% | 2425 |
| Solo, budget equipment | 50/64 | 154 | 55 | 33.4% | 3006 |
| Two, before bow tuning | 63/64 | 74 | 5 | 1.6% | 16636, 6515 |
| Three, before bow tuning | 62/64 | 70 | 4 | 6.8% | 4239, 8776, 15901 |
| Four, before bow tuning | 61/64 | 74 | 6 | 6.8% | 7457, 7443, 9647, 12593 |
| Two, after bow tuning | 52/64 | 175 | 52 | 34.5% | 10509, 9221 |

Two observations hit the 480-second simulation limit under the earlier rules. Neither awarded money nor advanced the campaign. The first solo run resumed from settlement 143 before stage 47 and enabled the pilot's paid refit with `VA_JOURNEY_REFIT_FROM=144`. Four seats resumed from settlement 72 before stage 63 and enabled moving draws with `VA_JOURNEY_KITE_FROM=73`. The table counts settled outcomes after recovery and omits the two discarded timeouts. They remain important potential stalemates. Those routes are not clean controls of one variable.

The new pair also had an unresolved stage 58. One survivor, unable to stand but still capable of fighting on the ground, remained near an enemy at the 480-second simulation limit. No purse was paid. The last settled state was 127. The resumed pair tried moving draws from 128 with `VA_JOURNEY_KITE_FROM=128`. This only changes the probe's inputs and ammunition choice. The timeout is separate from wins and losses. The underlying ground stalemate remains a risk worth testing.

From the same settled state after 127, a separate pilot test enabled `VA_JOURNEY_SPACE_FROM=128` instead of moving draws. The original pair needed 23 fights (10 losses, 1,381.10 seconds) through the first victory at 60. The spacing variant needed 8 (2 losses, 631.89 seconds). That variant also buys more frost arrows and aims differently. These are two continuations of a single save. The alternative later timed out at 63 and also used moving draws from attempt 141, outside this comparison.

The first pair used two bows from attempt 27 and won 48/48 of those fights. The revised pair brought a single bow at 27 and the second at 66 after more checkpoint retries. They won 72/110 fights carrying two bows, including retries. Their most frequent losses were at 58 (13), 38 (6), 63 (5), 42 (4). Opponents also use the draw rules. Different spending, party composition and routes after losses make the fixed lineup the better test of the weapon itself.

The intended mean across first visits is 81.99%. Repetition is concentrated in a few encounters. Test the hardest waves and mixed parties before any further blanket change. A single route cannot demonstrate a smooth difficulty curve. No shop price or payout was changed in this pass.

## Follow-up on the campaign branch

The four primary runs finished the first lap. Each has 64 first decisions, 64 retained victories and a checked ledger for each player. These are observations from one group per size. The target mean is 81.99% across the 64 positions. The chapter and party-size requirements in the [balance protocol](campaign_balance.md) remain unmet.

| Seats | First wins / 64 | Fights | Losses | Time replaying cleared stages | First 43 | Closing purses |
| --- | --- | ---: | ---: | ---: | --- | --- |
| 1 | 50/64 | 278 | 98 | 68.2% | win, 77.21 s | 2591 |
| 2 | 63/64 | 74 | 5 | 1.9% | win, 42.30 s | 16853, 9497 |
| 3 | 62/64 | 71 | 4 | 2.5% | win, 71.08 s | 9116, 10991, 15700 |
| 4 | 63/64 | 70 | 3 | 3.2% | win, 178.89 s | 6155, 10144, 10567, 9627 |

Use [the series runner](campaign_journey.md) with seed 5, one worker, 480 seconds per bout and the default changes of tactic. Use an isolated directory for each group. The comparison uses the same policy as the historical runs below. All four groups used the Colosseum and Dragon Lair, with real combat and settlement on a single host. Other arenas received structural validation only. This does not test real network latency, rendered clients or player enjoyment.

These are development runs. The groups ran with the new pursuit, co-op boss bleeding and price rules before the subsequent bear fix. Solo used the split opening at 38 from the start. The bear correction and the split at 58 were loaded on its scheduled process restart at attempt 133, before reaching either 54 or 58. The full series was not repeated from scratch on one frozen final revision. The controls below isolate individual changes. Keep the baseline at `cc7e0c5` and avoid treating an entire journey as an A/B test of one variable.

### Pressure and retries

* The solo pilot lost 13 times at 37, 13 at 38, 0 at 46, 30 at 58 and 6 at 59. The share of time replaying cleared positions in chapter five reached 82.0%. Losses later in a checkpoint segment force additional exposures to earlier fights. The pair and trio still lost five and three fights at 18. The four-seat group lost three times at 42.
* The six-second second executioner entry gave 2/8 wins at 38 and 1/8 at 58 versus 0/8 immediately before each split. Each comparison used six archer seeds and two spear seeds in that order. At 58 the control already included the spaced brutes. Against three bow seeds per encounter, the earlier spacing and two-active limit changed wins at 46 from 0 to 2 and left 58 at 0. Roster and first-entry difficulty are separate from the cost of retries.
* At 43 all four continuous groups brought at least one archer and earned skills. The paid spear control still lost 8/8 with early direct damage averaging 84.14 versus 89.70. Giving the spear its preferred range reduced time inside the ordinary thrust threshold from 54.6% to 49.0% of eligible standing ticks. Both versions lost 8/8. The two-seed experiment holding back the second melee fighter while limiting active enemies to two also lost 8/8. It was dropped.
* Across six controlled party boss fights median duration rose from 13.11 to 15.31 seconds. All were wins. Two archers with venom bows won 8/8 late bosses with live head correction and 8/8 with the head sampled alongside the torso. The number of fights without positive direct damage was seven and eight respectively. Requiring unchanged blood as well brought those counts to six and seven. Direct contact totals omit damage over time.
* In a separate solo run the player spent 459.31 seconds continuously down or rising at 54. The 480-second timeout paid nothing. A replay showed a bear driving the player into the wall after the rise animation had finished. A normal recovery step after a half-second physical stall brought the longest such period to 8.91 seconds in the checkpoint replay. The fight ended in 40.38 seconds. This includes recoverable off-feet time outside the narrower able-down measurement. The pilot could still strike on the ground.

### Co-op archers

From position 17 the co-op groups won all 90 ordinary fights and all 30 boss fights entered with at least one bow. An order to pursue was observed in 42 of the ordinary fights. The observation does not isolate the effect of a bow, of the other seats or of training.

A follow-up with fixed equipment compared seat/bow counts 2/2 at 38, 43, 58 and 59, 3/1 at 38 and 43, and 4/1 at 58 and 59, seed 1. All 22 seat fingerprints matched. The experiment retained an existing pursuit for at most 0.25 seconds through a gap between nocking and the next draw. Both groups won 8/8. In the control, 7/15 orders brought the runner within three metres and 4/15 led to positive direct damage to that archer in the observation window. In the experiment these counts fell to 5/13 and 2/13. Total party damage from all sources of direct contact went up from 3,305 to 3,868. No demonstrated improvement in the targeted behavior. Keep the measurement tool and leave the redraw change out.

### Solo checkpoint comparison

First visits can conceal replay costs. The solo pilot won 57 and 58 on entry but fought 40 times at 57 and 37 at 58. At 59, delaying the archer and waiting for room before the Praetorian still gave 2/8 wins in both matched groups and increased median duration from 26.8 to 50.7 seconds. The saved repeat of attempt 238 lost in both conditions. The change was rejected.

In a disposable copy of the settlement after attempt 237, keeping an extra save at the entrance to 59 gave six defeats at 59, then victories at 59 and 60. From attempt 238 through the win at 60, the primary took 30 fights and 1,090.01 seconds. The extra save took 8 fights and 220.59 seconds. The first replayed loss lasted 39.63 seconds, matching the unmodified replay in a separate process. It differed from 29.82 seconds in the uninterrupted primary. The exit purses were 2,637 and 2,727. This comparison shares its history and changes subsequent seeds and injuries. It cannot establish the effect over a full run.

A separate 12-attempt opening with the extra saves and seed 5 reached 5 after ten fights (211.69 s, 209 coins) versus seventeen (312.94 s, 260 coins). Three losses at the first boss restored the walk-in at 3 with 11 coins each time. After two losses at 5 the probe stopped at its configured limit. It retained four win credits and reconciled 150 opening + 474 credits − 529 spending = 95 closing. The four-position control rolled new runs after early losses. The first boss itself can therefore differ.

Filtering the primary log with [the replay tool](campaign_journey.md) removes 117 fights and 4,660.33 seconds after wins at 38 and 58. The remaining replay share is 40.7%. Extra saves every two fights would yield a projected 19.5% here and 26.9% in the historical solo control. These estimates hold later results fixed. The two-position trial is available only in the solo test harness.

### Spending

The solo control traded for a plain bow at 9 with seven coins on hand. The previous price allowed permanent poison on the same purchase. This confounds the solo results. The game now quotes a stock repair at most at its net replacement cost and charges for permanent ammunition. The group bonus remains at 20%. Replaying the new retained purchases with a 15% bonus from 49 puts four of nine participants below zero at some point. Starting at 57 leaves all those purchases affordable but cuts only 403 coins per participant. These calculations assume unchanged purchases. A final purse alone overstates earlier affordability.

Across 4,744 recorded offers, 4,645 were paid and 99 declined. All ten retained balances reconcile. Across first player visits, 0 of 626 known minimum readiness costs exceeded the current balance. 14 costs were unknown. This measures basic access to movement and an attack, far below the cost of full treatment or a preferred loadout.

Two exploratory solo routes shared the first 64 attempts with each other. The original took 272 settled fights and the version allowed to buy a venom bow later took 263. The latter is a genuine purchase with a 50-coin reserve. Both resumed after attempt 240 with the split at 58. In the original, wins there went from 0/17 to 4/11. On the refit route they went from 3/36 to 4/7. These are different attempts with differing equipment and injuries. Keep these routes separate from the primary table.

### Validation

The extended Godot run passed 602 tests. A yard rest test failed once in an earlier pass and succeeded alone and on reruns. A deliberate interrupted-save test logs a write error. The final probe changes passed all five journey tests and the Python campaign suite passed 50 tests. The structure audit found no errors across 444 configurations and 12,288 gate choices. The extra checkpoint projections, short probes and rejected AI variants are outside the main four journeys.

## Historical baseline at `cc7e0c5`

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

### Post-bow follow-up and separate combat probes through 9f99d8b

One seed-5 pilot party per size, Evolution Legionary ladder, 64 positions. These are descriptive records. The historical routes and the new routes diverged in purchases, equipment and tactics. Neither route measures a human completion probability. The newer AI changes were tested separately from these campaigns.

| Party | First starts won / 64 | First decisions won / 64 | Decided bouts | Losses | Unresolved attempts | Boss first wins |
|---|---:|---:|---:|---:|---:|---:|
| Historical trio | 62 | 62 | 70 | 4 | 0 | 16/16 |
| Post-bow trio | 59 | 59 | 84 | 10 | 0 | 16/16 |
| Historical four | 60 | 61 | 74 | 6 | 1 | 16/16 |
| Post-bow four | 60 | 62 | 81 | 7 | 3 | 16/16 |

Both post-bow parties missed the 80-decision budget and finished within 120, without a reset. The trio lost four times at 42 and three at 51. Four seats lost twice at 21 and five times at 51. Both won their first visit to 43. Neither size demonstrated the intended rare finish. Do not raise difficulty globally on this evidence.

- The post-bow code was frozen at b47cef3. The original 83-decision trio emitted stale collider errors at attempt 65. Exclude it. Keep the verified prefix through decision 61 and resume from the saved state before 62 with only the skin guard from 9f99d8b. The clean replay finished at 84. Replay trajectories differed.
- Four seats reached the 480 s simulation limit at 23, on a return to 49, and at 63. Keep those attempts separate from the settled ledger. Resume from the preceding state with a paid bow purchase policy at attempt 25, a moving draw at 54 and the spacing policy at 80. No timeout paid a reward. Retained win credit / retained net spending was 173613 / 146280 for three and 230531 / 192549 for four. These totals cannot establish affordability for each seat.
- With matched shopping records and the original policies, the isolated ground spacing change still timed out at 23. Adding the failed pickup limit yielded a win in 244.55 s. The combined candidate resolved the saved return to 49 in 86.08 s. No forced outcome or free weapon.
- In six 24 s opening comparisons, all 21 seat records matched. A flank increased total damage taken at 46 and 55 for both sizes. At 59 the changes had opposite signs, so it was left alone. In separate whole fights with the combined candidate, four seats still won 55, taking 308.16 s against 41.42 s on the saved reference. Check for excessive duration before extending the flank. The comparisons cover multiple changes together.
- Four historical dragon saves against 1c5c4a9 and 0fdd0a3 gave wins at both revisions. Times in seconds from one to four seats were 43.02 to 43.00, 39.24 to 46.11, 36.48 to 32.33 and 30.29 to 30.86. The last archers in the larger parties spent 4.20 and 1.98 seconds burning, previously zero. More exposure did not translate into a loss in this sample.
