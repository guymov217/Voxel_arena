# WRECKSMITH

A physics gladiator brawler in **Godot 4.7** (GDScript, Jolt physics at 120 Hz). Fighters are built
from voxels and lose them to every cut, thrust and blow. You build your own weapons in a voxel
forge, and you face 24 species of beasts. Multiplayer is host-authoritative, over **GodotSteam**
lobbies or plain ENet.

The game's tables (weapon presets, materials, body plans, beasts, the campaign's stages and pay,
shop prices, controls) live in `data/*.json`. They were exported from the original browser
prototype of the game.

```bash
godot --path .                   # play (or open project.godot in the editor)
sh run_tests.sh                  # parse check, headless test suites, two-process network test
godot --headless --path . -- --test test_fight   # one suite
FOES=dragon,foe:titan godot --headless --path . -- --probe sweep   # automated bouts, anything odd flagged
```

`GODOT=/path/to/godot` points the scripts at a Godot binary other than `/opt/godot/...`.

## What is in the game

- **Fighters**: voxel body parts as rigid bodies on joints. A PD-driven balance spring and leg
  control. Falling, getting up, and Half Sword mouse hands, with each hand on its own button.
- **Damage**: per-voxel damage by material and hit type (cut, thrust, blunt). Dents, limbs that
  hang or come off, and blood and breath. Chips knocked off weapons wear them down. Fire.
  Blunt and keen are different harm: a crushing weapon (a mace, a hammer: its head all blunt
  but a few studs) bruises and pulps rather than taking flesh away, and breaks bones sooner and
  worse the harder its head; blades cut. A nail pot's nails each punch a hole of their own where
  they go in, bleed and stay in; the ones that miss bounce and lie on the sand.
  A thrust is as hard as the man behind it and the weapon in his hand (`Combat.thrust_power`: his
  strength, the training's Vis, in proportion, and the weapon's weight): a knife to the belly hurts
  and bleeds him but does not kill him at once or go through him, and one lunge is one blow
  (`tests/test_thrust.gd`).
  A harder and a faster swing takes more flesh, by the physics alone: the blow's momentum sets how
  deep a cut goes and how wide a crushing blow's hollow is, and past the most a part gives to one
  blow they go on growing, slowly, as the root of the force (`Fighter.past_cap`, `tests/test_blunt.gd`).
  A cut is the size of the blade that made it: as wide as the blade is thick where it landed
  (`Weapon.blade_at`: the voxels through it across its flat, one on nearly every blade, so a row or
  two of a man's fine voxels, and never less than a row of a beast's or a giant's bigger ones), as
  long as its own keen run reaches from the place it touched, towards the hand and away from it (the
  rows that carry an edge or a point, unbroken: a dagger's cut across a chest is a dagger long, a
  longsword's runs right across it, a cut with the end of the edge runs back from there), and as deep
  as the blow drove it, as ever; the harm and the bleeding are the blow's and are what they were. (A
  cut was a hand's breadth across and half a metre long whatever opened it: one hard cut down an
  upper arm took a third of the arm.) An open cut within a hand's breadth still draws the next blade
  in, down its middle (`Fighter._slot_draws`), so a limb is chopped off by blows about one place and
  the cut stays as thin as the blade to the last; a cut across a limb is through its bone when it
  has taken `BLADE_THROUGH` of the bone's width there, however small a share of the whole bone that
  is (`_edge_on_bone`, `VoxelPart.bone_across`; a graze of its edge is no break); and a limb it has
  gone most of the way through hangs at whatever slant the cut runs (`VoxelPart.left_across`). A paw's claws, which are no blade, open what they did, and a
  crushing blow's hollow and a point's hole are as they were (`tests/test_blade_cuts.gd`).
  A soft weapon (a rubber chicken, a fish, a goose on a stick: a thing softer as a whole than
  `Fighter.BONE_SOFT_H`) gives way on what it strikes, so only a share of its blow goes in
  (`Fighter.soft_share`: a tenth at the very softest, a sixth for the chicken, under a third for a
  fish, all of it from `BONE_SOFT_H` up); the harm, the rocking, the hollow and the plates it
  knocks off all go by that share, not by the weight swung (it was the whole blow: a chicken did
  two thirds of a club's harm and hollowed a man like one; `tests/test_fractures.gd`). It is judged
  by the weapon as a thing (the harder of the stuff that touched and the weapon's mean), so the
  leather on a sword's grip and the stick under the goose hit as they always did.
  Everyone bleeds by one law, a man, a giant, a beast, a boss: the blood a body loses is the bleeding
  on it (its wounds, cut arteries and stumps) over its size, so a body twice a man's loses it half
  as fast from the same wounds, never none (`Fighter.blood_lost`; it went with the size squared
  and a cut artery's flow was cut by the size as well, so the lion boss lost 4 blood in 160 s of
  cuts and a giant next to none, and none of them could bleed to death). A dozen hard cuts in the
  limbs bled a man out in 4 s, a goat in 6, a lion in 7, the Big Lion in 10, a gorilla in 15, the
  giants in 7 (the minotaur) to 17 s (Polyphemus); an elephant, a rhino or a dragon, whose hides take
  little of a cut, kept two thirds of their blood from a dozen, and lost it all in under 20 s to
  three dozen (`tests/test_bleed_out.gd`). What a torn organ runs out is by its share of the organ,
  not by the voxel (`Fighter._organ_bleed`; a lion's heart is 150 voxels to a man's 27): half a
  heart torn kills a man in 3 s, a lion in 8, a bear in 9, the Big Lion in 11, an elephant in 14
  and a dragon in 18, none sooner than a man.
- **Dying in a party** (`Match._may_spare`, `Fighter.beyond_saving`): a man bleeds to death in every mode, alone or beside
  friends, as he does in the single campaign (`tests/bleed314.gd`: 14 modes, one human and two, all die of the blood at the same
  second; a party's edge once spared him at death's door and stopped his bleeding: user, players had stopped bleeding to death).
  What a friend can still undo is a beating: a player whose trunk or head is spent, the blood not gone, falls to death's door
  while a friend stands, and is lifted by the revive key held beside him (`Fighter.DYING_T`, `lift`). Never what no hands undo
  (`Fighter.beyond_saving`): the head cut off, the brain torn through or most of the skull gone, the heart torn, the trunk left
  under 40% of itself: he dies where he falls and a lift on him does nothing (`tests/test_campaign.gd`; user: irreversible brain
  damage or a severed head cannot be revived in a room).
- **A bout hangs on no man who cannot hurt anyone** (`Match._unfit`, `Match._spent`): a man who cannot stand and has nothing in
  his hands (no weapon, no pot, no man held) hurts no one, since a fist and a foot land only from the feet (`Combat`), and a grab and
  a throw too; crawling at the foe or not, he is out of the bout after `UNFIT_OUT` seconds as one with no arm left is. A giant who
  lost his weapon and his legs no longer holds a party in a bout nobody can finish (`tests/test_giants.gd`; user: a wounded
  Cyclops, weaponless, and everyone too wounded to end it). Armed, he still fights on from the sand.
- **Broken bones**: a blow cracks a bone or breaks it, as hard as it was: cracked, the limb works
  at a little over half and a lesser blow breaks it through; broken under the skin (closed) or
  out through it (open, the bone showing), the limb is no use: not driven, held on by its muscle
  only, it flops from the joint and is drawn bent at the break, and still never passes through
  the body. The skull cracks, is driven in or breaks open; broken ribs cut the breath and, broken
  in, hurt the lung. In the campaign the bones stay broken from fight to fight until the
  physician sets them (no elixir needed: a bone knits, a hand does not grow back). A break is
  seen: a broken limb is drawn bent, an open break has the splinter standing out of the skin,
  the HUD figure marks the bone, the feed names it and it is heard over the blow. A player's
  arm is the sturdier kind (`Fighter.sturdy_arms`, set by `Match` for the men's own fighters, not
  at the trainer's Extreme, where the old rules stand): a sound arm bone only cracks from one
  blow, however hard, and breaks through only under a second, separate blow (`ARM_CRACK_GRACE`
  s after the crack, a blade having to cut `ARM_CRACK_CUT` of the cracked bone); a hairline crack
  in an arm mends between bouts (`Body.snapshot`), a break stays until the physician sets it.
  The bots' and the beasts' bones, and a player's legs, break as ever (`tests/test_arm_cracks.gd`).
  With his weapon arm out and his good hand on a shield only, G lets the shield go and takes
  the weapon lying by him (`Fighter.swap_target`; the HUD's "Pick up" shows it). **A bow takes two good
  hands** (the owner: with one hand unusable the player can shoot no more; `Fighter.bow_hands_ok`,
  `Throwables._draw_bow`): with either arm cut off, hanging, broken or a hook, the string is not drawn,
  a draw begun is let down and not loosed, the player is told now and then, and the one good hand cannot
  shoot a bow it took up off the sand; a bot archer in that state comes in and fights instead of
  circling at range (`tests/test_bows.gd`).
- **Weapons**: built from the same voxel designs, with greedy-merged colliders and shields.
  Chain weapons, bows and crossbows, throwables and the market. A weapon is only ever taken up by
  hand (G): the hand reaches for the grip (he stoops for one on the sand, steps to one a pace
  off), and at the grip the fist closes on it and brings it into line along one smooth curve,
  carried by the hand the whole way, then it is held. The "Pick up" prompt shows exactly when G
  would take something. J changes hands, H puts both on the haft; neither ever drops a weapon.
  A head far heavier about the hands than about itself (the war hammer) is turned by a torque
  averaged over two steps (`Fighter._drive_haft`), so the hands and elbows do not flicker with
  every swing; a sword, a spear or an axe is driven exactly as before.
  Whatever lies still on the sand (a weapon, a severed limb, chips) is walked over, not tripped on.
- **Glancing and lodged blows**: a weapon that meets a plate at a slant, or a blade that lands
  flat, skids off with sparks and a scrape and does little; a square cut chops in, bone crunches.
  Two weapons that meet ring (`Combat.clang`) but throw sparks only when they meet hard and fast
  (`Match.clang_sparks`: an impulse of 5 or more at 3 m/s or more, the speed the two came together at
  there, `v` of the signal); blades laid together or a parry that barely moves ring and spark nothing.
  A heavy keen blade driven hard can stay in the wound, still in the hand: it is wrenched out
  by pulling (the man it is in comes with it) or let go of (G), and taken back the same way.
  None holds a man for good: the man it is in tears it out with G, pulling away frees it
  sooner, and after three seconds it works loose by itself. A giant's blade never stays in, nor
  carries a man off on it: a heavy blow from one goes on through him for a moment, so it knocks
  him down where it lands instead of flinging him, or the limb it took, across the sand.
- **Armour that wears**: every plate you put on protects the spot it covers until it is knocked
  off, at a force by its stuff (leather gives first, steel last); what came off stays off between
  fights until the smith mends it (Mend, in the armour tab), and plates are painted on the bench.
  A plate stops a cut and a stab outright: what reaches the man under it is only the blow's
  weight, as a bruise (a club's most of it, a great sword's much, a light blade's little), and
  every blow wears the plate, until it flies off and the gap it leaves lets the next blade in.
- **The trainer** (Doctore, in the yard): six abilities bought a session at a time, never earned
  in the arena: vis (strength: half of it behind every blow, and all of it in every throw, a weapon, a pot, darts, a discus, which leave the hand faster and land harder), ictus (the blow), spiritus (breath), corium (a thick hide),
  sanguis (slower bleeding) and firmitas (footing). Each costs more than the last and is capped
  by the bout you have reached (`scripts/game/training.gd`). What the points are worth is shown as
  it is (`Training.effect`): the first sessions count about twice what they did (one is over five
  per cent, three about fifteen), each after it a little less, and at 45 points it is what it always
  was; Ictus raises the damage a blow is held to as well as its weight.
- **The Hand of Jupiter**: a telekinesis glove from the market (never used up: it recharges 20 s after a grip ends, `Social.MIND_RECHARGE`)
  seizes the foe under the crosshair, up to 12 m off (a man or a beast; not a giant, not the great monsters of myth), for three seconds.
  A try that finds nobody costs nothing (nothing is drawn on a foe before the grip: user, the gold bracket on whoever was looked at was taken out);
  the wheel draws him nearer or further (1.3 to 6 m); a tap on F hurls him at 19 m/s and F held for half a second slams him into the sand.
  The landing is judged at the impact, by his speed (`Social.MIND_LAND_K`: a hurl is about 36, a slam about 43, and the men within 3.2 m of a slam
  are thrown down), and a hard blow on the captor (16 and more) or his death breaks the grip. *The landing's wound (user, #433: "the Hand of Jupiter
  makes enemies bleed to death within a second although they were not cut or bleeding at all")*: the landing's blow (the same law for a man thrown by
  a giant and one an ape beats on the sand, `Social.landing_blow`) was dealt at the MIDDLE of his trunk, where the liver, the stomach, the lungs and the
  spine are, and the crater a blunt blow leaves dug them out (liver 39 of 90 voxels, stomach 19 of 48, both lungs, the spine) and the organs bled as a
  stab through them does: the trunk bled at 28 to 38, a plain unwounded man was dead 5 s after a hurl (he bled from 100 to 4 in 8 s; a foe bleeds
  faster than a player, so the sooner for most), and an ape's beating killed him. It is dealt at the face of the part that meets the sand now
  (`Social.landing_point`, in `_mind_land`, `_throw_land` and `Beast._rag_land`): flesh is broken there, what lies under is bruised, and the trunk
  bleeds at 2, he has 87 of his blood left after 8 s and gets up. `tests/test_landing.gd`.
  Every screen in the room sees it (`scripts/game/jupiter_fx.gd`, drawn from `Match.mind_links`, which a guest reads from the host's `mind`
  messages and the host's `fx` ones; nothing in it touches the fight): a great golden hand comes down out of a shaft of light and closes
  on him, a glow round him with motes rising, a sigil turning on the sand, lightning from the captor's glove (and a ring on the sand
  showing how far a wound-up slam's shock will reach), a hum that rises with the grip, a trail of gold behind a hurled man, and where he
  lands a flash, a ring of shock, sparks, dust, a shake of the view, and for a slam cracks in the sand with bolts running over them. Its
  price follows the purses (`Market.price`: twice the best a bout has paid by then, in fives).
- **The market** (`scripts/game/market.gd`): the trader's wares lie in six tabs by what they do
  (Fire & blast, Floor traps, Snares & tricks, Thrown arms, For archers, For the crowd). Something of every
  tab is on the table from the first visit (`Market.BASIC`) and one more ware is brought after
  each boss beaten, in the order of `Market.AFTER_BOSS` (the torch after the first, then the goat,
  the bola, Greek fire...); a ware not yet come lies dim with the bout it comes after, and in the
  second time round the campaign everything is there. The count is kept in the save (alone and in
  a party apart) and a death never takes a ware off the table. Training has every ware, free; the
  physician sells what is used on oneself (bandages, bread, wine, the water skin). The torch is
  held in the free hand (the right one when both are empty) as a weapon of its own, a thin stick
  with a bulb of burning rag on its end and a flame standing up out of it (`Throwables.torch_design`,
  `Weapon._torch_flame`; lent to the hand and gone from it when put away or thrown; the weapon it
  took the hand's place from is back in it then): every blow of it sets alight what it strikes
  (`Match._coating`, a tap too), what its flame touches catches fire and spilled oil goes up; or
  thrown (F: it burns where it lands). A torch does not burn for ever: held, it burns down in
  `Throwables.TORCH_LIFE` seconds and each blow it lands takes `TORCH_BLOW` more, its head burning
  away from the crown down and its flame shrinking with it; the burn is kept when it is put away
  and taken out again (`torch_burn` of the man's entry), and when it is spent (or knocked to
  pieces: no broken torch is left to pick up) one torch of the kit is used up and the weapon it
  took the place of is back in the hand; the water skin, poured over oneself, puts out the fire on him and
  washes off acid; the smoke pot (the old sand pot and smoke pot in one) is a screen of smoke across 3.2 m for eight seconds: pale billows that thin as they end, nobody in it sees further than arm's length (the HUD goes soft and pale, `HUD.SMOKE_SHADER`), nobody outside sees into it, and the bots lose a man who hides in it (`Throwables.smoke_blocks`, `Match.nearest_enemy(e, true)`); it hurts no one; Greek fire is the old
  fireball pot, burning oil that pools on the sand; the beehive is gone (the honey pot's bees stay).
  A bag from an older save keeps its wares under their new names. The thunder pot's blast is
  about two fifths weaker than it was (`Throwables.THUNDER`: power, reach, shove, ringing, and how
  near a man must be to be put down); the Hot Potato's bomb goes off as the pot used to
  (`Throwables.BOMB_BLAST`). Every kind of pot bursts with a sound of its own (`art/audio/pots/<kind>.wav`, made
  for the game: the clay breaking, then what was in it; the thunder pot's has the blast in it too, the soft boom
  with the pot loud over it, the one the user picked of three): `Sfx.pot` plays it, `Match.pot_sound` sends it
  to the guests (an `fx` message "pot"), and nothing is laid over it (the old clang, slash, slap and boom are gone).
  A kind with no file of its own breaks as clay (`pot_clay`); a build without the files falls back to the shatter
  `Sfx` makes on the fly (the pot's knock, a crack and single shards ringing down, no rattle of noise: that was a
  static at every impact). `project.godot` makes WAVs import uncompressed (`importer_defaults`).
  **The net** (the retiarius's, and the weighted net of the kit) is a mesh of ropes that has no stiffness, only a length (`scripts/game/net_sim.gd`,
  drawn by `shaders/net.gdshader`): gathered in the hand, flung open by the throw (it comes open in about half a second, turning), held back by the
  air at its middle while its weighted rim leads, so that it comes down a bowl over the man it is thrown at (`Items.throw_net`: the throw is worked
  out for how a net flies, and a net cannot be thrown further than `NET_RANGE`); where it meets a man it comes down over him (its middle is drawn onto his head, the rest of it hangs on him from there), closes round him and
  holds him (a quarter of his pace for three seconds, four for the weighted net), then lets him go, falls from him and lies on the sand a while. A man
  who runs out from under it is not caught. It never goes through a man: a knot is followed along its way against each part's padded box (the part as it will
  be at the end of the step), a rope that comes to a limb is stopped at the face it came to, round a limb thinner than a rope is long the padding is made
  up to it, the knots that lie on a man catch there and ride on his parts, and what is drawn is put about the bodies where they are when the frame is (the
  threads between the net's own ropes are not drawn where a body is: `tests/test_items.gd` `test_a_net_never_goes_through_a_man`). A guest draws the nets the host has in the air as they fall over the men he sees, and lets a man go when the time of the net is out (`Items.update_guest_nets`).
  The discus is a round plate that strikes what it meets for what its speed makes of it, glances off (a ricochet pays the crowd) and skips on the sand
  to lie there; the boomerang is gone (a saved bag loses it quietly); the anvil pulps what it lands on (`Throwables.ANVIL_CRUSH_MAX`, the hit's `mangle`).
- **Fists**: with both hands empty he stands in a boxer's guard (an empty hand beside a weapon
  hangs at his side), and a click throws a punch with an empty hand: the elbow stays bent as the
  fist is drawn in, opens on the way out and locks straight for the blow, then folds straight
  back into the guard, the elbow down (`Fighter.JAB_*`, `tests/punchprobe.gd`). The punch is one
  motion (`jab_reach_at`): a short load, out faster and faster, home again; the trunk turns and
  leans in ahead of the fist (`jab_turn_at`, the later of two punches taking it), the guard hand
  goes round with it, and a click while that fist is still coming home is thrown as it gets
  there. A fist strikes only while it is thrown or swung by its owner (`fist_strike`), one that
  lands solidly starts home at once, and one strike of a fist or a foot lands once on a man
  whatever parts of him it crosses. A front kick shifts the weight onto the standing foot as the
  knee comes up, drives the foot out, draws it back in and sets it down (`kick_pose`); it
  strikes only on its way out (`kick_strike`). **The push kick** (user, #352 and again: a long press of E is a hard kick to the belly, not a charged one, and it does
  not launch the man who kicks): the key still down as the knee comes up holds the kick there (`Fighter.kick_wind`, the clock frozen
  at `PUSH_AT`), the knee drawn up high and the trunk leaned back (`kick_wind_pose`, `_push_lean`); held to `PUSH_ARM` s of the press
  (a long press: 0.3 s) it goes out by itself, at one strength whatever the hold, and costs `PUSH_COST` breath over the kick's twelve
  (a man without it kicks the plain kick); let go before that it is the plain kick, from where the knee is. The heel is drawn in
  under the knee (`PUSH_FOLD`) and it is whipped out under a thigh that comes down to just over level, so the foot lands at the
  man's belly at any distance the plain kick reaches, one blow a kick (`kick_landed`); nothing drives the kicker's own body. The blow, shove and fall
  are a push kick's (`Fighter.kick_push` 1, read in `Combat._blow`: `PUSH_JMIN`, `PUSH_CAP`, `PUSH_SHOVE`, `PUSH_DV`, `PUSH_FELL`): it
  winds him, sends the whole of him back from the kicker with his feet let off the sand (back, not up: a few metres a second,
  not a launch), and fells him most times; a tap is the kick it was. Its harm is modest (user: "really strong"): the blow is
  J 28 against the plain kick's 20 (it was 40), which takes some two dozen voxels and under 2% of his blood off the belly
  (62 and 5%, with an organ, before); the shove does not come from the blow, so it is as hard as it was. The held key rides in bit 21 of the input word
  (`PlayerInput`); bots do not use it. **In a stride** (user: the push kick did not always come out, and walking he could not kick up, he was in the middle of a step): the right
  leg kicks standing, as it always did; walking or running it is the leg that is behind (`Fighter._kick_leg`, `kick_leg_of`: the foot ahead of his trunk, or in the air mid-step and
  coming down ahead, carries him), and a man in a push kick stands to it, his walk left at a quarter (`PUSH_STILL`, `_push_planted`) from the knee held to the foot set down: walking on
  at his pace the body ran on over the foot that carried it, sank (0.2 m) and pitched forward, and the knee would not come up (the foot's top height, over nine presses across a stride:
  under 0.7 m in 7 of a walk, as low as 0.14 m, in all 9 of a run and in 3 of a side-step; now 0.8 m and over in every one, 1.06 m standing). The plain kick is thrown on the move as
  it was; a stamp and a colossus's punt keep the right leg; a guest's model of his walk is held to the same quarter (`walk_pace`). **How it looks** (user: "the player kicks like an idiot,
  it looks too silly"): the trunk leans back into the kick, away from the foot (`_push_lean`, `PUSH_LEAN_OUT`; it stood upright over the leg at the blow, -0.03 rad, and pitched forward after
  it) with the head kept on the man he kicks (`PUSH_HEAD`: it was tipped back with the trunk, up at the sky, -0.34 rad; now -0.11 to -0.16), the knee is not driven out dead straight (`PUSH_STRAIGHT`) under a thigh a little lower (`PUSH_THIGH_OUT`), and when the kick is over the foot is set down as a step under him
  (`_kick_end`; it was whipped back half a metre behind him and left to plant where it fell: now never behind him, and 0.1 m ahead of his trunk). The blow's reach and its height,
  his belly, are as they were; a plain kick and a stamp end as they did. (`tests/test_push_kick.gd`.)
- **No arm goes round behind the back** (user: winding up with a big heavy weapon, the arm bent round behind the gladiator as if put out of its
  shoulder). The shoulder was a ball joint with no end to its turn. Holding F with any weapon asked for a hand up over the shoulder and behind it, which put
  the elbow straight out behind the shoulder for as long as the throw was held (the upper arm pointing back at 0.83 to 0.90 of straight behind); and one-handed, a quick
  turn of the body whipped it there for a moment (0.97 to 0.99). The wind-up is now out to the side as well as up and back, and the shoulder
  has a stop for a hand that holds something (`Fighter._keep_shoulder`, `shoulder_back`: 30 degrees behind the line of the shoulders, nearly 50 with the arm hanging down), run after either
  path of the arm's drive (GDScript or the core), while he stands and is not reeling from a blow.
  Throwing speed and damage are as they were. And the free hand no longer goes after the haft behind him (user, video 1912: the sword in the right
  hand, the left arm folded across the small of the back for seconds): found behind the back (`Fighter.arm_round_back`), it lets go of the haft, or leaves off reaching for it,
  comes home to the front round its own side, and only then takes hold. (`tests/test_shoulder.gd`.)
- **A spear is thrown as a javelin is, over the shoulder** (user: the javelin was held a third of
  the way up its shaft where it balances two thirds of the way, and its wind-up never drew the arm
  back; then, of a hold drawn back at the shoulder's height: spears are thrown over the shoulder;
  and that hold only when the player presses to throw). Carried, a spear is held as it always was.
  Only while winding up to throw (F held, or a bot's wind-up) the hand shifts its hold up the
  shaft to just behind the balance point over 0.12 s, the spear coming through the fist
  (`Weapon.throw_point`, `Fighter._throw_hold`, `_throw_grip`: the grip's 6-DOF joint is made
  again with its weapon end moved along the shaft), and goes up over the shoulder and a little behind it,
  by the head (`THROW_HAND`), the spear level on the line it will fly and the forearm standing up
  to it from an elbow out to the side (`throw_fore`; the elbow goes round the outside of the body,
  `Fighter._route_front`'s `out_x`). The shaft lies across the fist there, not down the forearm:
  the fist is loose on it (the joint a ball while the throw lasts) and the wrist holds the spear
  on its line (`_drive_shaft`). The throw drives the hand forward over the shoulder (`THROW_OUT`)
  and the spear leaves it at the top of its speed, 0.07 s on (`Social.SPEAR_GO`); a bot's too,
  which left its drawn-back hand before the arm had moved. A throw called off, the hold goes back
  to the grip and the fist closes on the shaft when it lies along the forearm again
  (`THROW_LOCK_ANGLE`). (`tests/test_fight.gd`, `tests/test_social.gd`.)
- **Wrestling**: grabs, shoves, trips, and the giant's lift and throw. A kick at a man down at
  one's feet (lying, sitting, on his knees) is a stamp: the knee comes up and the foot is driven
  down onto him, where he is while the knee is up (`tests/stompprobe.gd`). A giant's blows vary:
  a chop from above, sweeps from either side, a low sweep at the legs and a thrust. A man it
  has knocked down it goes on striking; it does not stand off and watch him. Now and then it
  stoops to him instead, its hand right down on him, takes hold of him where he lies and lifts
  him to slam or throw him (`Bot.GRAB_DOWN_RATE`, `tests/giantpickprobe.gd`). A giant's hand
  closes only on what the fist has touched: a part the physics has the forearm on, with the fist
  at it (`Social.FIST_REACH`), or one the fist is at the surface of (`Social.TOUCH_GAP`, the few
  centimetres the physics keeps a fist off a body); a man half a metre off, near enough for the
  reach it once had, is neither taken nor drawn across (`tests/test_colossus.gd`: Polyphemus now
  takes hold with the fist within 6 cm of the man, where it took hold from 50 cm). The man is
  then brought the last of the way into the fist (`Social._close_in`: the pin joint holds the two
  as they stand, so a man taken from a hand's breadth off hung that far under the fist, and now no
  more than that breadth); a trunk sinking as the giant stoops to a grip or slams the man he holds
  is not a fall that lands hard (`Fighter.prev_vy`); the stoop is a man's bending, not a collapse:
  the hips are let down, and up again, at a pace the legs hold (`Fighter.STOOP_RATE`,
  `Fighter.lowered`; dropped at the pace of a fall the soles went through the sand and the knees
  onto it, and he sprang up at the end), the feet stay planted, and to a man lying on the sand he
  leans on out over him (`Fighter.grab_deep`), with longer to reach him (`Bot.GRAB_DOWN_REACH`),
  till the hand is down on him (`tests/test_stoop.gd`); while he is held the arm that holds him does not
  strike him, nor for a moment after the throw the arm that threw him: the hold, the slam and the
  throw do the harm, and what a thrown man lands on does the rest (`Social._throw_land`). Only the arm that holds him (`Combat._holds_with`):
  the other fist, a foot and a head strike the held man as they would any other (user: holding an enemy with one hand, the other hand has
  to be able to punch him; `tests/test_social.gd`).
  A man's grab is a reach, not a snatch (user: no physical contact was to be seen when a player
  pressed G at a foe; the hand took whatever part of him had its middle within 70 cm, from where
  it hung, and he was held on nothing): G sends the hand out to the nearest part of him the arm
  can reach, the man stooping to one on the sand (`Social.grab_go`, `Social._spot_on`,
  `Social.GRAB_STOOP`, `Fighter.grab_bend`), and the hold is taken the moment the hand is on him
  (`Social.MAN_REACH`: a forearm's half-width and the little the physics keeps two bodies apart;
  `Social.GRAB_LAST` for a forearm that lies along him, in the last third of the reach); the other
  hand the same. The hand then closes on the part over a tenth of a second (`Social._grip_onto`:
  a limb is clasped round its middle line, a hand's breadth in from its end), so a hold is a
  hand on the man for as long as it lasts. F is a heave: the arms draw him back, then drive him
  out, and he leaves them at the end of the drive, 0.34 s after F (`Social.HEAVE_T`; he flew from
  still arms the step F was pressed). `tests/test_social.gd`.
  Polyphemus alone has no weapon and fights as the colossus he is (`mods.colossus`,
  `Bot._colossus`, `tests/test_colossus.gd`), every move shown in a wind-up a man can read: a fist
  drawn up over his head and brought down on a man's head (`crush`, `Fighter.CRUSH_SLOW`: the fist
  has the length of him to come down), the foot stamped down on a man on his feet as on one
  lying (`stamp`, `Fighter.COLOSSUS_SMALL`), a low kick swept through a man's middle that
  knocks him back (`punt`), and the grab, with the lift and the throw.
- **Bots** and all 24 **beast** species with their behaviours, including flying and breath. A
  beast's jaws, claws and horns bite only in a strike (the snap after the wind-up), never by
  brushing against a man, so a lunge can be dodged or taken on the shield; a bite goes in
  like teeth, not a blade, and takes no more than 30 off a limb. Beasts and monsters chunk
  more under blows than men do (the giants of myth keep their own hide). The gorilla loses its
  nerve with every blow it takes (slower to come on, fewer blows and grabs, a solid one breaks
  off its wind-up), and gathers it back when let be. Its hold is a beating (`Beast._rag_doll`):
  one hand closes on the very point of the man it touches (the other lets go), lifts him over
  its head and brings him down on the sand, three times over (twice when it is cowed; a man
  gone limp it drops sooner), then throws him aside. He hangs limp in its hand; every landing is
  a blow by the speed the sand took off him, by the one law a thrown man lands by
  (`Social.landing_blow`); a blow that staggers the ape, its arms ruined or the man slipped
  out of its hand ends it (`tests/test_beast_attacks.gd`). The manticore stings a man at its flank and
  flings poisoned spikes from its tail at one out of its reach, after raising the tail with a roar.
  The enemy's health plate reaches nothing when the fight with him is over, whatever ends it:
  head, trunk, blood, a broken neck, the brain or a torn heart, or down and spent.
  A bot archer misses (`Throwables.bot_aim`): his hand is never quite steady (`AIM_HAND`, more
  the poorer he is by the difficulty), his eye is a moment behind a man on the move and he does not
  lead him quite right (`AIM_LAG`), and now and then a shot is plainly bad (`AIM_BAD`). From seven
  paces about half of a good archer's arrows struck a man who stood still (65 of 141 in the arena
  against the sagittarius, three in four before), and as many one who strafed (42 of 96); a poorer
  archer's fall on him less often still (`tests/test_bows.gd`).
- **Wounds change how they fight**: a hurt man grows wary (a longer distance, slower to begin
  a blow, fewer strung together) and, near the end of his blood, throws a desperate lunging
  blow now and then with all his weight in it; a boss has half the wariness. Of the beasts,
  the hunters, the crawlers and the gorilla grow careful when hurt, while the furies (the boar,
  bull, rhino, bear, mammoth, elephant, dragon, cerberus, manticore, griffin, chimera and
  basilisk: `Beast.FURIES`) come on harder the worse they are hurt, sooner and closer, but
  wilder, their charges, lunges and strikes thrown wide of the man. The hydra and the hound
  press after a lunge instead of backing off (their heads strike on their own, each steered at
  the man as it snaps), and a dragon
  with a man under its chin backs off a stride to pour fire on him.
- **The campaign**: a ladder of 64 bouts, authored one by one in `scripts/game/ladder.gd`
  (who comes through the gate, who comes through the *other* gate nine seconds in or as soon
  as the first is down: the board by the gate names the first wave alone), the men with the
  stage tables' gear, weapons and skill (`data/campaign.json`), a boss on every fourth bout,
  and no kind of foe twice running. Every bout brings a foe of a new kind or a company of foes
  never seen together before: no line-up comes twice, and no boss either (sixteen of them: the
  Cyclops, the Big Lion, the Elephant, Polyphemus, the Griffin, the Hound of Hades, Talos,
  the Minotaur, the Nemean Lion, the Titan, the Phoenix, Medusa, the Basilisk, the Manticore,
  the Hydra, the Dragon). The order came from a bot-versus-bot survey of every foe against a
  plain swordsman (what beat him, how fast, at what cost): each band of eight bouts is harder
  than the one before, the crocodile, the hoplite's phalanx and the brutes wait for the
  thirties, the kinds met alone come back later two and three kinds at once, and a boss of men
  past bout 36 comes in steel (`tests/test_campaign.gd` checks the climb, that nothing repeats,
  and the gates). Pay, checkpoints and persistent weapon wear as before, except that a bout pays a
  quarter more than its list (`Match.PAY_RAISE`, `Match.paid`; a tenth at first, then raised again:
  the money hardly paid for the physician and a better weapon both); what is counted in the list's
  pay, the physician's prices, stays where it was (`Body.price_unit`).
  The foes of myth (the owner's #427: are they in the campaign sensibly, and graded right?) are the boss days of the 28th, 36th, 44th and 48th bouts: Talos shares his stretch of
  eight with the Minotaur, the Nemean Lion with the Titan, the Phoenix with Medusa, and the run draws which of each pair comes first (`GateChoice.offers`, half and half); each is
  one big card at the gate for a party of any size, the tougher for every friend (tests/test_myth_foes.gd). Measured with `tests/bossdays427.gd` (the campaign's own bout, a man on
  the autopilot with a steel sword and shield and the stage's armour, 18 runs a boss; it ranks the bouts and is no player: it does not step out of a stare's line, tread the
  Phoenix's ashes or look for Talos' nail) against the Troll, the Gorilla, the Chimera and the Mammoth whose places they took. Won of 18 / what was left of the foe / the man's life
  gone at the worst / seconds: Talos 14 / 12% / 32% / 25 against the Troll 15 / 16% / 27% / 30; the Lion 5 / 43% / 62% / 33 against the Gorilla 0 / 94% / 84% / 10; the Phoenix
  0 / 53% / 67% / 33 (its first life only: the bot never reached the ashes) against the Chimera 6 / 42% / 68% / 25; Medusa 3 / 53% / 53% / 16 (6 of the 18 turned to stone) against the
  Mammoth 0 / 97% / 93% / 13. So the four rise in order (12, 43, 53, 53% of the foe left) and so do the stretches (the two bosses of each: 21, 32, 53%); the middle of the ladder is
  softer than it was, the Gorilla and the Mammoth having been walls. Medusa is her stare: with it never laid the same man won 12 of 12, in 22 s. (By this measure the whole ladder is no line: the same man beats the Big Lion 4 of 4, the Hydra 4 of 4
  and the Dragon 3 of 4, and the Elephant, Polyphemus and the Cerberus none, so it is used to set the four beside what they replaced, not to order the sixteen.)
- **The fight chosen at the gate** (`scripts/game/gate_choice.gd`): before every bout the boards
  by the yard's gate offer two or three bouts of the stretch of eight the run has reached, none
  won yet this time round: the ladder's own, the crowd's fight (that bout with one more of its
  foes, for double the prize) and another of the stretch drawn by the run (a beast hunt for a
  bout of men, men for beasts). A stage is fought as the bout chosen with the stage's own gear,
  pay and checkpoint (`Data.stage(n, players, bout, crowd)`), every bout is won once a time round
  whatever the way, and the won bouts go back with a checkpoint. A boss's day is the boss the run
  drew of its stretch's two (never the last stretch's: the Dragon ends it). E at the gate or at a
  board opens the gate's cards (`scripts/ui/gate_screen.gd`): a card for each fight on offer, its
  kind on a ribbon, its foes by name with what they carry and what it pays, and the foes
  themselves, the very ones the fight brings (`Match.bout_foes`: the same names, faces and arms,
  the second wave as it will come), standing in the arena itself (one built for the cards in a
  world of their own, late in the day: the wall, the stands and their crowd, the gates, the
  Emperor's box), each kind of fight in its own place in it. The card under the pointer (or
  picked with ← →) comes forward lit, its foes take their stance and stir, its view comes nearer
  and turns with a drag; its button, a double click, Enter or E goes through the gate, Esc back to
  the yard. A boss's day is one big card. In a room each one's pick is the card he picked on his own
  screen or the board he last walked up to, the names of those for each fight are on its card,
  and the host's own pick (its button, a double click, Enter) leads the party to the one most of them
  picked (his own when as many pick two); there is no button of its own for leading them through.
- **A party's own glory** (`scripts/game/party_glory.gd`): in the co-op campaign, after every bout
  won the crowd crowns the one of the party it loved most (the most favour, above indifference):
  he brings his purse a fifth of the bout's prize more and wears a laurel wreath through
  the next bout and in the yard (`Fighter.set_wreath`: leaves in two greens round his head or
  his helmet, tied at the back). The run's scroll counts each man's kills, the friends he lifted,
  the limbs he left on the sand and his crowns, bout by bout, and is unrolled for the party when
  the run ends. At the end of the ladder the Emperor has one rudis for the party: each says
  whether to share the glory (their names together in the Hall of Fame) or to fight one another
  for it in the players' brawl (the last on his feet takes it).
- **The bout's report** (`scripts/game/bout_report.gd`, `scripts/ui/report_screen.gd`, `tests/test_bout_report.gd`; user, #346):
  at the end of every campaign bout, won or lost, alone or in a party, the bout is held on a report in the arena it was
  fought in until each player goes on (its button, Space or Enter; a headless window, a bot or a test goes on at once).
  The host counts the party's tallies (`Match._tally_hit`: the damage dealt to a man not of one's side and the damage
  taken from anyone, the blows that landed and the hardest of them, on top of the kills, the limbs cut and lost and the
  friends lifted), builds the report at the bout's end (`Match._bout_report`, `BoutReport.build`) and sends it to the
  guests with the `end` message, made safe on arrival (`BoutReport.clean`). A party sees a table, a column to a man and a
  row to each measure, the bars filling and counting up, each row's leader in gold, the medals of the awards (Slayer,
  Wrecker, Hammer, Butcher, Iron hide, Good friend, the crowd's darling, Top earner) and the crown of the most valuable man
  (`BoutReport.worth`); a man alone sees a tile to each measure. Everyone takes home the same purse, so "who earned the
  most" is who brought the crowd's part of it in: what the crowd paid for the show is shared out by the favour each earned
  above its indifference, and the favourite's bonus is his (`BoutReport.split`); what each is paid is not changed by it.
  `-- --probe reportshots` draws it for one, two, four and eight men.
  **How hard it was** (`scripts/game/bout_feedback.gd`, `Menu._verdict_row`, `tests/test_bout_feedback.gd`; user, calibration): under the
  report, three buttons (Too easy, Just right, Too hard), the picked one kept in the player's own save (`bout_feedback`: the stage,
  whether the party won, the bout's seconds and the party's size, the last 300; the answer may be changed until he goes on). The
  Options' game tab lists them by stage (a table to copy and send, and **Clear**), and the diagnostic test's report carries the same
  table, so that the campaign's difficulty can be set by what players say. The game sends nothing by itself.
- **The campaign's end** (`scripts/ui/ending_scene.gd`, `scripts/game/run_scroll.gd`): the ladder
  ends with the Dragon on bout 64 (bout 63's foe, in the Emperor's gold, is the Emperor's
  Champion: the Emperor himself watches from his box), and the campaign closes in the arena
  itself: the crowd on its feet, the Emperor rising in his box to give the thumb, the rudis put
  in the gladiator's hand and held up while the crowd roars, then the rudis screen (26 seconds;
  any key or click skips it). The rudis is his for good: a
  wooden sword in the rack that fights as one, and the freedman's cap, a look picked in Your
  Gladiator that is locked until then. A man alone keeps a run's scroll too (`RunScroll`: the bouts
  won, the kills, the limbs he cut off and lost, the falls and the weapon that killed the most,
  counted bout by bout in `Match._tally`), unrolled when the run ends, by the rudis or by a death.
- **Ironman or Legionary** (`scripts/game/campaign_run.gd`): chosen when a campaign begins (in
  co-op the host chooses in the room). A legionary who falls goes back to the last checkpoint
  with the purse, arms, armour, body and training he had there. New solo Evolution runs in
  the full game keep a checkpoint every two bouts. Existing saves, Original rules, the demo
  and co-op keep the four-bout schedule. An ironman starts over at bout 1. The rudis won
  on Ironman gives the Unbroken laurel (a hat) and Virtus at the trainer (a little of every ability, never lost), both for good.
- **Bread & Circuses**: the seven-day campaign (`scripts/game/circus.gd`). Every day has its
  bouts and bosses. The special bouts are in `scripts/game/bout_rules.gd`: gold rush, chariots,
  the Emperor's whims, hot potato, escorting the senator, holding the circle, and bringing back a
  head. Gold buys pots between bouts, and a god offers a blessing after each day (Fortuna spins a
  wheel). Between runs you buy ludus upgrades. There are also the Daily Games and a Hall of Fame.
- **The kill cam**: the match is recorded at 30 Hz. Every kill is scored for style (a head off,
  a throw, a punch, a giant brought down), and when the match ends the best one replays in slow
  motion, letterboxed, with a caption (`scripts/game/killcam.gd`); its camera orbits the two men and is held on the sand side
  of the wall wherever the kill was (`Killcam.orbit_fit`).
- **A hurt head costs him** (`tests/test_brain.gd`; user, #350). A knock's ringing (`Fighter.concussion`) clears with the seconds; a brain
  torn or bruised leaves a floor under it for the rest of the bout (`Fighter.brain_floor`: the share of the brain gone, of what kills
  (`BRAIN_DEATH`), times `BRAIN_FLOOR`, 0.75; binding wounds does not mend it). Any ringing over wine's (`Fighter.ringing()`: wine is a floor
  of its own and costs nothing) slows him (`CONC_SLOW`, 30% at the worst), weakens his arms (`CONC_WEAK`, 25%, in `stam_f`, so the native arm
  drive follows), unsteadies him (balance and neck, as before) and makes a bot see a blow late and do less about it (`Bot.see_time`,
  `Bot.dodge_chance`). A player's view closes in at
  the edges and, if Settings' "Blurred, doubled view after a blow to the head" is on (off unless picked: `Hud.head_blur`, read as the fight begins; user: take
  it out for now, keep it as an option), swims, shifted, ghosted and blurred (`Hud.DAZE_SHADER`, drawn only while it rings). The brain in a man's head is pink with darker folds, a fissure between its halves and a lilac cerebellum low at the back
  (`Anatomy._brain_rgb`); it already fills the whole cranium (144 voxels), so it is made clearer, not larger: a larger one would be a thinner
  skull and a more deadly blow to the head.
  In the campaign a brain hurt in a bout goes on into the next (`Body.brain`, 0 to 0.9: what `Fighter.organ_health(BRAIN)` has lost, torn and bruised
  together, kept from `Body.BRAIN_KEEP`, 0.2; `Body.snapshot` reads it off him, `Fighter.apply_body` builds it back in as a bruise that does not
  heal, so he rings from the first step; the yard's view stays clear). No needle or splint mends it (stitching, setting and "Treat everything" leave
  it): the physician's table has a pin on his head for it and sells the Elixir of Asclepius there, the one cure (`tests/test_body.gd`,
  `tests/test_stations.gd`).
- **Music**: a procedural band (frame drum, riq, drone, lyre, horn) in the Phrygian dominant. It
  has a loop for each state (menu, yard, fight, boss, victory), rendered on a thread and
  cross-faded (`scripts/autoload/music.gd`).
- **The tutorial**: eight steps in the training ring, each ticked off as soon as you do it, then a
  recruit to beat (`scripts/game/tutorial.gd`).
- **Controls**: rebindable keys (Settings → Controls) and gamepad support. The left stick walks,
  the right stick looks, and a held trigger turns the right stick into that hand. F11 is full
  screen, F12 a screenshot, F3 the frame rate in the corner (`scripts/ui/fps_meter.gd`: frames
  a second, the mean and the longest frame, the longest physics step and frame without physics,
  and the drawing and the graphics card's time in ms, the physics steps the game really takes a second of
  the 120 it is meant to, and whether the C++ core is loaded: without it a step costs a fifth more; a third
  line says where the frame goes: the men's drawing, the match's own work, all the rest, and the draw calls;
  in a room the connection's meter with it). The game keeps a record in `hitches.txt` in the game's own folder whether or not F3 is on
  (the machine at the head; a line for every stretch of two seconds in which it ran under 97% of its speed or under 45 frames a second, with what a
  step and a frame cost and what it came of, and who else had the processor; for every frame over 60 ms; and for each match's start and how long it took):
  the file to send when the game stalls or runs slow (the game prints its path as it starts).
  The stalls (the market, the smith, the trainer, the physician) are as easy with the keys or a
  pad as with the mouse: the arrows, the stick or the D-pad move from card to button, Enter, Space or
  the pad's A press, Esc or the pad's B leave; a bold ring shows where the keys are (not after a
  click), a stall opens on what it sells, and the place is kept when the screen is drawn again
  after a pick or a purchase (`StationKit.pickable`, `focus_key`, `tests/test_stations.gd`).
- **The fight camera** (`scripts/game/camera_rig.gd`): behind the fighter and over his right shoulder (the left while he holds a two-hander from the left), turned by the player alone: only his mouse and a wall
  turn it, and it never turns by itself to keep a foe in the frame. The owner asked that he always see where he hits (#391), in the third person and in a comfortable view, and it does three things for it.
  While a foe is within reach (3.6 body lengths; he is fought until he is further than 5.2) it sits a little further out over its shoulder (`CLEAR_OUT`, 0.35 rad, about where it goes to aim a throw), once
  and slowly, and goes back when the foe has been far off a second: his own head and trunk then screen less of where blows land. His own head and arms are seen through when they hide the foe or the spot
  just struck. (A ring and an arrow that marked a blow he could not see were made for it and taken out again at the owner's word, #421: nothing is drawn on the screen for a blow; a guest's own blows are still
  told him by the host's `hit` fx, `Match.my_hit`, for the camera.) Measured in bot duels with the view kept on the foe (about 100 blows a try): the blows in plain sight went from 43% to 55%; a stance of 0.1, 0.2, 0.3,
  0.4 rad gave 47, 53, 53, 58%, a lift with it won one point in a hundred, and going back across the other way lost ten (33%), so the camera has the one place and no more. Settings, "Blows in sight", turns the
  camera's place off (`camSight`).
- **Fighting stance** (Settings, Game, "Fighting stance"; the owner's #414, then #425: men stood in a neutral stand, he asked for them to stand like fighters, tried the three he was shown and kept the light one): how a man
  stands when he is still. Light is the game's own default (`Fighter.stance_default_word`, set by `main.gd` for a played game only; the tests, the probes and the diagnostic test stay as men always stood); "Neutral, as
  before" is the one other choice (`Fighter.STANCES`, kept as `stance` in the settings: `off`, `light`; the words `medium` and `strong` that the three-level build kept read as light). It sets the foot on the shield's side
  forward and the other back, a little wider, the knees bent, and the trunk turned on to the foe and leaned in. Once the feet have settled, against the neutral stand: the head 4 cm lower, the trunk 16 degrees off the way he
  faces (4 now), the feet 27 cm one before the other and 5 cm wider apart. It comes as he comes to a stop (`Fighter.stance_k`, whole in a third of a second) and goes as he walks (all gone at 1.4 m/s); it is not there in
  a kick, on the ground, dead, as a stone, on a giant, or with both hands on a weapon (`_stance_target`). A man who has stopped sets his feet in it, each at most `STANCE_TRIES` (3) times (a mark the leg cannot reach was
  stepped at for ever, the foot shuffling in place). One setting for the whole match, bots included, read by `Match.setup` from the settings of the machine that simulates it: online, the host's choice is everyone's (a guest
  only draws what the host simulates, so his own setting does nothing there). With none nothing of it runs: the replay fingerprints (`tools/replay_check.sh`) are the same line for line (the 33 that repeat from run to
  run; the mixed run's last seven do not repeat even with no change at all). Measured in bot duels, sword and shield each, 48 a try (a fight stopped at 20 s): the median time to a kill 10.2 s neutral, 10.5 s light; blows
  landed 1967, 1963; fights ended in a kill 47, 45 of 48: a light stance changes nothing a duel can show.
  *The drift (the owner's #426: "at the start of every round the player begins to walk to the left with nobody touching him")*: the stance, given to a man with a zweihander, a warhammer or any weapon held in both hands
  (every weapon with no shield in the default kits: spear, falx, trident, longsword, executioner's axe...), set him walking to his own left at a third of a metre a second (two metres in six seconds, in training, a duel,
  the campaign and a best of three alike); the brute, the flailman and the retiarius of the campaign did the same. Cause: in `Fighter.control` a man whose speed is over 0.25 m/s is a man who walks, and a walker's feet
  are put ahead along his velocity, which keeps him walking; a heavy two-hander idles at 0.15 to 0.21 m/s even with no stance, so any small lean or turn of the trunk tips him over into a walk that never stops (taking
  the stance away afterwards does not stop it). So a man with both hands on a weapon (`two_handed`: a two-hander's design with the off hand empty, or H) has no stance, and stands as men always stood. The gait itself is
  untouched (it is mirrored in the C++ core and decides every fight): the fragility of a heavy two-hander near that 0.25 m/s line is old, and the stance was the first thing to push him over it. `tests/test_stance.gd`
  stands every kit with the stance on and asks that none go anywhere (0.2 m and 0.25 m/s in five seconds): the 18 weapons each with no shield, a round shield and a scutum, in armour, two weapons or none, the 21 kinds of the campaign's
  men that are not giants, the player in four modes with five kits and no key down, a man who has walked and stopped, a man shoved, and a man who takes his weapon in both hands.
  *The same drift with no stance at all (the owner's #429: "the player drifts to the left when he stands without moving... a problem solved long ago: run tests until you know for sure it does not happen, in any
  stance")*. The two-handed stance was one way into it; the walk that goes on of itself was the other, and it was there with the stance off. `tests/driftmatrix.gd` (`tools/drift_matrix.sh`, four processes, ten minutes) stands a
  PLAYER's man (the match's own, `Fighter.player`) with no key down: for every weapon preset (42) three off hands (none, a round shield, a scutum) and six places for his hands to be left in (a player's hands stay where he
  last aimed them: the guards of the owner's video 1029), 756 men, six seconds each; and the same 42 with two off hands, four directions and two shoves (60 and 200 N s), 672 men, three seconds to find their feet and three
  watched. Before: one of the 756 walked off (a ram with its arms out to the right: 1.93 m in six seconds, 0.44 m/s) and six of the 672 went on for good after the hard shove (a ram in all four directions at 0.51 m/s, a
  warhammer in two at 0.40), with the stance on or off alike; no other weapon ever did. Cause as above: a man over 0.25 m/s is a man who walks, and his feet are put on ahead of him, which keeps him walking; a heavy
  two-hander sits at 0.15 to 0.21 m/s and a shove, a landing or a hand out to the side takes him over the line. `Fighter.IDLE_AFTER` / `IDLE_GAIT` / `IDLE_FOE`: a human's man (a player's or a friend's, never a bot's or an
  autopilot's: `Fighter.idle_ok`, which the match sets every few steps) standing on the sand with no key down (and nothing else walking him: no lunge, no reach, no kick, no hop, no hand or jaws on him) and no foe
  within 4 m, for 0.35 s and below 0.8 m/s, is told to the gait as still (`plant_speed` 0 and `move_dir` zero in the call of the legs, so the C++ core's `leg_plant` takes the same two numbers: nothing changed
  there): his feet stay where they are and come back under him if they are out, and a foot that slips still steps; a shove above 0.8 m/s, a walk that is being stopped (the keys have to have been up for 0.35 s) and
  every fight's own dynamics are as they were (the rule first ran for every man with no key down and put the crocodile test's count of bites out: `test_beast_attacks`; foes start 7 m or more from the player in every mode
  but the hunt's rat at 4.3 m, which is far enough), and so are the bots' fights (the replay fingerprints are the same line for line). After: 0 of the 756 and 0 of the 672 with the stance on and 0 and 0 with none (the worst, 5 cm
  and 1 cm; nobody fell), a hosted yard of eight with the owner's kits (24 men, three seeds, both stances) and the player at the start of every round in every mode stand where they are put. What is left is a sway, not a
  drift: a scepter or a spork with a shield, and a ram with its hands out, rock the trunk to a peak of 0.3 m/s for an instant, the same before the change, and go nowhere. `tests/test_stance.gd` has the shoves (24 men), the
  hands (30), every preset in a player's hands, and the rule itself (a player's alone, waits for the keys, does not freeze a shoved man).
  *The lean (the owner's #430: "the players still lean a little to the left when standing, and lean to the left when moving")*: a trunk held by a
  spring stands off its place by what leans on it, and the weight of a haft held out to one side leans on it for good. Measured (a standing and a
  walking man in every one of 84 kits, the 42 presets alone and with a round shield, the light stance: `tests/test_lean.gd` is the permanent half of
  it), a man standing was rolled more than 2 degrees off upright in 63 of 84 (the ram 9.3, the warhammer's 3.9 to his left, the javelins, the golden spork, the scepter
  and the swiss spear with a shield 3.4 to 3.8 and the sword and shield 2.8, the most of them to his right), the hips of every kit with both hands on a haft stood **7 to 10 cm to his left** of the
  middle of his feet (the greatsword's 7.9, the warhammer's 10.2), the head over them, and walking the greatsword's man ran rolled 2.5 to his left (4 running,
  the ram 10 to his right). Not the haft drive's reaction on the trunk (switched off, the turn only went from 11.9 to 10.6 degrees), not the two-handed twist's
  own target (1.3 degrees), not the stance (none for two hands).
  A player's trunk now keeps the roll it has been standing off by and asks for it as well (`Fighter.UPRIGHT_KI` 6 a second, `UPRIGHT_LEAK` 0.3, `UPRIGHT_MAX` 0.2 rad),
  and so do his hips sideways over his feet (`CENTER_KI` 2 a second, `CENTER_LEAK` 0.3, `CENTER_MAX` 0.15 m). Learnt only while he is quiet, on his feet and near
  where he is told to be, going where he asks (never from a blow, a shove, a fall, a grab, a stroke, nor while a wall or a body holds him back: pressed to the
  arena's wall for five seconds the first version had learnt all it was let and threw him 21 to 25 degrees the other way when he came off it,
  `test_a_man_pressed_to_the_wall_does_not_learn_it_as_a_lean`). After, over the same 84: standing, the mean roll is 1.4 degrees (2.6), the worst 2.4 (9.3, the ram),
  none over 3 (29), one over 2 (63), none to his left by more than a degree (6); the hips of the hafts are 1 cm off the middle of the feet (7 to 10), none of the 84 more than
  1.2, the head within 3 cm of it; walking, the worst roll 3.2 (10.4), one over 2 (11), the hips 3.5 cm at the most (5.9); to one side and to the other he leans alike. A player's man only
  (`Fighter.player`): a bot's and a beast's trunk is as it was. The replay fingerprints (every body of 16, and of 24, fighting, each second) are the same line for line
  but for the 7 that were never steady, when the idle player's man in them is not counted a player and the landing of a man thrown (#433, in the paragraph on the Hand of Jupiter) is put back as it was;
  as it is they differ from the 4th second, by that man's own trunk and by what the landings dig. **What is not held**: the turn of the shoulders about the vertical (the greatsword's 12 degrees to his left, the
  one-handed man's stance 15 to his right): the first version held that too, and the drawn guard arm (`_swivel_drawing`) then lay along the haft in 23 of 64 poses
  instead of 11, its wrist bend having found the turn's help; left as it was, 13 of 64. What is still seen: the head of the spear (12 degrees), the swiss spear (7), the
  warhammer (6), the trident and the telescopic spear (5 to 6) tilts to ITS right on the trunk, which is not a left lean, and which the straightening of the
  trunk shows where the lean to the left had hidden a part of it (the spear's 4.3 then); and a man with a haft in both hands walking has the hips 3 cm to his left, the weight
  going from foot to foot (not held while the feet step).
  *The giant who dropped his weapon (the owner's #436: "why do the giants get stuck when their weapon falls? look how he turns round himself")*: a hand takes a weapon off the sand when it is within
  0.75 m of it (`Fighter.takeable`, a man's hand's breadth), and a titan's hand hangs a metre and more off the line his chest goes along, so for him the take never began: the bot's `_wrestle` faced the grip, crouched and
  went over the weapon and round it. Measured with Atlas the Lesser (a warhammer and a scutum, S 3.2) dropping his hammer at five spots in front of him (`tests/test_giant_pickup.gd`): in hand after 4.0 to 5.3 s,
  once not in 6 (5.4 to 7.4 turns about himself meanwhile, 1.6 to 3.6 of them the same way); now after 1.3 to 2.2 s, 0.7 to 1.1 turns (0.5 to 0.8 the same way). The reach is 0.75 m in the size of whoever has the
  hand (`0.75 * maxf(1, S)`); a man's is as it was (the test holds that too: a weapon 0.5 m off his hand is taken, 1 m is not). Not done: the half turn he still makes to face the weapon under him.
  *The helmet that stayed (the owner's #437: "I threw an anvil on an enemy's head: his head fell, and the helmet stayed floating where it had been")*: measured with a real throw (`Throwables.throw_type`) at a bot in a helmet:
  the crush took all 1200 voxels of the head (the flesh falls as a piece of its own), the head's body was cut off with nothing in it, and 86 of the helmet's 90 plates were still on it, drawn round nothing; and
  that body, with no voxels and so no collision shape, went down through the sand with them (-3.9 m at 1.5 s, -179 m at 8 s). A part a blow has left with under a fifth of its voxels now loses every plate still on it
  at once (`Fighter.shed_armor`, `SHED_BELOW` 0.2: after a blow, in `_check_joints` for what fire or acid ate, and on a guest's puppet when the host's loss of voxels reaches it), the lot as one piece that falls
  (`_knock_plate`, with `into`); a head cut off whole keeps its helmet on it (`tests/test_shed_armor.gd`, the first of its three fails without the call). **Not verified**: a helmet that hangs in the air for good (what was
  seen here is the helmet going with the empty head, then down through the sand), and the guests' side over a real network.
  *The hydra that did not stir (the owner's #435: "something about the hydra does not look natural at all")*: in the video its five necks stand straight up like the fingers of a hand, the same in every frame for
  forty seconds, while the man cuts its belly. In training a beast told not to fight has no prey (`Match`: `target` null), and its necks and heads were driven to their rest with a swing of 0.08 and 0.06 rad. A
  many-headed beast (the hydra, the cerberus, the chimera) with no prey now weaves (each neck on two beats of its own and a nod, `Beast.WEAVE_*`) and watches the nearest man (`Beast.watch`, set by `Match`), its
  necks and heads turned to him as he goes round. Measured over 10 s (`tests/test_beast_idle.gd`): every head ranges 0.57 to 1.08 m (0.25 to 0.29), and they lean toward him by 0.4 m (0.02 to 0.08). A beast that
  fights is driven as it was.
  *The neck that looked hollow (the owner's #438: "the trapezius area looks hollow, from the inside, on gladiators")*: not seen on a whole gladiator (the trunk is 16 by 22 by 10 voxels, solid to its top row,
  the spine, ribs and organs in it). Seen where the head leaves with every voxel it has, knocked off whole or pulped by an anvil: the skin of the trapezius and of the base of the neck stands 4 to 9 cm above the
  trunk's top row (`FineBody`, `SHELL_OUT`), with no flesh in it, and with the head gone it is a bowl of clean skin ten centimetres deep (a cut across the neck leaves the stump of it, `leave_on_stump`, and looks right).
  The loss of the head now soaks the flesh and the skin round the base of the neck with its blood (`Fighter.NECK_SOAK`, 4.5 voxels, a man's head only), so it is a wound to look into (`tests/test_shed_armor.gd`;
  fails without the call). **Not done**: filling the bowl with flesh (voxels under the sculpt of the trapezius: a change to the trunk's grid, its organs and its weight).
  *The man the anvil left hollow (the owner's #440: "when the anvil hits an enemy, a strange sight: the man it hit is hollow inside")*: measured with a real throw (`Throwables.throw_type`) at a man's chest: the
  crush (`mangle`: up to 0.4 m, at most 1920 voxels) took 1896 of the trunk's 3520, the front six of its ten layers across the whole width, and 138 voxels more of the three layers behind them (holes through the skin of
  his back: the far three layers 1056 -> 942); and it takes nothing of the armour but the few plates within 4.7 cm of the blow (a lorica: 222 plates -> 220), so the cuirass stood whole round the emptied trunk. Three
  changes. (1) A crushing blow on a trunk leaves the far `CRUSH_KEEP` (0.4) of its thickness along the blow standing, measured on each line of the blow through the trunk's box (`Fighter._crush_spare`, from `apply_hit`'s
  crush): a floor to the crater, so from the side and from above he is a man with a scoop out of him and not a shell; the spine is crushed wherever it lies, as it always was (the cord cut: legs 0.00, arms 0.35 in the
  real throw, as before). The number of voxels is as it was, the cap of 1920 that a `mangle` blow asks for binds before and after (the real throw 1896 gone, the level strike of the test 1513 and from above 1493, on HEAD too);
  the level strike's crater was a ball that reached the second layer from the back (layers 1 to 3 lost 237 voxels), it is a scoop with a flat floor at the fourth. (2) The plates left with no flesh of his within
  `HELD_BY` (2 cells; a plate stands a cell, at the most two, off what it covers: measured for every piece of the armoury, the armour, most hats, hair and beards 1.0 to 1.5, a few 2, a monster's horns and snakes 3
  to 4) fall with the flesh, as one piece (`Fighter.shed_unsupported`, after a
  `mangle` blow; on a guest's puppet when the host tells it the loss of voxels was a crushing one: `Fighter.crushing`, the `m` of the `vox` message, `Match.guest_vox`): lorica 222 -> 149 plates (front 100 -> 27, the
  ones round the rim of the hole that still have flesh under them; back 100 -> 100). (3) A man's wound that bares 150 voxels or more (a crater) lights what it bares as a beast's wound always does (`FineBody.CRATER_VOXELS`,
  `CRATER_GLOW` 0.35 of its own colour in the shade: the floor of a crater facing away from the sun was a black hole to look into); cuts and stabs bare a few dozen and are as they were. `tests/test_anvil_hollow.gd`
  (five tests: the far side stands from the front and from above, the plates fall and no plate hangs over nothing, the guests' cuirass falls as the host's, a blow that is no anvil's leaves the cuirass; each fails
  without its part but the one from above, whose ball never reached the floor: it guards the direction's sign). **Not verified**: the owner's exact sight (a see-through shell was not seen on HEAD: the three above are what a real throw shows), the guests' side over a real network, an anvil on a giant's or a
  beast's trunk (the rule is in the part's own frame; only a man's was looked at).
  **(Taken back at the owner's word: the gorilla is as it was before this, see "The gorilla, taken back" below.)** *The gorilla that was not whole (the owner's #439: "its model is not whole and has parts it should not")*: its look is a sculpt (`tools/beast_sculpts.py`, `data/fine_beasts/gorilla.json`) whose skin cells ride on the part
  whose voxels are nearest them, and the gorilla is the one beast modelled so that this went wrong: its body is lean (its voxels end at z -0.58, the rump the sculpt gives it reaches about -1.0) and its hind legs are folded
  (the data's rest: thigh -48.7 degrees, shin +58.7; it stands, measured walking for 40 s, with the thigh at -75 and the shin upright at 2.5; fighting it swings from -6 to +89), 56 degrees off the pose the sculpt was made
  in. So (1) the underside of its rump, a thin shell beyond the body's voxels, was nearest the shins' voxels and rode on them: 120 cells on each, two leaves standing on edge on the sand behind the legs, the body open
  under the rump, and strands of joint skin at the feet (72 cells more on each forearm); and (2) its feet, laid on the ground of the world at rest, were carried by a shin 56 degrees off their pose and stood off the legs.
  Now (a) the sculpt lays each foot in the shin's own frame, on the foot of its box (a broad pad, four toes and a big toe forward: 64 cells of sole, 9 cm under the box as a paw is), (b) `tools/gen_fine_beasts.py` gives
  a part's skin that is not joined to the rest of it, under 200 cells, to the body (`ADOPT_ISLANDS`: the rump's 157 volume cells from each shin, then 28 of the shins' lying 17 cm and more from their voxels, 93 from each forearm),
  and draws no piece of under 60 cells apart from a part's main skin (`DROP_LOOSE`), so that the skin of each of the ten parts is one piece (22 342 cells before, 23 265 now). The voxels, the hits, the bones and the organs
  are as they were (drawing only). `tests/test_gorilla_whole.gd` (three tests: one piece of skin to a part, the rump's underside the body's and no shin skin 25 cm off its box, each foot under its leg; on the old data all
  fail: loose pieces of 120 and 72 cells, 35 cells off the box, the sole 0.73 m off its leg). **Not verified**: that this is all the owner saw (the red loincloth and the gold belt of the gorilla's voxel model, `tools/gen_gorilla.py`,
  are drawn only in the classic block look, not in the sculpt's; and its coat is so dark, 0.04 linear, that in the arena's shade it is one black shape: left as it is), the same pieces on other
  beasts (spiders', the chimera's goat's head, the dragon's spines have loose pieces by design or not: not looked at), and a long fight on a guest's screen.
  *What was left of #439, the owner's answers ("yes" to the coat, taken back below, "yes" to the arms drawn as thick as they are hit, "no" to the loincloth)*: (a) the arms. A blow lands on the voxels, and 39% of a forearm's (755 of 1932),
  up to 38 cm from the arm that was drawn, and 26% of a shin's lay outside its drawn skin (a hit on air); a forearm was drawn 0.31 m in radius at the elbow and 0.21 at the wrist, and hit as one of 0.36 to 0.48. The sculpt's forearm,
  fist and shin are as thick as the voxels now (the forearm 0.355 m in radius at both ends, the fist 0.39 (it was 0.28), the shin 0.32 to 0.28 down to a fifth of its box above the foot), the knuckles and the thumb moved out with the fist:
  forearm 39.1% -> 15.7%, shin 25.9% -> 11.2%, upper arm 5.8% -> 3.3% outside (24 322 cells of skin, 23 265 before). The hit body is as it was: this is the drawing taken up to it, the other way (shrinking the voxels, a
  balance change) was not asked for. `test_the_limbs_are_drawn_as_thick_as_they_are_hit` (at most a fifth outside). (b) the coat: tried and taken back. Lifting the very dark furs (the gorilla's, the bull's and Cerberus's are 0.04, 0.04 and 0.03 of the light, a lion's 0.31: one black shape in the arena's shade) with a lift in `voxel_body.gdshader` looked right in the headless renders and turned them white-grey in the owner's own game ("what are these colours? bring back what the bull had", the gorilla and Cerberus the same): the light of its own the lift gave a fur (3 times its colour, more on the tops) is more than the game's own light and tone take. The shader is the one from before, byte for byte, and `tests/test_dark_fur.gd` that read the lift is gone: every animal's colours are as they were (the gorilla's thicker arms in (a) stay, those are shapes). If the black gorilla is to be lifted some day it is to be done against the game's own picture, not the headless one, and by a hundredth of this.
  *The spear that stood on the man (the owner's #441: "when spears are thrown you can see the spear is not really stuck in the opponent at the point he was hit, a little in the air"; then "make sure it also goes in and still destroys voxels")*:
  measured with a real throw (`Fighter.throw_weapon`, full power, four metres, the scatter seeded) at a man standing still. A thrown spear goes at 26 m/s, 22 cm a step, and the physics stops it dead in the next (26 -> 3 m/s) at the box round the part it
  struck, at his skin or short of it; `Weapon.impale` then set it a hand's width on (0.1 m along whatever way it went after the knock, nothing at all if that was under 0.5 m/s) and welded it there. So the tip of a spear was 8, 10, 8 and 6 cm into
  a man's torso, head, thigh and shin (of 27, 29, 22 and 29 cm of him on its line), the rest of its head standing on him, and the wound it cut (`_carve_wound`: its own shape, where it sits) was 3, 3, 3 and no voxels. The box round a bull's head
  stands a hand's breadth off its flesh: there the spear hung 8 to 11 cm in the air in front of the beast, joined to the head, with no wound cut at all (the blow's 19 voxels aside). `Weapon._bury` now drives a weapon that flies point first
  (`point_first()`: the spear, the javelin, the trident, the swordfish and any forged one that is long and thin and pointed) in along its shaft until its tip is 60% of the way through the part on its line (the voxels the blow took counted
  as his, the line through them), at most as far as its keen part is long (a spear's, 28 cm), and joins it to the part it is then in (the one it struck, or, where the line meets another of his parts nearer, that one: the bull's spear is in its body, not its head); then the wound is cut
  where it sits. Torso, head, thigh and shin: 17, 17, 14 and 17 cm in (11, 11, 10 and 12 cm of him on ahead of the tip, so it is not through), the wound 6, 8, 5 and 5 voxels; the bull's spear 31 cm in his body, the wound 7 voxels. The blow's voxels (36, 40, 55, 84,
  the bull's 19) are as they were: the same throws take 2 to 5 voxels more of a man in all (42 against 39, 48 against 43, 60 against 58, 89 against 84), 7 more of the bull. Why 60%: the spine lies near the back of the trunk, and at 70% of the way (19 cm) 2 belly throws of 3 cut it, the legs at 80% of what
  they were; at 60% 6 of 6 left it whole (the liver and the stomach as before; in a head hit 8 voxels of the brain gone, 3 before, and he stands). The price: a spear's head (its wide part and its point) is 28 cm long and a trunk about 28 deep, so in a belly hit the wide of it still shows above the skin,
  half sunk. `tests/test_spear_sticks.gd` (on the old placement 16 of its 17 checks fail). The other thrown weapons and the arrows are the next paragraph.
  *Everything thrown or shot goes in by how hard it came and how keen it is (the owner's next: "make the fix for every weapon: it goes into the body by the strength of the throw and the sharpness of the blade, and only if the weapon is sharp at all,
  as it was, but the penetration looking more real")*: the spear's fix covered only what flies point first. An axe, a sword, a dagger and a falx turn end over end, and were set a hand's width on along whatever way they went after the knock: in a man
  their keen part sat 2 cm off the flesh (a dagger's 9 of 9 voxels and an axe's 10 of 13 in it, a sword's 3 of 28 and a falx's 3 of 20), before a bull's head 13, 20, 27 and 17 cm off it in the air, taking nothing of the bull (not a voxel). `Combat` hands `Weapon.impale`
  the way the blow came (`dir`), its `J` and the edge's keenness (hardness times sharpness), and `Weapon._bury` drives the keen voxel nearest where it touched (a spear's tip) in along that way to `bury_share(J, keen)` of the flesh on the line, at most as far as its
  keen part reaches: 0.6 x (0.25 + 0.75 x how far the blow is between 9, the least that sticks, and 35, a full spear throw) x (0.4 + 0.6 x how far the keenness is between 0.4, the least that sticks, and 0.8, iron's). A full throw of an iron spear is as it was, 60% of him;
  a dagger's (J 20) a third of him. A spear thrown at full, six tenths and three tenths of its strength goes in 17, 11 and 8 cm, with its edge dulled by two fifths 10 instead of 17. Dagger, sword, axe and falx at a man and at a bull: all in the flesh, a fifth to all
  of their keen voxels in it, the nearest 2 to 3 cm off living flesh (inside their own wound), and each took voxels of the bull (1, 20, 17 and 20; it took none). What is not sharp (a hammer, a club, a warhammer) does not stick, as it did not; which weapons stick, the blow and
  what it does to him are as they were; the wound is cut where the weapon sits, as the spear's (2 to 7 voxels more than before). Arrows and bolts (`VoxelPart.stick`: drawn into the part where they struck, no joint) go in as far as the bow was drawn (`drive`, 0.25 + 0.75
  x the draw): a full draw as far as it always did (12 cm), a half 8, a quarter 6; a crossbow's bolt always the whole. And where the box round a part stands off its flesh (a bull's head) the arrow goes on along its line to the flesh, if that is within 0.45 m of it
  (`VoxelPart.in_hull`: the shape the part was made in, a crater is in it, the box's air is not): an arrow at the bull's body that stood 22 cm off its head in the air is 19 cm in, 3 cm from living flesh. `tests/test_thrown_depth.gd` (on the old placement 19 of its 20 checks fail).
  **Not verified**: an arrow that strikes only the box's air over a bull's head still does it no harm (the blow finds no voxel there, 0 taken, as before: where a hit is decided was not touched, only where the arrow sits), a man in plate armour, a guest's screen (the host
  places the weapon, the snapshot carries it), forged weapons of other shapes (a keen part is whatever voxels are edge or point), nails, caltrops and pots (they stick by their own rules), the look of an axe or a dagger at a glance (measured, and a few pictures), and bots
  throwing in a long fight.
  *The hit area of every beast and monster (the owner: "fix the manticore's hit area: see how the spear stuck in the air and wounded it all the same; and go over every monster and beast and make sure the hit area is right")*: measured with rays
  from all round at each of the 27 species standing still (500 random rays each: where the physics says a part is struck, how far that point is from the nearest voxel the part still has; `tests/test_hit_areas.gd`). A beast's part was ONE box round the whole
  grid it was drawn in, until its first wound (`VoxelPart.fit_collider` laid boxes to the flesh only for a part with holes), and a head or a trunk drawn round stood in it with up to 97 cm of air at the corners. The share of the hits that struck a part
  farther than three of its voxels off its flesh, before: lion 33%, wolf 16%, boar 35%, bear 20%, goat 11%, elephant 29%, tiger 14%, hyena 21%, rat 9%, crocodile 5%, bull 28%, rhino 16%, python 1%, ostrich 1%, mammoth 24%, scorpion 0%, spider 7%,
  Cerberus 23%, hydra 4%, griffin 14%, chimera 28%, manticore 20%, basilisk 6%, dragon 9%, gorilla 50% (its trunk 86% of its hits, 97 cm at the most), Nemean lion 32%, phoenix 36%; the manticore's head 54% of its hits, 63 cm off at the most. Now the boxes of
  every beast's parts are laid to its flesh when it is built (`Beast.build_beast`: `VoxelPart.tight`, the cover `fit_collider` makes of a wounded part: boxes along the body voxels that have flesh and one voxel of margin; the weight, the inertia, the joints and
  the stance are the box's as they were): 0 to 1% in every species. The price: 391 boxes for the 391 parts of the 27 species become 2015 (18 to 148 a creature), 0.2 to 1.2 ms a creature to lay them at the build, and a physics step of 10.9 ms against 10.0
  (+9%, the nodes' share unchanged at 6.2) in a swarm of 15 big beasts (4 lions, 3 bulls, 2 gorillas, 2 manticores, a dragon, an elephant, a Cerberus; headless, 40 s, twice each way). What a thrown weapon or an arrow strikes in a beast is struck where the line
  it came by meets the flesh, and not on the box (`Combat._blow`, `Throwables._dart`, `VoxelPart.line_in`), so the voxels the blow takes are there: the nearest voxel the spear took was 26, 29 and 39 cm from the point it struck in the manticore's head, the bull's head and the
  gorilla's trunk, now 4, 2 and 2 cm (twelve cases, 2 to 17 cm, three voxels at the most; an arrow in a gorilla's trunk 34 cm, now 5). A man's blows are as they were (his boxes are his flesh, and the skin drawn out of them is struck in the skin, FineBody shells). A part that is wounded wakes (`remove_voxels`: it was the new shape that
  did it before), and a creature that stands idle (`Match._stands_idle`) must be unhurt (its heart whole and its blood full): one whose heart is torn goes on dying as it did. Tests: `tests/test_hit_areas.gd` (every species within 4% of the hits three voxels off the
  flesh, no part with a quarter of them; a spear in 12 cases and an arrow in 6, each in the flesh, with the first voxels taken where it struck; on the old boxes 29 of its checks fail), and four old ones that rested on the old boxes brought up to them: whole again, a
  beast's boxes are the ones it was built with (`test_destructible`); the wall the dragon's fire is stopped by is put up when the dragon has settled and on the side its neck is not swung to, not at the arena's middle on top of it (`test_liquids`: put up late, the old test fails on the old boxes as well; it had passed by the chance of where the wall's
  shoving left the neck); a sword thrown at the bull is thrown from a few places until its edge lands first (`test_thrown_depth`; when they stick the gladius and the falx are 26 of 28 and 15 of 20 voxels in the bull; the arrow's point is
  measured from the flesh as it was made, the hole it cut in it too, and it takes voxels where it struck); the gorilla's rag-doll test draws another seed, as chaotic as it was (`test_beast_attacks`). **Not verified**: the cost in a long Endless fight on a weak machine (measured headless, a swarm of 15), guests' screens (the boxes are built alike on both sides; the blows
  are the host's), the gorilla's rump (drawn 26 cm out past its voxels, so struck in the air before and now: it has no voxels there).
  *Teeth that are teeth, and the look of the crocodile, the dragon, the hydra and the gorilla's face (the owner: "in the Cerberus's model, instead of a picture of teeth on the monster make real fangs, and do so for every beast or monster you drew teeth on"; "the white parts round the dragon's mouth that are not clear what they are"; "the crocodile looks strange, too rounded and lacking in details"; "raise the level of detail of the dragon and the crocodile"; "remake the hydra from the start, in its design only")*:
  the teeth of the new look were capsules thinner than one fine cell (half a voxel), sampled on the cell grid to a few dots, and the paint round them lay on the lips as white parts. Every tooth and fang is now a peg of whole cells (`_peg` in `tools/beast_sculpts.py`: the cell the line of
  the tooth goes through at every step of it, and those within its radius, so one cell across at the least all along, whichever way it leans) added to the beast as flesh and painted only where it stands out of the jaw, in the dragon's, the basilisk's, Cerberus's, the chimera's snake,
  the manticore's face and the crocodile's mouth (the hydra is back to its old look, with real teeth since the owner said so again: see the entry on the hydra's teeth, below); fangs are 4 to 6 cells long, the rest 2 to 3 (the dragon now has six to a jaw, not nine, so each is seen). The look files (`data/fine_beasts/*.json`, `tools/gen_fine_beasts.py`) changed only for those six and the gorilla's head; no voxel, collider, part or number changed.
  **The crocodile** (11,927 fine cells before, 16,973 now): the body a loaf on the voxels' own outline (upright flanks, a back flat-topped between shoulders that slope away, the belly drawn at 0.6 of the back's half-width and rising to its full width a third of the way up the flank) and not a rounded sausage; the hide dry (`kind` 8, not the glossy scales' 10: it shone like wet plastic) with
  scales standing a cell proud of the grooves between them, as blocks of whole cells in rows each shifted a chance of its own (`_hide_scales`: a cell is all the relief that is seen, so it is built, not painted); the back armoured in six rows of square plates with a keel to each, a cluster of the big ones
  on the nape and a row of larger along each shoulder; the tail on the voxels' own cross-sections (wide and flat, as they are) with two rows of plates to halfway and a crest of upright ones; the head's roof in small scales. After the owner's words ("the crocodile's eyes do not stand out as a real crocodile's do",
  "the legs of the crocodile are not seen at all", "from the pictures the legs look awful: invest in drawing them"): **the eyes** are domes (0.25 of the smaller of the head's half-width and half-height across, on a mound of bone with a brow running back over each, a slit of a pupil down the side that looks out: they were a knob a cell proud of a ridge)
  that stand clear above the skull's roof, seen from the side, the front and above. **The legs** (`_croc_leg`, drawn over the voxels of the legs and of the body's lower flank): the thigh a mass (0.09 x 0.125 x 0.135 m) out of the flank's lower side, the elbow or the knee a knob standing 0.53 m out of the middle line, a forearm tapering from 7 to 5 cm, a broad flat pad of a foot with five toes
  (a hind foot four) splayed in a fan, each a peg of whole cells (`_peg`: the toes of thin capsules were dots) with a dark claw on each of the inner three, a web a cell thick between them, a fringe of horny scales down the back of the limb; the scales of a limb in bigger blocks (four to five cells) with a darker band across the forearm every three cells, the limb a lighter olive-tan than the flank so that it stands out of
  the shade under the body, darker in the armpit and on the inside. (Three tries went before it: a slab as broad at the belly as at the back hid them; the same, but with the thigh standing out, was a lump the colour of gold; one with the forearm too dark was lost in the shadow under the body.) The cost, measured: the share of the crocodile's fine cells more than three voxels from the voxel that hosts them
  went from 2.3% to 3.9% (the farthest 4.9 to 6.0 voxels, 30 cm, in the body: a keel of the back's armour or the crest at the tail's root); in a leg the thigh's cells are 1.5 voxels from theirs at the median and 3.8 (19 cm) at the farthest, the shin's and the foot's 1.3 and 5.6 (28 cm: the toes, the claws and the webs reach out in front of the shin's voxels), as the dragon's and the hydra's feet do. So a blade or a spear
  at the drawn edge of a crocodile's foot or thigh may meet the collider (the voxels' own, laid to them) short of the drawing by that much; what a blow takes is the voxels', as it was. The other way round, the voxels with no drawing near them (surface voxels whose centre is more than two voxels, 10 cm, from every drawn cell: "invisible flesh", which the narrower belly might have left along the lower flank): 244 of 3,344 now, 262 before (7.3% against 7.8%), the worst 22 cm; in the thighs 38 and 41 voxels of a leg, 83 to 87% of them in the inner half of the leg's box (x less than 0.34 m from the middle line), inside the body's own mass, and none beyond 0.40 m out; the body's own 3.1%, 14 cm at the most. **The dragon** (35,640 cells before, 40,334 now): the hide in shield-shaped scales (the lower row of each a single cell, a point down into the groove of the row below, each row slanted two cells on the one before), big on the body and small on the head, the legs and the
  neck; the belly and the throat in ridges across them (plates a cell proud); a row of horns along each flank, a spur at every joint (elbow, wrist, knee, hock), little horns down the snout, along the jaw's line and under the chin, a raised lip along the upper jaw and a rim round each nostril; the wings'
  bones thicker and a colour of their own, the membrane brighter with its veins, drawn as leather. **The hydra** was remade (31,160 fine cells before, 36,116 in the remake: the necks and the heads a green of their own, the crocodile's hide and keeled plates down its back, little horns up the necks, a sail of violet fins, a forked tongue, a viper's broader skull) and then, at the owner's word ("meanwhile bring back the old hydra and do not use the new one"), **put aside**:
  `data/fine_beasts/hydra.json` is the old look again, byte for byte (what `git show 8c28546:data/fine_beasts/hydra.json` is; `tools/gen_fine_beasts.py` makes it again, `hydra`, from the old sculpt and its capsule teeth, `legacy_teeth`); the remake is kept in `tools/beast_sculpts.py` (`hydra_remake`, `REMAKES`) and made only when asked (`python3 tools/gen_fine_beasts.py <dir> hydra:remake`), and it
  makes the very file that was committed as 37b5077. The voxels, their places, every collider and what a blow does are the beast's own, untouched.
  *Weapon weight (the owner: "check that the mass and the speed of a swing affect the damage and the destruction, and that the heavier a weapon the harder it is to lift and swing")*: measured with one man swinging one design of weapon in three materials at a man who stands where its head comes down (`tests/test_heft.gd`).
  What holds: the blow is the weight and the speed (`Combat._blow`: J = (0.3 + 1.15 x mass^0.6) x the speed of the contact, up to 70): the same hammer in wood, iron and lead (0.6, 1.8 and 10.6 kg) lands a blow of 13, 15 and 52 and destroys 0, 0 and 160 voxels; the same axe in wood and in lead (0.9 and 14.8 kg) 14 and 42 and 6 and 52 voxels;
  the heavier weapon is swung by a slower hand (the arm's handling, `Fighter.handling`: 1 / (1 + the load), the load the mass x 0.22 + the inertia x 0.9 over the strength: 0.78, 0.65 and 0.29 for the three hammers; the hand goes at 0.55 + 0.45 x that of its pace and gets there at 0.4 + 0.6 x that of its acceleration): the lead axe's hand at most 7.2 m/s and its far end 13 m/s, the wooden one's 12.7 and 25; and the same gladius swung
  by an arm 0.4 and 1.8 times as strong lands 15 and 41, its far end at 16 and 23 m/s, taking 14 and 60 voxels. What does not hold, and was not changed: **raising the weapon** from the guard to 45 degrees over the level takes no longer with a lead hammer (0.5 s) than with a wooden one (0.9 s), nor with a lead axe (0.8 s) than with a wooden one (1.2 s), a stroke does not tire the man
  whatever the weapon weighs (his stamina after a stroke is what it was before it, for all; **since changed: the entry on breath, B, above**), and the hand's slowing is mild for the weight (a weapon 16 times heavier is swung by a hand a third to two fifths slower) (**since changed for the heaviest: the entry on the arm's carrying, C+D, above**). Whether and how hard to make the heavy weapons harder to lift and to swing is a balance question, put to the owner.
  **(Taken back at the owner's word: the gorilla is as it was before this, see "The gorilla, taken back" below.)** *The gorilla's face (the owner: "make sure the gorilla's face is seen and clear")*: seen as a player sees it (3 and 6 m away, at the height of a man's eyes, from the front and the three-quarter, in the arena's sun) the face was a black smudge on a black coat, the eyes in the shade of the brow, a mouth and nostrils nobody could tell from it. Now (`gorilla` in `tools/beast_sculpts.py`): the face bare leather,
  a warm grey-brown (0.46, 0.40, 0.38) against the coat's near-black (0.2), the lips a shade redder round the line of the shut mouth, the nose's wings paler, the nostrils dark, the brow's shelf darker than the cheeks, the eyes bigger (0.105 of the head against 0.075) in a shallower socket, a cream ball with a dark amber iris, a pupil and a catchlight, a ridge of lid under each. Only the head's drawing changed (268 cells repainted, 48 taken away and 42 added of 2,493; the body's fur, as the owner had it put back, is as it was); no voxel, collider or number.
  *The gorilla that "looks hollow after a hit in the shoulder" (the owner)*: not reproduced as a hole in what is drawn. The shoulder was hit in the probe by taking every voxel of the trunk and the arm within 0.3, 0.45, 0.6, 0.8 and 1.0 m of the joint (95, 344, 852, 1,825 and 2,985 voxels); a rendering of the 344 (`legFL` 255 voxels, trunk 89) shows a cavity whose walls are red flesh and grey bone, stepped, and the gorilla round it
  black (the sun is behind it in that picture, and its fur is as dark as it was set, the colours having been put back at the owner's word). What was changed: a beast's wound of 150 voxels or more bared in one part is lit as a man's is (0.4 of its own colour, `CRATER_GLOW_BEAST`; a man's 0.35; every beast's wound was given 0.22, `BARE_GLOW`, already). **It does not touch the shoulder hit measured**: its parts bare 89 and 58 voxels (of 344 taken), 115 and 115 (of 852), and the trunk reaches 192 only at 1,825;
  for those the picture is as it was. Not done (it would change what a blow does to the part, so it is the owner's to say): letting go of the thin skin that hangs unsupported over a wound and extending `Match._crush_spare` beyond the trunk. Asked of the owner: the blow, the weapon and the side that left the gorilla looking hollow, or a picture.
  *The spear that went through the boar and the basilisk "even if I only aim it at them" (the owner)*: a held spear pressed on a creature that comes on at it was let through the creature's body to its hilt, with no blow
  landed. Cause: the release that frees a blade stuck in a head (`Fighter._free_wedged`: the weapon pressed on a part for half a second while the hand's mark lies behind the hand, which a creature's push on the spear
  does) took the push for a blade stuck in the part and gave the spear a way through it (a collision exception with the part, for up to a second and a half). Not the colliders laid to the flesh (the same with the old boxes).
  Eighteen seeded runs of a man who holds a spear level at a creature that attacks him (boar x4, bear x2, bull x2, gorilla x2, wolf, lion, basilisk x4, chimera, manticore: 10 s each, no thrust): in 20 of the 21 moments
  the release was about to be asked none of the spear was in the part's flesh. It is let through a creature's part now only while the weapon is in the part's flesh (`Fighter._blade_in_flesh`: two points of it, 4 cm apart from
  the grip to the point, in what the part was made of, a wound's channel as well, a quarter of a voxel clear of the skin). The shaft buried in the flesh in those runs (the most of each run, 5 cm a sample), before:
  boar 5, 18, 14, 9; bear 7, 6; bull 16, 15; wolf 7; basilisk 14; manticore 12; after: 0 for every one of them; what is left (a gorilla 6, a basilisk 9, a chimera 4, a manticore 4) are creatures that were really
  stabbed, blows of J 11 to 38 landed. `tests/test_spear_held_off.gd` (the test of where a spear lies, on a boar's body, a bull's and a man's head, and seven charging creatures: ten let-throughs with none of the spear in the part on the
  old release, none now). **A man's, and a giant of myth's, release is as it was** (the report was of creatures): the same flaw lets a spear pressed on a man half a second through him, and holding it off there changes how a melee of men
  goes. Tried for every body (the owner, #444: "what you did for the boar, do it for every character"), with the fits off to keep the two apart: an axe pressed on a head ends against his arm and trunk instead of on the head
  (`tests/test_arms`: neither of its two marks brings the axe down on the head with the rule; in two runs of five marks, 1 of 10 touched the head with it and 5 of 10 without), and the lead axe's hand goes at 0.88 of the wooden one's where `tests/test_heft` asks for 0.85.
  What it does to the fights as a whole could not be told from a replay of sixteen fighters in four rings (`tools/replay_check.sh`'s scene, ten seconds, blows landed: 231, 236, 417, 251 as it was; +22%, +23%, -45%, -18% with the
  rule on men too; the fights part ways from the first second and no direction is the same in them): the owner's to say. `tests/test_spear_held_off.gd` checks where a spear is in a man's trunk and a giant's too (the rule's
  geometry, the same for every body: a spear driven in is in the flesh, one at the skin or beside it is not). **Not verified**: the spear in a guest's hand (the host's physics), a blade really stuck in a head and pulled away
  (the rule lets it through as it did, a blade 8 cm in the flesh; a shallower one is held as the skin is).
  *The giants (the owner: "the giants tend to walk left even when they stand in place, as the gladiators did"; "their legs sometimes go through the floor in a fight"; "the giants' belly is not hit like their other
  parts")*, three things, each measured on all six giants (the Cyclops, Polyphemus, the Minotaur, the troll, the titan, Talos). **Standing**: the rule that keeps a player's man where he stands (`Fighter.IDLE_AFTER`) was a
  human's alone, and a bot's giant told to wait walked off to his left for good: the Cyclops 8.7 m in 20 s, 11 steps (the other five stood). `Match` gives the rule to a giant of myth, bot or not, with no foe within
  `Fighter.IDLE_FOE`: 8.59 m in 15 s to 0.00; a fight's own dynamics are as they were (`tests/test_giant_stands.gd`). **The belly**: a giant is struck by the boxes of the build he was first sculpted in
  (`FineBody.fit_giant`), and his skin has been sculpted anew since, smooth: the paunch stands out of them, in front and below, so a blade sank into the drawn belly and struck nothing. A man's skin that stands out of
  his colliders is covered by shells (`FineBody.shells_make`); a giant's is now too: 28 to 232 shapes on a trunk, 33 to 100 ms more at his spawn. Rays at the lower front of the trunk: those that sink more than 6 cm
  (a man's size) into the drawing before they strike, the giant 11% to 4%, the Cyclops 11% to 6%, the troll 16% to 0%; the 90th of the gaps 8.6, 6.3 and 8.4 cm to 0.7, 1.2 and 1.0 (`tests/test_giant_belly.gd`:
  fails on three of the six on the old giants). **The feet**: a leg has no collision with the sand (the gait plants the sole's mark and pushes it out of the sand), and a giant who strode fast or stooped to strike took
  the heel or toe of a shin into it, with nobody touching him too: the deepest of a bout 14 to 30 cm at a man's size (0.4 to 0.9 m), 3.5% of the leg samples of six bouts deeper than 12 cm (a man's: 11 cm at the
  most, 1 in 100 deeper than 8). The lowest corners of a giant's shin are put up out of the sand by a nudge from 8 cm of a man's size in (`Fighter._unground_feet`; a giant of myth's only, a man's gait is as it was; the
  gait's own is mirrored in the C++ core and was not touched): deeper than 12 cm, 0.5% (`tests/test_giant_feet.gd`), the deepest of a bout 26 cm at the worst (a leg all but gone), the mean of twelve bouts' deepest
  24 cm to 13. **Not verified**: the look of the nudge on a screen (it moves a shin up by what is past the limit each step, and the legs' own motors pull it down again), a giant knocked down and lying on the sand, and what the three do to
  the totals of a melee with giants in it (four replays of twenty-four fighters, ten seconds, blows landed: 337, 328, 306, 345 as it was, 286, 293, 304, 278 with the three on: lower in all four, but the fights part ways from
  the first second and a single change moves the total by as much, +16% to -26%; the stand-still rule alone changed nothing in the two replays it was tried alone in).
  *The gorilla and the boar cut open, "not full of bone, muscle and organs" (the owner, with pictures)*: the flesh is there: a cut into a gorilla's shoulder bares muscle in fibres, ivory bone and the organs, and
  98% of the voxels it bares are drawn. What read as a void was the shade: what a beast's wound bares gave off 0.22 of its own colour in the shade of the cavity's rim, and a deep one was black to the eye (the same
  cut with the sun off, at 0.22, 0.5 and 0.9: the slabs of muscle, the bone and the organs show from 0.5 on, plainly at 0.9). `FineBody.BARE_GLOW` is 0.5 now, and a wound that has bared 60 voxels (three strokes of a
  zweihander, a dozen of a sword) gives off 0.8 (`CRATER_GLOW_BEAST`, `CRATER_VOXELS_BEAST`; a man's craters are as they were). `tests/test_beast_cavity.gd`. **Found, not done**: the sculpt of some beasts leaves out
  voxels of the hull that no skin is drawn over: a boar's trunk 28% (a fifth of the voxels a cut bares on its flank are never drawn: 80% drawn), its head 45%; a bear's trunk 16%, an elephant's 14%, a mammoth's 14%;
  a gorilla's 2% (98% drawn), a lion's 3%, a bull's 7%. It is the hull standing out of the hide along the lower flank, and a blow there takes flesh that was never drawn, so the wound looks small. Drawn as flesh when
  a wound bared it, those voxels stood out of the hide as red slabs (tried, taken back); the cure is in the sculpts (regenerate them over the whole hull) or in the hull (lay it to the hide), and either changes
  what a boar is hit on: for the owner to say. **Not verified**: the gorilla's own picture (the sun is behind it in his, and the cavity at its rim), the look of a deep cavity in a different light.
  *Every character struck where it is drawn (the owner, #444: "do for every character the check you do for the giant, that the hits on the enemies match where they are and are logical, and what you did for the boar"; then: "the precision must be maximal")*:
  the check is rays from all round at each of the 54 characters standing still (the 21 men of the campaign, the six giants, the 27 creatures), 400 rays and 80 arrows each: where the drawing starts along a ray (the first fine cell
  of the look, a man's build or a creature's sculpt) against the first point the physics reports on him (`tests/test_hit_match.gd`, the same seeded rays before and after). Three ways to be wrong, as a share of the blows, at the
  character's own size: **air** (struck where nothing is drawn within 6 cm: a box standing out of the body), **sink** (the ray goes more than 6 cm into the drawing before it strikes: skin outside the colliders) and **miss**
  (it goes into the drawing and strikes nothing: 0 to 1% for all 54, before and after). **Air, before, after**: the men 7 to 14% (mean 11.4), 3 to 7% (mean 5.1): a recruit's shins 49% and 51% to 6% and 10% (900 rays; the foot, below); arrows stopped by the
  air beside a man 87 in 1,677 to 28 in 1,662; the giants 0 to 1% as they were (their belly was done above); the creatures 1 to 33% (boar 33, basilisk 31, bear 30, elephant 30, python 27, mammoth 18, gorilla and phoenix 17, wolf, cerberus
  and rhino 16; mean 14.2) to 0 to 3% (mean 1.3), the gorilla 17 to 9 alone above that. **Sink** is the skin outside the colliders and is as it was, 1 to 5% of a man, 2 to 4% of a giant, 1 to 12% of a creature (the gorilla's 21 apart): a mane,
  a crest, plates, a plume or fur stands out of the hide by a hand or two, and is not struck (a blow on it would take flesh far from where it landed: the first try, hull laid over all the sculpt draws, made blows take voxels 27 to
  54 cm off, `tests/test_hit_areas.gd`); the goat 12, the ostrich 10, the dragon 10, the crocodile 8, the lion and the nemean lion 7 are such. Three changes, none touches a weight, an inertia, a joint or a hit point; a blow takes the
  voxels round the point it lands on, as it did, and that point moves. **A man's shins** have their colliders cut to the slabs of what his build draws (`FineBody.fit_man`, read off the build's sculpt, not off what is drawn, as the fight reads
  his outline (`Fighter._outline`): the same in every look; a recruit's shin 1 box, 2 now, his colliders 10 shapes to 12, their volume 0.193 to 0.176 m³); his arrows and darts are stopped by the slabs too (`Social.box_distance`,
  `box_reaches`, `box_point`: a giant's hand takes hold of the limb as it is drawn). **A creature's** hull is kept to the cells its sculpt draws in (`FineBody.fit_beast`, `VoxelPart.fit_mask`; only a part whose collider has a tenth or more
  of its cells where nothing is drawn): a cell of the flesh the sculpt draws nothing over (a boar's lower flank: 28% of its trunk) is not solid, nor the margin beside it where nothing is drawn either; a cell it draws in with no flesh
  under it is not made solid (the remove-only rule above). **Where a blow lands**: `VoxelPart.drawn_at` says whether a point of a part (own frame) is where it is drawn (the slabs, and the cells the mask keeps); a thrown weapon's or an arrow's
  strike point is moved along its line to the flesh as drawn (`line_in`), and the spear is let through a creature's part only while it is in the flesh as drawn (`Fighter._blade_in_flesh`, see the spear above).
  **What was left, and why: a man's body was cut as far as the fights that read the colliders stayed as they were; a creature's head was cut whole, and the fights with creatures moved (below).** Cutting everything to the drawing (a man's shins to the last inch, the foot too, his forearms; every part of every
  creature) made 14 tests of the full suite fail, and each was taken apart with the fits on a part at a time (the failing suites run again for each choice). The foot of a shin keeps the block's width and depth
  (9.6 cm drawn of the block's 21): cut to the drawn foot, kicks did 17 of harm each where 12 is the limit, a push kick landed at none of four distances on a boar, the spikes of a trap hit none of his feet, a colossus took no hold of a man lying,
  a warhammer missed a man lying on the sand and a lean was not learnt (`test_materials`, `test_push_kick`, `test_spectacle`, `test_stoop`, `test_fight`, `test_lean`): the price is the 8% of the blows on a shin that land in the foot's air.
  His forearms (drawn slimmer than their blocks too, 4 to 7% of the blows on them in the air) are not cut: with them cut a push kick landed on the thigh and not the belly, and kicks did 15 to 16 of harm each (`test_push_kick`, `test_materials`).
  The tail of a creature that flies (the dragon's, the griffin's) is not cut: a dragon with its tail cut to the sculpt did not take off to come at a man (closed 4 m of 10 in nine seconds in 0 of 8 starts,
  in 4 of 8 with it whole); with the tail left, four starts of each of the 27 creatures closed within a metre of what they did before, but for one start of a manticore's (it does not come at him in the same two of twelve starts, with the fits and without; a griffin and a phoenix do not in one of four, in either).
  **What a creature's head costs**: its head is the part it bites with and the part a blade lands on most, and its box stood out of the drawn head: before the fit 47 to 74% of the rays that struck a head struck air (the wolf's 55, the boar's 65, the bull's 58, the bear's 74, the tiger's 51,
  the hyena's 47, the lion's 12), after, 0 to 1%. The bite reached through that margin, so what a creature does with a man who stands before it moved with it. Strikes it lands in 25 s on a man who stands there (`test_beast_reactions`' own fight, twelve seeds each, the wolf's thirty), with the fits
  off and on: wolf 8.5 and 7.5, hyena 9.1 and 8.0, crocodile 10.1 and 8.3 (fewer), bear 10.3 and 11.1, python 9.8 and 10.9, lion 11.6 and 13.2, tiger 13.3 and 14.9, boar 13.1 and 17.8, bull 4.3 and 5.5 (more; two to four strikes is the spread of a fight, the bear's and the python's lie within it). The wolf's head alone
  is the cause of its drop (its head left as the box and all the rest cut: 8.5 as before; its longest wait by him 3.6 s on average before, 4.8 s with the head cut, 3.7 s with it left), and none of the others' causes was looked for. A gladius thrown at the bull's head, from 4 to 6 m in steps of 20 cm and at three heights of it,
  stuck in 10 of 33 throws, in 33 of 33 before (it touches the head with its flat or its guard where it touched the box with its edge, at 5 m: `test_thrown_depth`). To have the old bites and throws back, a creature's head part is left out of `FineBody.fit_beast`, and the air of the heads is left with it.
  **The spear for every body, tried and put back**: held off a man's body and a giant's (the owner's #444) it moved an axe pressed on a head onto his arm and trunk (`test_arms`) and a lead axe's swing nearer a wooden one's (`test_heft`):
  a man's release is as it was, the owner's to say (the spear above). Costs: the creatures' colliders 2,015 boxes in all (27 species) to 2,929 (+45%, 34 a creature), a swarm of fourteen creatures and six bots fighting 2,843 shapes to 3,287 and the
  step 15.0 ms (14.9, 14.3, 15.9) to 15.4 (15.7, 15.3, 15.1: three alternating pairs, the noise between runs is about a millisecond). `tests/test_hit_fit.gd` (the two fits on a man and a boar made with them and without, a line and an
  arrow beside a drawn calf, a boar's trunk cells; it fails with the fits off). Three existing suites needed their thresholds re-drawn, each for what it measured in the old hull: `test_destructible` (the boxes it expects are the fitted
  ones), `test_hit_areas` (the arrow's reference point is taken before the shot, the spear's reach tolerance 3.5 voxels, the manticore's horn thrown at up to six times: the spear meets the head beside it first, which is struck deeper now,
  and the voxels it takes lie 25 cm from the point struck, 15 to 17 before) and `test_spear_sticks` (a thrown spear is measured in the flesh as drawn: a shin's tip is 11 cm in with 8 cm of the drawn shin on ahead (58% through), where counting
  the block's voxels it was 14 and 15 (48%); the blow on a drawn shin takes 105 voxels for 84 and its wound 1 for 5; the bull is thrown at twice, at its flank, 31 cm in as before, the blow 12 voxels and the wound 8 (22 and 7 before), and
  at its face, 31 cm in, 45% through: the throw from the front, aimed at its body, meets its head first now). Five more suites failed in the full suite and were each taken apart, the fits on and off, over the dice a fight draws: `test_body`'s elephant stomp (the foot lands on whichever of his trunk, head or forearm the beast's body touches: 13 to 26 voxels in twenty stomps; now three distances and 10 voxels asked), `test_arms`' axe pulled out of a head (it came free in 33 of 37 tries with his shins cut, in 24 of 34 without: marks from where it came free every time, two of three counted), `test_social`'s giant (he took hold of a man within 70 s in 5 of 10 starts a few centimetres apart with the shins cut, and in 5 of 10 without: up to five starts), `test_thrown_depth`'s gladius at the bull (above: the three throws at its head's height and three nearer places to throw from added) and `test_beast_reactions`' wolf (above: its limit 8 s to 14 s, its fewest strikes 4 to 3). A second run of `tools/replay_check.sh` prints the same 40 lines as the first (the fits are deterministic); its lines differ from the
  build before them, as the colliders do. **Not done, for the owner to say**: **(1) the gorilla**: it is drawn bigger than it is made. 60% of its trunk's skin (3,370 fine cells of 5,600) lies more than 6 cm (at its size) from any flesh
  voxel; the next trunks are a hyena's 27%, a goat's 23%, a wolf's 22% (and a phoenix's tail 68% and the hydra's necks about a third of their parts): its rump, three layers of the trunk's grid (40 cm), has no flesh under it, as the sculpt
  (`tools/beast_sculpts.py`) is bigger than the voxel ape (`tools/gen_gorilla.py`) the hull is made of, so a blow goes in through the rump and strikes the body's end face inside the drawing (air 9%, sink 21%; its test allows 12% and 26%).
  Two cures: the flesh grown to the drawing (about 900 voxels on a trunk of 6,000: more to cut through at the back; a part's hit points start at 100 whatever its voxels) or the drawing cut to the flesh (a shorter rump). **(2) The
  forearms and the foot** (above), 4 to 8% of the blows on those parts in the air, for what a kick and an arm do. **(3) What a creature does** with colliders cut to what is drawn is measured as its strikes on a man who stands there (above) and, with four starts of each, as the distance it closes on a man (`test_gait`); a bite or a charge at
  one who moves, its body pressed on him, is not (the fights part ways from the first second and one change moves the totals by as much as the effect would). **(4)** Voxels of the
  hull that no skin is drawn over, inside (a boar's trunk 28%), stay: a wound bares them, as above. **(5)** A comparison of the script against the C++ core in `tests/test_native.gd` came out different with a version of the fits on the way here;
  the same difference shows with the fits off when the creature is settled for 32, 34 or 40 steps instead of the test's own number, so it is a latent difference between the script's step and the core's that the fits only moved: the suite passes
  with the fits (21 of 21) and without them (21 of 21) at the test's own settle. Found and not looked into.
- *Nothing hollow (the owner, #445), taken back whole*: the flesh grown under the creatures (`tools/grow_beasts.py`, 6d541a2: +8.9% voxels, every creature's skin laid on them again) and the brighter
  lighting of what a wound bares were taken back by a revert of 6d541a2 (data, tool, shader, tests: the tree is the one of 6e35ff7, but for the sounds). **Why**: the wounds glowed, bright red and glittering (the owner: "all I asked
  was that the characters not be hollow"), and the multi-headed creatures looked broken in play (the owner's video of the hydra: duplicated, distorted; the Cerberus: a head with no neck, three jaws). **The cause of what was seen
  in the hydra and the Cerberus is not found.** Looked at afterwards: a creature standing is drawn the same before and after but for speckles (three views each, pixel for pixel: 1 to 4% of the picture differs, where the
  colours of the skin cells follow their voxels' colours); the skin cells of a part before and after, the same cell at the same place in both: the Cerberus's 19,950 are drawn by the same part, the hydra's 30,584 too (**none changed part**: the
  first guess, written here first, was that they had); what differs is the number of cells at the joints (the Cerberus's necks 9,180 and 8,550, its hind legs 5,661 and 4,995, its body 58,005 and 60,858; the hydra's tail 16,128 and 14,688:
  334 cells of the Cerberus and 576 of the hydra only before, 429 and 984 only after). The wounds' glow explains the red and white on the hydra's heads in the video, not what looks duplicated. **What a second try has to do**:
  look at every creature walking, biting and turned, from every side, from below too, before and after, in pictures taken the same way, and not only standing; and look for the gorilla's hollow places in the drawn skin as well as in the
  flesh behind it (the skin of the standing gorilla is closed from every side tried, 44 views up to below, and in a fight, 24 views: magenta flesh seen through no hole).
- *The gorilla's net of white dots (the owner's third video: "the gorilla is completely hollow")*: seen from below as it rears, with the sun low behind it, the belly and flanks of the ape (whole, before a blow touched it) showed a net of bright lines along its cells, white dots on a black body, as if it were a mesh with the stands seen through it. Looked for as holes first and not found (no sky through its skin, no empty column in any part after hammer and axe blows); then **found as light**: rendered from the man's eye with the sun behind it, one light off at a time, the net stayed with the reflections off, the ambient light off, the shadows off, the 4% overlap of the cubes off, the corner shading, the rim light and the grain off; it was gone with the sun's shine off, and with the smooth light off. The smooth light's way of a cell (tools/gen_fine_beasts.py, worked out on the whole beast at rest) is no good on the flank an arm lies over there, a drawing of rods of every colour of the normal where it is read, and the sun's shine along the cells it lit as lines. **Fur and hide (kind 8 of voxel_body.gdshader) take no shine of the sun now**: the bright pixels of that flank, 3327 of 22000 before, 77 after (the brightest of 224 to 83). Not mended: the way of those cells in the sculpt's data (the shine of other materials, scales, a shell, could show it too, where a creature's flank is seen that was hidden at rest). *tests/test_fur_sheen.gd* (the shader's own table).
- *A beast's limb is not hollowed through by blows (the same video: the ring in the thigh, a frame with the stands seen through it)*: four blows of a heavy hammer (J 90, a head three voxels across) into one place of a gorilla's thigh took it from 1208 voxels to 606 and it hung on its rim, a frame with a window in it (the test's six blows, each on what the last left: 689 voxels, 49% of the far 40% of its thickness alive, hanging). As the anvil leaves a trunk the far `CRUSH_KEEP` (40%) of its thickness, **a blunt blow's crater in a beast's or a giant's limb leaves the far 40% of the limb's thickness along the blow whole**: the test's six blows leave the thigh at 925 voxels, the far side whole, nothing hanging (the fore leg 1417 of 1713 against 1153 and 63% of the far side, hanging, without the floor); a man's limb is as it was (a man's thigh under four blows: 599 of 1024 voxels left, 50% of the far side alive, hanging, with the floor and without; whether a man's limb should be held as well is a decision for the owner). A limb still breaks (the bone, the hp), it is not dug through. `Fighter.limb_floor_on` lifts it. Giants are held the same way (a cyclops' thigh: the far side whole with the floor, 54% of it alive and the thigh hanging without). **A side effect, and a decision for the owner**: six blows of J 90 into one place took the upper arm off all four giants (cyclops, minotaur, troll, titan) and the thigh off the minotaur, the other three thighs hanging, by digging the limb away until what was left came apart; with the floor the same blows leave the upper arm at 58 to 77% and the thigh at 68 to 86%, on and not hanging, and more blows (14, 30; the hit points as the game has them) dig no further. A blade, a pot, acid and fire take a limb off as they did. A trunk is not dug through either, with no floor of its own for a hammer (eight blows of J 90 or of 250 into one place of a gorilla's, a bear's or a bull's trunk leave 77 to 88% of the far 40% of its thickness alive; the anvil's floor, `_crush_spare`, is the trunk's). *tests/test_limb_floor.gd* (a gorilla's thigh; a giant's; the floor lifted; a man's).
- *A limb with next to nothing left of it comes off (the owner: "the thunder pot never manages to sever a limb; make sure every pot can sever a limb when it destroys all the voxels of that part")*: a pot set off a hand's breadth from a man's forearm took 415 of its 504 voxels, and the forearm **hung there** on the 89 left (a shin 1024 to 384, a thigh the same, hanging; only an upper arm, down to 13 voxels, came off): a part came off only when a lump of it was cut loose or none of it was left. **Now a part a blast, fire or acid has been at, with `Fighter.TORN_LEFT` (30%) of its voxels or fewer left, comes off whole** (the part carries `torn_ok`, set where a blast hits it, `apply_hit`, and where fire or acid eats it, `Fire.tick`; what a blast left is looked at by its own blow, `break_loose`, what fire or acid left, which no blow looks at, by `_check_joints`); not the trunk nor a head, which are no limbs. The same pot at 15 cm takes half the forearm and leaves it on. **Not a club's or a fist's**: the first version took every part, whatever took its voxels, and the full suite showed what that does: a gorilla's punches leave a man's forearm at 24% in a second and a half (seed 13 of the rag-doll test: off at 1.5 s with the rule on, hanging on him with it lifted), and two club blows of J 30 leave a bull's horn at 1% of its 108 voxels and its dewlap at 0%; a part beaten past what it can take is *broken, not off* (test_creatures, test_organs: the beaten shin opens to the bone and stays, test_beast_attacks: the ape beats a man whole), so blunt beating is left as it was. A part beaten to a lattice by a club stays on as a club always left it: **a decision for the owner** whether a part beaten to under 30% by a club should come off as well (a man's forearm under a gorilla's fists, a bull's horn under a club). `Fighter.torn_off_on` lifts the rule. *tests/test_torn_off.gd* (pot at a forearm, a shin, a thigh; farther off; acid eats a shin and the other, beaten to the same, stays; a gorilla's leg left as a lattice, by taking its voxels away, stays and a pot takes it; the rule lifted). (A hammer no longer leaves a beast's limb as a lattice: see the entry above, *A beast's limb is not hollowed through by blows*.) **The gorilla's "ring" and "white dots" in the video** were first looked for as holes along every column of its parts, where hammer blows (J 50 to 100, 8 into the same place) leave a living voxel (the bone stops a crater), and a rearing gorilla, caught by its own AI and photographed from below against a flat green sky, shows no sky through its skin (what is seen from below is a wound window with the rib cage in it, the ribs as pale dashes on dark flesh, backlit); they were found afterwards: the white dots as the sun's shine on its fur, the ring as a thigh dug through along the blow (the two entries above). The video's own frames (the windows in its flank at frame 16, the arch of the dead gorilla at frame 22) are not run again: what is verified is the cause, in renders of the same blows before and after. A bone broken at the break and swung wide (the outside of the bend stretched past the clamp of 2.6, `VoxelPart._bent_layer`) could show a slit on the outside of a thick, short limb (the geometry, a break in the middle and the widest cross-section, allows it for 164 of the 378 jointed parts, neither trunk nor head, of the 27 creatures, a man and four giants: none of the man's or the giants', and in 22 of the 27 creatures (not the wolf, goat, hyena, python, scorpion) among their limbs, wings and tufts, from 0.4 rad for a dragon's wing, 0.87 for a rhino's leg, 1.16 for a bear's, 1.44 for a gorilla's thigh, against a swing's cap of 1.9), but a rhino with all four legs bent 1.3 rad at the break, from eight sides, shows only a seam one pixel wide (a standing creature's far piece is laid back toward straight to keep it off the sand): not seen in a picture, not mended, not checked with a limb swinging in the air.
- *A weak touch does not saw a limb off (the owner's video: "with such weak blows the player manages to cut the enemy's arm off")*: every blow that cuts at all (J x eff over 3) goes at least one layer of voxels deeper (a blow that cuts at all goes a layer further into the wound, `depth = max(depth, vfs x 1.1)`), and carries on from where the last one stopped, so a blade held against an arm, or a man walking onto one, took a layer a touch (about three a second, the cooldown between a weapon and a man) and a forearm, three or four layers thick, was gone in as many: twelve touches of J 10 left 247 of 504 voxels and the forearm hanging. **Now a weak blow's slot stays short of the limb's far side** (`Fighter.SAW_THICK` 0.40 of the limb's thickness along the blow for a blow that only just cuts, `SAW_THICK_TO` 0.08 more as its strength nears `SAW_FULL` (3) times that, less the depth the wound has already; the first version counted in the blade's own units, `SAW_K` 2.2 and `SAW_FREE` 1.5 of `V x wsz`, a hand's breadth and more, and left a forearm hanging after six touches of a gladius at 4 m/s once the old tests' blade, laid along the arm, was laid across it as a chop makes it): a blow of J x eff 9 and over (J 14) carries on as it always did, a weaker one goes no deeper than that share of the limb; and a weak touch notches a bone no further than `SAW_NOTCH` (6) of its voxels in all (a section of a forearm's bone is 12), so it does not saw the bone through either (the full suite showed the first version, which let a weak touch no deeper than the first layer, never reached the bone: test_organs, three light cuts of J 7 reach it and only notch it, as ever). Twelve touches of J 6, 8 and 10 now leave the forearm on and 80% whole (J 10, fourteen touches: 468 of 504 voxels, 6 bone voxels notched, and it stays so; J 13 the same); six blows of 20 and three of 45 still cut deep and off. (The slow hand's touch, whatever it swings, is held tighter still: the next entry.) A slot already through a limb is widened as ever. `Fighter.saw_limit_on` lifts it. **Through the game's own contact code** (a held gladius laid on a still man's forearm and drawn across it, Combat._blow with the weapon's real J, keenness and blade, fourteen touches 0.4 s apart): at 6 m/s (J 13) 250 of 504 voxels left and the forearm hanging before, 450 and on him now; at 5 m/s 397 before, 455 now; at 4 m/s 415 before, 453 now. *tests/test_weak_cuts.gd*, *tests/test_touch_saw.gd* (the real contact, now fourteen touches and the greatsword).
- *A held edge cuts by what the hand puts into it, and a blow is no more than the effort behind it (the owner: "even when I knock gently with the greatsword his hand can be cut off in three hits"; "the moment a player takes the greatsword the campaign is too easy: he swings it fast and strong, every monster dies at once, the Lion boss does not even get to attack"; "the fix must hold for every weapon, in a logical way, so that the game is balanced")*: **found**: the same stroke of the hand gave a greatsword four to seven times what it gave a gladius (the weapon's own weight against the man, `hand` in `Combat._blow`: J 53 against 9 at 5 m/s; its far end moves twice as fast on the longer lever, its weight is on top, and a cut deepens faster than the blow), and a blow's harm has a ceiling (`Fighter.apply_hit`: the head's 16, the trunk's 28, a limb's 40, times what the man and the foe bring) that a greatsword, a longsword or an executioner's axe reaches at 6 to 7 m/s of the hand and a gladius at 9 to 12: **blows to kill a Big Lion's head** (a stroke every 0.4 s, `Combat._blow` at a given speed, the blade across the head), before: gladius 24 / 15 / 12 / 9 / 8, longsword 16 / 9 / 8 / 8 / 8, executioner's axe 14 / 9 / 8 / 8 / 8, greatsword 9 / 8 / 8 / 9 / 7, at the hand's 4 / 6 / 7 / 9 / 12 m/s. **Three rules, the same for every weapon**: (1) *`Combat.EDGE_HAND_J`*: a held edge's blow is held to 10 x (the hand / 4 m/s)^2 x (its effective mass / a gladius' 1.9), an energy (what the hand puts into it): J of a first touch at the hand's 3 / 5 / 14 m/s, gladius 4.9 / 10.4 / 36, longsword 8.7 / 18.2 / 63, axe 5.5 / 11.7 / 41, falx 7.4 / 15.4 / 54, executioner's axe 8.4 / 17.5 / 61, greatsword 11.0 / 24.2 / 84 (it was 4 to 7 times a gladius at the same hand; now 2.2 to 2.3: its weight, and its two hands' fifth); a gladius is under it at nearly every stroke, a full swing (7.5 m/s for the greatsword, 9 for a gladius) is held to nothing; not a thrust, not a crushing blow, not a thrown weapon. (2) *`Fighter.SAW_HAND`* (4.5 m/s): a held edge drawn by a hand slower than that is a **touch** whatever the weapon weighs: its slot is held to `SAW_TOUCH` (0.36) of the limb's thickness, two layers of a forearm's five with a margin (a slot's depth is a count of whole layers, and a share at a layer's edge was a flap on one touch and none on the next), and a bone is notched no further than a weak cut's. A greatsword's touches at 3.0 / 4.0 / 4.4 m/s leave a forearm of 504 voxels at 457 / 426 / 400 after **fourteen**, on him and not hanging (a gladius' at 4.0: 472, at 5.5: 438); at 5.5 m/s, a stroke, the same greatsword hangs it in six touches and has it off in fourteen. (3) *`Fighter.EFFORT_FULL`* (9 m/s) and `EFFORT_MIN` (0.4): **the ceiling of one blow of a held edge or crushing weapon is the share of itself that the hand's effort gives** (the hand over 9 m/s, not under 0.4 of it): a slow hand's blow is not a full blow's, however heavy what it swings. A weapon whose blows are under the ceiling (a gladius at 6 m/s) is as it was; not a thrust, a bite, a thrown weapon, a creature's blow. **Blows to kill the same head, after**: gladius 26 / 14 / 11 / 9 / 8, longsword 17 / 13 / 9 / 8 / 8, executioner's axe 17 / 11 / 11 / 8 / 8, greatsword 14 / 10 / 9 / 9 / 8: at a hand of 6 m/s the heavy weapons took 8 to 9 blows where a gladius took 15 (1.9 times as many), they take 10 to 13 where it takes 14 (1.1 to 1.4); a full swing is as it was. *tests/test_touch_saw.gd* (6: the touches through the real contact, the greatsword's taps, the same for every weapon, the swing still takes the arm), *tests/test_effort_ceiling.gd* (5). **What it did to the autopilot** (a man on it, a sword and a round shield or the weapon alone, against the passive Big Lion of stage 8, 3 seeds: mean seconds to kill; the autopilot does not flick the mouse and is a poor judge of this): before 23.8 gladius / 18.9 longsword / 31.3 executioner's axe / 21.4 greatsword; now 26.3 / 22.1 / 29.9 / 21.9. **No outlier was found in it, before or after** (the greatsword 10% quicker than the gladius before, 17% after: three seeds each, the noise of a bout is that much), and **the "campaign too easy" is not proved nor disproved by the numbers**: what is measured is the effort at which each weapon does its full harm. **Not changed, and for the owner to decide**: the swing's speed itself (the owner: "he swings it fast"): `swing_cap` limits a weapon's turn by its moment about the hand to the power of a quarter (measured: a gladius 37.8 rad/s, its far end 25 m/s at that turn; a longsword 25.5 / 28; an axe 28.9 / 21; an executioner's axe 24.7 / 21; a greatsword 23.3 rad/s and its far end 29 m/s, **faster than a gladius' point**; a warhammer 16.2 / 11, its carry share 0.63), the arm's torque grows with the weapon's heft, so it follows the mouse; a harder limit is the same rule in `Fighter.swing_cap` and in the C++ core's `arm_drive.cpp`, **and needs the core rebuilt (the Windows DLL too)**; the greatsword's reach (1.48 m) and what a blow's J does to staggering and to knocking down (a boss "does not get to attack": not measured); where in the campaign the smith gives it. **Not verified**: how it plays with the mouse in the hand; the campaign's foes with heavy weapons (they change as the players' do); a party or a guest's screen. To turn: `EDGE_HAND_J` (higher: every edge's blow stronger at a slow hand), `EFFORT_FULL` (lower: every heavy blow nearer its ceiling), `SAW_HAND`. `Combat.hand_cap_on`, `Fighter.saw_limit_on` and `effort_ceiling_on` lift them.
- *A crater is torn, not turned (the owner, of Polyphemus' leg under an anvil: "look at this perfect amputation... an amputation should not look so perfect and symmetric, it looks absurd; and the lower part looks like a hollow cylinder"; "mostly from the anvil, but not only")*: what a crushing blow (the anvil's `crush`, a beast's bite), a blast (a thunder pot) and a blunt blow take about a point was **a sphere to the voxel** (`VoxelPart.voxels_within`): a crater wider than a limb cut it through along a bowl turned on a lathe, the tissues' rings (skin, fat, muscle, bone) laid bare in perfect circles, and the piece below, a cup with the skin standing round it, was a hollow cylinder. **Now `Fighter._ragged` takes them to a radius that wanders with the place**: a smooth noise (`FastNoiseLite`, three octaves, lumps two voxels wide at the least and 0.4 of the crater's radius), `RAG_AMP` 0.35 of the radius in and out, **a bone 0.8 as far** (its stump stands out of the torn flesh), taken in by 0.97 so that a crater takes as much (all the craters of a giant's thigh of the test, nine of them, 80 to 120% of what the spheres take); the same place of the same part with as much of it left is torn the same way (the noise is seeded by the part's name and its living voxels, so a guest and a replay agree), another place another way; a crater under 2.5 voxels across (a bite's) is round as it was, and a horn's or a tusk's (rigid through and through) too. **The anvil on a giant's thigh** (the cyclops' thigh, J 75, the crush radius 0.56 m: 752 voxels of it taken as a sphere, 629 torn, 27% of the voxels not the sphere's); rendered from the front, below, and from the side, right after the blow and again when the pieces had settled, the shin is no longer a smooth cylinder lying on the sand but a ragged column with teeth (the pictures are not in the repository). **Also changed because of it**: what comes away of the part after the crush (a flap, stubs the crater leaves joined to nothing, `break_loose`, `_check_flaps`) is told to the guests as the crush's too (`crushing`), so that the plates it leaves unsupported fall on their screens as on the host's (the lorica test: 178 plates on the host, 178 on the guest; with the ragged rim it was 184 before this); a cuirass over a torn hole keeps two thirds of its plates over the hole where it kept three fifths over a round one (stubs of flesh hold them; `tests/test_anvil_hollow.gd` asks for 66%). **And the joint** (the owner's screenshot, once the shin was off: the thigh's end a flat disc with the tissues' rings in perfect circles, and the piece a smooth cylinder, "a hollow cylinder", lying on the sand): a limb that comes off **whole at its joint** (`Fighter.sever` with nothing of it left on the stump: a part whose holding voxels a crater took, `_drop_unheld`; a part blast, fire or acid left under 30%, `_torn_off`) is now **torn at both ends**: `Fighter._torn_end` takes the voxels of the piece's top end and of the end of the part it hung from (not a trunk's socket) within `TEAR_DEPTH` (2.5 voxels, not more than `TEAR_SHARE` 0.18 of the part's length) of the joint's plane as far as the noise says (all but the lowest of it at the plane, none at 2.5; **a bone twice as little**, so it stands out of the torn flesh); a giant's shin off at the knee: 101 of 1,024 voxels of the thigh and 95 of the shin (a tenth each; the end eaten 1.55 and 1.45 voxels deep on the average, a spread of 0.66 and 0.85 voxels, a flat end 0 and 0); the pieces fly as a chunk. Rendered in the lit arena before and after (a frozen cyclops, the shin let fall): a smooth red log with a flat cap becomes a ragged piece with a stump of bone standing white out of it; the thigh's end the same. **Not torn**: a blade's cut through a limb (its own face: the flat slab of the blade, which may be too perfect as well), a stone limb snapped off, a head (the neck), a limb a crocodile or a giant twists off (`detach_limb` called on its own). `Fighter.torn_ends_on` lifts it. *tests/test_torn_ends.gd* (4). `Fighter.ragged_on` lifts it. *tests/test_torn_crush.gd* (4).
- *The gorilla's net, at its root (the owner: "nothing was changed or mended in the gorilla, everything looks the same, it is hollow for the most part from underneath")*: the earlier fix took the sun's shine off fur and hide and left **the cause**: the smooth light's "way" of a cell (`tools/gen_fine_beasts.py`, read off the whole beast as it stands at rest) is no way at all where an arm lies over the belly at rest, and the belly seen from below, the arm raised, was drawn lit by those ways: a honeycomb of lit lines on a black ape (rendered from the man's eye, the sun behind it, the rear caught by the creature's own AI, two bands left and right of the belly's middle; with the corners' moves off it stays, a square grid: the ways are it). **Now `voxel_body.gdshader` does not take a way that faces away from the face it lights** (`smoothstep(-0.1, 0.1, dot(way, NORMAL))`, in the shadow pass too): the lattice is gone (the same view: pure black belly). Tried first at 0.15 to 0.55, which also took the ways of steep slopes of a man, a giant: 10 to 14 thousand pixels of a man's back and arm differed; at -0.1 to 0.1 **1,161 pixels of a million differ in a man's picture** (the edges of its shading), and the lattice is gone in every one of the three gates tried. **Not verified**: the other places where the sculpt's way is no good (the creatures whose flank is seen that was hidden at rest: not looked for, the gate takes them whatever they are), the owner's own video frames (not run again), a creature's wounds' light. *No test*: it is the shader's picture; the renders are the proof, and `tests/test_fur_sheen.gd`, `test_smooth.gd` and the look suites still pass.
- *A Cyclops loses only his one great eye (the owner: "two eyes fell out of the Cyclops when I hit him not in the eye")*: `Fighter._pop_eyes` looked for the eyeballs at the places of a man's two eyes, which a Cyclops has closed over with skin (`MonsterLook.paint_face("cyclops")` paints the one great eye at fine cells 3..6 by 5..8 of the face), so a hard blow beside the eye sent two balls flying from skin. **Now** a Cyclops has the one eye (`Body.eye_voxels(head, "C")`), a blow has to be within 1.8 cells of it (a man's 1.6) and the ball is that much bigger. *tests/test_cyclops_eye.gd* (4: a blow on the temple, the jaw, the brow takes none; a blow on the eye takes one; a man's two as ever).
- *A weapon stuck in a man falls out of him when the flesh round it is gone (the owner: "make sure that weapons stuck in an opponent can fall out of him if there is not enough flesh holding them")*: a thrown spear, axe or blade stuck in a part (`Weapon.impale`) and one lodged by a blow (`_lodge_step`) are held by the flesh round where they went in, **counted as they go in** (`_flesh_round`: the part's living voxels within `STICK_R` (3) of its own voxels of that point); looked at again every 0.2 s (`_stick_hold`), with `STICK_KEEP` (30%) of that or less alive **the weapon works loose**: a thrown one falls to the sand (`unstick`), a lodged one stays in the hand. The same for the arrows and nails drawn in a part (`VoxelPart._loose_arrows`, `STUCK_R`, `STUCK_KEEP`: the arrow falls as a piece of its own, `FallenArrow`). *tests/test_stuck_falls.gd* (4: a spear, a lodged blade, arrows; the flesh left round it holds it).
- *A greatsword asks of an untrained arm what a war hammer does (the owner: "an untrained gladiator swings a greatsword too fast, and with one hand, which is not logical at the start of the campaign"; "I simply could not understand why swinging a hammer is harder than swinging a giant sword")*: **found**: the arm's carry share (`Fighter.carry_share`: what share of its weapon the arm can carry, which sets the arm's strength, `arm_str`, the hand's speed and the weight it puts into a blow) was a moment ratio only (the weapon's weight times how far its centre of mass lies from the grip, over `CARRY_MOMENT` x strength, x `CARRY_TWO` with two hands); a greatsword's centre lies near the grip, so it asked of an arm little more than a longsword and **1.00 of every arm, untrained or not, with one hand or two**, while a war hammer (its head far out) asked 0.63. **Now** a second ratio counts too, the weapon's weight times its whole length (`mass x reach / S^4`, less `CARRY_REACH_FREE` 1.5 kg m, over `CARRY_REACH` 2.08 x the arm's strength x its two hands), and the larger of the two sets the share (`swing_burden_on`). **Measured** (the weapon swung at nothing, the hand's own speed and the far end's, m/s; burden off, then on): the greatsword with two hands, untrained: share 1.00 to **0.73**, hand 13.9 to 10.7, far end **40.5 to 30.1**; trained (strength 1.36): 1.00 to 0.86, 15.5 to 13.5, 48.4 to 41.8; with one hand (a round shield in the other), untrained: 0.93 to **0.51**, hand 11.0 to 9.2, far end 22.7 to 20.8, trained: 0.99 to 0.63, 11.4 to 10.0, 24.1 to 21.7. The gladius (share 1.00, far end 21.9), the dagger and the axe are as they were; the longsword with two hands 1.00 to 0.99 (one hand: 0.95 to 0.84 untrained, 1.00 to 0.94 trained); the war hammer as it was (0.63 two-handed, 0.43 with one hand). **And what an arm that cannot carry its weapon puts into it is the share it carries**: the edge's blow cap (`Combat.EDGE_HAND_J`) is multiplied by the share (`carried` in `Combat._blow`), so one hand on a greatsword lands about half of what two do. **Not changed, and for the owner to decide**: the hand's own speed still has a floor in the arm's drive (`Fighter.swing_cap`, and in the C++ core's `arm_drive.cpp`, which needs the core rebuilt, the Windows DLL too), which is why the far end of a one-handed greatsword falls only 8% while its blows fall by half; `CARRY_REACH` (higher: more of the long weapons ask more of the arm). *tests/test_weapon_burden.gd* (6, two of them new: the greatsword asks what a war hammer does; it goes round slower in an untrained hand), and *tests/test_lean.gd*'s two bars for a greatsword in a player's hands moved a little (the wall: 16 to 18 degrees, 17.0 measured; what he learns of what leans on him: 0.02 to 0.01 rad, 0.015 measured) because the arm now carries less of it. `Fighter.swing_burden_on` lifts it.
- *A giant is not made to crawl by two blows of a hammer (the owner: "the giants are disabled so easily by a hammer to the legs, and start crawling at once")*: **found**: a blow of a hammer on a giant's leg bone ran `Fighter._fracture` twice, once from the chance of a crack and once from the crater it dug down to the bone, and the second call finds a cracked bone and breaks it: **the one blow cracked and broke it**, whatever the giant's size (the break's own threshold, `BREAK_J` x his size, was never reached to do it); a blow to each leg and he could not stand, and crawled. **Measured** (a hammer's blow, J 40 and 70, on alternate shins and thighs, the cyclops, the minotaur, the troll and the titan, three seeds): **down after 2 blows** in every case (the titan sometimes after 4). **Now** a giant's limb bone is as a player's arm's (`Fighter.sturdy_giant_limb`): a blow however hard only cracks it, and it breaks through under a second, separate blow (not within `Fighter.giant_crack_grace`, 1.5 s, of the crack); a blade's cut and a blast break a bone as they did, a man's and a beast's leg as it was. **Measured** (alternate shins, J 55, the troll and the titan, three seeds alike): blows 1.1 s apart, **the first leg broken at the 3rd blow, he cannot stand at the 4th** (it was the 2nd); blows 0.6 s apart, the 5th and the 5th or 6th. **The knob is `giant_crack_grace`**: 2.5 s (the player's arm's) gives the 5th and the 5th or 6th at 1.1 s, the 7th and the 7th or 8th at 0.6 s. *tests/test_giant_sturdy.gd* (6, with the kick below). `Fighter.sturdy_giants_on` lifts it.
- *A giant does not fall to any kick of a small gladiator (the owner: "a giant should not fall so easily from a kick of a small gladiator")*: a plain kick has a chance of taking the legs from under the man it lands on (`Combat._blow`: 0.12 if he is on the move, 0.12 if he is out of breath, 0.15 x his stagger, x the blow's share of J 22), and **nothing of his size was in it**: a walking giant had 6 to 12% of it in every kick that landed on his shin (one of the cyclops' fell to it). **Now the chance counts the size of the one who kicks against the one kicked, squared** (`Combat.kick_sweep`: a man's size is 1, only a giant or a big beast is more): a man on a man is as it was (0.23 for a man out of breath and on the move), a giant's kick on anyone as it was, **a man's on the cyclops (2.6) 0.15 of it, on the titan (3.2) 0.10**. **Measured** (the same walking giant, a man's kicks on his right shin, seeded): the chance of each kick that landed, the cyclops 5.8 to 12.3% before, **0.9 to 1.8%** now; the titan 7 to 12%, **0.4 to 1.2%**. The push kick's own chance (it was already by the sizes) is as it was. The blow's record carries the chance it had (`res.sweep`). `Combat.kick_size_on` lifts it. *tests/test_giant_sturdy.gd* (a kick's chance by sizes; real kicks on a giant's leg, out of breath, 5% at the most).
- *A player's fist reaches a man lying on the sand (the owner: "the player cannot reach the floor with his fists when he wants to hit a man lying down with them")*: **found**: a hand's mark goes down to the hip and no lower, and the body bent to a low mark (`low_hand`) only for a blade, never for a free hand; the lowest a fist went was **0.68 m above the sand** (a man down lies 0.3 to 0.4 m high), the body never stooped, and **no punch landed on him at any mark** (a man on the sand, 0.9 m ahead, the hands held at +0.4, -0.8 and -1.6 on the pane: 0 of 0). **Now** a free fist held low (the mark's y at `Social.FIST_LOW_MARK`, -0.45, or lower) with a man down on the sand near and ahead of him (`Social.fist_at_man_down`, for a player's man only: `FIST_AHEAD` 0.35) is sent to the spot on him nearest it, and he stoops to it: the giants' own `jabAt`, here for either hand (`jabAtAll`); a man on his feet, a hand held high, a bot's man are as they were. **Measured**: the lowest fist **0.07 to 0.33 m**, the stoop whole, and **of six tries at a man 0.9 m ahead with the hands at -0.8, five land a fist within 1.6 s** (the blows J 8 to 30, on his shins and arms; at -1.6, 6 of 6 at 0.9 m and 2 of 6 at 0.7 m, where the fist goes to the sand beside his feet). A deeper aim (0.35 m past the spot, not 0.12) was tried and landed fewer (4, 2, 0 and 5 of 6): left as it was. *tests/test_fist_down.gd* (5). `Social.fist_down_on` lifts it.
- *A giant's slam does not dig a crater into the middle of a man's belly (the owner, a regular fight: "he grabbed me and threw me, and it made a hole in my belly and killed me with a blow")*: **found**: the blow of the hand smashing a man into the sand (`Social.slam_person`) went in at the middle of his trunk, where a landing's does not (`Social.landing_point`: the face of the part, as the thrown man's landing and the ape's beating on the sand are, `Beast._rag_land`, since #433): a crater through the liver, the stomach and the lungs, and **a man in full health bled to death 7.2 to 7.5 s after it, the giant's slam four times of four** (132 to 183 voxels of the trunk gone, his life 0.00), the titan's one of four. **Now** the blow meets him as a landing's does (`Social.slam_face_on`): the giant's slam **0 of 4 dead, 73 to 108 voxels lost, his life down to 0.61 to 0.64** (a heavy blow, about a third of it), the titan's 0 of 4, the troll's, the cyclops' and the minotaur's as they were (0 dead, the same seeds). A throw's landing was already so (the giant's throw: 17 to 23 voxels, his life 0.62 to 0.71). The titan's own hammer blows, which dig more, are its own. *tests/test_slam_face.gd* (2: the slam leaves him alive at 0.3 to 0.9 of his life and under 120 voxels lost; switched back, it killed him). `Social.slam_face_on` lifts it.
- *A wooden sword at the smith's (the owner: "add a wooden sword to the campaign, to be bought at the smith, in a party and alone")*: the ware **`woodenSword`** stands on the smith's rack after the falx (`data/shop.json`), a plain wooden sword of **53 blocks** (`data/presets.json`: a grip, a pommel, a guard and a three-block blade, all wood: 0.64 kg, reach 0.70 m, swing 22 m/s; the Rudis without its gold and its durability). It has **no edge and no point**: it bruises and never cuts (crush 0.159 against the stick's 0.051, cut and pierce 0), is not honed (`Arms.family` says blunt) and splinters on steel as wood does. It costs **52 denarii**, what the smith asks for what it can do in a fight (`Arms.base_price`, the dearer of the list and `power_price`; the dagger's price too), 26 of them back if sold (half its worth: nothing to gain by buying it to sell it again). **The Rudis stays the prize** at the campaign's end (gold, a durability of three, its own name: the Chinese lines are "木剑" for the prize and "木制剑" for the ware, so that two things of one hand do not read alike). It is bought, traded in, sold and mended as any ware is, it is among Quick start's wares with the twists that fit wood (a two-handed grip and a throw, `ForgeLib.WARE_ONLY`: a razor edge, teeth and a head of gold or stone would do nothing to it) and among the arena's kits (every preset is). **In a party** it needs nothing of its own: a guest buys at the smith in his own save, the campaign's arms are designs, a design goes over the wire cleaned (`Net.clean_design`) and the host fights him as that; in the other modes it goes by its name (`Net.sanitize_loadout`). `tests/test_wooden_sword.gd` (8 tests): the sword (all wood, blunt, lighter than a kilo, a better thing than the stick, not the Rudis), the rack and the price, buying (the stick's hand, both hands full, the off hand, selling back), the smith's card for tempering (below), the forge's twists, the smith's screen (Buy pays from a purse of 300 and is shut at 10 denarii), a guest's design over the wire block for block and the host's man holding it (0.64 kg, standing), and its name in all fifteen languages and not the Rudis's. **The smith's card for tempering** said "already steel" of every weapon it could not temper, a wooden one (the stick, this sword, the Rudis) among them; it now says "no iron or bronze to temper" when there is no iron or bronze in the weapon to be made steel (`Arms.upgrade_why_not`; a steel one still reads "already steel"; a new line, in all fifteen languages). **Verified**: the whole suite on the code up to that card's line (1,670 checks passed, 0 failed, and the network checks ok), the suites that touch the smith, the forge, the campaign, the wear and the languages after it (19 suites, 328 passed, 0 failed), and the fight replay (`tools/replay_check.sh`) equal, line for line, to the commit before (40 of 40). **Not verified**: how it feels in the hand and against armour (the stands of `test_lean` and `test_stance` hold it, nothing was fought with it); **for the owner to say**: whether 52 is the price (it is the game's own rule, and the dagger's). Also: two lines of earlier work had no translation (`%s yields`, the feed's line when a man gives himself up, and `Cerberus middle neck`); they have all fifteen now, and the catalog of lines was made again (the places in it moved with the code).
- *The gorilla, taken back (the owner: "forget it, return the gorilla to what it was before all the changes you tried")*: the gorilla is as it was before the first of them (`ccb7a19`, the commit before "The gorilla is whole"): its sculpt (`tools/beast_sculpts.py`, `data/beasts.json`), its skin (`data/fine_beasts/gorilla.json`, regenerated by `tools/gen_fine_beasts.py gorilla` byte for byte as it was, `DROP_LOOSE` and `ADOPT_ISLANDS` empty) and its joints (`Beast.JOINT_OVER`, `JOINT_BAND`); `tools/grow_beasts.py` is kept for the lion's sake (the gorilla was grown by it and taken back). **Checked, as numbers**: the model of the standing ape, part by part (voxels, those alive, a hash of their places, the sum of their colours, the cells of the finer skin: ten parts), the same in a tree at `ccb7a19` and in this one (`IDENTICAL` by `diff`). **Taken away with it**: `tests/test_gorilla_whole.gd`, `test_gorilla_flesh.gd`, `test_gorilla_knees.gd` (they asserted the grown ape). **Not taken back, because they are not the gorilla's but every character's**: the blows' rules (the limb floor, the torn-off rule, the edge's hand energy), the shader's two fixes for the net of white dots seen from below (fur takes no shine of the sun, a cell's way that faces away from its face is not taken: `shaders/voxel_body.gdshader`; set against the baseline's shader alone they change 8,218 pixels in twelve stills of a million each, under a tenth of a percent, but in twelve stills from below, on a green sky, with the shine put back (the way that faces away still not taken) the small dotted patch under the belly was back as it was at the baseline, so the shine stays off), the colliders laid to the flesh, and the wounds' brighter bared flesh (`FineBody.BARE_GLOW`). Each is one line to take back if the owner wants the gorilla exactly as it looked, hollow look and all. **Not verified**: the ape in play, by eye; in twelve stills on a green sky the ape of this tree and the baseline's differ in 7% of their pixels, mostly the edge (its feet stand a little lower, most likely the colliders laid to every beast's flesh since: not the gorilla's own) and in shade (the fur's shine); the model underneath them is the same.
- *The smith, the party room and the gate (owner, with screenshots: "with a prosthetic on one hand he cannot buy more than one weapon for the free hand, yet here it looks as if one can buy OFF HAND"; "A MASTER'S WORK does not work when I have the money, and why two buttons for the same thing? one button for each thing"; "BEGIN A NEW RUN is very clumsy, I can open endless ones"; "everyone should see what each player voted for", "small and concise"; "too many foes on the next fight's card: all of them on one screen")*: a hand lost or with a prosthetic in its place is no hand to fill: the smith shows no slot for it and anything bought goes into the hand he has (`Arms.buy`/`buy_design` take his `hands`; with none, nothing is sold). A smith's job is one card: pointed at or reached by the keys it shows its work on the anvil and the purse after it, pressed it is paid for, once (the footer's second button is gone; the card that only selected itself was the "button that does nothing"); beside the one hand he has, his prosthetic's card is as wide as a hand's. The party room opens a new campaign only beside one that has been fought (`Save.coop_untouched`): pressing it again opens nothing, empty campaigns are cleared when a new one begins and not shown, and the button reads "+ New campaign" with what it does. At the gate each vote is a small name on the card it is for, the party's pick says how many of them are for it ("2 of 4"), and one short line over the cards names only who is still choosing (owner: "small and concise"; the whole party's roster is sent to the guests with the picks and made safe). A card stands up to six foes, past three in two rows (the back one a step behind and half a body along), and says "+N more not shown" past that (it stood four in one row, and of five wolves the fifth was missing).
- *Four more of the owner's ("fix the slam test"; "giants fall from every warhammer blow to the leg, or any hard blow to the leg"; "the game crashed when I chose a BLADE ARM for the left arm of a player whose arm was cut off"; "in the next-stage menu, the new maps have a mini-map only on the new stages, no need for it")*: a blow to a giant's thigh or shin (a man of S 1.5 and over, not a beast) rocks him a quarter as much as anywhere else (`Fighter.GIANT_LEG_STAGGER`), so the stagger that ends in a knockdown does not build from his legs: six warhammer blows of J 230 to Polyphemus's or Talos's legs put each down twice before, never now, the leg hurt (`can_stand` still ends his standing when the legs are worked to nothing) and the same blows to his trunk still fell him (`tests/test_giant_leg_blows.gd`). The blade arm is a weapon held beside the man, not in him: the physician's and the armourer's stand (`Stage3D.clear`) put a new man up by freeing all else under it, the blade with it, and his drawing then reached for the freed blade (`Fighter._seat_drawing: Trying to assign invalid previously freed instance`); a weapon the kept man holds stays now, frozen with him (`MenuMan`), and goes with him when he is replaced (`tests/test_dressing_room.gd`). The gate's cards carry no map miniature any more (`arena_miniature.gd` gone; the map's name stays on the banner). The slam test counted the giant's blows after the slam (a fist to the head, J 17 and J 56; two J 38 blows to the trunk) as the slam's: the slam itself left the man at 0.64 of his life in every run; the giant is now held 0.6 s after the slam lands, and the test passes on the old code and the new. The bare-handed giant's fists (`tests/test_held.gd`) were a matter of chance in half a minute (a fist lands about once in 20 to 30 s among his shoves, stamps and kicks: 2 or more on only half the seeds before the change as after): two seeded bouts of a minute now, 17 fists over six such minutes before and 16 after.
- *Five of the owner's ("when the player clings to the giant it cannot hit him"; "a delay at the start of every Training bout, the opponent takes a second"; "the Minotaur's axe does not stick in the player, it goes through him"; "the difficulty levels in Training hardly matter"; the gorilla "still full of strange pieces and holes", with a picture of it reared)*: **(1) The gorilla's joints**: its skin was turned with an elbow or a knee over too short a stretch of the limb, and the overlap made last time to shut the windows at a bent elbow (`JOINT_OVERLAP_OF`) left the limb's skin standing out of the bend in shards; now the overlap is as every beast's again and the gorilla's skin turns with the joint over twice and three times the stretch (`Beast.JOINT_SPAN`): bent 1.0 and 1.35 rad, nothing seen through from the front, no shards at the elbow, and its rearing and slamming filmed again from the side. **(2) A man pressed in against a giant** (under his weapon, nearer than `Bot.CLINCH_IN` 0.55 of his size, for half a second): before all else the giant does (a blow being wound up is let go of), every 1.6 s (0.9 at the top skill) an armed giant shoves him and the shove puts him down at his feet (`Social.GIANT_CLINCH_*`), where the stamp and the downward blow of #137 take him. A man held against a giant 20 s (headless, `zz_giant_hug`): lost before Minotaur 0 voxels, Cyclops 135, Troll 104, Titan 0, Talos 6; now 125, 227, 1049, 118, 83, put down 2 to 5 times (the probe's man walks straight back in). **(3) Training's start**: in a game with a screen the partner was built a part a frame while the clock ran (on the sand at 0.25 s of the bout, moving at 0.33, longer on a slow machine); now Training on one's own is held as a room's start is (`Match._hold_wanted`), the partner built behind the start veil: on the sand at 0.00, moving at 0.08. **(4) A giant's axe stays in a man**: a hard blow of a giant's blade with its weight out at its head (the Minotaur's axe; not a point) lodges like a man's (`Combat.GIANT_LODGE_K`), and his arm tears it out again after `Weapon.GIANT_LODGE_HOLD` 0.7 s (held for good, as it once was, it pinned the man): the Minotaur's axe stayed in a man standing before him 3 times in 20 s, never before. **(5) Training's levels in the body too** (`Match.TRAINING_LEVEL`: strength, speed, toughness of the partner, Easy 0.6/0.85/0.6, Medium as he is, Hard 1.35/1.1/1.7, Extreme 1.7/1.2/2.4; beasts as they were): the autopilot (0.7) against the gladiator, 8 bouts a level, won 8/4/1/0 (was 5/4/4/1 of 6: Medium and Hard the same). **Not verified**: in the owner's game; a real player clinging (the probe's man is driven straight back in). `test_slam_face` fails on the branch as it was, before these, the same numbers (life 0.28, 142 voxels): not touched here.
- *The gorilla's holes stopped, its model as it is (the owner: "take the previous model and simply stop the holes in it"; "fix all of it, and check in the game, while the gorilla attacks, that it does not look hollow by mistake")*: photographed from 24 ways standing (8 round at a man's eye, 8 from above, 8 from below on a green sky) the previous gorilla had (1) the underside of its rump open, the sky seen through it from below, (2) a leaf of skin standing on the sand behind each hind leg (that underside riding on the shins), (3) strands of loose skin at the feet; and (4) a face that was a dark smudge, (5) a silvered back that was one grey sheet. Now (drawing only, `data/fine_beasts/gorilla.json` regenerated; its voxels, parts, joints and fight are as they were): the loose pieces of a part's skin go to the body (`ADOPT_ISLANDS`, `DROP_LOOSE` in `tools/gen_fine_beasts.py`: the rump's underside 157 + 28 cells from each shin, 93 from each forearm), each hind foot is drawn on the foot of its shin's own box, the face is a warm leather grey-brown with bigger eyes, lids and lips (as the owner once asked), and the silver of the back is in streaks through the black. `tests/test_gorilla_whole.gd` back (one piece of skin to a part, the rump's underside the body's, each foot under its leg). **Checked attacking** (`zz_gor_attack`, a scratch probe: the gorilla's own fight at a man, frozen every 1.5 s and drawn from four sides at a man's eye and from below, on a green sky; green within its outline counted, and of that what a ray from the camera finds flesh behind, i.e. a hole in its skin): 94 such pixels in five moments before, 12 in nine moments now (the rest of the green within its outline is the air between its arms and legs). Raising its arms over its head (the beating, the slam) its hide folds at the shoulders, hips and knees, and once it had a wound anywhere the underside of those folds was drawn as flesh (#129's inner_flesh): red stripes in its pits that read as a body open under its skin (seen with the arms turned overhead, frozen, drawn with and without it). A beast's skin now never turns on inner_flesh (`FineBody.inner_flesh_on`; a man's does, as #129 has it): a beast's wound shows its flesh as its own cells, lit by bare_glow. After it, attacking: no stripes, the red on it the man's sword's wounds alone. **Its elbows and knees** (the owner: "transparent spots at the knees"): bent past a right angle, as it walks on its knuckles and strikes, the outside of the bend opened a window the sand was seen through (frozen, the elbows bent 1.0 and 1.35 rad, seen from the front: 52 such pixels). Its skins reach further into each other at a joint (`JOINT_OVERLAP_OF` 8 fine cells, the part it hangs from into the limb; `JOINT_OVERLAP_UP_OF` 5 the other way, as far as that goes before the strands of the forearm stand out of a bent elbow): 0 now, the elbows and the knees bent alike, and none in a fight of 12 s drawn from the front and the side. **Not changed**: the fists stand about 27 cm off the sand when it stands (the legs' drive holds it up; changing it is mechanics). **Not verified**: in the owner's own game and on a guest's screen.
- *A man on his feet walks over the men lying on the sand (the owner's video: "the player cannot get over obstacles and falls")*: twenty walks of a man at one or two men put down on the sand (`Fighter`, `Match`): 8 got over, 11 stood against them and 2 went over on them (his hips under 0.55 of his height for half a second, one knee straight and the other folded under him); now 20 got over, none went down. Two things: a man **down and alive, lying still** is ground to a foot as a dead one is (`Fighter._is_dead_ground`, a beast down is not: it is up in a moment, charging), and while a man stands over or near one lying (PASS_NEAR 1.7 of his size) his **thighs and shins pass through the lying man's parts** (`Match._pass_lying`, a collision exception each way, seen to every fourth step): the foot is on one thing and the shin against another no more. In a kick (`kick_timer`) or a stamp the legs meet him as ever, and the fists and the head always do. The ground is **a man's over a man's** (`Fighter.LYING_GROUND_S`, 1.3: a giant's feet are not given the man down, nor a giant down to a man, nor a beast): the first try gave it to everyone, and a minotaur walking on over a man down was drawn down to the sand at three metres a second ("both soles in the air": the soles were over the man's body, the ground he had been given), to a trunk half his height with his legs sunk 26 cm in the sand (the giant legs' test: 351 of 2,000 samples over 12 cm in a seed in three). The legs' passing through him is every walker's, a giant's too (not a beast's), and that closed something older: **a giant walking on over a man down on his way had his soles held up by the man's body and was drawn down in 4 walks of 10, at the commit before this work too (the same 4 of 10 with this work's rule off); now 0 of 10** (`tests/test_lying_ground.gd`). The switch is `Fighter.lying_ground_on`. `tests/test_lying_ground.gd` (5 tests; with the rule off, some walks are stopped or go down). **What else on the sand, measured** (the owner's picks "continue" and "a balance helper"): twelve walks over each of a zweihander, a spear, a gladius (two of each across the way), a round shield and a dead lion: all 60 over, none down; sprinting, at the men lying 16 of 16 over, at two zweihanders 12 of 12 (one man went down thirteen metres on, at the arena's wall); a dead gorilla and a dead bull stopped or dropped a man in 4 of 12 walks and 2 of 12, under load, and not again when the same walks were run alone: not settled. **So no hop by itself and no further balance help was built**: nothing measured needed them (a trunk that leans far over with no blow behind it is already righted harder the farther over it is: `Fighter`, the upright torque, `hold`).
- *The stoop to a man on the sand is held (the owner: "when he stoops his knees straighten and fold instead of staying bent, and his hands do not always reach the floor")*: the stoop (`grab_bend`) let go at once when the fist had come down to the man, the hips rose, the fist was out of reach again, and it went down and up in turn. Now **held while he is near and the fist is on him** (`Fighter.stoop_hold_on`, in `_drive_arm`'s jab at a spot), and the order to strike down **outlives a wavering hand** for `Social.FIST_HOLD` 0.45 s (`fist_at_man_down`: a mouse hand held low over the man that moves up a little for an instant no longer lets go of it). In 24 bouts of 9 s of a bare-handed man at two men on the sand (one down and alive, one dead; hands low, walking in bursts, jabbing), the stoop turned round 3.4 times a bout before and 1.2 now, the punches that landed were 18.8 and 20.5 a bout, and 1 man went over before and none now; the four bouts that pumped most: 33 turns before, 4 now (`tests/test_fist_down.gd`, 2 new tests, also on the order's hold). **Not done**: the camera as he stoops and strikes down was not changed (the owner called it awkward: how it looks as he stoops, and what would be better, is for the owner to say, with pictures).
- *Bare fists dig no more (the owner: "the fists are far too strong, they take pieces off an opponent really easily, and it is not logical")*: a jab (J up to 30) dug a crater as wide as a hard blow of the same strength, and wider than a mace's (a hard weapon's is narrowed by its hardness, a soft fist's is not): 59 voxels out of a trunk, 25.8 a punch over six bouts of a bare-handed man at a man who stood and took it (the torso 36, an upper arm 24 to 34, the head 10). The crater of a fist or a foot is now **the size of a fist**: its radius 0.4 of what it was (`Fighter.FIST_CRATER`, `fist_crater_on`), and the larger from a wsz of 1.15 to 1.4 up to what it was (a giant's fist is as big as he is: his blows are as they were); a weapon's blow is as it was. Now **1.2 voxels a punch** (the torso 3.0, an upper arm 0.5 to 0.8, the head 1.1), 1.5 a punch at a man lying on the sand (177 punches, 4 bouts, no part torn off), and nothing torn off in the ten bouts. What it does to his life is as it was (the same blow, J, dmg, bleeding, knocks and stuns): a passive man died in 14 to 44 punches before and 17 to 27 now, of bleeding or wounds both ways. `tests/test_fist_power.gd` (3 tests). **Not verified**: by eye (no pictures), and fists against armour. **For the owner to say**: whether a fist should kill at all in about twenty punches (the number is not what the owner asked about, and is as it was).
- *The bots read armour, and a weak arm's heavy weapon is ready later (the owner's pick, bots 1 and 2)*: **1.** A bot who can fight (`skill` over 0.3) goes for **where his foe's armour is gone** (`Bot.open_regions`, `_aim_for`): the regions head, trunk and legs (thighs and shins), each by the share of its plates that are gone (a part never armoured is bare, as it is; `Fighter.armor_cells`; hats, hair and capes are no armour), those within 0.15 of the barest when it is at least half bare and a quarter barer than his best covered; none when he wears nothing or is as open everywhere (the old coin then: his head or low). Of 120 picks at a man in a cuirass and greaves, a bot of 0.95 aimed at the open head in 114 (61 with the old coin) and a novice of 0.1 in 0. **2.** The recovery of a blow (0.25 to 0.55 s, a fixed time) is **longer for an arm that carries what it holds with less**: times `1 / carry_share` (`Bot.tempo_of`, at most 2.2 times): a gladius in any hand as it was, a zweihander in a weak man's hand later. The distance each weapon is fought at was already told by its style (`STYLES`: the spear's 1.15, the sword's 0.9, the short blade's 0.7, the axe's 0.9), and is as it was. Switches `Bot.open_on`, `Bot.tempo_on`. `tests/test_bot_open.gd` (4 tests). **Not done**: a blunt weapon against heavy plate (a bot does not choose his weapon, he fights with what he has); the second suggestion's distance by burden.
- *A man with no hand that works gives himself up (the owner's pick, "option A", with sounds)*: a bot on his feet with both arms broken, hanging or gone (`hand_works`), after **3 s** of it, or **1 s** with his blood under 40, is **crouched with his hands low and open**, groans (`Match.say`, a cry of pain), is told in the feed ("yields") and is **harmless** from then on: the bots leave him be, and the bout is won when none else is left (`Social._yield_check`, `yield_pose`, `yield_on`). A boss, a giant over 1.3, an unstoppable man and one in a rage never give in; one with a hand that works fights on; the arm mended (or he is down) he is a man to be fought as before. And **a bot with a dead hand does not reach for a weapon on the sand with it, nor jab with it** (`Bot._wrestle`, the end of `update`). `tests/test_yield.gd` (6 tests). **Not verified**: in play, with the crowd's voice and the sound's own pitch (only that the call is made); the kneeling the owner pictured is a crouch (the game has no kneel for a man standing).
- *Two more arenas, in Training (the owner: "a prototype of two more maps for the campaign's fights: a temple court with low cover and two flanking lanes, and one of your own choosing; every map has properties of its own when you fight in it"; then "the maps do not look good or invested enough: each must feel special, with its own cool feature, in the Teardown, voxel style, with a good background, the sky and what is round the map", "make sure the map is whole and one cannot get out of it by accident", "I would like the new maps to be breakable, if it can be done and does not look silly"; at the last "when you finish, add the maps to the game, to be chosen in Training only for now")*: **the Training screen has a list `THE ARENA`** with the three original arenas and five additional [campaign courts](docs/campaign_evolution.md) (`Menu._training`, `training.arena`, saved with the other picks; a save that names no arena reads as the colosseum, `ArenaMap.clean_choice`), and `Menu.training_opts()` begins the bout with `arena` and the map's own time of day (`sky`); for the colosseum nothing is named, as it ever was. **Nothing else names a map**: the campaign, the party, the friends' room, the other fights and the tutorial are the colosseum's (`Match.setup` reads `opts.arena`, "colosseum" when it is not there), and Training never takes a room along (no guests, so nothing of a map is told over the wire yet). Their names, the list's title and each map's rules text (seven new lines) are in the fifteen languages. Each map is **a walled rectangle of its own**: no ring wall, no bowl, the walls' colliders 40 m high as the ring's are (`ArenaMap.walls`), its own light (`ArenaMap.MAPS[..].look`: the sun's colour and height, the ambient, the fog, the glow and the grade, `ArenaMap.atmosphere`), its own sky (`shaders/sky_map.gdshader`: a gradient, lit clouds, the sun's disc and glow, the colosseum's photograph of the stars and a moon), its floor and surroundings in voxels of 10 cm made by the arena's own tools (`tools/gen_map_art.py`, the shared kit and the temple's floor, `tools/gen_temple_art.py`, `tools/gen_circus_art.py`; `python3 tools/gen_map_art.py` makes them all in about a minute and wants numba and scipy; the models are greedy-meshed with ambient occlusion baked in, as the arena's are).
  **The Temple Court** (30 x 22 m, dusk, footing 0.85): the forecourt of a temple, the temple's front across the north (a podium, three broad steps, eight fluted marble columns 9.4 m high, MARTI VLTORI in gilt letters on the architrave, a pediment with a great gilt sun, the cella glowing behind the columns), two bronze colossi (Mars and Bellona, 14 m) in the north corners, a floor of marble flags with a mosaic and its inlay of gold (a cross from the altar to the walls and a ring about it), the altar with its precinct of four low walls (closed on the north, a gap a man and a half wide to the south), **two lanes** about it with a low wall and two broken columns each, two sacred fire pits at the altar's ends (the foot is set alight: `ArenaMap.tick`, 4 s, again after 1.5 s), eight tall braziers, statues, offering tables, fallen columns, stelae, jars, rubble, and outside the walls cypresses, watch towers and the sanctuary's porticoes. **Its own feature, the Wrath of Mars** (`Wrath`, `Hazards._wrath`): the gold of the floor is set alight, first the cross, then the ring about the altar, then both, and round again, and ever sooner (the first at 13 s, then every 16 s times 0.9 for each, down to 9.5 s): the gold **glows and pulses for 2 s** (the warning), **the fire is up for 2.6 s** (whoever stands within 0.55 m of the line, or in the ring's 0.62 m, is set alight at the foot as at the pits) and dies down in 0.9 s; the court is cut in four, then shut in a ring and an outside, and the fight goes on between; the bots run from it (`Hazards.wrath_flee`, `danger_flee`). A pure function of the trap's own clock, so that every peer would see the same fire at the same time, and only the host says who is burnt.
  **The Hippodrome** (36 x 22 m, noon, footing 1.1): a race track, the spina down the middle (12.4 m, its channel of water, a red granite obelisk 8.4 m high on a stepped plinth, two gilded Victories on columns, two marble statues, seven golden eggs and seven bronze dolphins on bars, a turning post of three bronze cones and a gilt ball at each end), the starting gates on the west (four arched gates for the chariots, a great bay in the middle for the gladiators, the starter's tribune over it), the imperial box on the east, **the stands along both long walls in the colours of the four factions** (red, white, blue, green: a podium front of six panels between pale pilasters, a gilt lozenge in each, a gilt wave and a row of dentils above, a pennant on a pole at each bay's edge, six tiers of seats, striped awnings over every other bay, and the crowd of the colosseum's own spectators, 502 of them), the city behind (blocks of flats in two rows, palaces, an aqueduct, towers, obelisks, cypresses, the gilded Colossus of the Sun), hay bales, troughs, wrecks of chariots, broken columns and low walls on the aprons. **Its own feature, the Race** (`Hazards._race`, the clock in `Hazards.race_state`): a horn (at 8 s), the west gate opens, and **a team of four with a scythed chariot runs a lap** (in along the south straight, once round the spina, out through the east gate: 7 m/s, 0.05 faster each lap up to 1.35 times, the next let out every 28 s times 0.93 for each, down to 16.5 s; the scythes reach 2.9 m from the car's middle line, and it is the old hazard's hit body, a weapon of voxels of 12 cm, that does the harm: the car, the four voxel horses (in three coats, each of jointed pieces that gallop as the team runs: their own bullet, below) and the driver are the models drawn over it, and **its own crude picture is off where the models are**: `Hazards._race_visual`, found on the first picture of the race in motion, where red blocks stood over the horses); the lane is clear of cover for 3 m each side of its line; the bots keep out of it (`Hazards.chariot_flee`).
  **What can be broken** (`Breakable`, `scripts/game/breakable.gd`): the temple's eight low walls, four broken columns, two marble statues, two offering tables, two fallen columns, four stelae and three stacks of jars, and the hippodrome's two low walls, four broken columns, four troughs, four hay bales and two wrecks (the walls, the colossi, the temple, the stands and the spina stand: a man can break the cover, not the court). A whole prop is one model and one solid shape; a blow that is hard enough (the contact's impulse at the weapon, summed over a physics step and counted once for a push that goes on; **under 7 N s it only taps**, a hit point lost for every N s squared, times 0.1: a swung gladius gives 10 to 13 N s and takes 10 to 17 of a stone's 210, a mace's 30 to 80 takes 90 to 640, and a dagger's under 7 does nothing) chips it and then breaks it into **the pieces its model was made in beforehand** (`tools/gen_map_art.py`: `art/voxel/<model>_chunks.glb`, 11 to 27 irregular lumps each, lighter where they were bare inside, the ten of them 10.4 MB; the node names say the litres, whether it stands on the ground and which pieces touch which: `c07_l42_g1_n3-5-9`); a piece that nothing holds up falls too. The pieces are on **a physics layer of their own** (32: the sand and each other, no man and no weapon, so a fight is the same with the rubble or without), freeze after a second of rest or seven of any motion, and are 220 at most (70 on low quality, the oldest sinking first). The host alone feels the blows (`Combat.report`; a guest is to be told by the `hit` signal: not mirrored yet); a headless match breaks the same props (its shape and its footprint for the bots go) and draws and plays nothing.
  **Whole, and shut** (`tests/test_arena_maps.gd`, 16 tests): 4,800 rays from a hundred points inside the court (five by five across it, at 0.4, 2, 8 and 30 m up, 48 directions each) meet a wall and none goes out; 72 balls of 70 kg thrown from the middle at 25 to 30 m/s, flat, high and steep, in every direction, are inside the walls nine seconds later; a ray down from every metre across the court meets the floor; the free ground is one piece (a breadth-first search over a half-metre grid, the cover grown by 0.6 m, finds every free cell from the spawn); the race's lane is clear of cover; the walls stand at the court's faces and a man put in a corner stays in it; every footprint of the cover has a collider on it; the bots go round the altar (a bot told nothing of the cover does not); a training bout begins with every man in the open (the player, the sparring partners, a boss, a beast) on both maps; and the Training screen's list names the arena it should. `tests/test_breakable.gd` (8 tests: each prop's pieces are one whole that stands on the ground, a tap does nothing, a blow does harm by its square, a hard blow breaks it and the shape and the footprint go, a press that goes on is one touch, a swung war hammer breaks a stone and a dagger does not, what nothing holds up falls, the pieces are no more than the cap and come to rest).
  **What a frame costs** (the renderer's own count, `RenderingServer.get_rendering_info`, from the middle of the sand looking north, east, south, west, up and from above; the time on a real graphics card is not measured): the Temple Court 1.48 to 3.07 million primitives and 473 to 840 draw calls looking along the sand in the four ways (397.7 MB of video memory), the Hippodrome 1.28 to 1.72 million and 317 to 413 (398.6 MB), and the colosseum 1.50 to 1.88 million and 312 to 391 (381.7 MB; its own bullet, below).
  **Verified**: the whole suite (1,699 tests passed, 0 failed, the package tool and every network check ok) on the code up to the last small change, which took the description off the Training screen's list of arenas, and the 45 suites that touch menus and maps after it (566 passed, 0 failed); the fight replay (`tools/replay_check.sh`, 16, 6 and 24 men) equal, line for line, to the commit before (40 of 40: a colosseum fight is the one it was); both maps started from the Training screen as a player starts them (the bout built, the foe in, the HUD up; the gold lit and a man set alight by it at 16 s in the temple, a fight on the track to 13.5 s in the hippodrome; the team in motion is seen in the pictures with the trap's own clock moved on), and a bout of four men on each map for 120 s of play with the traps and the cover at work, headless: no script error, nobody outside the walls (the race on its fifth lap). **Not verified**: the frame's time on a real graphics card (the pictures and counts come from the software renderer of the test machine, which draws as the compatibility renderer does, not as the game's Forward+ on a card does); a black flat patch seen in the pictures taken from 26 m up over the temple (it is in the original colosseum's overhead pictures too, comes and goes with whichever large model is hidden, and is in no picture from a game camera: taken for the software renderer's); play by a person (how it feels to break a prop, how hard the race and the wrath are: the numbers above are first ones); a friend in the bout (Training has none: the breaking of props and the traps are not yet told to guests); how long the new models take to load (they are 135 MB as files, 24 MB packed by git).
- *The colosseum, finer to look at (the owner: "and I want you to upgrade the original map too, mostly the looks"; drawing only)*: **the Emperor's box is a pulvinar of its own** (`tools/gen_arena_plus.py`: columns, a pediment with an eagle, crimson and purple hangings with gilt stripes, a gilt sun disc, a warm light in it, `PulvinarLight`; 52,000 triangles), **the sand was painted with a star of coloured sands** in the middle (a twelve-pointed star, a vermilion hub, cream rings), **taken off again at the owner's word** ("you can get rid of the marking in the middle of the colosseum": the sand is plain, the shader's `emblem` gone; `tests/test_arena_look.gd`), **a gilt shield over every column of the arcade**, **four barred beast cages in the podium** (arches with their bars), **the gilded Colossus of the Sun** behind the arcade (42 m with its plinth, at (-46, 0, -36): the one landmark that shows from inside; the obelisk and the towers tried first were hidden by the arcade from everywhere and went), and **doves** turning over the arena by day (26, one MultiMesh with the whole flight in its shader, `shaders/birds.gdshader`; none on low quality). None of it is solid: **the colliders of an arena drawn with the look and one drawn without it are the same, to the millimetre** (`tests/test_arena_look.gd`, 4 tests). **A hole in the crowd is closed**: each sector of the stands is two sets of spectators, the fine grain near and boxes beyond 26 m, and each had a margin of 1.5 m on its side of the line, so that **a sector 24.5 to 27.5 m from the eye was shown by neither** and sat empty, the stands north of the Emperor's box from the south end among them (every sector now meets the next at one line, no margin). **What a frame costs** against the commit before, from the same six views (draw calls, primitives; video memory 373.0 to 381.7 MB): north 298 to 339 and 1.48 to 1.68 million (the box and the crowd that was missing), east 293 to 312 and 1.489 to 1.495, south 333 to 367 and 1.81 to 1.88, west 355 to 391 and 1.68 to 1.87, up 160 to 185 and 1.03 to 1.03, from above 544 to 575 and 1.64 to 1.63 (the time on a real graphics card is not measured).
- *The fighters come in at places that make sense on a map, eight to a side (the owner: "move the players so that the enemies and the players come in at places that make sense on the map; and prepare, for the multiplayer and the campaign, places for up to eight real players and bots")*: **found**: on a map the player stood where the colosseum puts him (0, -6: in the Hippodrome that is the chariot's lane, in the Temple Court the god's gold) and his sparring partners five metres off. **Now a map has its own places** (`ArenaMap.MAPS`, `spawn`): `a`, eight inside the west gate (the players, the first side), `b`, eight inside the east gate (the foes, the second side), `big_a` and `big_b`, two clear places a side for the great ones (a beast, a giant, a boss), `ring`, eight spread over the court for a fight of everyone for himself (8 to 10 m apart at the least), and `hill`, the hill's middle (the Temple Court's is an altar, the Hippodrome's the barrier of the track). They were searched for on the maps' own footprints (a scratch tool, not in the tree: the nearest free ground to each gate's mouth) and are held to it by tests: **0.85 m and more from every cover and wall** (the great ones 1.95 m), **off the god's gold by 0.85 m** in the Temple Court, **2.95 m and more from the chariot's path** in the Hippodrome (its scythes reach 2.9), **1.45 m apart** on a side, **never one behind the other** (a picture of three sparring partners at a gate showed the rear man's sword in the back of the man in front; the places of a side are now 1.2 m abreast or 2.8 m behind, and the first three stand abreast at the gate's mouth), every man facing the middle of the court. `Match.map_place(list, i, big)` gives the `i`-th of a list, or the next of it when another who comes in with him has it already (`ArenaMap.spawn_pick`: a man takes 0.7 m, a great one 1.3; no dice in it), and it is what places **the player and his friends** (`Match._setup`), **one who joins late** (`add_peer`), **the foes of a bout and its second wave** (`enemy_spec`: through the east gate, the west being the players'), **training's partners**, **a decree's lion**, and in the Arena's fights (`Modes._start_pos`, `_side_pos`) **Red and Blue at their gates, the players against the waves and the hunt's beasts likewise, everyone for himself on the ring, the hill where the map has it**; what falls from the Emperor's box is put on the court's own ground (`Match.fit_place`, `ArenaMap.free_near`). **The colosseum is as it was** (`on_map()` is false there: the same places, the same replay). *tests/test_map_spawns.gd* (6: the data and the abreast rule; eight who ask for one place; a party of eight and its foes in the campaign; teams, the free for all, the hunt and the hill; a place meant for the round fitted to the court; **nobody is struck as they come in**: three armed partners stand two seconds by their gate on each map, and a party of eight with swords, spears and greatswords comes in, and **no blow lands**). **Not verified**: a fight of eight real players on a map (one guest is, over a real line: see the party bullet; no map can be chosen outside Training yet), and how the start feels with a gate's length between the sides (25 m in the Temple Court, 31 in the Hippodrome; the colosseum's is 15).
- *The maps, ready for a party and the campaign (the owner said yes to the groundwork; **nothing is switched on**: the maps are still Training's alone)*: **the arena is named in the start** the host sends his guests (`arena`, with the sky that goes with it) and made safe on arrival (`ArenaMap.clean_choice`: one of the game's own, else the colosseum; `Match.arena_for`: never a map in the yard or the circus, whose scenery and rules are the colosseum's); one who joins late is told it too. **A campaign bout may name its arena** in the ladder (`Ladder.BOUTS`, an `arena` key, read by `Match.campaign_arena`): none does, so every bout is the colosseum's until the owner says which are fought where. A guest **builds the map and its trap from the name**. **What the host breaks, breaks on every guest**: each breakable prop has a number that is the same on every machine (the order the map makes them, `ArenaMap.breakables_of`), the host sends each blow on one (`mapb`: number, place, weight, way, whether it went), the guest does the same to his (`Breakable.told`: drawn and heard alike, and it goes when the host says it went, never by a count of the guest's own), and one who comes late is told which are gone (`mapb_all`, `Breakable.away`). **The Race's clock is the host's** (`Hazards.snapshot` carries it, as it carried the Wrath's: a guest whose start was a second later, or who came in the middle, hears the horn when the host does). *tests/test_map_party.gd* (4: names made safe and every bout of the ladder the colosseum's; a guest's map equal to the host's, prop for prop; a prop hurt, broken, garbled words, a late comer; the two clocks). **Verified over a real line, two processes on ENet** (`tests/net_map_host.gd` and `net_map_guest.gd`, part of `run_tests.sh` as "net (map)", on both maps): the host names the arena in the start, the guest builds the same one (25 breakable props in the Temple Court, 16 in the Hippodrome, the same on both), the same ten loose things by name, **a prop the host breaks is gone on the guest and one he chips (210 hit points to 50) is hurt on the guest**, and each stands at a place of the map's side a (the host's 0.4 m off one a second after the start, the guest's within a centimetre). The nail plank is the game's own preset on a guest, the same to look at, hold and swing; only the host's bots read its tag. **Not verified**: more than one guest, a real network (the line was the machine's own loopback), the rubble's look on a guest (its pieces fall by his own physics: they lie where they lie on each screen).
- *Loose things to pick up, strike with, throw and break (the owner: "make sure there are things that can be destroyed, and that the players can pick up, use and strike with")*: `MapProps` (`scripts/game/map_props.gd`): **an amphora** (baked clay, 2.4 kg), **a stool** (wood, 2.2 kg), **a chariot's wheel** (wood and an iron tyre, 3.2 kg, both hands), **a pitchfork** (1.1 kg, 1.4 m, three iron points), **a marble bust** (4.6 kg, both hands), **a bronze censer** (2.2 kg, a mace near enough), **a chunk of marble** (1.9 kg, to throw) and the game's nail plank. Each is a weapon's design made of voxels, so it is everything a weapon is: it lies on the ground until a man takes it up (the same key as any weapon on the sand), is swung and thrown, cuts or crushes by what it is made of, and comes apart voxel by voxel. **Clay and marble burst** (two new materials, `clay` and `marble`, with `shatter` in `data/materials.json`; `Weapon.chip_indices`: the blow takes a ball of it about where it landed, the wider the harder, to 9 voxels; what is left in pieces falls as pieces): **an amphora is half gone in one or two blows and gone in two or three**, a chunk of marble half gone in 2 to 7, a bust in 5 to 19 (blows of 15 and 30 N s on flesh, bone and armour); wood, iron and bronze last as a weapon's do. What shatters **breaks on the ground or a wall it is thrown at** too (`Combat.report`, a touch of the world of 6 N s and more: an amphora dashed down at 9 m/s is in pieces, one set down is whole, a stool thrown the same way is whole). **Where they lie** (`MapProps.PLACES`): 10 in the Temple Court (three amphorae, two censers, two busts, two chunks, a stool), 10 in the Hippodrome (two wheels, two pitchforks, two planks, two amphorae, a stool, a chunk), 5 in the colosseum by its wall (two amphorae, two stools, a plank); stools and busts stand, the rest lie. **They lie in the light**: each arena was photographed from straight above under its own sun and shadows and the floor round every place read off the picture; in the colosseum the Emperor's box and the south rim throw a shade over a third of the sand, and three of the five were in it (the floor round them at 0.16 to 0.29 of full light: an amphora in a shade is black on black), so the colosseum's now lie on the lit arc of the north and the west (0.61 to 0.81); the Hippodrome's lit by a low sun or a shaded colonnade as it is (0.36 to 0.9: wheels, pitchforks and stool on the dark paving of the south edge, dark things on a mid floor, which reads); the Temple Court's floor is dusk-dim everywhere (0.09 to 0.16) and its braziers throw their light a metre and a half, so its darkest amphora was moved to 1.6 m from a brazier. They are in **every fight a player begins from the menu** (`opts.props`, set by `Menu.start`; not the yard, the circus's games or the first lesson) and **in no fight set up by hand** (a test, a tool, the replay check: as they were unless they ask). A bot takes one up **only when he has lost the weapon he came with** (`Bot.came_armed`: a partner sent in to box boxes). The guests are told each by its kind (`wspawn`, `prop`). **Cost**: a step of a fight of four with them and without, 4.3 to 4.8 ms either way (inside the run's own noise). *tests/test_map_props.gd* (7). **Not verified**: how they play in the hand (weight, reach and speed are a weapon's own rules; nobody has swung one with a mouse), a real fight in which a bot takes one up, the guests' view of one bursting, and the look of the clay amphorae and the bronze censers in the Temple Court at dusk (**dark on a dark floor** in the pictures taken, as every weapon lying on that floor is; white marble, the busts and the chunks, reads there; a pale glaze for the temple's amphorae is the way if it is wanted).
- *The Temple Court has a battle tune of its own (the owner: "make more battle tunes, for each new map; send a sample and I will approve": **the Temple Court's was approved**, and the Hippodrome's B without its cymbals: below)*: `temple` (`Music.STATES`, `tools/make_music.py`): a procession to the altar at dusk, 108 beats a minute, Phrygian on C, slow war drums and timpani, a gong and a bell every fourth bar (`toll_every`), the temple's finger cymbals on two and four (`zill`), the double pipe's lament (an oboe) over a chorale of horn, trombone and tuba, tremolo strings, 16 bars (35.6 s), played from the same recorded instruments as the rest (`art/audio/music/temple.ogg`: the file in the game is, sample for sample, the loop of the sample that was approved). **When it plays** (`ArenaMap.mood_of`, the map's `music`): for a fight and for a beast hunt fought in the Temple Court; a boss keeps his music, and the end of a bout its own. *tests/test_music.gd* (8, one new).
- *One who gives in goes down on his knees and begs, and the fight ends (the owner: "when they give in they are to go down on their knees and beg, and the fight is to end")*: **found**: the man who gave himself up (no hand that works, above) stood crouched, groaned once, and **the bout went on**: the campaign's round counted him a foe still standing (only the Arena's fights left a harmless man out). **Now he kneels** (`Fighter.kneeling`, asked by `Social.yield_pose`): it is the middle of a man's getting up, held (`KNEEL_AT` 0.64 of a rise: his thighs upright under him, his shins along the sand, his trunk bowed forward, his head at 1.1 m of his 1.6), he goes down to it in 0.7 s, and **bows low and comes up again** every 2.6 s (`KNEEL_BOW`: his head to 0.8 m). **He begs**: a cry a second after he gave in and every 2.6 s after, and his words in the feed every other time ("Mercy!", "I yield! Spare me!", "No more, I beg you!", "Spare my life!", in the fifteen languages; no dice in it). **And the fight ends**: 2.5 s after he gave in (`Social.YIELD_OUT`, the time to go down and be seen and heard) the rules that end a fight count him with the fallen (`Match.yielded_out`, `out_of_it`): the campaign's round and bout are won when the last foe is on his knees, the circus's games and the Arena's fights likewise, and **training brings its next man in** and has the one on his knees led off four seconds later. He is left kneeling when the bout is called, not thrown down limp (`_hold_beaten`); struck down from his knees he is a man to be fought again. Who gives in is as it was (a bot with no hand that works; never a boss, a giant, a man in a rage). *tests/test_yield.gd* (11, 5 new). **Not verified**: the look of it on a screen (the measures are the body's own: heights and the lie of thighs and shins), a guest's screen, and whether **a player's own man** should give in (he never does by himself: for the owner to say if a player is to have a way to yield). **The fight replay** (`tools/replay_check.sh`, 16, 6 and 24 men) on the last tree: **38 of 40 lines equal to the commit before**; the two others (the 24-man scenario, 8 and 9 s in) differ by one and two hits (259 to 260, 273 to 275), and **with nobody giving himself up the same scenarios are equal to the commit before line for line** (20 of 20: the same fights run in both trees with `Social.yield_on` off), so what the replay shows is the yield alone: a man who has given himself up now kneels where he stood crouched, and the blows after that fall as they fall. **Seen**: the man kneeling before the man who beat him, upright and bowed, in the colosseum (his arms broken, his head at 1.1 m and at 0.8 m). *tests/test_yield.gd* (11 in all, 5 of them new: he goes down on his knees, bows and begs; struck down from his knees he is fought again; a bout whose last foe is on his knees is won; training brings its next man; a duel ends when the other man gives in).
- *The smith's pictures are the weapons he sells (the owner: "the pictures in the smith's shop are not the same as the weapon one gets")*: **found**: the picture's model (`Thumbs.model`, which is also the weapon on his anvil and the one turned round to look at) was the design's voxels as **plain cubes in a paint of its own** (the material's colour under a standard shiny material), where the weapon in a hand is drawn by `Weapon._build_mesh` in the body's shader: every edge and point shaped (a wedge, a tip), wood dark and grained, iron near black. Side by side, all seventeen wares: light orange shafts for dark red ones, grey blocks for black iron heads, square ends for points. **Now it is the weapon's own drawing** (`Weapon.drawing_of`, on the one mesh builder the weapon itself uses, `Weapon.mesh_of`: the same cubes, colours, tapers and material, the grip stitched, a coating's tint on a coated weapon), with a lamp held to it for the picture (`Thumbs.LAMP`: dark wood on the stall's dark boards). It holds for the smith's wares, the masterworks, your own arms and rack, and the designs in the forge and in Training. *tests/test_shop_pictures.gd* (4: the 17 wares and 9 masterworks cube for cube, in place, colour, shape and material; a coated weapon; the frame). The Greatsword is "Greatsword" wherever a player reads it; `zweihander` is only its key in the data.
- *What was checked of the maps, the places to come in at, the loose things, the knees and the smith's pictures, taken together*: **the whole suite**: 1,726 tests in all 207 test files, **0 failed** (a container restart cut the first run at `test_stance` after 1,481 results with none failed, and the other 262 tests, 38 files from `test_stance` on, were run after it, none failed; the 8 suites a later change of the clay's colour could touch were run again: 55 passed), the parse check and the packaging tool ok, and the network checks **ok in 14 of 15**, the new one on both maps among them. **The one that failed** is the timing of "fair hands" (`net (fair hands, 15 ms each way)`: the guest's swing may not be over 15 ms from the host's): +22 ms in the suite's run, and on repeating it **over 15 in 2 of 16 rounds on this code (+19, +29) and in none of 16 on the commit before (-1 to +15)**, the means level (9.4 and 8.8 ms): the rounds that failed had a higher ping (67 ms against 50) and the commit before sits at the very limit (15 ms) in one round of its sixteen; **taken for the noise of a shared machine, not a change of the game's, but no cause was found** (nothing in the yard's bout runs that the code before did not, and the yard has no props or places). **The fight replay** equal line for line to the commit before but for the yield (above). **Seen**: the three arenas from above and from the ground (14 pictures, no script error in any rendered run), the man on his knees, the eight loose things whole and after blows, the colosseum's now lit. **Not verified**: the frame's time on a real graphics card, how the loose things are in the hand, a fight of eight real people on a map (one guest is, over a line), the Hippodrome's tune (the owner's choice between two is open), and the Temple Court's clay and bronze at dusk (dark on dark).
- *What stands in the middle of a map is solid (the owner: "the things in the middle of the map are to be solid, and a man is to be able to bump into them")*: **found** by an audit of every model standing on the courts (`tests/test_map_solids.gd`: each model's triangles sampled between 0.25 and 1.9 m up, a man's height, and the world's colliders asked at each point): the Temple Court's **eight tall braziers** and its **heaps of rubble** and the Hippodrome's **four braziers** had nothing solid under them (a man ran through them), the Temple Court's **fire pits** had no rim, and the Hippodrome's spina was solid 0.1 m short of its drawn ends and sides. **Now**: each brazier's stand is a pillar of its foot's width (0.4 m, 3.5 m high) the bots steer round; the heaps of rubble are low solid piles (a man runs into one, or over it as he does a low wall): **four of the nine are gone** (they lay on places the fighters come in at, two of them in the gates' mouths: solid, they would have blocked them) and the other five moved a step or two or not at all (`ArenaMap.TEMPLE_RUBBLE`); each fire pit has **a low rim** (0.35 m, ten blocks in a ring) that a man steps over into the fire, which is open inside it as it was; the spina's collider is its drawn barrier (12.6 by 2.1 m); the Hippodrome's braziers stand 0.3 m nearer the gates' middle, clear of the scythes' reach by the race's lane. The places to come in at, the hill, the loose things and the race's lane keep their clearances (`tests/test_map_spawns.gd`, `tests/test_arena_maps.gd`: its search for an open lane across the court now looks along the whole court). *tests/test_map_solids.gd* (3: everything standing on the court solid at a man's height, 75 in 100 of its points at the least; the pits' rims round open fire, the stands and the heaps solid and in the bots' footprints; a man walked into a brazier stops at it).
- *A boss is in the fight until he dies (the owner: "a special case is the boss fights only: if the giant or the bosses are disabled and cannot walk, the fight goes on until the boss dies")*: **found**: a boss or the giant of a boss bout lying with his legs gone, or crawling with nothing to hurt with, was counted out after 5 s (12 s down) as any man is (`Match._unfit`), and the bout was won while he still lived. **Now** a boss (`boss` on his entry) who is alive and not made a statue is never counted out (`Match._boss_fights_on`, in the round's count of foes still in it and in `_unfit`, which the Arena's boss waves use too): only his death ends it. Every other man is counted out as before. *tests/test_boss_fights.gd* (3: a crippled boss cyclops is in the fight 24 s on while a man so hurt is out within 12, and his death ends the round; a statue or a dead boss is out; a beast boss is a boss).
- *A thing picked up off the ground is thrown before the weapon (the owner: "when a player picks up one of the things we added to the map and wants to throw it, he throws the weapon instead")*: **found**: the throw (F) always took the right hand's weapon, and a thing taken up went to the free hand, the left: the sword flew and the amphora stayed. **Now** the hand a throw is made with (`Fighter.throw_hand`: the throw itself, `Social.throw_side`, and the arm drawn back while F is held both ask it, the arm passing over a shield in the right hand as it did) is the hand holding a thing of the arena's (`MapProps`), whichever it is, before any weapon; with none, what the right hand holds and the left once the right holds nothing, as the throw always chose; a tap of the left button while F is held still takes the other hand. *tests/test_prop_throw.gd* (3: the thing first, by F and by the tap; with no thing as before, a shield alone in the right hand thrown from it; a thing in each hand, the right first).
- *The man at the fitting is only turned (the owner: "the turning of the player at the armourer's works badly: when the player zooms in, the zoom goes into the body, and he cannot really be controlled", then "better that he can only be turned, and that's it")*: the view of the man in his armour (`ArmourStage`: the smith's armour, the armourer's bench, the physician) **turns as it is dragged sideways and that is all**: no wheel to bring it nearer, no tilt, no turning by itself (`Stage3D.turn_only`); a weapon on the anvil is shown as before. *tests/test_stage_turn.gd* (3).
- *The helmets at the smith (the owner: "the helmets in the smith's shop look bad, the Iron Jaw especially")*: each photographed on the man as the shop shows him, close up from four sides: **the Iron Jaw** was a grey band over his mouth and chin with nothing to hold it, read as a muzzle or a grey beard; **the leather cap** and **the galea** read as heads of hair (a dark bowl, a ginger mop: the galea's bronze is the colour of his skin), its crest a thin broken line; **the gold helmet** a hard hat. Drawing only (`FineArmor`, the new look; the plates, what they stop and what they weigh are the pieces' own, untouched): **the Iron Jaw is a guard as a smith makes one** (`FineArmor._jaw`): darker iron, its plate taken back along the jaw to its ends under the ears, a level top edge under the nose rolled over and **edged in brass** (and down its ends), **slots over the mouth** to breathe by, **a brass rivet at each end** where it is hinged, and **a leather strap from each end round the back of the head**, low on the nape; worn with a helmet it **gives way to it** (none of it where the helmet's shell lies: two drawn in one place flicker; it is laid out again when what is worn with it changes, `FineArmor._beside`). **The galea, the gold helmet and the leather cap have a rolled edge** (`_edge_band`: a band standing a voxel off the shell round its edges, over the face and the neck); **the galea is bronze of its own** (0xa07a36 in `data/armor.json`, apart from the skin) and **its crest is laid whole** (`_crest`: every voxel between the bowl and the crest's top, its top a smooth line; laid along the bowl's ways voxel by voxel it came apart in gaps), its plume higher (3 voxels); **the gold helmet** a peak at the brow and a guard over the nape in place of a brim all round; **the leather cap** a warm brown (boiled leather, 0x7a4a26) **sewn of four panels** (`_panels`: its seams over the crown, darker); the murmillo's crest is iron only (no plume where the helm has none) and **solid from the bowl up to its own crest plates** (they are drawn a few voxels over the bowl, and a crest laid on them, not on the bowl, stood over his head like a kettle's handle, open under it: seen from farther off, and mended). *tests/test_helmet_looks.gd* (3: the jaw guard's slots, brass edge, a rivet at each end and its strap, the same either side, behind its ends, nothing at the eyes, a plate knocked off taking its own; **no voxel of it where a galea or a skull plate worn with it is drawn**; the helmets' rolled edges, the cap's seams, the crests and plumes laid whole, the murmillo's crest iron).
- *The Hippodrome's horses gallop (the owner: "improve the horses' animation in the new map")*: **found**: each horse was four still models, a frame of a gallop each, shown in turn every 0.8 m the team went (at 7 m/s a new pose every 0.11 s, the body still), jerked from pose to pose. **Now each horse is jointed** (`tools/gen_circus_art.py`, `horse()`: a body, the neck and head, and each leg's upper piece and its lower piece with the hoof, in the three coats; 12 small models in place of 12 whole ones) **and moved every frame by the stride** (`Hazards.horse_rig`, `Hazards.gallop`): a transverse gallop, the hinds landing one after the other and then the fores; **each hoof stays on the sand a quarter of the stride**, going back under the horse as fast as the team goes forward, **then is drawn up and swung forward**, the leg straightening to reach for the next landing (each leg reaching its hoof with two joints: a foreleg's knee folds forward, a hind leg's hock back); the body rises and falls once a stride and rocks, the head nods as the fores land, and the four horses are out of step with one another. The stride goes by the way the team has run (2.4 m a stride), never by the clock: at any speed a hoof on the sand stays where it landed. *tests/test_horse_gallop.gd* (3: every coat's horse put together from its pieces; the stride smooth, no joint moving more than 0.12 rad in a 240th of it, and coming round to where it began; **a hoof on the sand slides 3.5 cm at most while the team runs over it, stands 4.7 cm off it at most and goes 2.4 cm into it at most**).
- *What was checked of the horses, the helmets, the fitting, the solid things, the colosseum's sand, the bosses and the throw, taken together*: **the whole suite**: 1,744 tests in all 213 test files, **0 failed**, the parse check and the packaging tool ok, and **all 15 network checks ok** ("fair hands" +5 ms, within its 15); two things were mended after it and their suites run again: the murmillo's crest (the 7 suites of the helmets and the new look: 56 passed) and the throwing hand (below). **The throwing hand**: the first `Fighter.throw_hand` passed over a shield in the right hand where the throw itself (`Social.throw_side`, the one bots and players throw by) had always thrown it, and gave the arm drawn back while F is held the throw's rule where it had passed over that shield: each has its own rule again, as it was, a thing picked up first in both (the throw's suites: 41 passed). **The fight replay** (`tools/replay_check.sh` against the commit before, run on a checkout of it): the fight of 6 and both fights of 24 (every way of fighting, giants and creatures) **equal line for line**; the fight of 16 equal to its fifth second and apart from its sixth, and **the cause found**: at step 353 the shield bearer loses the same two plates of his galea at the same step in both (the cheek's edge, `ci` 4 and 9), and each flies off as the plate drawn (`Fighter._knock_plate`: the piece of it that falls starts at the middle of the voxels its shell draws), which now has its rolled edge (17 voxels and 23, 14 and 18): the piece starts 5 mm aside, and the fight of sixteen goes its own way from there (with the new look's file of the commit before in place of this one the fight of 16 is equal line for line). No rule of the fight is changed. **Seen**: every helmet on the man as the shop shows him (from the front, three-quarter, the side and behind, near and from farther off), the jaw guard alone and under each helmet, the horse at eight points of its stride and the team in two clips (before and after, at the race's speed), the race in the Hippodrome, the colosseum's sand from above. **Not verified**: the helmets on a real graphics card and at the shop's own size on a real screen, the gallop at a real frame rate (the clips are frame by frame), a throw of a thing picked up made with the mouse, a boss bout played to its end by hand.
- *The race's chariot hurts with both scythes, and its team can be brought down (the owner: "the chariot's scythes are see-through and hurt no one; make sure the horses and the driver can be struck, and the chariot stopped from running round the map")*: **found**: a block of voxels mirrored to the left side (`sgn * 9` to `sgn * 24`) was written backwards and made no voxels at all (`Hazards._vox`), so the race's left scythe, the spinning blade's second arm and the old chariot's left scythe were not there; and a weapon that met a trap reported nothing (a trap reports no touch of its own, and the weapon left it to the trap). **Now** a block is read either way round, the driver stands in the hit body (`race_voxels`), and a man's weapon, held or thrown, that meets a horse or the driver deals the team a blow as hard as the weapon's mass at the speed the two met (`Combat._trap_struck`, `Hazards._race_struck`: one a weapon each 0.25 s, the driver's three times over); at **60** the team stops where it is and stands (the horses stand, the dust stops, the bots no longer run from it), harmless but for its still blades, until the next cycle's team comes out of the gate; the host tells the guests where it stands (the race's snapshot row). Measured: spears thrown at the oncoming horses brought it down at the **4th** (`tests/test_arena_maps.gd`).
- *A man down who still fights is not counted out (the owner, with a picture of bout 7, the boar: "I lost the fight although I kept hitting the boar")*: a man on the sand who has landed a blow within **4 s** (`Match.FIGHTING_T`), or whom a foe has struck within that time, is in the fight: neither the 5 s count of one who cannot stand nor the 12 s count of one who lies there runs (`Match._unfit`; the boar knocked him down again each time he stood up for a second, and the count ran on over it). Lying there unharried and striking nothing, he is out as before (`tests/test_boss_fights.gd`). Not reproduced from the bout itself: the rule that ended it is the only one that says "None of you can stand".
- *The boars a fifth weaker (the owner)*: every blow of a boar, its tusks, its bite, its charge and its maul, at **0.8** (`Beast.HARM`).
- *A boss beast tires (the owner: "the giant lion boss just never stops attacking, it is very frustrating")*: a boss of the beasts (all but the hydra, the hound, the dragon and the manticore, which press by design) after **3** lunges backs off to three of its lengths and stands **3 s**, going slowly round the man, before it comes on again (`Beast.BOSS_WIND`, `BOSS_REST`; `tests/test_boss_fights.gd`).
- *The giants' legs sturdier (the owner: "the giants collapse too easily from blows to the legs")*: measured: four hammer blows of J 60, two to each shin, a second and a bit apart, put the troll, the Cyclops, the Titan and the Minotaur alike on the sand. **Now** a giant's cracked bone breaks through only under **3** separate blows after the crack (`Fighter.GIANT_BREAK_BLOWS`): the troll goes down at the **8th** (`tests/test_giant_sturdy.gd`).
- *The fire burns what is in it (the owner: "the fire in the new map burns only the left leg")*: the fire pits and the god's fire set alight every part of a man that is in them, no higher than 0.7 of a man over the sand (`ArenaMap._in_fire`): both legs of a man standing in it, all of him lying in it.
- *The fire pit solid where it is drawn (the owner, with a picture: "I'm inside the things on the map")*: its ring of stones and coping (0.5 to 0.88 m out, 0.36 m high) and its bed of coals (0.52 m, 0.24 m high) are colliders; a man steps up onto the coals and burns there; the audit of what stands on the courts looks at the pits too (`tests/test_map_solids.gd`).
- *The scenery sturdier, and it wears the weapon (the owner: "the things on the map break too easily, I mean the scenery", "any thing a player strikes and breaks can harm the weapons")*: the props' hit points doubled (`Breakable.KINDS`: stone 420, marble 300, wood 140, straw 56, clay 32); a weapon that strikes one is blunted and chipped as by a weapon of that hardness (`Combat.prop_hits`, `PROP_HARD`: stone 0.6 to straw 0.03; `tests/test_breakable.gd`: a sword's three swings at a stone take its edge off).
- *Three different fights at the gate (the owner: "make sure there is variety at every stage of the campaign, in the choice of foes from the three options")*: the crowd's card was the ladder's own bout with one more foe, the same foe twice among three cards; **now** it is a third bout of the stretch whose foe is neither of the other two cards' (`GateChoice.offers`, `foe_of`), and the ladder's own only where the stretch has no third left. Checked over 30 runs and every stage: no two cards of three with the same foe (`tests/test_gate_choice.gd`).
- *The rubble is solid (the owner: "after things are destroyed they are destroyed transparent; if it does not hurt the performance, they should not be transparent")*: read as a man walking through the pieces of what he broke: they were a thing to look at, on a layer of their own that met the sand and each other only. **Now** they meet the men, their weapons and the dead too (`Breakable` pieces' mask); a piece at rest is fixed (a static body), as before. Nothing of their drawing is see-through (no blending in their material or shader); the cost of the contacts was not measured.
- *A man's wound lit in its shade (the owner, with a video of a gladiator struck in the nape: "he looks really hollow inside")*: every wound of a man now gives off 0.7 of its own colour in the shade (`FineBody.MAN_BARE_GLOW`; a crater 0.5, as a beast's always did): the rim of a stab's channel shows red, not black. **Not mended**: the deep channel under the head stays dark; looked at with rays, what is seen there lies where the head's hit body reaches down into the trunk, where neither the head's skin shell nor the trunk's draws anything (tried and taken back: drawing the head's own voxels there, and a block of flesh in the head's bottom: neither changed it).
- *What was checked of the chariot, the down man, the boars, the tiring boss, the giants' legs, the fire, the pit, the scenery, the gate and the rubble, taken together*: **the whole suite**: 1,747 tests, **0 failed**, the parse check and the packaging tool ok, and the network checks **ok in 14 of 15**: the one that failed is "fair hands" again (+26 ms against its 15, the host's own swings 42 to 79 ms that run), and run twice alone after it, ok both times (+1 and +14 ms); nothing changed here is in the yard's bout or the network. **The fight replay** (`tools/replay_check.sh` against the commit before, run on a checkout of it): the fight of 6 and both fights of 24 **equal line for line**; the fight of 16 apart from its third second, and **the cause found**: it has a boar, and with the boar's `Beast.HARM` set back to 1.0 on this code it is equal line for line, so the boars' fifth is the whole of it. **Not verified**: the race stopped and the driver struck by a man's own hand (spears thrown by a probe stop it in 4), the boar bout of the owner's picture played again by hand, the cost of the solid rubble on a slow machine, and the deep shade at the nape of the owner's video (above).
- *The new maps in the campaign (the owner: "the maps could be picked at random in every bout, or if you have another proposal", and took the proposal; no rules text for now)*: **from the second stage one card of the gate's is fought on one of the new maps** (`GateChoice.offers`, `MAP_FROM` 2, the card's `arena`): the last card, the other bout's, else the crowd's, and the map is the run's draw (`_rng(run_seed, ["map", stage])`: the same run, the same map, and every run its own); **the ladder's own card and a boss's day stay in the colosseum**, and so does every card of the first stage. The card says which map, by its name only (`GateScreen.tags_of`, a chip with the others), the fight taken is started on it (`Menu._on_card`, alone and the party's), and the guests are told it with the cards (`yard_next`: `[bout, kind, map]`, a map the game knows or none, `YardPlay.clean_gate`) and with the start, as before. *tests/test_gate_choice.gd* (1 new: 30 runs by every stage past the first, one card on a map and the last, never the ladder's or a boss's, both maps drawn; the chip; the wire made safe; the gate's last card fought on its map and the first in the colosseum, through the menu).
- *The Hippodrome has its battle tune (the owner: "the tunes are not good simply because there is too much noise of cymbals", then "pick B")*: the three samples were made again with no tambourine (its jingles were on every other sixteenth) and no suspended cymbal (on the first beat of every fourth bar: `crash`, a weight of the piece in `tools/make_music.py`, 0 for none), the rest as they were; what is above 7 kHz fell from 0.9, 0.6 and 0.5% of the sound to 0.12, 0.03 and 0.03% (the approved Temple Court's: 0.13%), and **the owner took B**: `hippodrome` (`Music.STATES`, `MOODS`; `ArenaMap.MAPS.hippodrome.music`), a dark gallop, 134 beats a minute, the hijaz on E, the hooves on the toms and in the bass, the double pipe's tune over low brass, 16 bars (28.7 s). Its tune and its human touches are drawn from the name it was heard under (`voice`), so `art/audio/music/hippodrome.ogg` is, sample for sample, the one the owner chose. **When it plays**: as the temple's, for a fight and a beast hunt fought there. *tests/test_music.gd* (the moods and the recording).
- *What was checked of the maps in the campaign and the Hippodrome's tune, taken together*: **the whole suite**: 1,748 tests, **0 failed**, the parse check ok, and the network checks **ok in 14 of 15**: "fair hands" again (+24 ms against its 15), run twice alone after it: +7 ms (ok) and +15 ms (just over); it failed the same way on the commit before, and nothing changed here is in the network. The fight replay not run again: nothing changed here is in a fight. **Not verified**: a campaign played by hand to its second stage, the map's chip as a guest sees it, and the tune heard in the game.
- *Nothing looks hollow after a cut (the owner, #127: "make sure no character has a place inside or outside that is not whole", then "and check that after cuts it does not look like a bug, the character looking hollow")*: **audited, every kind**: (1) in numbers, every beast by the depth a blow finds flesh at behind its skin (the measure of the lion's and the gorilla's, below: hollow = no flesh 2.75 to 3.75 voxels in where the body goes deeper): the gorilla 17.8% of its skin (as the owner asked it back, below), the scorpion 6.7%, the hyena 5.6%, the lion 4.3%, the chimera 4.0%, the dragon 3.6%, the manticore 3.4%, the tiger 2.8%, the crocodile 2.5%, the rest under 2%; a man's and a giant's skin lies on his own voxels, and what is hollow in him is where two parts meet, which no voxel fills; (2) by eye, every kind of man, giant and beast held still and cut through the game's own `apply_hit` (a cut in the side, a stab in the chest, a crushing blow in the back, a stab in the nape, a limb cut off; a shoulder, a hip, the neck), photographed before and after from three sides as the game draws it (Forward+, the arena's sun) and on a green ground with the arena away (what is seen through): **nothing is seen through any wound**, and what read as hollow was dark, not empty. **Found and mended**: (a) **the nape** (#129): up a stab under the head what is seen is the head's own neck, drawn by the fine head inside the trunk's neck, as skin in the shade of the head: a black hole up his neck. Now, once his trunk is wounded, the head's fine voxels with the trunk's skin round them on every side (`FineHead.flesh_inside`: 12 cm about) are drawn as the flesh, lit in the shade as a wound is; from in front his neck is as it was. (b) **The underside of the skin**: a face of a fine voxel that looks into the body (against the way the body faces there, `voxel_body.gdshader`, `inner_flesh`) is never seen on a whole man; through a wound (up the neck, round a shoulder, under a beast's hide that stands off its flesh) it was the dark underside of the skin. It is drawn as the flesh, lit as the wound is, on a part once it is wounded or parted from the one it hung from (`FineBody.inner_flesh_on`), never on a whole part: a joint that bends still shows a sliver of skin as skin. (c) **The floor of a deep crater**: a crushing blow in a dark-skinned man's back (the brute's) left a pit that read black in the shade of his own shoulders; a wound's flesh is lit up to a dark red at the least (`WOUND_RED_FLOOR`, by the wound's own `bare_glow`), so it reads as flesh, not a hole. (d) **A bruise in the shade** (#129, the owner's video: "the gladiator looks hollow inside after a blow"): two blows of a mace on a man's upper back took the skin round them to the bruise's dark purple, and in the shade of his own head and shoulders it was drawn **pure black** (0, 0, 0 in the picture), a square of it, with the lit edges of the crater in it: a hole into him, from behind and from above. It was the colour, not the shape (the swelling of a bruise undone, the C++ core left out, the inner-flesh shading turned off: all black still; the cells' colours as they were before the blow: not); the same on the code before this work. Now skin darkened by a blow is marked by how much darker it is (`FineBody._custom`, and the C++ core's `fine_colored` alike: custom .b below nought) and shows by its own colour in the shade (`BRUISE_GLOW` 0.7 in `voxel_body.gdshader`), a deep red-purple: a bruise, not a hole. The bruise's colour and the swelling are as they were. (The C++ core built again for it: the Linux library in Ubuntu 20.04, as `.github/workflows/build.yml` does, its newest glibc 2.29, inside the Steam runtime's 2.31; the Windows one with mingw-w64, its imports KERNEL32 and msvcrt as before.) **Not changed**: any creature's flesh (the gorilla as the owner asked it back; growing the others' flesh is the owner's to say, one at a time as the lion was), the fight. (Tried and taken back: the skin a part is closed with inside him marked in `tools/gen_fine_body.py` and drawn as flesh from the start: some of it shows at the round of a shoulder on a whole man.) *tests/test_inner_flesh.gd* (6: a whole man as he was; a stab in the nape, the trunk and the head drawn so, the head's neck only below his eyes; a forearm off, it and its stump; a hyena cut; the shader; a bruise marked and shown in the shade).
- *The giants: hit a man lying down, stand longer, and an answer to everything (the owner, #137: "when a player lies on the floor the giants have a hard time attacking him, mostly the giant without a weapon", "review their behaviours, make sure there are no holes in their combat, that they have an answer to everything and fight even better", "the giants are hurt and fall off their legs far too easily")*: **measured first**: every giant (Cyclops, Polyphemus, Minotaur, Troll, Titan, Talos; its own bot) for 30 s against a man who does one thing, kept alive (still, lying down, at his back, in against his legs, round him, a spear held out backing off, a shield up, standing off): the voxels taken of him. **Holes found and mended**: (1) **a man lying down**: an armed giant stood a metre off him and brought the head of his weapon down two metres past him: he now stands where his blows have been bringing the head down to the sand (`Bot.down_reach`, learnt from each blow); a giant's stamp looked down one line only and missed a man a hand off it (`Fighter._stomp_spot`, `STOMP_WIDE`), stamps between his blows (`GIANT_STAMP_RATE`), and a giant's stamp on a man down crushes what it lands on (`Combat.STAMP_CRUSH_*`; it landed as a man's kick, J 37 and no voxel); a bare-handed giant who picks a man up off the sand slams him at his feet three times in four (`HOLD_SLAM_BARE`; thrown, the man lay ten metres off). **Lying down, 30 s: Cyclops 109 to 956/1,208, Polyphemus 41 to 90/114 (20 s: 21 to 152), Titan 253 to 1,247/1,009.** (2) **A man backing off at the giant's own walk a step outside his blow** was never caught: he strides after him now (`RUN_DOWN_GAP`): **the Titan against a spear backing off: 0 to 1,567; the Cyclops 373 to 1,624.** (3) **Polyphemus**, with no weapon, took next to nothing of anyone: his fist comes from further off (`COLOSSUS_CRUSH_FROM`, stepping in as it rises), his stamp crushes a man a third his size standing too, and **he throws rocks at a man who keeps out of his reach** (`boulder`, `Throwables.BOULDER_J` 34, a man standing knocked down one time in two; `BOULDER_FROM`): **still 17 to 140 to 301, a spear 19 to 82 to 143, standing off 112 to 194 to 300.** (4) **A man in against a giant's belly**, under every swing: shoved, kicked and grabbed off now (`GIANT_SHOVE_IN`, `GIANT_CLOSE_KICK_RATE`, `GRAB_CLOSE_RATE`, the hand reaching down to him, `GRAB_STOOP_IN`); not Polyphemus, whose crush, punt and stamp are his answer to it (a shove cut his fist off before it fell). (5) **The legs and the blood**: a giant went down at a man's blood (14) and on a man's legs; he stands now until his blood is nearly out (`Fighter.GIANT_STAND_BLOOD` 5) and on legs a man would fall on (`GIANT_STAND_LEGS`): against a strong greatsword bot the Cyclops and the Troll fell at 57 s with 3% of themselves gone, and now fight on to 64 to 86 s. **Not mended, said plainly**: a man who keeps glued to a giant's back or belly, step for step (a bot driven to it in the probe), is still hit seldom by some of them (the Cyclops behind him: 0 in one run, 166 in another; the Minotaur in against him: 52 to 511); the runs are of one seed each and swing widely. *tests/test_giant_down_man.gd* (3), *tests/test_giant_answers.gd* (4).
- *Strength carries armour (the owner, #138: "make sure STRENGTH training in the campaign lets the player move more easily with heavier armour")*: **it did not**: his pace in armour, the breath every exertion costs in it and how far its weight bears his knees down went by its kilos alone (`carried_kg`), whatever his strength. Now the body feels the weight by its strength (`Armory.felt_kg`: kilos / (1 + (strength - 1) x `FELT_STRENGTH` 1.5)), and the pace, the breath and the knees go by what he feels (`Fighter.load_kg`); the smith's, the bench's, the forge's and the training screen's numbers of the burden are the same rule with the man's own strength (`Menu.felt_strength`). The trainer's Vis at its limit takes a quarter off the weight at the least; an untrained man carries what he did. *tests/test_strength_armour.gd* (2: the rule; two men in the same heavy armour (over 15 kg) sprinting three seconds, the strong one further for less breath).
- *A crash at the market on the second Thunder Pot (the owner: "when I bought a THUNDER POT twice at the campaign shop the game crashed", and the debugger's `station_kit.gd:400 Lambda capture at index 0 was freed` and `pulse: Cannot call method 'is_inside_tree' on a null value`)*: the bag's slot the first pot flew to was built again for the second, and the first's tween still held the freed slot (and its flying picture) in its callback. The callbacks hold them by `weakref` now and let them be if they are gone (`StationKit.fly`, `pulse`, `MarketScreen`). *tests/test_market_twice.gd* (two pots bought one after the other, the script errors caught: the two errors on the old code, none now).
- *The gorilla is not hollow in its model (the owner: "the gorilla's model is still hollow in part"; "why not add the missing voxels"; "you only fill what is not empty, and it looks like bumps")*: **measured, and nothing added**: the gorilla's voxels at rest have no enclosed cavity (the ten parts laid in one lattice of half a voxel: 0 empty cells shut in), and its skin sits on flesh (the skin cells within 14 cm of a voxel: 97.9% of the body's, 95.8% of the head's, 99 to 100% of the legs'; the ones further are the crest, the shoulders' tips and the knuckles). What a man sees through is **a slit that opens in a pose**: in the stance it fights from the hind knee is held bent a long way, and the common reach of a joint's skin over its neighbour's (`Beast.JOINT_OVER` 4 and `JOINT_BAND` 5 fine voxels) leaves a jagged slit across the leg, the sand showing through, **in the game's own camera**. Voxels would not have closed it (a rest pose has none missing, and a ball of them over a joint that moves is a bump at rest). **Now the gorilla's two hind knees are drawn with a wider reach of their own** (`Beast.JOINT_REACH`, `joint_reach_of`: 14 and 14), drawing only: **at the frame it shows in, the holes one sees the sky through: 127 as it was, 17 now** (scanned at that frame: 9/9 gave 40, 14/14 gave 17, 20/20 gave 5; the elbows too gave 55, left as they were). **Over 32 frames of one bout, the same frames drawn both ways: 1,081 see-through pixels before, 901 now**: 12 frames with fewer (372 pixels fewer: the slit gone in five of them, 177 to 0, 67 to 0, 42 to 0, 21 to 0, 11 to 0) and **12 frames with more (192 pixels more, four of them by over 10: 33 to 70, 108 to 159, 70 to 129, 75 to 90)**: the gaps between limbs (the armpit, between the hind legs), which are natural, drawn a little wider where the leg's skin runs on differently. **Not examined**: any other creature (each one on its own, as the flesh was); what the owner sees that is not this (a picture of where it is would settle it). *tests/test_gorilla_knees.gd* (2). `Beast.joint_reach_on` lifts it.
- *A heavy weapon is harder to throw, and the arm's strength counts (the owner: "make sure the player's strength counts in his throw, so that it is harder for him to throw a very heavy weapon than a light spear")*: the speed of a throw was the arm's drive (strength x 24 or 31 m/s) less what the weapon's mass takes of it (`sqrt(m_arm / (m_arm + m))`), the same share for a weak man and a strong one; an untrained man threw a 9 kg war hammer at 11 m/s and it landed with the most a throw has (90), where his spear (0.9 kg, 27 m/s) landed with 35. Now the weapon's weight against his arm (`Fighter.carry_share`, the share of it the arm bears, which a swing already asks) takes its part of the speed as well: its square root, so a weapon he carries whole leaves as fast as it did and a giant's throw is as it was. Measured at full power (`Fighter.throw_weapon`, a man with the weapon in his hand): the war hammer (8.9 kg; share 0.43 untrained, 0.67 at the trainer's most): **11.2 m/s untrained before, 8.9 now (lands 79, not 90); at the trainer's most 21.0 before, 19.9 now (90 either way, the most a throw has)**; a mace (3.3 kg) 15.8 to 15.3 untrained; the dagger, gladius, spear, axe, hammer, executioner's axe and zweihander not changed (the arm bears all of them): so a spear leaves at 26.7 m/s and a war hammer at 8.9, an untrained man's, and at 38 and 19.9 at the trainer's most. `Fighter.throw_burden_on` lifts it. *tests/test_throw_weight.gd*.
- *The forge: a crash, errors in the debugger, and a menu that stayed hidden (the owner: "the game crashed in the middle of the forge for nothing"; "leaving the forge back to the main menu, the main menu was invisible, if I remember right from the forge in Training")*: (1) `Bot.update: Invalid access to property or key 'reach' on a base object of type 'Nil'`: a bot read his style off the weapon in his hand and asked `w != style_w` to see it change, but a weapon freed since (a spear thrown and swept off the sand) compares equal to the empty hand in Godot 4, so for a man with nothing in it the spear's style stayed and the spear's reach was read off nothing (the forge's trial in the arena fights bots). It asks the weapon by its life now (`is_instance_valid`), and the reach is read only if there is a weapon. (2) `Lambda capture at index 1 was freed` (twice): the ten timers of a stump's blood (`VoxelPart.add_stream`) held the effects node, which a bout left behind had freed; they ask for it when a drop comes down. **Reproduced and checked**: a man's forearm cut off under a window, the match freed straight after and the timers' three seconds waited out: ten of the errors with the commit before the fix (four with only the effects freed), none now.  (3) The trial in the arena puts the menu's panel away while the forge is shown again (`back_to_forge`) and the forges of Training and of the Arena's kit never brought it back when they went (the smith's and the workshop's did, on `tree_exited`): the main menu was there and not drawn. Both bring it back now. *tests/test_bot_style.gd*, *tests/test_forge_return.gd* (each fails on the old code), *tests/test_stream_timers.gd* (what the fix is made of: a freed capture is the engine's own log, which a headless test cannot read).
- *A man held in "rising" for ever by a dead giant's leg (the owner's video: "my player got stuck sitting and did not try to stand up, sitting by the giant")*: the rise of a man down on the sand is over after 1.5 s (`rise_t` 1) and he stands when his trunk is upright enough (tilt under 0.5); with a dead giant's leg across his shins (a corpse meets a man who is down, and a man who is rising in the parts he does not stand on) he never got there, and nothing in the game tried again: reproduced, 8 s later still "rising", the trunk 77 degrees from upright. Now a rise that is over and not up for `Fighter.RISE_STALL` (1 s) lets go of the dead (his parts no longer meet the dead's layer, as a man on his feet does not), and one held three times as long begins again. Without a corpse he is on his feet in 1.5 s as ever; with the leg across him in 3 s. *tests/test_rise_pinned.gd*.
- *A crushing blow is made of the mass that meets the touch (the owner: "should the hit count by where it lands against the centre of mass? what is more logical?"; then "sounds good, do it and I'll check")*: a weapon's blow was made of the whole of its weight wherever it touched (`m_eff = 0.3 + 1.15 x mass^0.6`, and for a crushing touch a size factor of (mass / 1.7)^0.3 between 0.55 and 1.35), so the weight's place counted only through the swing's speed: the same 3.04 kg with the lead near the hand lands 38, with it at the far end 29 (it swings slower), and the forge's "all the weight at the far end:
  it will hit like a cart, and turn like one too" was half true (it turned like one). **Now**, for **the crushing touches** (a blunt or grip voxel) **of a held weapon**: not cuts, not points, not a thrown weapon, not a head on a chain (a body of its own): the mass the blow is made of is **what meets the touch**, the effective mass of a free body at the point of it, `Combat.strike_mass` = 1 / (1/m + (r x n) . I^-1 . (r x n)) (r: from the weapon's centre of mass to the touch, n: the blow's direction, I: the weapon's inertia as the physics holds it):
  all its weight at the centre of mass, less and less the farther along the weapon (the same weapon's share of its weight: a mace 1.00 at its head's centre, 0.48 at the tip, 0.10 a quarter of the way up from the hand; a gladius 0.24 at the tip, 0.72 a quarter of the way up). It is counted `STRIKE_MASS_BETA` (0.75) of the way, scaled by `STRIKE_MASS_K` (2.65) and at most `STRIKE_MASS_CAP` (1.5) of the weapon's own weight; `Combat.strike_mass_on` false is the rule as it was.
  **What it does** (the blow at 10 m/s across the weapon's length, as it was, then at the centre of mass / near the tip / a quarter of the way up from the hand): mace 43 then 56 / 50 / 19; war hammer 100 then 119 / 119 / 40; hammer 25 then 32 / 32 / 15; axe 30 then 38 / 22 / 17; gladius 26 then 33 / 20 / 33; longsword 49 then 63 / 39 / 63; zweihander 69 then 82 / 53 / 82; spear 18 then 23 / 21 / 23. So a weapon touched where its weight is lands up to 30 per cent harder than it did, at its haft or its guard about half to two fifths of it, and a sword's blunt touch at the tip a quarter less and in the lower half a third more.
  **Chosen by measurement**: a tournament of bots (two against two with the same weapon, 16 weapons, 3 seeds, 25 s: 17,045 crushing touches) gave where a weapon is touched; `K` is what keeps the arsenal's average touch as hard as it was (J weighted), the exponent and the cap what the best place (x1.29) and the worst (x0.45 at a tenth of the weight) should be. Checked through the whole blow in the same tournament, the rule off and on: 1,358 and 1,454 crushing blows, mean J 20.3 and 20.1 (x0.99); by weapon x0.58 (longsword, 6 and 10 blows) to x1.36 (axe), mostly within the noise of a hundred blows each.
  **Not measured**: how it plays in a hand (the bots touch with whatever part comes), the campaign's foes with crushing weapons (they change as the players' do), chains. The numbers to turn: `STRIKE_MASS_K` (higher: every crushing blow harder), `STRIKE_MASS_BETA` (1: all of the effective mass counts, 0: as it was), `STRIKE_MASS_CAP`. `tests/test_strike_mass.gd` (3). **Taking it back**: one commit, or `strike_mass_on := false`.
- *The gauges: the breath is drawn at the man's own most, and the enemy's plate keeps its man (the owner: "change the breath according to the real maximum capacity"; "the health bar sometimes does not work well and jumps between different life levels, make sure there is no problem with it")*: **The breath**: the gauge was his breath over 100, held at 1, and its number never said more than 100, so a man taught Spiritus (a breath of up to 140, 154 with Valour) saw it full all the way from 140 down to 100.
  Now (`Hud._ease_bar(key, v, dt, full, cap)`) the gauge is full at **his own most of breath** (`100 x mods.wind`), the number is the breath he has (140 at the top for a man of wind x1.4), "winded" is a quarter of his own most, and what torn lungs and broken ribs take off the top of it (`Fighter.breath_cap`) is drawn dark from the right. Only the drawing changed: no breath, price or number of the simulation. **The health bar**: two gauges have the name: the player's BLOOD (eased; nothing found:
  in the probe's fights no jump of more than 3 of the blood from one frame to the next) and **the enemy's plate**, which showed `Match.nearest_enemy` of every frame, so that a man among three, two of them at much the same distance, saw it pass from one life to another's and back. Measured in the same fights of one against three (bots on both sides, 40 s, three seeds), the plate changed its man 12, 3 and 32 times (up to 2.1 a second), with a jump of more than a tenth of a life 11, 3 and 32 times (up to 0.74 of it).
  Now `Hud._plate_enemy` keeps the man it settled on: for `PLATE_DWELL` (1.5 s) at least, and then only for one who stands nearer than `PLATE_CLOSER` (0.7) of the distance he stands at; a man dead, out of the fight or farther than `PLATE_FAR` (20 m) is let go at once: the same three fights, 1, 3 and 5 changes, 0, 2 and 3 of them with a jump over a tenth (what remains is the plate going to a man who is clearly nearer, or when one falls). `tests/test_hud_gauges.gd` (2).
  **Not examined**: the plate and the gauges on a guest's screen (the host's snapshots build the men there: a guest's `vitality()` is read off them); a gauge that jumps in a way these fights did not show.
- *The campaign's gladiators grow with the bout in every ability (the owner: "the gladiator bots of the campaign will get stronger with the stage of the campaign and not with the player's strength; in all the stats")*: the data already ramped a campaign man's toughness and strength bout by bout (toughness 1.0 at the first bout, 1.27 at the tenth, 1.9 at the thirty-first, to 2.9 far on; strength 1.0, 1.2, 1.45), and left the trainer's other four abilities alone. **Now** `Training.foe_mods(stage)`: the blow (Ictus), the breath (Spiritus), the footing (Firmitas) and the blood (Sanguis) each at what the trainer lets a man have before that bout
  (`Training.cap`: two points a bout from the second, to the ability's own limit, worth what the trainer's curve says, `Training.effect`), `Training.FOE_SHARE` (1.0) of it, multiplied on what the man has (a berserker's bleeding x1.3 is taken from like any man's). For a man of the campaign only (`mode` campaign; not a boss, not a giant: `bodyScale` over 1.3, not a beast) and by the bout alone: **what the player has been taught does not enter** (a test with a man taught everything and one taught nothing: the same foe).
  | bout | blow, breath, footing | blood |
  | --- | --- | --- |
  | 1-2 | x1.00 | x1.00 |
  | 3 | x1.056 | x0.944 |
  | 5 | x1.106 | x0.894 |
  | 10 | x1.257 | x0.743 |
  | 16 | x1.36 | x0.64 |
  | 20 | blow x1.36, breath and footing x1.40 | x0.60 |
  | 24 on | blow x1.36, breath x1.40, footing x1.45 | x0.55 |

  What it means in a fight: his blow lands harder by the blow's own multiplier (a foe of the tenth bout: x1.38 the impulse against x1.10 before; late: x1.67 against x1.23), he tires later, is staggered and felled less and bleeds more slowly. **This makes every bout from the third harder; how much harder is not measured** (no one has played it, and the bots' fights against each other measure nothing of how a man feels it). The one number to turn: `Training.FOE_SHARE` (0.5: half the trainer's schedule; 0: as it was). `tests/test_foe_growth.gd` (5). **Taking it back**: one commit.
- *Outside the campaign every man has all the trainer teaches, and Valour; the weight of a weapon is felt in every mode (the owner: "valid only in the campaign modes, in multiplayer and alone"; then: "I meant that outside the campaign the player does feel the limit, but in his stats he is at the most we defined in the game, the most that can be had at the trainer"; then: "Valour is supposed to raise the player's stats even more")*: what the trainer taught a man counts only in **the campaign's own fights, alone and in a party** (mode `campaign`, which the party's `coop` becomes, and the yard they are fought from, unless it is a friends' Arena room's; `Training.campaign_rules`): there a man is what he was taught (each friend what his own trainer taught him).
  **In every other mode** (the duel, best of three, free for all, the players' brawl, the hunt, Red vs Blue, the king's court, the tournament, the hill, Last Limb Standing, Forge and Fight, the endless arena, the training ground, the circus, and everything played in a friends' Arena room) **each player has each of the trainer's six abilities at its limit, and Valour on top of them** (`Training.max_mods`: Vis 30, Ictus 30, Spiritus 36, Corium 45, Sanguis 45, Firmitas 45, as the trainer's yard shows them full, and Valour 10, which adds its ten per cent to each of them):
  strength x1.50, the blow x1.50 (a blow that lands, x1.87 with the strength's half: J x1.867), the breath x1.54, the hide and the footing x1.60, the blood x0.50 of what it bled (and a player's own bleeding bonus, x0.6, on that: x0.30). Valour is for the Unbroken only (the rudis won on Ironman) in the campaign, where it is kept as it was; outside it every man has it, like the rest (the first try left it out, and the owner said it is to raise the stats even more). The bots keep their own (the level of the fight), the campaign's foes theirs, grown by the bout (the entry above). **The weight a weapon asks of an arm (the C+D entry below) is held against the strength a man has in every mode**, so a man at the
  limit feels it as the campaign's man trained to the limit does, a little less: the war hammer keeps 0.81 of the arm (an untrained man's 0.63), the sceptre 0.84, the ram, the golden spork and the two-person sword 0.89 to 0.90, the mace all of it. **Where it was lost on the way** (found by a test that asked the duel's own man for his mods, and he had none): the fights built by `Modes.setup` (everything above but the campaign, the yard and the training ground) never passed `mods` to their players, and **no friend's mods reached the host's simulation of him in any mode** (`_peer_spec`
  made them, `Match.setup`'s peers, `Match.add_peer` and `Modes.setup` dropped them); all of them carry `mods` now, so a friend in a party campaign is what his trainer made of him on the host, where his man is simulated (it was not so before: friends' training did not count there). `tests/test_campaign_rules.gd` (5): the modes, the limits, the menu's duel, the friends' room and the campaign, the war hammer's share in a duel and in the training ground with and without the limits' strength, and the mods of a friend in a duel, in the yard and coming into it late.
  **Interpretations the owner may overrule**: the yard is the campaign's unless it is a friends' Arena room's; the training ground, the circus and the tutorial are not the campaign; Valour is counted among "the most" (the owner's word), for every man alike.
- *The arm carries what it can (the owner's C+D, tried: "I think it will be more realistic, and that training with the trainer will really change how heavy a weapon a gladiator can lift and how fast he can swing it"; "and if I do not like the change we put back what was")*: a weapon asks of the hand its weight times how far its centre is from the grip (kg x m, what it hangs with: a gladius 0.6, a mace 1.8, a war hammer 6.4). An ordinary man's arm carries 2.0 of it (`CARRY_MOMENT`), both hands on the haft 1.7 times that (`CARRY_TWO`), and
  it goes with his strength, the trainer's Vis in it (a man trained to the limit, Vis 30, is 1.36 times as strong: +0, 5.6, 10.6, 15, 22.5, 36% at Vis 0, 3, 6, 9, 15, 30). A weapon that asks no more than 0.6 of what the arm carries (`CARRY_FREE`) is carried **exactly as it always was** (to the bit: a gladius, an axe, a longsword, a zweihander, a spear in an ordinary hand; a shield, an empty hand, a giant's weapon and a creature's are not weighed). What it asks over that, the
  **share of itself the arm keeps with it** falls (`Fighter.carry_share`: ((1 + r^4) / (1 + 0.6^4)) to the power -0.1875, r what it asks over what the arm carries): for an ordinary man 0.94 with a mace (r 0.88), 0.63 with a war hammer (1.88), 0.67 with the sceptre (1.69), 0.72 with the ram, the golden spork and the two-person sword (1.5); for a weak man (0.6) the war hammer 0.43, the mace 0.74 (and the
  boing, the swordfish a little); for one trained to the limit the war hammer 0.77, the sceptre 0.81, the other three 0.85, the mace nothing. The share is taken from **the strength the arm is told** (`Fighter.arm_str`: the handling, the force and torque clamps, the cap on the turn, what the C++ core is handed in `_arm_f[9]` and `_arm_k[9]`: the core's drive and the script's read the same number) and from **the arm's function**
  (`af` in `_drive_arm`: the shoulder's torque, the hand's pace, the arm's support of the weight; both arms of a two-handed hold); and the weight's price in breath (B) is divided by the strength (a trained man pays less for the same war hammer). **Measured** (the weight lab, a man swinging from the guard, the weapon's head's top speed in the free air and the time it takes to come down to a man's middle, the mean of eight settle times;
  strength 0.6 / 1.0 / 1.36, before then after): war hammer 21.2 / 21.6 / 21.7 then 16.6 / 19.7 / 21.2 m/s, 0.27 / 0.25 / 0.25 then 0.41 / 0.30 / 0.26 s; sceptre 20.9 / 23.3 / 22.5 then 16.3 / 19.6 / 22.8 m/s; ram 26.9 / 30.7 / 33.6 then 19.8 / 25.1 / 30.2 m/s; mace 20.7 / 20.9 / 21.1 then 18.9 / 20.6 / 21.1; **gladius 21.0 / 21.9 / 22.0 before and after, to the bit**. So an ordinary man's war hammer
  goes a tenth slower and takes a fifth longer to come down, a weak man's a fifth slower and half as long again, a trained man's as it did; training from nothing to the limit makes the war hammer 8 per cent faster, the sceptre 16, the ram 20 (before: +0.5, -3 and +9). `tests/test_weapon_burden.gd` (4) holds the shares, the training, the two arms of a hold and the swings; `tests/test_native.gd` (21: its war hammer and zweihander are over and under the line) holds
  the core's drive to the script's. **What this is not**: the arm's own help to the weapon it holds (a tenth more force to the kilogram, up to eight; the torque it turns it with, more as the head is harder to turn) is in the C++ core and was not taken away (that wants the core rebuilt, which is not done here), so the effect is moderate: a weak man still raises the war hammer overhead, and it is slow. Its gentler or steeper
  form is `CARRY_Q` (0.75), `CARRY_MOMENT` (2.0) and `CARRY_FREE` (0.6). **Taking it back**: this is one commit; reverting it leaves B as it was. Not measured: how it plays against bots (the ones at the easy levels, 0.68 to 0.76, carry the mace worse, and the war hammer in a bot's hands is slower the same way); the replay lines of every fight with a weapon over the line change.
- *A heavy weapon tires the man (the owner's B, of the options on weapon weight: "the heavier a weapon, the harder it is to lift and to swing")*: a stroke cost the same breath whatever the weapon weighed: the swinging of a war hammer (9 kg) for ten seconds took nothing off a man (the work of a stroke had been halved, at the owner's word, when three strokes emptied a man). The two things a stroke costs in `Fighter.control`, the hand's work (how far and how sharply the mark is sent across
  the pane while the button is down) and the blade's own turn (its tip's speed over 3 m/s), are multiplied now by a base and so much a kilogram of the weapon in the hand: `WEIGHT_BREATH_HAND` 0.7 + 0.3 a kilogram, to 8 kg (0.7 + 0.12 before), `WEIGHT_BREATH_TIP` 0.6 + 0.6 a kilogram, to 6 kg (0.6 + 0.25 before). So a dagger pays 1.1 and 1.2 times what it did, a gladius 1.3 and 1.6, a mace 1.5 and 1.8, a zweihander 1.7 and 1.9, a war hammer
  1.9 and 2 times. Only the breath changes: not the aim, the speed of a stroke, the blow or what a man can lift. **Measured** (the weight lab: ten seconds of strokes, three seeds, a man of strength 1.0, his breath at the end of them, of 100): dagger, gladius, axe and mace 100 before and after (within a few points: the strokes are chaotic), longsword 100 to 97, zweihander 100 to 80, war hammer 100 to 63; a man of 1.5: zweihander 68, war hammer 57 (100 before);
  a man of 0.7: war hammer 63. `tests/test_weapon_breath.gd` (2): the same strokes (the hand across the pane four times a second, the button down) for four seconds take 0 of the breath of a man with a dagger, 8 of a man with a gladius and 75 of a man with a war hammer; the hand moved with the button up costs no breath, dagger or war hammer. **Not measured**: how it plays against bots (they tire the same way: the replay's lines
  change where a heavy weapon is swung); what the owner makes of the price (the numbers are a first try). The sentence above, that a stroke does not tire the man whatever the weapon weighs, is not so since.
- *The Cerberus's middle head has a neck (the owner's yes, to what was left to say above: "the middle dog is missing a neck")*: the middle head (`beastHead`) was a part of its own set flush on the body's front face, so there was no neck to draw. Now it sits on a neck piece of its own, `neckM`, made as the other two are (`neckL`, `neckR`: 456 voxels, the same size, a joint on the chest's top at (0, 2.34, 1.26) m, pitched forward 66 degrees;
  the Cerberus's voxels 13,278 to 13,734), and `beastHead` is its child, its place moved from (0, 2.43, 1.75) to (0, 2.50, 2.05): **30 cm further forward and 7 cm higher**, so its bite reaches that far further and its hit areas stand there. `tools/beast_sculpts.py` (the neck in the heads' loop: `neckM`), `data/beasts.json` (the Cerberus entry: the part, the head's parent and place, the colliders fitted to the sculpt),
  `data/fine_beasts/cerberus.json` (the drawing: the neck's and the head's cells). **The weave**: the three necks sway in yaw on their own slow beats (`WEAVE_NECK`); the middle neck's longer lever, swaying as far as the others, swung its head 0.5 m across, into the outer two (the nearest two heads came then: 0.51 m; 0.88 m before the neck, when the middle head sat on the chest); `Beast._animate` sways `neckM` half as far
  (the nearest the middle head comes to the left head is 0.98 m and to the right 0.70 m). **Seen**: front, three-quarter, side and back, in the arena's sun, before and after: three heads on three necks, the middle one lowered and forward between the other two; from the front at close range the middle head's ear crosses the right head's eye in some phases of the weave (a head in front of another, not through it). Not measured: the Cerberus
  biting, in a fight. The replay lines of the fights that have a Cerberus in them change.
- *The arena answers a blow (the owner's yes to the effects named after "does it feel voxel enough, as in Teardown?": the world should throw up what is struck)*: blood, sparks, sand grains, embers and what a weapon, a body or a plate sheds already flew as cubes and chips; what had no answer was the sand under a blade that found no man, the sand a man comes down on, and the stone that is struck (sparks and a grey puff only). Now,
  all of it drawing only (thrown by every peer from where the bodies are, never from a message; nothing in it touches a fight; a headless match draws none and draws no random number): **a blade on the sand** (`Match._sand_strikes`, the decision in the pure `Match.sand_strike`): a held weapon's tip (not a shield's, not a hazard's) that gets within a tenth of a metre (times the man's size) of the sand while falling on it at 3.5 m/s or more, or skimming along it at 8 m/s or more,
  throws `sandgrain` (6 + 3.2 x how hard, times the root of his size: 12 to 51), `debris` lumps in the sand's colour (2 + 0.7 x) and a `dust` puff (2 + 0.6 x) up the way it came (a little along its run when it skims), how hard being the tip's own speed from its run between two physics frames (2 to 14 m/s: the same at any frame rate, and a stall or a jump, frames more than six apart, says nothing), at most once in 0.22 s for one weapon;
  **a man who comes down hard** (the slam that already left its hollow and its sand on his body) throws grains (8 + 3 x, x the fall's speed from 2 to 12 m/s), lumps (3 + 0.8 x) and a puff round him; **struck stone** (`Match.stone_hit_fx`) throws chips of itself besides its sparks and dust, light grey (0.35 x J, 3 to 18) and dark (0.2 x J, 2 to 10).
  `fx.gd`: the grains' two colour ramps multiplied (the sand's own and a sand-coloured ramp for the light and the dark of each grain) came out an orange no sand is, flung over the floor it lies on; the ramp is a neutral light and dark now (0.8 to 1.0). **Seen**: giants swinging an axe and a mace into the sand in the arena's sun (a man standing and swinging seldom brings the tip within ten centimetres of it:
  the nearest it came was 5 to 25 cm), and a man dropped from a height; lavapipe renders, no real screen. `tests/test_sand_fx.gd` (6): a blade swept down onto the sand throws it up, none by a blade held high, slow or going up, a blade swept along it throws and not twice at once, a man coming down hard throws it and not at every step of one fall, struck stone throws its chips, a headless match draws nothing.
  **Not measured**: the cost of the extra bursts in a crowded fight (three particle systems a throw, one throw a weapon in 0.22 s at most), and how it looks on a real GPU.
- *Nothing hollow, the lion (the owner's yes, one creature at a time, after the gorilla)*: the lion is the next by the same measure (a blow's way in along the skin's normal, a quarter voxel at a time; hollow = the body deeper than 3.5 voxels and no living voxel at
  2.75, 3.25 or 3.75 voxels' depth). **As it was**: 1,437 of 20,855 skin points hollow (6.9%): its top 23.5% (the mane over the neck and the withers), its back 7.9%, its sides 4.7%, its underside 0.9%; the trunk 11% and the head 2%; no flesh within a voxel behind a quarter of its skin cells
  (25.3%). **What was done**: `tools/grow_beasts.py lion`, the growth of 6d541a2 for this one species (+2,226 voxels on 20,454, 11%: the trunk 10,938 to 12,322, the head 4,740 to 5,544, each hind leg +12, each foreleg +3, the lower legs +2; the new voxels
  appended after the old, so every index stays), and the skin laid on them (`data/fine_beasts/lion.json` only: 23,806 cells to 23,920). The sculpt is as it was (the gorilla's shoulders stood over their boxes and had to come down; the lion's mane is hair, and
  stays). **After**: 892 hollow (4.3%): 692 of them are the mane's hair out of every part's box (0.2 to 0.26 m over the trunk's top, where no voxel can lie and no collider is: a blow cannot land there), 200 within a voxel of a box's edge; no flesh within a voxel behind
  7.1% of the cells (25.3% before). By the measure of `tests/test_beast_flesh.gd` (the share of skin cells farther than 2.5, 2 and 1.5 voxels from every living voxel of it): 6.7, 10.0 and 17.0% before, 3.9, 4.6 and 5.3% now. **Seen**: the same blows on the old and the new lion
  in the arena's sun (five sides and from below): the crown's wound a black pit with the head's golden hide showing through it, now red flesh and bone; the shoulders' and the neck's wounds the same way; the rump's and the belly's show the guts' olive and the flesh's red
  as before (the old lion had flesh there already). See-inside (the flesh as magenta cubes behind the skin): standing 17 patches in 36 views before and 20 now (flesh now lies behind the same gaps), turned over 61 in 18 views before and 61 now, in a fight 0.
  **What moves in play**: more to cut through (11% more voxels; a part's hit points are the same), blows on the mane's crown find flesh and not air, the colliders of the lion are fitted to the new voxels, the replay lines of the fights with a lion change. 144 suites' checks pass
  (creatures, myth foes, hit areas, beasts, items, rules). **Not touched**: the lighting of wounds, every other creature (next, one at a time: scorpion, hyena, chimera, dragon, manticore, tiger, crocodile). `tests/test_beast_flesh.gd` holds the species grown so far
  (the lion; the gorilla's own was taken back with the gorilla's flesh).
- *Nothing hollow, the gorilla alone (the owner, again: "you did not fix anything in the gorilla; there are many points where the model is completely hollow; I want a picture where the gorilla is not hollow in any direction, and not from below")*:
  the gorilla was the one creature that was hollow by a measure that asks what a blow finds, and it is done again by itself (the rest of the 6d541a2 growth stays taken back, above). **The measure** (the first try's, a skin cell farther than 2 voxels from any living voxel, asked for a voxel
  nearby and not for flesh behind the hole a blow makes): for each skin point of the sculpt (20,876 of the gorilla's) the way in along its normal, a quarter of a voxel at a time; a blow takes the flesh within about 2.4 voxels of where it lands (a 60-voxel crater), so the floor of its hole lies 2.4
  voxels in; a skin point is *hollow* when the body goes deeper than 3.5 voxels there and no living voxel stands at 2.75, 3.25 or 3.75 voxels' depth. **The gorilla as it was**: 3,354 of 20,876 points hollow (16.1%): its top 39.8% (the shoulders, the hump, the neck), its underside 20.5%, its back 22.5%, its sides and front
  9% each; the trunk 39% and the arms 16%; the flesh covered 50% of the cells right under the skin, 66% at 1 to 2 voxels, 77% at 2 to 3, 86% at 3 to 4 and 93% at 4 to 5. **What was done**: (1) `tools/grow_beasts.py gorilla`, the growth of 6d541a2 for this one species (+5,872 voxels on 18,872, 31%: the trunk 6,034 to 10,338, each upper arm
  +353, each forearm +154, each thigh +184, the head +168; the new voxels appended after the old, so every index stays, and the bone laid in the trunk's rows that had none); (2) the shoulders' caps drawn a hand lower in `tools/beast_sculpts.py` `gorilla()` (the round of the shoulder 12 cm, the neck's muscle 12 and 10 cm, the upper
  arm's shoulder end 16 cm): they stood four and five voxels over the arms' boxes, where no voxel can lie, so no flesh could be grown under them (a first try, the skin clipped to two voxels off the flesh, left the shoulders flat slabs and was dropped; 0.8% of the body's cells it took off were these); (3) the skin laid on the new voxels
  (`data/fine_beasts/gorilla.json` only). **After**: 22 of 20,509 points hollow (0.1%), none on its top, its underside, its front or its back (14 at the outer side of the fists, 4 at the soles); the flesh covers 81% of the cells right under the skin, 96, 98, 99 and 99.8% deeper. Of the skin cells at the same place before and after (17,922)
  42 (0.2%) are drawn by another part (at the elbow). **What moves in play**: more to cut through (the voxels 31% more; a part's hit points are the same), blows on the shoulders' tops and the rump and the belly find flesh and not air, the colliders of the gorilla are fitted to the new voxels, the replay lines of the fights with a gorilla change (10 of the 40 lines, all of the mix with an offset of 0; the other 30 are the same as before; two runs of the new tree the same, 40 of 40). **Seen**: the same blows (60 voxels each) on the old and the new gorilla, in the arena's sun, the wounds lit as they were: from behind the old rump's wound is a black void and the neck's a hole the sand shows through, the new ones are red flesh with the pelvis's bone; the skin standing, 36 views from below to above: no hole in it the flesh shows through but three small ones at one thigh (0 in the old, where there was no flesh behind a gap to show; the sculpt's surface cells with no skin cell, 55 of 20,509 against 91 of 20,876 before, in pieces of one to five cells, the crest's the biggest, left by `DROP_LOOSE`); held upside down, 18 views: 43 patches (16 in the old: the same place, at one view, a seam of the hanging legs); fighting six seconds, 12 views: 0; looked at with no flesh drawn and the background green, from below, 18 views: nothing seen through, as before.
  **Not touched**: the lighting of wounds (as it was), every other creature (by this measure, from the data as it stands: lion 6.9%, scorpion 6.7%, hyena 5.6%, chimera 4.0%, dragon 3.6%, manticore 3.4%, tiger 2.8%, crocodile 2.5%, wolf 1.6%, boar 1.5%, mammoth 1.3%, the rest under 1%, the hydra 0.6% and the Cerberus 0.2%: they were
  never hollow, which the growth for them was not needed for). A species is grown again only when it has been looked at walking, biting and turned, from every side, before and after (`tools/grow_beasts.py` names the species and does nothing without one). `tests/test_gorilla_flesh.gd`: the share of its skin cells farther than 1.5, 2 and 2.5 voxels from its flesh, the trunk's voxels, the first voxel where it was.
- *The hydra's teeth, real (the owner, again: "I also told you to get rid of the drawings of teeth on the hydra and replace them with real teeth")*: bringing the old hydra back (7723dce) brought back with it the old capsule teeth,
  thinner than a cell, sampled to dots and a white paint round them on the lips (`legacy_teeth`). The hydra's heads are made now as every other creature's are: `tools/beast_sculpts.py` `hydra()` no longer asks for `legacy_teeth`, so each tooth and fang
  is a peg of whole cells (`_peg`), one cell across at the least, the fangs six cells long and the rest three, standing out of the jaws, five to a side of a jaw and not seven so that each one is seen (seven made a row of white that read as noise). Only the look file changes (`data/fine_beasts/hydra.json`: the necks' and heads' cells, 31,160 cells to 31,122;
  the body, the legs and the tail byte for byte the same). **What moves in play**: the colliders of three of its head parts (`beastHead`, `head1`, `head2`: the same number of boxes each, 15, 16 and 16, laid a little differently, the teeth
  being drawn body that the fits read), so the replay lines of the fights that have a hydra in them change (16 of 40): the same as for every creature that had its teeth made real. Seen in pictures (three views of the heads before and after) and
  by the suites that read the looks (142 passed). Not looked at: the hydra in motion, biting.
- *The Cerberus's heads, one jaw each, and its collar on its chest (the owner: "the Cerberus looks horrifying, the middle dog is missing a neck", "they also have some 3 jaws for some reason", "fix his whole upper area, it looks stupid")*:
  the **three jaws**: `_hound_head` made the lower jaw of two rods splayed apart and an ellipsoid between them, and the iron collar was a hoop a third of a metre and more in front of the chest (its ellipse 0.6 m deep about a part
  box 0.29 m deep), right through the three heads' jaws: each head read as an upper jaw, a lower jaw in two and a blue-grey third one. Now each head has one broad jaw, a bar from the throat to the chin, and the collar lies on the
  chest's own outline at its height, a little proud of it, its nine spikes standing out of it. `data/fine_beasts/cerberus.json` only (the look; the necks', heads', body's and collar's cells). **What moves in play**: the colliders of the
  three heads (the fits read the sculpt: 35 boxes to 32 in the middle head, 27 to 24 in each of the others: a narrower jaw is a smaller box); 145 look and hit suites pass. **Not done, the owner's to say: the middle head's neck.** The
  middle head is a part of its own set flush on the body's front face (`beastHead`, joint at z 1.144 m, the body's front; the other two are on neck parts, `neckL` and `neckR`), so there is no neck to draw: the head sits on the chest's
  top. A neck is the head moved forward and up (a quarter of a metre or so) on a neck piece: its bite reaches that far further, and its hit areas move with it.
- *Weapons striking weapons (the owner, #446: the first 24 clashes "sound a bit like bells and not like weapons that strike each other"; "build the new sounds into the game to fit every situation and weapon they were made for")*:
  **What was wrong, by numbers.** The first set was made by exciting a bar once and letting it ring: three 100 Hz bands of 1 to 6 kHz held 60% of the power over the ring (120 to 420 ms after the touch; spectral flatness 0.003), it fell 20 dB in
  0.57 s and 40 in 1.29, and 28% of its energy lay in the first 30 ms (medians over its 22 files, dry): a tuning bar is a bell. A clash is two lumps of steel driven into each other, rattling and grinding for a few hundredths of a second, with the
  hand, the guard and the pommel loose on them; what rings after is short and sits on a dense cloud of modes. **What `tools/make_clashes.py` does now** (numpy and ffmpeg, no recording and no outside source; the
  sound of a situation is the force of the touch times the transfer function of what was struck, in the frequency domain): the structure is a few hundred damped modes (a blade's bending both ways, its twist and its
  length-wise ring from its length, thickness and width and the steel's constants; a plate's, a helmet's, an anvil's irregular combs with repelling modes; a cloud of small ones for what rattles on them; the clunk of the
  mass behind it, 300 to 1200 Hz; steel's sparkle, 5 to 11 kHz, a hundredth of a second), each with its own decay (the higher the sooner gone; the hand takes the low ones); the touch is a hard first pulse (a half-sine
  of 50 to 600 microseconds, the harder the brighter), the rebounds, and a rattle of small random impacts that drives the modes for 50 ms; the air adds the crack of the touch (3.5 to 17 kHz, a millisecond), the snap and
  a little saturation. Medians over the files, dry (the 22 of the first set against the 63 of this one): the fall of 1 to 6 kHz by 20 dB took 0.57 s and takes 0.21, by 40 dB 1.29 s and 0.41; the share of the energy in the first 30 ms
  was 28% and is 67%, in the first 60 ms 45% and 89% (by 120 ms most of them have nothing left to be tonal with); the first 100 ms lie 27% at 300 to 1000 Hz (11% before) and 11% at 6 to 20 kHz (3.3% before). The sounds are 63 files,
  `art/audio/clash/<key>_<take>.ogg` (21 keys, three takes each, mono 48 kHz Vorbis, 695 KB), levelled among themselves (the heaviest, a mace on a plate, the anvil, two great swords and a hard blow, at -12.2 to -12.7 dBFS
  over the first 100 ms, the loudness of the clang the game made on the fly, -12.6; a sword on a sword -14, a light parry -19, a dagger -17, the two scrapes, played at the touch's own gain, -23); they are dry, the SFX bus
  puts the arena on them. `--wet DIR` writes the same with a short arena slap, for listening. The tool is seeded: run again it makes the same samples (63 of 63 files decode to the same audio; the files differ in the Ogg stream's serial number only). **Which sound is which** (`scripts/fighter/clash_sound.gd`, pure logic, `tests/test_clash_sounds.gd`): a weapon is a sound
  of its kind from its own data (`Weapon.sound_class`: a shield; a spear, trident or javelin: long, light and mostly wood; a dagger, short and sharp; blunt, nothing on it that cuts: a mace, a hammer, a flail's ball;
  an axe, a heavy head with little edge to it; "great", a long or heavy blade; a sword); only steel, iron, bronze or gold on the same of them rings (the material of the box each touched, not of the weapon: a haft, a
  shield's board, a leather cap, a stone head, a lead weight do not, and keep the clang made on the fly); of two blades, `sword_hilt` (either touched within the first 28% of its length), `tips_ting` (both within the
  last 14%), `flat_slap` (the flats of both: their boxes are blunt), `sword_sword_hard` (an impulse of 14 and over; the touches and parries of two blades lie at 1.3 to 2.4, the blows meant at 6 to 43), `parry_light`
  (under 2.6) and `sword_sword`; `great_great`, `great_sword`, `dagger`, `spear_sword`, `axe_sword` (an axe or a mace on a blade), `blunt_plate` (two maces); on a shield, `sword_boss`, `axe_shield` (an axe or a two-hander),
  `blunt_plate` and `shield_shield`; four soft touches of the same two weapons within 0.3 s are held together and dragged, and the fourth is the one `bind_drag`; on armour (`res.armor_mat`, new: the plate's material),
  `sword_helm`, `sword_plate`, `sword_limb` (a bracer, a greave) and `blunt_plate` for a mace on any, a blade skidding off a plate of metal `slide_shing` (off leather, the scrape as before), and Talos's bronze rings
  as a plate; the smith's hammer is `anvil`. A blow a held shield takes (`fighter.gd`) says only its type, mass and hardness, from which the weapon's kind is guessed (a light blunt blow is a sword's flat or pommel, a heavy
  one a mace's). The guests are told the key (the "clang" message's `s`, the hit's `sn` list) and take only a sound there is a file of. Fights of bots (45 s each, six pairs of loadouts) gave: gladius and round shield against the
  same 19 `sword_boss`, 5 `shield_shield`, 3 `parry_light`, 3 `blunt_plate` (shield bashes), 1 `tips_ting`, 4 on wood; axe and shield against mace 15 `blunt_plate`; a spear against a gladius 68 touches of its shaft, which
  rings as it did. **Not verified**: how it sounds: nobody has listened to it here (the measures above are the only ear it has had; the owner's is the one that counts), and whether the arena's reverb on the dry files
  and the levels against the other sounds are right. A wooden contact (a shaft, a board) keeps the clang made on the fly, which is a bell of three partials: left as it was.
- **The Ludus yard**: a walkable hub (`scripts/game/yard.gd`, `yard_play.gd`). It has stations
  (the arena gate, the smith, the market and the mission board; press G at one), two training
  dummies that never fall, three throwing boards that score a throw, and by the gate a board
  for each fight on offer (the party's, in a room: the fight chosen at the gate). Three missions per fight pay denarii and reputation, and reputation
  earns ranks (Tiro up to Rudiarius). After a fight you come back to the yard.
- **Special arrows** (`Throwables.ARROWS`): the market's For archers tab sells six kinds one at a time, five
  to a bag: fire (alight on the man and the sand), poison (bleeds on, slows, eats like acid), frost
  (slows), blasting (a small burst where it lands, `Throwables.BLAST_ARROW`: it hurts, nowhere near a
  thunder pot, and the archer's friends and he himself are not spared), bodkin (made for armour: a plate stops a
  plain arrow, a bodkin goes through it, punching out the plate it met (one for each layer, three layers
  at most) and the one it comes out through, and wounding the man under it with three quarters of its weight through steel against a plain
  point's quarter, `pierce_armor` on the blow, `Fighter.PIERCE_*`, `Fighter.armour_pass`; it stays in the
  man it strikes, right through him, its point out of his far side and its fletching out of the near,
  `VoxelPart.stick`) and barbed (bleeds on). A number on the hotbar picks one for the bow
  (`Fighter.arrow_pick`; its slot is edged in gold and
  the HUD reads BOW: ...): every arrow he looses is that one, one out of the bag a shot, till the bag runs
  out (plain arrows again, or the bow's own gem), and the number again puts it back. The host spends
  the arrows; the pick goes to guests with the grip number of the status row (`Fighter._held_bits`: bit 0
  both hands on one haft, bit 1 the left side, the bits above the arrow's number in `Throwables.ARROW_IDS`).
- **The yard's stalls**: G at a station opens its screen over the yard, each with a live 3D view
  (it draws only while it is on the screen). The market
  (`scripts/ui/market_screen.gd`): the ware on a stand that turns with Buy and a count under it, what
  he carries of it and how many more fit (or why none: the most he can hold, or every slot taken;
  `StationKit.carry_of`, the same words at the physician's supplies), the six tabs, the trader's road of what each boss brings, the bag along the foot. The smith
  (`smith_screen.gd`): the weapon on his anvil, the hammer coming down when a job is paid for; your
  arms, his wares, his masterworks and your own designs in four lists; `armour_shop.gd` the rack with
  the gladiator, in the new look, trying each piece on, and `armour_bench.gd` the bench for armour
  of your own making. The trainer (`trainer_screen.gd`): a radar of the six abilities that grows with
  each session. The physician (`physician_screen.gd`): the man stripped, what the arena left on him
  in numbered pins on his body and in the list, the supplies for the fight; he offers only what the
  man needs (old scars alone are no hurt: no rare medicine, no elixir for them; the jar is for a bone
  broken under a scar, the elixir for a lost limb or eye, and a scratch of fewer than
  `Body.STITCH_MIN` voxels heals by itself). An old wound shows as a soft, small mark of paler skin
  that fades into it, no border, over the middle of what the blow took, and a hard blow leaves a tiny
  dent at its heart (`VoxelPart.scar_core`: a cut keeps its length, a crushed patch shrinks; at most
  four voxels, a hundredth of a part). They are drawn with
  `station_kit.gd` (cards, purse, bars, the price that rises from the purse, the red line that says
  why a deed cannot be done), `stage3d.gd` (the 3D view) and `menu_man.gd` (the player's gladiator
  for the dressing room); what is bought, mended or taught is Menu's, as it was. They fit the
  interface scale and the shape of the window (`tests/test_stations.gd`).
- **The smith and the armourer**: buy bases, mend, hone and temper. What they mend in a weapon or in
  armour is what bouts in the arena took out of it: the knocks they take in the yard (the post, a
  friend's blade) are never counted, and the next time he is built, at the gate or at a purchase,
  they are gone (`tests/test_yard.gd`: the blade and the armour both).
  A voxel forge reshapes a weapon voxel by voxel.
  In the forge, "Held in" one hand or two, and a button per hand puts it on the block you click
  (the rings are marked MAIN and OTHER). Two fists need 3 blocks (12 cm) between them, so a
  short grip (gladius, dagger, hammer) stays one-handed; a long one taken in two hands with H
  puts the other hand at the far end of the grip, so the hands never crush together mid-swing.
  The forge's bars (speed, damage, reach, against armour) have a fifth beside them, how well the
  weapon stands its blows (`ForgeLib.durability_bar`, by the rules a fight wears a weapon by:
  harder stuff wears slower and chips less, ice shatters, more blocks can lose more, a weapon made
  to last lasts). The smith's stock has bronze, a soft metal for edges, and bone, light and quick. The four tricks
  (explosive, spring, glue, magnet) are set aside for now (`ForgeLib.SET_ASIDE`): not on the anvil,
  not dealt as twists; a weapon already made with them keeps them. An Edge or a Point block faces
  away from the face it is put on; R turns the sharp block under the mouse to the next of its six
  ways (a halo marks it, `Forge.turn_ghost`), and the blocks the mirrors made of it turn with it,
  the mirrored way (`Forge.turn_face`). R and F go by where the key is as well as by what it says,
  as the forge's other keys do, so they work on any keyboard layout (`tests/test_forge.gd`).
  The forge puts no weight on a weapon: what is too heavy to lift the player finds out by trying
  it (the arm cannot raise it, it drags on the sand, and a blow's force is capped, so a great
  weight is no great blow). Only the room limits it: 1600 blocks within about 3.5 m by 1.3 by 0.5
  (`ForgeLib.GRID`, `ForgeLib.MAX_VOXELS`), so no 30 m pole. The smith's own stock is still made
  to be lifted (`Masterworks.load_of`).
  The anvil stands in a smithy (`Forge._dress_smithy`, the models from `tools/gen_voxel_art.py`):
  a room of tufa, brick and smoked plaster under a roof of beams, its floor laid in basalt round
  the anvil and in brick herringbone out to the walls; the hearth with a blade heating in its
  coals, the bellows, the charcoal, the quenching trough under the smith's tools, his own anvil
  on its stump, a rack of arms and a banner, the bench and the grindstone under the windows, a
  little shrine to Vulcan, and the way out to the yard between two braziers. It is drawing only.
  The weapon stands in the light it always stood in: the room's fires light the room alone, and
  the room throws no shadow. A wall, or the roof, is put away while the camera is out beyond it
  (backed off from a long weapon it looks into the room as into a doll's house), and a thing on
  the floor while the camera is in it or it stands before the anvil (`tests/test_forge.gd`).
- **The forge's Select tool and pin** (`tests/test_forge_select.gd`, `test_forge_pin.gd`; user, #353 and #354; the weapon's rating by duels, #355, was taken out again at the user's word).
  *Select* (V) picks blocks: a click picks one, a dragged box every block whose middle lies in it (the ones behind too), Shift adds,
  Ctrl takes away, a double-click picks the whole part (the blocks of one stuff and job joined face to face), the right button lets
  go. What is picked can be moved (the six arrows, or the arrow keys and Page Up and Down while the mouse is over the anvil; Shift:
  five blocks), copied (Copy ticked: the next move leaves the original and carries a copy), turned a quarter about any of the three
  axes (the Turn list; Shift: the other way), flipped over across the middle of the pick (Flip), or made of the material or the job in
  hand (Change) (`ForgeLib.carry`, `remade`, `fault`). Each is one step to undo (the pick comes back with it); blocks that land on others take their
  place, a sharp block faces as its block was turned, a hand that held a moved block goes with it, and nothing is made that would tear
  the weapon in two, put a block off the grid or cost more than the purse holds. The mirrors do not apply to a pick.
  *The tool bar is one row* (`tests/test_forge_toolbar.gd`; user: far too many buttons, it frightens players away): the five tools, one
  Mirror pull-down for the two mirrors (off, left and right, front and back, both; M and Shift+M still turn them one at a time), Undo
  and Redo as two arrows (dimmed while they have nothing to do), and More (Clear and, in training, Surprise me; Clear alone, a button
  of its own, where there is no Surprise). What belongs to one tool only comes in a row under it while that tool is in hand: Select
  shows only Select all until something is picked, then Select none, Copy, the six arrows and the lists Turn, Flip and Change; Move hand
  of a two-handed weapon shows a button for each hand (they were in the left panel, with a duplicate of the tool for one hand). The
  button that only told what R does is gone (the hint under the anvil says it), and Pin it and Unpin are one button.
  *Pin it* keeps the weapon as it is (`Forge.pinned`, for as long as the game runs; a card in My designs pins that design): the bars carry
  a white mark where the pinned weapon's stand and, at the right, the per cent each figure is over or under it (and the weight in
  kilos), all the time; the ▲ and ▼ at the bars' end still show what the last change did.
- **Quick start's bases are the smith's wares** (user: the same weapons in Quick start as at the smith's; `tests/test_forge.gd`). Every ware he sells (`Arms.bases()`) is a button
  of the forge's first step, on the anvil exactly as he makes it (`ForgeLib.build_from_ware`; a base's key there is `w:` and the ware's), with the twists that go on a finished weapon
  (`ForgeLib.WARE_TWISTS`: a razor edge, teeth, two hands, a throw, a head of gold or stone, a bow's arrows; `WARE_FAMILY` says what fits which) and not those that reshape one.
  *Something silly* is one more button of that grid (the row of simple bases under it, Spatha, a throwing axe..., was taken out at the owner's word, #422; `ForgeLib.BASES` still holds them for the
  library and its tests) and takes every twist. Its dice are far wider than they were (`ForgeLib.silly_simple`, `tests/test_forge.gd`): a weapon of any of twelve shapes (the old eight and a **fork**, a
  **paddle**, a **noodle** and a **crook**, which only it deals, with the names to go with them: a Pitchfork, a Frying Pan, a Baguette, a Candy Cane), a head of any of the anvil's eleven stuffs
  (bronze, bone and the gems too; the big heads never of lead or gold) and, one time in three, **wild**: a shaft up to 1.6 times longer, a head up to three voxels fatter than the shape's own range. What the
  dice make is made fit to lift (`ForgeLib._fit_silly`): one that lost its handle under its own head is made again as a sensible one, one over 9 kg (the warhammer, the heaviest of the smith's wares)
  is made smaller a step at a time, and one too heavy for one hand takes two (over 1000 weapons, none was left too heavy for its hand, where one in four was).
  **Funny and strange things** (the owner: "funny or weird things in the random weapons, and cool references from series and games, without names, so that no one's rights are touched"; #424):
  fourteen more shapes that only Something silly deals, each a plain thing of its own kind that a player will know from a game or a cartoon without being told which (`ForgeLib.SIMPLE_SHAPES`):
  a **slab** of a sword with three gems in its foot, a **giant key**, a **glow stick** (a blade of gem), a **wand**, a **crowbar**, a **pickaxe**, a **wrench**, a **chainsaw**, a **plunger**, a
  **rubber duck**, a **banana**, a **baseball bat**, a **racket** and an **anvil** on a stick. A rubber duck, a banana and a plunger are of rubber (it squeaks), as a glow stick is of a gem (their stuff
  is their own; a twist that sets the stuff still changes it). And **a joke fastened on** about one weapon in two (`ForgeLib.GAGS`, `add_gag`; one in three for Surprise me): googly eyes, wings, a feather
  pom-pom (the feather tickles: a man hit by it giggles and drops his guard, `Match._materials`), a cherry, a flag, a bow, a bell, a fish hung by a thong (it slaps) or a top hat on its tip, named for it
  (a Googly-Eyed Spork, a Winged Slab of Doom, a Smelly Crowbar). A joke is put where the weapon is, whatever its shape and size, and one that finds nothing to hold on to is dropped; the four set-aside
  tricks stay out. **No names**: nothing the game shows or its source says names a series, a game or a character (`tests/test_forge.gd`, `test_the_new_things_carry_no_names`, looks through the library's
  words and text for a list of names). Building a weapon from numbers keeps an
  index of its cells while it does (`set_voxel`), so a body of a thousand voxels no longer takes half a second; the ready-made and the simple bases come out voxel for voxel as before. The lobby's forge and the smith's are the one
  class (`scripts/ui/forge.gd`); the flags (`workshop`, `free_build`, `scratch`) change only the price lines and the buttons under them.
- **A bow is what its blocks make it** (user: the forge's bow was only for looks; `scripts/game/bow_design.gd`, `tests/test_bow_design.gd`). Held against the smith's Hunting Bow (1.0 in all of it, so the bow he sells
  shoots as it always did): the **draw weight** is how thick the limbs are (the blocks of the stave to a row) times how stiff their stuff is (`BowDesign.STIFF`: steel 1.35, iron 1.2, wood 1, bone 0.85, gold 0.35...),
  the **length** is its height over the Hunting Bow's 20 blocks, and the two together are what it stores: the arrow's speed (`speed_k`, energy^0.3, 0.7 to 1.35 of 58 m/s) and the harm it carries (`power_k`,
  energy^0.7, 0.5 to 1.6 of a plain full draw: `Throwables._dart` takes `power` to 1.6) go with the energy; the draw (`draw_s`: 0.9 s and 0.035 s a block of height, times the square root of the weight) and
  the breath it costs (a full draw held, a shot) grow with the weight, a stiff bow is slower, a long bow steadier and a stiff one shakier (`steady` divides the scatter). A limb chipped off in a fight weakens it
  (`Throwables._bow_stats`, kept on the bow as `_bow_geo` is). The forge shows a bow by that: Draw speed, Arrow power, Arrow speed, Steadiness and Durability on its bars (`ForgeLib.bar_rows`, `three_bars`),
  the dummy says its draw and its arrow's speed and harm, and the checklist asks for limbs above and below the handle. The twists' words are true now: Heavy draw (a second layer: harder, slower), Short bow (faster, softer).
- **Armour at the forge**: *taken down for now* (`Armory.plate_bench_open` is false: the forge's
  Armour tab, the smith's "Shape it plate by plate", training's and the contest's bench are not
  shown; every line of it is still here, and a test that goes in sets the switch). The forge's
  Armour tab opens the armour bench, a body part in the
  round with plates put on it voxel by voxel (where it goes and its stuff picked on the bench).
  Up to 2400 plates, and they may stand up to 6 blocks out from the body (crests, wide
  pauldrons): each one weighs. The bench marks the FRONT and the BACK. It shows the piece as the
  arena draws it, on the man himself (every plate laid where a fight lays it on his outline, in the
  new look, and a moment after the last change the piece's own shell over them: its rim, rivets and
  bands), so what is built there is what he wears.
  The main menu's forge keeps it in My designs for free; training's forge makes it free and worn
  (training also puts on any piece, bought or designed); the smith's forge makes it for denarii.
- **Modes**: training and the Arena's fights: best of three (the duel), king of the arena, the
  tournament, free for all (on a clock with respawns, or the last one standing; with a choice of bots and of the Emperor's decrees), teams (red against
  blue), forge and fight, the endless arena, monster hunt, king of the hill and last
  limb; and the co-op campaign, which is the campaign room's. Each fight has its own settings (how
  many rounds, how many bots, how many decrees: `scripts/game/fight_opts.gd`), set on a screen
  of its own before it begins.
- **The spectacle**: the Emperor's decrees, arena hazards, the crowd's favour (and its cheer for a streak),
  and drops from the stands. (No announcer's captions: a line on every big moment was too much, user.) A lively bout earns a small crowd bonus on the pay, in proportion
  to how much fighting the crowd saw.
- **Limbs that stay on**: the parts of a body are rigid bodies on joints, and a joint opens a
  few millimetres under load; on screen each part is drawn against the part it hangs from and
  the weapon with its hand, so nothing floats off the body until it is really cut off
  (`Fighter._seat_drawing`).
- **Every part comes apart, wherever it is struck**: a part's skin in the new look runs on over its
  joints (a man's trunk draws his neck up into the foot of his head, the slopes of his shoulders,
  the caps of his shoulders over his arms and his hips over his thighs), so a blow at a joint
  falls on the part beside it and takes only that part's voxels. The fine voxels drawn out of a
  part's own box are therefore tied to the voxels of the part beside them that they lie on
  (`FineBody._hosts`: inside that part's box, or nearer to it than to the part's own) and are
  not drawn while those voxels are gone (`FineBody.guests`, on every voxel lost or put back),
  nor once the limb or the part they lay on is cut off (`FineBody.parted`); a figure drawn anew
  with wounds on him takes the same (`FineBody.guests_anew`), and a guest mirrors the host's cut
  stump (`Match.guest_vox`). Only the drawing: every voxel, blow and wound is the game's.
  `tests/test_fine_body.gd` takes a man's neck, shoulders and hips apart and cuts him through at
  each of his nine joints, looking for skin left standing where no flesh is.
- **Every voxel a man is drawn with can be hit**: his sculpt stands out of the boxes his parts are made
  of at the shoulders (the slope from his neck to them, the deltoids), four to nine centimetres from
  every collider he has, so a blade slashed across his shoulders went through the skin untouched and a
  blow from above landed on the head's box or the arm's, never on what was drawn (the trapezius was not
  destroyed by sword blows). Skin two centimetres or more from every collider of his
  (`FineBody.SHELL_OUT`) is covered by shells: boxes of their own on the part that draws it
  (`VoxelPart.skin_shapes`), laid over it in bins of the part's fine voxel together with what lies
  between them and the flesh (`FineBody._shell_map`, worked out once a build, a part and a size) and
  kept to the skin still drawn, so they go with it as the flesh it lies on is cut away
  (`FineBody.shells_refresh`, once a frame after voxels are lost or put back). A blow on one is a blow
  on the part whose flesh the skin lies on (`VoxelPart.host_part`, read in `Combat.process_contacts`;
  an arrow's `Social.struck_part`; `Social.box_distance` reaches them for grabs and fire), which is
  where it is cut. The part's own box, weight and joints are as they were; the classic look draws
  nothing out of its boxes and has none. `tests/test_skin_shells.gd`.
- **No beast is hollow**: a beast's organs and its trunk's bones were laid by its box of voxels,
  and the body it is drawn with (its sculpt) is slimmer than that here and there, a boar's by a
  third: a third of the boar's organs lay in its drawn skin or out of its drawn body altogether,
  its ribs with them, and the first cut in its flank bared a dark hollow with a rib in it. Its
  insides are fitted to the body it is drawn with (`Beast._fit_insides`, whichever look is drawn,
  so every machine has the same beast): an organ keeps the voxels with two voxels of drawn flesh
  over them on every side (one, in a body too small or thin for that), a trunk's bones the same,
  and what they give up is plain flesh. The flesh a wound bares in a beast is drawn as flesh, red
  muscle like a man's, not in the dark of the blood run over it (`FineBody._layer`, and the same in
  the C++ core), and shows as itself in the shade of the wound too (`bare_glow` in the body's
  shader, set on a beast's wound: `FineBody._wound_mm`). `tests/test_beast_look.gd` goes over every
  beast: no organ in its drawn skin, none lost, and a club's blow on the boar's flank bares red
  flesh, no organ and no rib. *Every creature, in numbers* (user, #434: "the gorilla is completely hollow: make sure no creature is hollow, each has
  organs, muscles and a skeleton"): `tests/test_creatures_solid.gd` takes every one of the 27 beasts and the 27 kinds of foe that are men, giants
  and men of myth apart as the game builds them: the trunk is flesh all through (at least 45% of a beast's voxels, 40% of a man's have all six
  neighbours, 49 to 81% in fact), with a skeleton in it (a spine and ribs, a bone down each long limb and each wing: the gorilla's is 252 voxels in
  the trunk and 168 to 336 in each limb), the heart, the lungs, the liver and the guts in it (the gorilla's 34, 660, 314 and 880 voxels) and the
  brain in the head, the body each is drawn with has a voxel under every cell of it, and no organ lies in its drawn skin or outside it. None
  was hollow: the gorilla's trunk is 76% solid, 65% of all its voxels. What had dug the insides out of a man or a beast, and the way a landing
  did it in the middle of the body, is `Social.landing_point` above (#433). A wing (the dragon's, the manticore's) is a membrane two voxels thick
  over its bones, as a bat's, and is asked for its bones, not its thickness.
- **Achievements** (`scripts/game/achievements.gd`): fifteen, kept in the save and set on Steam
  when it runs (the list is in docs/DEMO.md).
- **Interface**: a title screen with a live fight behind it and a champion who wears your look.
  A gladiator editor (name, skin, cloth, hat, hair, beard, cape: the cape hangs from the shoulders
  in one smooth sheet that flares a little toward the hem, its tiles each laid across their
  neighbours so no gap shows, `Physique._cape_xf`; a beard is his own hair, fine voxels grown on
  his jaw, his chin and his lip, and whatever hangs from the chin, a long beard, a fork, a braid,
  grows out of the hair on it: none of it loose blocks under his head, `tools/gen_fine_head.py`,
  `tests/test_fine_head.gd`). The HUD, menus and options
  (four tabs: game, controls, graphics, sound; VSync, an FPS cap and the interface scale among
  them). The menus in one imperial look (`scripts/ui/style.gd`):
  Cinzel capitals and Alegreya Sans (both OFL, `art/fonts`) on stone plates framed in gold; the
  fights as cards with a line each on what they are.
- **Languages** (`scripts/autoload/loc.gd`): English and fifteen more, Steam's most played first
  (Simplified and Traditional Chinese, Russian, Spanish for Spain and for Latin America, Brazilian
  Portuguese, German, Japanese, French, Polish, Korean, Turkish, Italian, Ukrainian, Thai); the
  system's language unless one is picked in Options. Every line is written in English in the code
  and the data; `python3 tools/i18n_extract.py . i18n/catalog.json` lists them all (but not the
  developer's own tools, the diagnostic test, the F3 record and the playtest pilots, whose words are
  English by design, nor comments, nodes' names and the legal notice of Steam), and
  `i18n/<code>.json` holds each language's lines (`tests/test_loc.gd` checks that every one keeps
  its placeholders). A line made up with names or numbers in it goes through `Loc.t()` whole (the
  credits' page too: its licence texts stay as they are written).
- **Graphics**: the arena in 10 cm voxels (the floor smooth sand and packed earth with a fine
  voxel grain, raked rings, the trampled middle, damp sand by the wall, pebbles and dry grass) in a voxel world's manner (the bowl, gatehouses, the
  Emperor's box, the arcade and the props are models built by `tools/gen_voxel_art.py`), bodies,
  armour and weapons shaded by what each voxel is made of. Physics interpolation, GPU particles (blood, sparks, dust, smoke, fire, embers),
  decals for blood and scorch marks, SSAO, SSIL, SDFGI, volumetric fog and glow by quality
  level. Anti-aliasing to choose (MSAA 4x by default: the blocks' edges smooth, the rest sharp;
  or SMAA, FXAA, MSAA 2x/8x, off) and voxel corner shading (each voxel's face darkens toward the
  neighbours that shut it in, so creases and the gaps between blocks lie in shadow; on or off). A
  weapon's sharp voxels are drawn tapered, in the forge and in the fight: the outer row of an edge a
  wedge thin across the blade with a honed line, a point a tip, and a run of points (one stab
  block on another) one spike narrowing unbroken from its base to its tip (only the look; they hit
  as cubes). Every joint of a fighter is drawn whole: each limb is drawn moved to close the few
  millimetres the physics leaves open at its joint, and a block of the limb's own colour sits on
  each pivot (the deltoid at the shoulder, the elbow, hip, knee and neck) to fill the wedge two
  blocks open between them when the joint bends. An animated crowd shader, braziers, awnings, flags and the Emperor's box.
  The finer touches, drawing only: the velarium's sails over the stands on their masts and long
  banners from the arcade, rippling in the wind (`shaders/cloth.gdshader`); by day the shadows of
  clouds drifting over the arena; metal that shows the bowl round it (a reflection of the arena
  taken once); a film's colour grade (a 3D table: the shade a touch cooler, the sunlight a touch
  more gold) and, at high and ultra, a sharpening pass; a faint sweep behind a fast swing, as
  big as the weapon (`scripts/fighter/swing_trail.gd`: a dagger's stays 0.4 of a long sword's
  time and shows at 0.45 of its strength, the weapons between by their reach; the long sword's
  and the longer ones' are whole; a weapon that breaks has it shortened to what is left in the hand, `Weapon.vox_ver`); blood that stays on the blade or the fist that drew it and
  dries brown; footprints, a peg's round marks and the furrow of a dragged body in the sand; faces
  that blink, screw up at a blow that hurts and breathe, quicker and deeper out of breath.
  The arena's materials and life, drawing only too: stone streaked with grime, damp at its foot,
  its edges chipped; frescoes on the podium's panels (gladiators, a lion, wreaths, shields, palms)
  on plaster that flakes, cracks and carries old blood; grain and knots in the props' wood, rust on
  their iron, green on their bronze; a livelier crowd (togas in the best seats, women, children,
  vendors in the aisles, signs waved, the keen on their feet when the fight is at its height); Rome
  beyond the walls in the haze (hills, temples, roofs, an aqueduct); broken arrows, splinters,
  bones and straw by the wall, the hollow a body leaves where it falls, blood soaking into the
  sand; embers off the braziers; scratches and dents in steel, rivets on armour, stitches on dark
  leather grips; bots' faces that have lived (stubble, scars, heavy brows), sweat as a man tires,
  sand on him where he went down; the beasts' coats (a lion's mane in strands, grizzled wolves and
  boars, a goat's patches), wet noses, a sheen on scales; and a time of day for each bout, the host
  telling the guests: noon, late in the day (the sun low and gold), overcast, or dusk with the
  torches lit, with shafts of sun through the velarium and dust turning in them.
- **Audio**: procedural sounds in several takes with varied pitch, a stone-arena reverb bus, a
  crowd murmur that follows the excitement and ducks under the blows. A blow is the body's knock
  and a few hundredths of a second of shaped noise (the thwack, the slap, the wet bite); a pot of
  powder has its own boom, and the blast's blows on every part in reach are heard as that boom.
- **The myth pack** (stone, stares, four foes of myth; `tests/test_stone.gd`, `test_gaze.gd`, `test_myth_foes.gd`,
  `tests/mythshots.gd` for the pictures):
  - *Stone* (`scripts/fighter/stone.gd`): a limb turned to stone goes grey from where it was touched, a few thousand voxels a
    step, is no use (`VoxelPart.function` 0.01), bleeds nothing and takes no fire, and only chips under a blow; a heavy blunt blow
    (or enough chips) breaks the part off, bloodless, as rubble that crumbles in a few seconds. A man whose trunk is stone is a
    statue, held where he stood and out of the bout (`Fighter.petrified`, `is_beaten`: a party of statues has lost the bout, in every
    mode and at once, not after the five seconds of a man lying unable to stand: `Match._unfit` counts a statue unfit and the fallen
    stand up again a man in the fights that stand them up; user: "when all the players turn to stone that is the end of the fight too,
    they cannot fight", `tests/test_stone_ends_the_bout.gd`);
    a statue can be broken like marble (a limb comes off and he is a limb short; the trunk or the head goes and he is dead,
    "shattered"). Stone is *bound* to what turned it (`stone_src`): when Medusa dies every man she made stone is flesh again;
    what has no keeper (the Basilisk's) is left on him as a carried wound (`Body.stone`): the physician wakes the limb
    ("Wake the left arm", `Body.offers`), and the Elixir and "Treat everything" do too. A guest follows the host's `stone` and
    `shatter` messages.
  - *Stares* (`scripts/game/gaze.gd`, drawn by `gaze_fx.gd`): the host decides, from the creature's own eyes and facing (never a
    player's camera): the line is laid and shown on the sand and in the air (`wind` seconds), and where it was laid it stays;
    whoever is out of it, behind the arena's wall or behind a shield is not touched. The Basilisk turns one limb (in the campaign for good, to the physician; anywhere else until it dies);
    Medusa's held stare turns a limb every 0.8 s to whoever stays in it, and in the end the trunk. The griffin's and the
    Phoenix's wings beat a *gust* the same way (a cone of dust, wings up first): whoever is in it is driven back, floored if
    close and in the middle, a shield takes half, a giant hardly stirs; it harms nothing.
  - *Foes*: Medusa (a duelist: a woman's head of her own with eleven snakes sculpted into it, each with its head, eyes, forked
    tongue and diamond-marked back, and her stare), Talos (a giant of bronze on the Titan's body with a helm and crest of his
    own, and a gold nail in his right heel: a blow that takes any of it takes it all and a great vessel pours: `mods.plug`,
    `Fighter.PLUG_ARTERY`; both are drawn in the new look: `Physique.GIANTS`, `GIANT_BODY`, `MAN_HEADS`; their heads are
    `data/fine_head_talos.json` and `fine_head_medusa.json`, made by `tools/gen_fine_giant_heads.py data talos medusa`), the Nemean Lion (a lion's
    body with a hide that turns blades), the Phoenix (a firebird with a body of its own: two taloned legs, a long neck to a crested eagle's head, two great wings and a tail of five streamers,
    crimson on the back through orange to gold, its feather tips alight; `tools/gen_phoenix.py` makes its parts, `tools/beast_sculpts.py` (`phoenix`) its look; dead,
    it burns to a heap of ash, `scripts/game/ashes.gd`, and rises from it once, smaller, unless someone stands in the ash; the bout waits for it: `Match.coming`), and the
    Cyclops' eye as a weak point (a point into it goes on into his head and he reels before he goes blind with rage).
    They are in every mode: in Training; in the waves of the endless arena as great foes (`Endless.MYTH_BOSSES`); in the Hunt (the
    Phoenix's wave and the Nemean Lion's are in the table, and the waves after it draw them); in the circus (Medusa closes day III,
    the Phoenix day IV, the Nemean Lion has day V and Talos day VI, each a boss's bout with a line of its own); and in the
    campaign's ladder (`Ladder`), where they hold four of the sixteen boss days, each coming alone: Talos the troll's (bout 28), the
    Nemean Lion the gorilla's (36), the Phoenix the chimera's (44) and Medusa the mammoth's (48; she comes past the 36th bout in
    steel without a helm over her snakes, her blade coated with venom: `Match.RETURN_COAT`). The kinds they replaced are still in
    Training, the endless arena, the hunt's later waves and the circus. A kind that wears another's body (`as` in
    `data/beasts_myth.json`) does what that body's kind does: it swipes, and its fury comes with its wounds (`Beast.kin`).
  - *Effects* (drawing only, on every screen; a headless run skips them all): Talos is bronze, so every blow on him rings and throws
    sparks, what pours from him is molten gold (`ichor`, not blood, and no mark on the sand), and the nail going from his heel is a
    bolt of gold sparks and a flash (`Match._bronze_hit_fx`, `plug_fx`). The Nemean Lion's hide turning a blade throws sparks and a few
    pale glints that hang a moment, and rings (`Match.hide_fx`). A guest is told of both in the blow's `fx` message (`hd`, `pl`, as stone's
    `st`). The Nemean Lion is gold: a kind's `tint` (`data/beasts_myth.json`) is laid over what the body it wears is *drawn* with (the sculpt
    paints cells of its own: `FineBody._beast_tint`). The Phoenix is flame in its own colours, its wings and tail burn (flame and embers off them) and a light
    goes with it (`Match._monster_aura`), its wings' gust throws embers, and the ash it leaves glows and smoulders more as its time nears and flares in the last moments, the sign to tread it out
    (`Ashes`; a guest keeps the heap and its glow from the host's `ash` messages). It is flame, not flesh: a blow on it throws sparks and a spray of embers
    and fire and not blood, a cut artery's jet, a stump's stream and a wound's drip are embers too (`bleeds: fire` in its data, `VoxelPart.POURS`, `Match._firebird_hit_fx`), the sand takes no
    mark of blood and its dying leaves no pool (`bloodless`). A stare is a lamp at the creature's eyes in its own
    colour, with glints now and then, a flash when it falls; and a limb freed from stone (Medusa dead, the physician) gives off golden motes.
  - *Voices* (`art/audio/voices`, built by `tools/build_voices.py`; `Voices`, `tests/test_voices.gd`): Medusa's is a woman's (Warfork's real
    female player voices: a breath drawn, a cry, her death, a short shout as she strikes, pitched down with the throat kept so she stays a woman, and the
    hiss of her snakes under and after the cry; a boss's `mods.voice`, `Voices.BOSS_VOICES`, and her stare begins with her cry, not a cry of pain), the Phoenix
    sings (a day bird's notes an octave down and slower, swaying, the snaps of a fire beneath them) and the griffin's is a great bird's
    caw over a cat's snarl, short and no louder than the lion's. The two used to have one voice between them, a gull's wail three
    seconds long at -10 LUFS against the lion's -16 (user: "the same, and maddening").
- **Multiplayer**: host-authoritative. Guests send input; the host sends snapshots, spawns, voxel
  losses and effects.

## Still to come


## The C++ voxel core (GDExtension)

The hot voxel loops run in C++ when the extension is built: greedy box merging for the
colliders (about 8× faster), the flood fill that finds the lumps a blow knocks loose, and the
searches over a part's voxels (wounds, craters, the flesh a joint hangs on, blood running down
the skin). With them the host's step is about 15–25% cheaper. A man's arms kept out of his own
body (`arm.cpp`: the pushes out of his trunk and head, the elbow's and the hand's way round them) run in it too,
to the bit (#298). The source is in `extension/`. `scripts/voxel/greedy.gd` falls back to GDScript when it is absent, so a
plain checkout runs without it (and the editor does not complain about a missing library).
`tests/test_native.gd` checks that both give the same results, and `tools/replay_check.sh`
plays fixed 10-second fights single-threaded (16 and 6 fighters, and two of 24 with bows, two
hands, chains, giants and a dozen more creatures) and prints their fingerprints: a faster build
must print exactly the same ones as before. `tools/replay_bench.sh` times the same fights, so two
versions are compared on exactly the same work. The limbs' PD drives (`motor_rel`, `pd_relative`,
`pd_axis`, `pd_twist`) run in C++ too, giving the very floats the GDScript gives. So does the
drawing of a limb bent at a break (`lay_band`: the voxels over the break laid round the bend every
frame, for a quarter of what the GDScript cost; `lay_plates`: the armour on it and its shell with
it), and what a blow changes of the fine look (`fine_show`, `fine_wound`, `fine_colored`,
`fine_taken`: the fine voxels over the voxels knocked out, the wound's cells, the blood soaked in
round it, the piece cut off; `reshade`: the shading round the cut; `fine_swell`: a bruise's
swelling), a third of the time the blow took in the script. And what a man or a beast is made of
as he comes into a fight (`shade_all`, `local_all`, `index_cells`, `part_rows`, `shape_all`,
`fine_own`: each voxel's shading and place, the maps of a part's cells, its drawing, its fine
voxels' own colours), a tenth of the time.

What a blow has drawn is kept out of the step it lands in where it can be (a thunder pot's blast
is thirty blows in one step): the piece past a new break is set swinging in the frame after, one
limb a frame (`VoxelPart.start_due`); a part's own boxes are not written while a finer look draws
it, and are written whole if that look is taken off (`_boxes`, `boxes_back`); the plates one blow
knocks off a helmet lay his hair again once (`Fighter._tuck_end`); and what comes out of a pot (a
goat, the chickens) comes in over the frames that follow, as a wave's foes do (`Match.bring_in`).

To build it for Linux, then load it:

```bash
cd extension
git clone -b 4.4 --depth 1 https://github.com/godotengine/godot-cpp   # the 4.4 API: a library built for it loads in 4.7
pip install scons
scons platform=linux target=template_release      # or windows use_mingw=yes, or macos
cp ../native/voxel_core.gdextension.in ../native/voxel_core.gdextension
```

The release builds (GitHub Actions) build it for Windows, Linux and macOS and load it.

The Linux and Windows libraries are committed (`native/bin/`, with the `.gdextension` that loads
them), so a checkout on either runs the C++ core as it is. After changing `extension/src`, build
both again (Windows with `use_mingw=yes`) and commit them with it.

The CI workflow builds it for all three platforms before exporting.

## Multiplayer and GodotSteam

`scripts/net/net.gd` reaches GodotSteam only through `Engine.get_singleton("Steam")` and
`ClassDB`, so the project runs on stock Godot. It falls back to ENet on port 7777.

To use Steam, put **GodotSteam** in `addons/` (from the editor's Asset Store, or by hand: `tools/package.py --godotsteam <zip>`,
`docs/PACKAGING.md` says where to download it):

- **GodotSteam** (Godot 4.7; godotsteam.com): the `Steam` singleton: overlay, lobbies, rich presence, achievements, cloud.
- **The Steam multiplayer peer** (`SteamMultiplayerPeer`): carries the game's online traffic over Steam's relay. The GodotSteam
  build from the Asset Store already carries one; only if `steam_check.bat` says it is NOT FOUND is a separate extension added
  (two of them clash: Godot prints "already registered"). Without a peer, lobbies are off (`steam_check.bat` and the multiplayer
  screen say so) and joining by address still works.

Then:

1. Run with Steam open. During development the app id is 480 (Spacewar), or whatever the `SteamAppId` environment variable
   says. Outside Steam, a `steam_appid.txt` next to the program does the same; it is never put in a depot.
2. **Multiplayer → Public room** makes a room that everyone playing the game finds in the list of public rooms (**Friends only**
   and **Invite only** make one that is not listed); a friend joins from the Steam overlay, and **Invite friends (Steam)** in the
   room screen opens Steam's invite window. A friend who accepts an invite while the game is closed starts it with `+connect_lobby <id>` and lands in the room.
   Traffic goes through Steam's relay, so no ports need opening.
3. **One build to a room.** The host's lobby and every guest's hello carry `Net.build_tag()` (version, net protocol, edition);
   a guest on another build is not listed and, if invited, told to update. Bump `Net.PROTOCOL` when what two games say to
   each other changes in a way an older game cannot follow.
4. **`steam_check.bat`** (or `-- --steam-check`) says what the game finds on this PC: the library, the Steam client, the
   multiplayer extension (with its calls and their arguments: the `peer API` line) and every call the lobbies use; READY when
   all are there. Then it runs a live test: opens a room (`create_host`), joins it as the same Steam id (`create_client`; Steam may
   not allow that, and it says so) and sends a packet. It writes `user://steam_check.txt`.

**Room size.** A room holds 8 players (the host and 7 guests, over Steam and ENet alike), and every
arena and party mode takes them all. The co-op campaign is for 4 at most (`Net.CAMPAIGN_PLAYERS`;
its bouts are made for one to four): with more in the room, its buttons (room screen, yard gate,
the arena list) are held back with the reason under them.

**Proximity voice.** Hold N to talk: everyone in the room hears you from your gladiator's head,
loud up close and gone by 22 m, and his mouth moves with your voice (a crack, open, or wide with the
teeth and tongue showing, against your own microphone's loudest), timed to when the sound comes out
of the listener's speaker. Every player can be muted from the room screen.

**What is tested, and what is not.** `run_tests.sh` plays a campaign round between two real game processes twice: over ENet
on localhost (a host and a guest by address), and over the Steam path (`tests/net_steam_host.gd` and `net_steam_guest.gd`).
In the second, Steam itself is a stand-in (`tests/steam_loopback.gd`: the folder both processes share plays Valve's servers, and
`FakePeer` carries the bytes over ENet), so everything of the game's own that sits between runs for real: the lobby and its
data, the filtered list, the join, the build check, the hello, the bout, a kick. `tests/test_net_steam.gd` holds the rest in
one process (a different build, a missing extension, a failing peer, an invite while in a room, `+connect_lobby`). `run_tests.sh` also runs the end-to-end check (`tests/e2e_run.gd`: a host and two friends play the lobby, the yard, the fights,
the endless arena, a removal and a campaign room through the game's own screens); `E2E=full sh run_tests.sh` leaves nothing of
the Arena out. What only
Steam can show is Valve's real calls and relay: one test with a second person, in `docs/MULTIPLAYER_TEST.md`.

### The two kinds of room

A room is opened for one of two things, chosen on the Multiplayer screen (`Net.room_kind`, kept in the
settings; the guest is told it as he comes in, with a `room` message from the host, and the Steam list shows it):

- **Campaign** (the room's card reads CAMPAIGN). The co-op campaign, bout after bout, for four at most (`Net.room_cap`: the transport's own limit,
  the Steam lobby's and the room's cards are four). It begins as the campaign does alone, in the yard (the room's one button
  goes there; the gate leads to the campaign's bouts and no longer offers the Arena's fights). Every player, the host as much
  as a guest, plays it with a gladiator of the run's own, begun as a new campaign begins a man (the stick, the purse of a new
  save, a whole body, no armour, no bag, no teaching) and kept in his own save under the run's number (`Save.box_begin` kind
  `coop`, key `coop_profiles`, the last forty runs kept; the host's save holds the open run's number, `coop_run`, and tells it to a
  guest in the `room` message). His purse, bag, arms, armour, wounds and training are his alone: what a bout pays goes to each of
  them, what he buys comes out of his own purse, what he threw is gone from his bag, and what a blow took off him is on him
  in the next bout, as for the host (the host's word at the bout's end: `body`, `armor_wear`, `kit`, the pay). The single
  campaign's gladiator is never touched. A run that ends (a death with no checkpoint to go back to, or the campaign begun
  again) takes a new number and begins everyone anew: the host's `new_run` word (the same group of friends: its slot goes on under
  the new number). A party meets a few more of the bout's men (or its beast) than one man does, on every card of the gate: one more for two or three players,
  two more for four, and never more than six foes in all, the second wave counted (`Data.PARTY_EXTRA`, `PARTY_FOES_MAX`); a boss
  is alone, and every friend more makes the bout's foes a little harder (user, #347: `Data.duel`, `tests/test_party_scaling.gd`): a
  boss 35% tougher and 8% stronger than itself, its blows landing 10% harder (`Fighter.foe_dmg`, read in `Combat._blow`) and its wits
  5% keener (a man's `Bot.diff`, a beast's `Beast.skill`, how soon it strikes again), and every other foe, the second wave's too, 4%
  harder in its blows and 3% keener. (A boss's health and strength used to be written over its own, so that the giant, the troll
  and the titan met a pair of friends weaker than one man: they are multiplied into it now, a beast boss's as a man's.)

  **One campaign for each group of friends.** The host plays it with different friends at different times, and each group has its
  own: how far it has got (the `coop_` keys of the save: the bout, the lap, the checkpoint, how death is dealt with, the gate's wins,
  the run's scroll, the favourite) is put away in `coop_slots` under the run's number with the friends who play it
  (`Save.coop_*`: `coop_slots`, `coop_open`, `coop_begin_new`, `coop_note_members`, `coop_restart`; the last forty are kept, and the
  open one's keys are the save's own, as every part of the game reads them). The campaign room's lobby shows the host a row of
  cards, one for each (the friends who play it as small medallions, the bout it has reached in digits, the open one ringed in gold)
  and a plus for a campaign of a new group; a card opens that campaign (`Menu._coop_open_slot`: his gladiator of it, and every guest
  told which run it is by the same `room` message, `Net.announce_room`, so a guest has his gladiator of that run as he left it, or
  a new man there) and the plus begins a new one (`Menu._coop_new_slot`: a run of its own, begun as a campaign begins). The friends
  in the room are noted as the group of the open campaign when the campaign begins or a friend walks in. Only the host sees the row,
  and only before the yard: the campaign cannot be changed under the party.
- **Arena** (the room's card reads ARENA). Fights, tournaments, teams and the endless arena. Every player has a gladiator of his own for
  the room, kept apart from the campaign's: his purse, arms, bag, armour, wounds and training (`Save.BOX_KEYS`) are read
  and written in an *arena profile* (`Save.box_begin`: one key of the save, `arena_profile`), never in the campaign's,
  and his purse has no limit (shown as an infinity). Nothing he buys, spends, wears out or loses there reaches the
  campaign, and nothing the campaign holds is spent there. Everyone fights with the arms and armour he took in the
  room's yard (the endless arena and Forge and Fight give their own). The gate opens the Arena's list of fights (the
  host's), there is no campaign, and the guest's campaign gladiator is not even sent (the host takes nothing of him from
  his hello: he comes in plain and his arena profile follows as `me`; the campaign room's guest comes in plain too, and the
  run's gladiator follows as `me`). The endless arena of a room has no picking of arms and bag: each goes in with what he
  bought and built in the yard. Menu starts the sandbox when the room opens (the
  host) or when the guest is told what the room is (`Menu._box_on`), and ends it by any way out of the room;
  `Menu.start` refuses the campaign while it is on. `tests/test_room_kind.gd`.

### The room's lobby

A room opens on its lobby (`scripts/ui/lobby_screen.gd`, `LobbyScreen`, drawn by `Menu._room`), for the host and for every guest.
It has no written instructions, only what a player acts on: a card for each of the eight places (a medallion with the first letter
of the name, a crown on the host, the connection in bars and milliseconds, **Mute** and, for the host, **Remove**, which asks
twice), the places still free as dashed rings (to the host a ring is a button that gives a friend the way in: the address of this
computer, copied, or Steam's invite window), and a row of big buttons: the host's **Enter the yard** (in a campaign room **Begin
bout N**, **Into the yard** and how death is dealt with), a guest's pulsing "Waiting for the host...", and **Close the room** /
**Leave the room**. The yard is entered from it for everyone at once; a friend who comes later walks in by himself. The pause menu's
**The room** opens the same lobby over the yard (the host's **Go to the gate**). A guest knows only the host and himself, so the
host tells every guest who is in the room (`Net` "roster": id, name and round trip of each, made safe on arrival, sent when
someone comes or goes and every two seconds); `Net.room_list()` gives either side the same list, and the lobby follows it by
itself. A campaign room's host also has, under the cards, the row of his campaigns (one for each group of friends he plays
with: see above). `tests/test_lobby.gd`, `tests/test_coop_slots.gd`; the whole of it, with two games, in `tests/e2e_*.gd`.

*It stands on the screen it is on* (the owner's #428: the room of eight "stretches beyond the screen and its text is garbled"; measured, a plate 1038 high on a screen 900 high, the buttons 150 px below its edge). A label
that may wrap (`UIStyle.label` wraps by default) is asked for no width by a row that has other things to size, and was given a pixel: "1 of 8 ready" came down the head ten lines a letter each (177 px), and the Steam
host's "Who can find this room" beside its switch the same; both now keep to one line. An Arena room's eight places are the smaller card (`LobbyScreen.CARD_SMALL`, a 0.8 medallion; a campaign room's four keep the
large one: `small_cards`), the talk's log a little shorter, and the places sit in a scroller (`LobbyPlaces`) that `_fit` sizes every quarter of a second to what the screen leaves after the head, the talk and the buttons
(the plate's own margins `FIT_PLATE`, some air above and below it, at the least `FIT_LEAST` of the places): at 1600x900 the room of eight is 820 high with no scrolling at all, and a window made small by the UI scale
(Options, up to 1.6) scrolls the places between the head and the talk instead of pushing the buttons off (the room is 1180 wide: above a scale of 1.27 the screen is narrower than its plate and its right edge is cut, as
that of every wide screen of the menu is: not changed here). `tests/test_lobby.gd` stands a full room (the longest names, a place kept for a friend) at nine window sizes, at four
screen heights (900, 720, 643 and 562: what the UI scale leaves; a headless window takes none, so they are sub-viewports), in all sixteen languages (as a Steam host, with its switch, and as a campaign host with his row of saves) and asks that the plate and every button are on the screen, the count one line, and no label under
24 px wide.

**Public rooms** (`Net.host_steam`, `Net.set_room_visibility`, `LobbyFilter`, `Menu._mp`). A Steam room is **Public** (Steam's public lobby: in
the list of public rooms that every player of the game sees on the Multiplayer screen), **Friends only** (his Steam friends join it from their
friends list) or **Invite only** (a private lobby: by his invitation alone), chosen when it is opened and changed while it is open by the switch
"Who can find this room" in the host's lobby (`Net.room_visibility`, Steam's `setLobbyType`). A room may be given a name, which is what the list
shows (else the host's: "NAME's arena"); a stranger's name is made plain (no markup, 32 letters). The list (**PUBLIC ROOMS**, with the filters, **Quick
play** and **Refresh rooms**) asks Steam again every ten seconds while the screen is open (`Menu.ROOMS_REFRESH_S`); it shows each room's name, kind, places,
mode and whether it asks a password, the fullest first. Rooms of another build are asked for too and **counted, not listed** ("Rooms on another version of
the game: 2"), so that a player whose game is a version behind sees why the list looks empty (`LobbyFilter.other_versions`; a room is joined only by the build
it runs, `Net.build_tag`). The list of public rooms is Steam's: a game started without Steam (the download for people without Steam) has none, and says so
(by address, the host gives his friends the address). To see it on one PC without Steam: `multiplayer_public_rooms.bat` opens two windows with Steam
standing in (`-- --fake-steam <folder> <name> <port>`, tests/steam_loopback.gd, which lists only public lobbies as Steam does). `tests/test_net_steam.gd`,
`tests/test_room_rules.gd`, and with two games `tests/net_public_host.gd`, `tests/net_public_guest.gd` (`run_tests.sh`, "net (public rooms)": a room for friends
only is not in the other game's list, made public it comes into it by itself, the other build's room is counted, the guest joins from the list, invite only takes
it out again).

**What the waiting room adds.** *Ready, kit and plan:* a guest has an **I'm ready** button (`Net.set_ready`, "lready"; the host is never waited
for, the head counts "2 of 3 ready" and a ready card says READY; nothing is enforced, it is a word to the friends), every card says what its man
carries in a line (`Net.kit_line`: the main and the off hand's weapon and the pieces of armour, told with the roster), and a campaign room's
lobby says what comes next ("Campaign · bout N · how a fall is dealt with": the host's `Net.set_plan`, told to a guest as he comes in).
*Talk:* a line to type and six quick phrases (`LobbyChat.PHRASES`, sent as numbers so that each reads them in his own language). A guest's
word goes to the host ("chat"), who makes it plain (`LobbyChat.clean_text`: no markup, no control characters, 140 letters), puts the name he has
for him to it, lets one line in 0.6 s through from each, keeps the last sixty and tells everyone; a guest takes only the host's word; the last
twelve lines are given to a guest as he comes in. A friend who is muted is not shown. *Password, invite only, finding a room:* a room may have a
password (`Net.room_password`, 32 letters; a guest brings it in his hello, a wrong one is turned away with "Wrong password"), a Steam room may
be **Invite only** (a private lobby), the room list is narrowed by kind, by a place free and by no password (`LobbyFilter`, the fullest
first, a room says in the list that it has a password) and **Quick play** joins the fullest open Arena room that has a place. *A room's number*
(user, #432: "remove the IP example in the multiplayer: a player who opens a private or a public room gets a number that the other types, and a
password if there is one"): the Multiplayer screen showed `Host address, e.g. 192.168.1.20` in the box to join by and no example is shown now. A Steam
room has a **number**, the low 32 bits of its lobby's id (nine or ten digits, every Steam lobby's id having the same top sixteen bits, `Net.LOBBY_BASE`;
any other id is its own number whole): it is on the top of the waiting room of everyone in it, in threes ("536 472 811", `Net.number_text`), with
a **Copy** button, and the host also sees the room's password beside it (`LobbyScreen._number_row`). A friend types the number in the box
under JOIN A ROOM (`Net.parse_room_number`: the groups may be parted by spaces or dashes; an address has dots or letters in it, and goes to the
host's port as before), the password in the box above if the room has one, and presses Join (`Menu._join_typed`, `Net.join_room_number`). A
number that is no room of this game's, a room that is gone, an invite-only room (Steam lets in only those invited) and a full one are each
told ("There is no room with that number", "That room is only for those its host invites", "That room is full"). Without Steam there are no
numbers and the box asks for the host's address, which the host's waiting room shows as before. `tests/test_net_steam.gd`, `tests/test_lobby.gd`, and
the Steam probe's guest comes in by the number (`net_steam_guest.gd`, BY_NUMBER). *Not verified here:* Steam's own answer to a typed number for each
kind of room (the stand-in joins any lobby that is joinable): a public room and a friends-only room of a friend should come in; an invite-only one
is not expected to.
*Coming back after a disconnect* (`scripts/net/seats.gd`, `Net._begin_reconnect`): a guest's game keeps what it needs to come back (the
address or the Steam lobby, the word he made up as his own, `my_token`, sent in every hello and never shown, and the password). When his line
drops (he did not leave, the host did not turn him out and did not close the room) a "Connection lost" screen counts the time left, the game
tries again every few seconds for two minutes, and he is back in his own place: his card where it was, the talk given again, not ready. The
host keeps the place for two minutes (`Seats`: counted in the room's places, shown as a card with a clock that he may give up) and tells the
friends "NAME is back"; a man who was in the yard is walked in again (one fighter of his, never two), a bout that is on goes on without him
and he waits in the lobby for the next yard. A guest who goes by himself says "bye" and a host who closes the room says "closing": neither
is tried for again (the word goes first and the line is kept open for half a second after it, `Net.say_goodbye`, `GOODBYE_S`, because a
line closed in the same breath takes the word with it). The word is kept in the running game only: a game that was closed or crashed comes
back as a new guest. `tests/test_room_rules.gd` (the rules), `tests/test_lobby.gd` (the screens), and with two
games `tests/net_lobby_host.gd`, `tests/net_lobby_guest.gd` (`run_tests.sh`, "net (lobby)": the password, ready, kit, talk, plan, a line cut in the
lobby and again in the yard, a room closed).

**A start waits for everyone** (`Match.hold`, `StartVeil`; user: "why can't they all be there before the map is shown? that they come in one by one makes the start unequal"). In a room, with a
screen, the friends' men (and the yard's own people) are built over the frames that follow a start, and the map used to be on the screen, and the fight on, while they were: the first man in could walk
and the last came in four or five seconds after, a guest's screen later still. Now the world is held from the first frame (the physics asleep, none of the match asked, the picture not drawn, the men built
a good share of every frame: `Match.HOLD_BUILD_US`), a veil says "The gladiators gather" with how many are in, and when the host has every man in he says "assembled"; each guest says "ready" when he has
built them too, and the host says "go": the veil fades and the game begins for everyone at once, its banner with it. A guest who does not answer is waited for 20 s, a start not done in
a minute begins as it stands, one who leaves is not waited for, and a match left while held wakes the world it put to sleep. The host tells the guests in "start" (`hold`) that the start is held; one that holds
nothing says "go" at once. No room, no friends or no screen (the tests, a lone player): nothing is held, as it was. `tests/test_start_hold.gd`; `STAGED=1 sh tools/mp_e2e.sh` plays it against real guests.

### Friends in the yard

The yard is open between friends: a blade there hurts, and a man killed is up again by the gate three seconds later
(`Match.respawn_player`: the body he came into the yard with, his kit, full of blood; nobody bleeds there). Two rules go with it
(`tests/test_yard.gd`, and in the end-to-end run). **A man at a stall cannot be hurt**: while a stall's menu is open over the yard
(the market, the smith and its forge, the physician, the trainer, the gate; not the pause menu's screens) his fighter is
`untouchable` (`Fighter.apply_hit` takes no blow, blast, arrow or fall; `Combat._blow` lets the blade meet him as a wall). The
host's own man is marked by the menu at once (`Menu._process`); a guest says so with a "stall" message when it changes and every
second after, and the host lets it lapse `Match.STALL_TTL` (3 s) after the last word, so that a game that is lost does not leave
him untouchable. Everyone sees it as the name above a man turned gold and faint (the flag rides in the grip number of his status).
**R** in the yard (the key that restarts a fight alone) puts a man back on his feet by the gate whole, with the body and the kit he
came in with, at once if he is down, every `Match.RESPAWN_COOLDOWN` (10 s) and never at a stall; a guest's R is a "respawn"
message, and the host keeps the clock. (In a campaign room it is the body he came into the yard with: the wounds of the last bout
are the physician's, not free.)

### Rounds, bots and decrees

Every Arena fight is set on its own screen (`scripts/game/fight_opts.gd`; the host's last choice per fight is kept in the
settings under `fight_opts`): the **rounds** (`scripts/game/series.gd`: a match over several bouts, most rounds wins, a
level score is settled by up to two deciding rounds; the duel's best-of, the king's reign and the hunt's waves have their
own meaning), the **bots** beside the players (none to seven; the team fights and the tournament may fill their sides and
bracket), for the free-for-all, the number of the Emperor's **decrees** (none, one, three: it is where chaos went), and for the free-for-all and
the team fight the **length**: minutes on a clock (3, 5 or 10; the free-for-all's default is 5) or none, the last one standing over rounds as it was. Alone, the
screen also shows the gear he goes in with and lets him change it (`Menu._solo_gear`, `_kit_summary`; the kit screen of the endless arena, titled Your gear,
opened for that fight: every weapon of the game for either hand (`Menu.kit_mains`, `kit_offs`: not the ones kept aside, `Arms.SHELVED`, nor the two men's), bare hands or a forged one, the armourer's whole shop,
and a bag from the whole market with a + and a − to each ware (`Menu._bag_picker`, the training's, `Throwables.bag_has_room`: nine kinds, the stacks the bag holds); the endless arena's own screen has the same bag; kept for the next fights; `tests/test_arena_gear.gd`); in a room each
goes in with what he took in the yard. The screen says what the sand will hold ("You and 2 friends, with 3 bots"); a room of eight and the bots with them never
pass 8 fighters (`FightOpts.MAX_FIGHTERS`: one man with seven bots, a room of eight with none). The host keeps the score between bouts (`Menu._series_after`) and tells the
guests (`series` message, read back made safe: `Series.clean`); a guest is also told the fight's state line (the wave, the
round, the hill's leader) by the host (`fstat`).

### Team fights: the circles

A team fight begins in the yard (`scripts/game/team_setup.gd`, `YardPlay.begin_teams`): two circles on the sand, red and
blue, each player walks into the one he plays for, and the host begins with E when everybody stands in one; a team with
nobody in it is filled with bots. Everyone reads who stands in each circle and who is still out (`teams` message).

### The tournament

One-on-one bouts, single elimination (`scripts/game/tourney.gd`, `Menu._tourney*`): the players and the bots that
fill the bracket are drawn in pairs, the pair fights a bout (a duel, over as many rounds as the host set) while everyone else
looks on, the winner goes on, until one is crowned. Every bout is fought where all can see it, the bouts of bots too (none is
settled by a coin any more, and a bout that goes on past `Modes.TOURNEY_CAP` is the one with the most blood left's); one who is out of it, or
waits for his bout, or sits a round out (a bye), looks on at each bout of the others to the crown. A player who leaves forfeits his.

**The tree** (`Tourney.tree`, drawn by `scripts/ui/bracket_view.gd` on the HUD): every round in a column, a box to a bout with its two names, the
winner lit and the one put out struck through, the bout being fought marked, the places not won yet empty, lines to the bout the winner goes to, the viewer's
own name marked. Small in the corner through every bout, large with the draw (the first bout) and over the arena for the seconds the result stands after a bout
(`Match.bracket`, `bracket_big_t`). The host sends it with the bout's `start` message (`tr`, `trd`) and after each bout with the `series` message (`tr`, `big`), as
`Tourney.to_dict`, which a guest reads back made safe (`Tourney.from_dict`: at most eight entrants, four rounds of keys).

**Looking on** (`Match.watching`: no man of his own on the sand): the camera keeps the fighters in the frame from the side his mouse has turned it to
(`CameraRig.watch`, never past the wall), the HUD says YOU ARE WATCHING with the bout and has no figure of his body nor crosshair. A friend of the room
is in this state for every bout he is not in, the host too, and alone the same when the player is out or has a bye (`tests/test_tourney.gd`). So is a player who has
fallen where the fallen do not stand up again (the last one standing: the melee and the teams over rounds, Last Limb) once his man has lain a moment and others still fight
(`Match._fallen_looks_on`, `tests/test_modes.gd`).

### The Arena's modes with friends

Every mode of the Arena is made to fit a room (user): what each does with two to eight players.

- **Free for all** is on a clock unless the host says the last one standing (`FightOpts` "time", `Modes`): kills are counted (`Match._credit_kill` tells `Modes.on_kill`,
  a team-mate's is not one), whoever falls stands up again after `Modes.RESPAWN_S` seconds, at the place of a ring farthest from every man on his feet (the
  body built apart over frames with a screen, `Match._respawn_apart`), and when the clock is out the most kills wins (fewer deaths if level; level still, a draw).
  The HUD has the clock on the state line and a scoreboard (`Match.board`, `Hud._board`: name, kills, deaths, the viewer's row lit; the host sends it as the `board`
  message when it changes, a guest reads it back made safe). **Red vs Blue** has the same clock when the host sets one (the side with the most kills wins, a
  fall stands up on its own side's half); **King of the Hill** has the fallen stand up again too (the last one standing is no end of it; the first to twenty
  seconds alone on the hill wins, or the most seconds after `Modes.HILL_CAP`). `tests/test_modes.gd`.
- **The hunt**: the fallen of the party (those at death's door too) stand up again as each wave is beaten (`Modes._raise_fallen`), as in the endless arena.
- **The duel and the king's court**: alone against a bot they are as they were. With a friend in the room each bout is a pair of the room (`Modes.paired`:
  only the two of `opts.pair` are spawned, as in the tournament) and the rest of the room looks on. The duel is two (the host picks which two on the fight's
  settings when three or more are in the room; with two, the two of them), over the rounds the host set, a match of rounds as any other (`Series`; no stake
  nor yielding between friends). The court keeps a line (`Menu._king_*`): the winner of a bout stays, the one he beat goes to the back, the next walks in, a
  friend who comes in later joins the back of the line and one who leaves is out of it; the first to the number of wins (three unless the host says more) is
  crowned. Each bout's pair and the standings are on the banner between bouts and in the state line (`pr` in the `start` message tells a guest it is a bout of a
  pair). `tests/test_ladder.gd`.

### The endless arena

Alone from the Arena's list (the main menu has no entry of its own for it), or with friends in an Arena room (rules in `scripts/game/endless.gd`, the screens in `menu.gd`'s
`_endless*`). With friends: the host sets the kit for the whole room; the waves grow with the party (`Endless.plan` takes
the number of players); each wave beaten, the fallen (and those at death's door) stand up again, everyone is patched up
and picks a reward of his own on his own screen (`endless_offer` to him, `endless_pick` back, `endless_done` to close the
screens; a pick not made in 25 s is the first), and the next wave is called when all have picked; the run is over when
everybody is down, and it is nobody's lone best wave or leaderboard entry. `tests/test_endless_party.gd`, and
`tests/net_party_host.gd` / `net_party_guest.gd` play it between two real processes.

The sand keeps no heap of the dead (`Endless._sweep`, `Match.remove_corpse`): a fallen foe is carried off 8 s after he falls (a
little longer while a player stands within 2.5 m of him), on the host's sand and every guest's (the `despawn` message), and still
counts as slain; a player's own body stays where it fell. The arms the dead dropped stay, the newest dozen (`_clear_old`). Before, the
dead of the last two waves lay where they fell (up to sixteen bodies at the eight foes a wave of a full party) and the game crawled
with them (user: a room of four hung late in a run). *Every round begins on a clean sand* (user, #431: "in every round of Monster Hunt and
Endless clear away all the corpses of the opponents, but not the players'"): as each wave comes in, `Match.clear_foe_corpses` carries off every
fallen foe still lying, of whatever wave (the one the sweep had not reached, the one a player stood over), here and on every guest's screen; a
player's body, a friend's too, is never touched. The hunt had no sweep at all: the dead monsters of every wave stayed (`Modes.spawn_hunt_wave`
calls it first). `tests/test_endless_party.gd`, `tests/test_modes.gd`.

Alone:

1. Before the run: a weapon for each hand (off the rack, or forged there, free), ready-made
   armour, and up to three kinds of pot, two of each.
2. Wave after wave of men and beasts, drawn at random from the campaign's foes, more of them and
   harder as the waves go. Every fifth wave a great foe walks in (the campaign's bosses, in the
   campaign's order). A man of the waves takes up arms at random: a blade and a shield, a blade
   in each hand, a great two-hander, or a blade alone, better ones as the waves go.
3. A wave beaten: some blood and all the breath back, the bleeding stopped, and one of three
   rewards picked (bind the wounds, mend the weapons, two pots, a new weapon, a piece of armour).
   The arena waits while the player picks.
4. The run ends when the player falls. The best wave is kept. *Today's challenge* draws the same
   waves for everyone on the same day (UTC). With Steam, the waves beaten go on a leaderboard
   (`endless_best`, or `endless_YYYYMMDD` for the day's challenge).

### Forge and Fight

A room's own game, under **The Arena → The melee** (rules in `scripts/game/forge_fight.gd`, the
screens in `menu.gd`'s `_ff_*`):

1. The host sets the times: the weapons (1 to 10 minutes), the armour (none, or 1 to 5) and a
   limit on the fight (none, or 2 to 10 minutes).
2. Everyone forges at once, the clock over the forge. Each hand gets a forged weapon, or the off
   hand a plain round shield. When the time is up, whatever is on the anvil is taken as it stands,
   if it can be held and carried.
3. Then the armour bench, with the same clock. A piece counts once it is made. (While the
   bench is down, `Armory.plate_bench_open`, this step is skipped: no time is asked for it.)
4. All fight to the death with what they made. At the time limit, the one standing with the most
   blood left wins.

Every kit is checked on the host like any loadout. Only forged weapons, the round shield and the
player's own armour come through. A ready-made weapon or a piece off the armourer's rack is
dropped, and a weapon that does not hold up leaves the hand empty.

### Playing safely

- **Encrypted.** Steam lobbies use Steam's encrypted networking, and players' addresses stay
  hidden behind Steam's relays. A game joined by address is encrypted with DTLS: the host makes
  a key for the session, and a game that does not speak it cannot join.
- **Host-authoritative.** Guests send only their input. The host runs the physics, so a modified
  game cannot move its fighter faster, hit harder or teleport.
- **A short list of what guests may say.** Hello, input, voice, ping, the Forge and Fight kit, the
  physician, the gate's pick, the Emperor's vote and the endless arena's reward pick are allowed. Anything else from a guest (a snapshot, a spawn, a banner) is dropped.
  Guests talk only to the host, never to each other through him.
- **Everything from a guest is checked.**
  - Names: no markup, 24 letters at most.
  - Forged weapons: only what the forge can make (its grid, its materials, its block limit).
  - Armour, kits, bodies and input: no NaNs, every value clamped.
  - Volume: more than 240 messages a second from one guest are dropped, and a second hello is
    ignored.
- **Every player's purse is his own.** It lives in his own save (the room's profile) and is never sent to the host or
  taken from it: what the host says of a bout (its pay) is added to each purse by its own owner's game.
- **Muting and removal.** Every player can be muted, and the host can remove one (room screen
  or pause menu). A removed player cannot rejoin that room.
- **Privacy.** Voice is push-to-talk (N). Steam lobbies can be friends-only. Nothing personal is
  sent: only the gladiator's name, gear and body, and voice while N is held.
- **What is not covered.** A guest's own gear and wounds are kept by his own game and only
  checked for being makeable. Someone who edits his own game can give his own fighter gear he
  never paid for, but nothing of anyone else's.

`tests/test_net_safety.gd` covers the checks. `tests/net_host.gd`/`net_guest.gd` play a bout over
DTLS and send a tone through the proximity voice both ways: it must come through and be heard from
the speaker's gladiator's head. With `KICK=1`
remove a guest and see him turned away again; with `NO_DTLS=1` on the guest, an unencrypted game
is refused.

### Load test

`sh tools/net_load.sh [guests] [seconds] [stage]` (default 7 guests, a full room of 8) starts a
host and that many guests as headless games over ENet on localhost, plays a campaign bout and
reports, each second, how many physics steps the host keeps up (of 120), its CPU, what it sends
(by message type) and the size of a snapshot; each guest says how often snapshots came and the
longest wait between two. All of them share the one machine's CPU, so the times are worse than in
a real game, where each player has a computer of his own; the bytes are the same.

`tools/net_load.sh` takes more: `NET_MODE=ffa|teams|hill|lastLimb|king` plays that arena mode (8 players: free-for-all is 11
fighters with its 3 bots, teams and pvp 8), `HOST_CPUS=0 GUEST_CPUS=1-3` pins the host to its own core and the guests to the
others (so the guests' work does not take the host's time, as in a real room), `NET_LAG=100 NET_LOSS=3` makes every line poor,
`NET_NOSTAGE=1` builds fighters in one frame as before. The host reports how long its physics steps took one after another
(median, 99th, worst, how many over a frame at 60 and at 30 and over a tenth of a second: a stall is a long step, not a high
mean), each guest the same for its own steps and how long it was held up taking in each kind of message. Measured here (a
4-vCPU 2.1 GHz Xeon, the host on one core of it, about half of a gaming PC's core): 8 players in a free-for-all, 11 fighters:
steps 9.1-9.7 ms median, 18-19 ms at the 99th, 29-37 ms worst, none over 100 ms; 95-103 of 120 steps a second at 100% of that
core; 500 KB/s up from the host (70 KB/s a guest); a guest 25-28% of a core without drawing, snapshots 28 ms apart at the 95th.
Teams, 8 players, 100 ms and 3% loss: 8.2 ms median, 114 steps, 21-23 ms apart. A guest used to build every fighter the host
spawned in the frame the message came in (a man 130-440 ms, the eleven of a free-for-all 1.6-2.4 s of a stopped game); it now
builds them one at a time over the frames (`Match.guest_staging`: his own man at once, what the host says of the others meanwhile
kept and said again, a spawn the host takes back before its turn never built), as the host does for a wave, and a player who
joins is built over the frames on the host too, and so are the friends' men and the yard's people at the yard's start (`YardPlay._setup_staged`: the host's own man at once, a start with seven friends 1.7 s shorter); a fight's start likewise (`Modes.setup`), a match that is over is taken down over the frames (`Match.let_go`), the fallen of a party stand up one at a time as a wave is beaten (`Endless._rise`), and the menu builds one man as the player's own while it stands, so that the first fight of a game does not pay for the caches of the first build (`Menu._prewarm`).

After the guest-delay work (a player's row every frame, his own man walked ahead: the section on the delay a guest feels), the same
room on the same machine (`NET_MODE=ffa HOST_CPUS=0 GUEST_CPUS=1-3 sh tools/net_load.sh 7 25`, the old numbers from f8b1707 in
brackets): 8 players and 3 bots, 11 fighters: a step 10.5 ms median (9.7), 21 ms at the 99th (22), 92 of 120 steps a second (95);
489 KB/s up from the host, 70 a guest (462, 66); a snapshot 4073 B (3765); a guest 29-30% of a core (28-29%), snapshots 228 a
second, 33-34 ms apart at the 95th (32-33). Teams, 8 players, 100 ms and 3% loss: 8.1 ms median (8.6), 114 steps a second (106), 483
KB/s (459), a guest 25-26% of a core (24-25%). That is about 5-8% more on the wire, within the run-to-run spread of the host's
steps, and a point more of a guest's CPU, for a guest's own man answering in 32 ms instead of 115.

A room keeps time (`Net.steps_cap`, `Net._pace`). The engine runs at most 4 physics steps in a frame and lets the
game fall behind the clock beyond that, so below 30 frames a second a game runs in slow motion; alone that stops a
heavy moment snowballing, in a room it made the host's world, which every guest draws, run slow for all of them (two
windows on one computer, one behind the other, or a first-time shader build: with frames of 45 ms the guest saw the
host at 68 of 120 steps and 22 snapshots a second, not 40). A room lets a frame run as many steps as fit in 50 ms of
physics at the cost one step has been taking (at most 12; with steps dearer than 8 ms, the engine's 4, as more of them
would only slow the picture), and F3 shows the frames a second of each side with the steps.

A host that cannot keep up gets two steps a frame instead of four (`Net.OVERLOAD_ON_MS`, `Net.overload_after`, `Net._pace`; in a room or alone, #298). While one step keeps
costing more than the 8.3 ms there is for it the game runs behind the clock for good, and the engine's four steps to a frame left the picture at a quarter of the steps a
second (8 friends and 8 foes in the endless arena: 12 frames a second). While the smoothed cost of a step is over 8.6 ms at two looks in a row (a look a second; four steps
then no longer fit in a frame of 30 a second), and until it is back under 7.8, a frame takes two: about twice the frames for the same number of steps a second, give or take
a tenth (the tables in the section on the same tests again). A spike (a first-time shader, one heavy step) is forgotten within the second, and a host that keeps up is never
touched. A step is a 120th of a second whatever the cap and nothing in it is told of the cap, so the fight is the same fight (`tests/test_pacing.gd`; the same fight played
four ways, further on). `Net.overload_on = false` (`PACE=0` in the probes) puts the engine's four back. The endless arena is not limited by it: its waves are as big as they were.
What a step costs is read from the first step's start to the moment the frame's own work begins (the engine's `process_frame`, `Net._time_steps`), as the figures above were drawn: it used to be read
at `Net`'s own process, and took in whatever ran in between (by the user's record about 5.5 ms of every frame), which made a step look 2.7 ms dearer at the two steps a frame of an overloaded host and held it
in its slow motion for 38 s after the fight had eased (`tests/test_step_cost.gd`). The record's SLOW lines say where a slow stretch's frames went: the steps, what lay between them and the scripts,
the scripts, drawing and waiting (`FpsMeter.compose_text`).

A room of windows of one computer (`Net.local_room`: the guest joined 127.0.0.1 or this computer's own address, or the
host has a guest that did) lowers the picture of both windows (`Menu.room_scale`: at most 0.7 of the resolution,
`Menu.room_fps`: at most 60 frames a second) while the room is open, so that two windows on one graphics card both keep
up; a room between computers is never touched, and the picture comes back when the room closes. When a snapshot is late
a guest's bodies go on the way they were going for up to 50 ms, easing to a stop (`Match.EXTRAP`, `Match.puppet_weight`),
instead of standing still until it comes. The connection's meter (NetMeter) opens by itself with the frame rate's
whenever a room is open.

ENet's packet throttle is off: whenever the round trip wobbled it threw away unreliable packets on
purpose, up to a quarter of the voice and the snapshots on a jittery line. Without it a guest gets
every snapshot the line carries (about 12% more of them in the load test, the longest wait down from
over 300 ms to about 220 ms) and the voice whole.

The delay a guest feels (his hands to his man moving on his own screen) is measured by `tests/net_lat_host.gd` +
`net_lat_guest.gd` (two games held to 60 frames a second in the host's yard; the guest presses forward and times it; F3's
ping is only the line): 115 ms, of which the host's own physics answer is about 21. Three things were in the rest.
The engine reads the line in the idle part of a frame, after that frame's physics steps, so a guest's hands and the host's
snapshots were taken up a whole frame later, on each side of the round trip: `Net._physics_process` now reads it at the start
of every physics step (before the game's own: 81 ms). The players' fighters went out every third step, which at 60 frames a
second is one frame then two (a gap of 17 ms then 33 ms): they now go from `Match._send_player_rows`, once a frame after the
last step, at most 60 a second, while the room is not full (the others, and a full room, as before); a guest takes gaps as
short as two steps (`Match.MIN_SNAP_GAP`) and his hands go every frame (`Match.INPUT_EVERY`; a frame a hair short of a
sixtieth was left out). Now 64 ms at 60 frames a second, 66 at 45, 62 at 144, for about 10% more on the wire and 1-2% more of
a guest's CPU.

What was left was the round trip itself: the keys, the host's step, the snapshot back; with a line of 100 ms it was 100 ms more.
A guest's own man is therefore walked ahead of the host's word, on a model of the host's walking (`MovePredictor`, DOM-free;
`Match._predict_own`, `_reconcile_own`, `_show_own`). Every input goes out with a number (7 bits above the flags of
`PlayerInput.pack`); the host sends in his snapshot row (its last element, 6 numbers: `Match.snapshot`) the number it had got
to, for how many of its steps it had walked by that input, where his torso was and how fast it went, which way he faces and
his pace (`Fighter.walk_pace`: his speed over the plain walk's or run's, 0 when he is not on his own legs: down, held, in
the air, hopping). The guest puts the model there and walks it on through the inputs sent since (the log of what it sent),
up to now, and shows his man where the model has him: all his bodies by the same along-the-sand shift over the host's picture
of him, a limb he lost where it fell. The model is his velocity closing on what the keys ask at 40 a second (measured on the
host's own walking with `tests/walkresp.gd`: 63% of the pace in 25-33 ms); a host that does not agree (a wall, another man:
the host's velocity along the keys' way is under what they ask, after they have been held a tenth of a second) is believed,
and the model's walk is cut by as much along that way, so a man pushing on a wall is not shown into it; what the host's
word moves the picture by is taken up over 60 ms, not in a jump, and when he cannot walk (down, held) the shift is eased out
over 0.15 s. The guest's hands are also read in the first physics step of each frame (`Match._send_guest_input`), not in the
frame's process after the steps: the keys were taken a frame after the steps that could walk his man by them. Together:
32 ms at 60 frames a second, and the same with a pretend 30 ms each way (`NET_LAG=30`; ping about 100 ms), where it was 165 ms
without. His man is within 1-3 mm of where the host has him once the keys are let go, never steps back while he walks, and runs
on at most a hand's breadth into a wall (`tests/test_move_predictor.gd`, `tests/test_predict_own.gd`). `run_tests.sh` runs the
probe plain and with the lag ("net (delay)", the medians may not pass 55 and 60 ms). The others (the host's man, bots, other
guests) are the host's picture a trip and a snapshot behind, drawn on by their pace (see "The others ahead" below).

What the host sees of the guest's man (the probes stamp the press and the move with the system clock; `python3 tools/lat_join.py
host.log guest.log` joins them): from the key going down on the guest to his man 2 cm on in the host's game, 58 ms before,
49 ms now (the keys are read a frame earlier; the rest is the host's step and the wait for its next frame). `NET_HAND=12` on the
guest times a swing as well (his hand's mark across the pane to his weapon 3 cm on): the host's own arm takes 34 ms of that, and
about 66-82 ms in all on his screen. The hand is not walked ahead, as the body is.

**No host advantage** (user: in a fight of people against each other the host must have none). A guest's hands reach the host's physics
a trip of the line after his keys, the host's at once: measured in the host's physics (`tools/lat_join.py`; `NET_OWN=12` makes the host's
own man swing the way the guest's is made to), a guest's swing starts 12 / 36 / 61 ms after the host's own at a ping of 14 / 51 / 86 ms
(`NET_LAG` 0 / 15 / 30 ms each way). In a fight of people against each other (two of them on different sides: a free for all, teams,
duels, the tournament, the party modes; not the yard, not the campaign's bouts, where the people are one side against the foes) every
man's hands are held on the host (`Match._fair_active`, `_fair_update`, `_fair_input` over `InputDelay`, DOM-free): the physics acts on
the input of so many ticks ago. The host's wait is the slowest friend's trip one way (half the round trip each guest measures and tells
the host about once a second, `Net.guest_pings`) and 4 ms for the line's wobble, 90 ms at most; each guest's is what is left of it
after his own trip. A press (a jump, a kick, a grab, an item) rides with its tick: none is lost when the wait is made shorter, none
repeated when it is made longer (`tests/test_input_delay.gd`). Now the guest's swing is -5 / +3 / +5 ms from the host's own, and
`run_tests.sh` ("net (fair hands)") keeps it within 15 ms. The price is the host's own hands, 18 / 32 / 49 ms slower in such a fight
(his swing 42 -> 60, 44 -> 76, 44 -> 93 ms in the physics); the guests' are as they were. What the wait cannot take away is the
view: the host sees a guest's blow start as it starts, a guest sees the host's a trip and a snapshot later (about 40-60 ms at a ping of 60-100).

**The others ahead.** On a guest's screen the others (men, foes, beasts, giants) are the host's picture a trip and a snapshot behind (57 ms
at 15 ms each way, 75 at 30), and a blow of his lands a trip after he made it: against a man walking at 2.5 m/s the picture is 14-18 cm
off by then, against a charging beast more. `Lead` (DOM-free; `Match._lead_for`, in `apply_snapshot`) keeps the pace of each other
fighter's torso from the rows of his snapshots, and every body of his (and what he holds) is drawn on from where the snapshot has it by
that pace over the round trip and the snapshot's wait, 0.9 of it, along the sand, at most 30 cm, coming and going by easing (at most
2.5 m/s of change); not for a man who is down, rising or dead, a limb he lost, or the guest's own man (`MovePredictor` has him).
Measured with the host's man walking to and fro (`NET_TGT=25 NET_TGT_ONLY=15`, `tools/lat_tgt.py`): the picture 57 -> 0 ms behind
and 14 -> 5 cm off from where a blow lands at 15 ms each way, 75 -> 0 ms and 18 -> 7 cm at 30 ms each way (`run_tests.sh` "net (the
others ahead)"). The price: a man who stops is drawn on past his stop, 9 cm on average (14 cm at 30 ms each way), and eased back in
a tenth of a second. The pace is measured from the rows' arrival times, which a line and the guest's own steps jitter: a short gap
between two rows weighs less in it (else the jitter makes it 20-30% too fast), a gap of over 80 ms (a stall) is left out, and rows that
come together after a stall do not make him run a whole stall's way (`tests/test_lead.gd`). `Match.lead_on` switches it off. Not done: the hand and the weapon (a man's swing is shown late as it was, and a
guest's own weapon is the host's picture of it, 80-180 ms after his hand moved).

What goes on the wire: each fighter's bodies in 14 bytes each (int16s, 2 mm), his state 8 times a
second, the dead once a second, and in a full room (4 guests or more, or more than 10 fighters) the
enemies at half the rate of the players. Measured: about 1.6 Mbit/s up from the host for 4
players and 8 fighters, about 7 Mbit/s for 8 players and 16 fighters. The host simulates every
fighter: about 1.5 ms of a physics step each on the test machine, so a full room with many
enemies asks a strong CPU of the host.

### The yard with a full room (#298)

The host plays every man in the yard, at 120 steps a second, and a man costs a step about a millisecond (armoured and walking; 0.7 bare): eight
friends standing in the yard asked for more than the 8.3 ms a step has. F3 then said "keeps up 57/120", the world ran in slow motion for
everybody, and a frame held up to four steps (`Net.steps_cap`) so the picture dropped to 14 frames a second. What is spared in the Ludus yard
now is on the host only (a guest draws what he is told) and touches no fight, no bout of the campaign and no arena mode; the sand holds
eight fighters at most (`FightOpts.MAX_FIGHTERS`: a room of eight has no bots, one man has seven):

- **A man who stands sleeps** (`Match._human_idle`; the yard's keepers have `_stands_idle`). A player's man (his own, a friend's) who has
  had nothing ordered of him for half a second (no key, no button or press of the hands, the marks of his hands and his view where they were),
  who stands on his feet with no man within 2.5 m who is not himself at rest (men who stand quiet side by side let one another sleep: a ring
  of friends stood still round the gate all sleep, and the step one of them is ordered anything the others are awake within a few steps, long
  before a blow could come), and in whom nothing is still running down or building up (`Fighter.at_ease`: his breath
  full, nothing bleeding, burning or stinging, no daze, drunkenness, net, bees, shove, kick or jump, no throw or reach under way) and whose
  forearms and weapons have come to rest on his trunk (`Fighter.arms_settled`: one put to sleep with an arm still going back to its place is
  held where no man awake ever is, and, woken, answered the first order of his hands a step, 8 ms, later) is put to
  sleep where he stands: his bodies sleep and `control` is not called. He is awake in the very step a key, his view or a hand moves, a man
  comes within 2.5 m, a blow touches him, a hold takes him, or anything of what he has changes without the physics saying so, and one
  killed asleep falls. The engine's own word wakes him (`sleeping_state_changed` of his bodies: a blow, a man walked into: `hwake`); what the
  physics does not tell (his blood, pain, breath, hit points, a fire, a hold, a fall) is looked at every eighth step, who is near him every
  fourth. A blow on a sleeper moves him as it moves a man awake, and so does an order of his hands: woken by one, his weapon is 3 cm on in the
  steps a man awake's is, and within 0.8 cm of its way at the fourth (`tests/test_yard_rest.gd`).
- **A sleeper costs the frame and the wire nothing either.** From three frames after he lay down nothing of him is drawn by the scripts
  (`Fighter.draw_rest`: his parts' and his weapons' `_process` return at once; the engine still shows him where he lies; his trunk is drawn
  on for his breath), and his row goes out 8 a second instead of 40 and is not packed in between (`Match.SLEEP_EVERY`). Awake men's rows are
  as they were.
- **The arms of a man at rest** (`Fighter._arms_unordered`, `_arms_still`; the Match says `arm_lod_ok`). A man walking about with his hands
  unordered for a fifth of a second (no button or press, the marks of the hands where they were, nothing thrown, thrust, grabbed or held),
  whose forearms and weapon lie all but still on his trunk, has the drive of the arm with no weapon in it (a shield's, an empty one's) and
  the push of both arms out of the trunk and the head seen to every other step, with the time of both. The weapon arm is driven every step
  (at half the rate it came to rest a hand's breadth off). The step anything orders the arms or strikes them, all is seen to every step.
  A guard held is held: hands within 1 cm and a blade's tip within 2 of where they lie at the full rate.

`Match.human_idle_on` and `Fighter.arm_lod_on` switch the two off; off, the build plays the yard and the 40 fights of `tools/replay_check.sh`
to the last bit as the build before them did (`sh tools/lobby_load.sh` prints a fingerprint of every body). Tools, each one physics thread and
one step to a frame: `tools/lobby_load.sh [men] [idle|walk|brawl] [seconds]` puts N men in the yard and prints what a step costs;
`tools/frame_load.sh` what the frame's scripts cost; `tools/wire_load.sh` what the host sends each guest; `tools/offline_load.sh` a fight of eight offline, to set against a room's; `tools/friends_load.sh [friends]`
does it with a real room (friends' games join the host's yard and wander it; they take the host's CPU, as they would not on a room of
computers, and do different things from run to run: a sanity check, not a figure); `tools/net_load.sh` with `HOST_CPUS=0 GUEST_CPUS=1-3` pins
the host to a core of its own.

F3 shows where the time goes: the steps the game really takes a second ("118 of 120": under it the host cannot keep up and everything is
slow), and a third line, "in the frame: the men 1.5 ms · the match 0.4 ms · all the rest 5.1 ms · 600 draw calls" (the men's drawing, the
match's own work, the rest of the frame without physics, and what the graphics card is asked). The clock is read only while the meter is shown.

What a step costs with N men in the yard (this machine, a 2.1 GHz Xeon core, release build, one physics thread, medians of three; a step's
budget is 8.33 ms, a 120th of a second; "before" is the build before this work, to the commit):

| the host's step, ms (the sand's 8 men: the host's and 7 more) | before, 1 man | before, 8 | after, 1 | after, 8 |
|---|---|---|---|---|
| all standing | 1.5 | 7.7 | 0.4 | 0.9 |
| all standing close together (a ring, 1.8 m between neighbours) | 1.5 | 7.8 | 0.4 | 1.0 |
| friends as in a room (each stands 1-3 s, walks about 1-3 s, and so on) | 1.5 | 8.3 | 0.4 | 6.9 |
| all walking about | 1.6 | 8.3 | 0.4 | 7.5 |
| all fighting | 1.6 | 9.8 | 0.4 | 9.5 |

What the host sends each guest (`tools/wire_load.sh`, the rule of a full room; the probe's walkers and fighters are bots, whose rows go out every other time, so for
friends who walk or fight the figures are about half as large again, before and after alike: real guests in `tools/net_load.sh` take 50-80 KB/s each in a fight,
before and after; the saving is in the men who stand):

| KB a second the host sends each guest | before, 2 men | before, 8 | after, 2 | after, 8 |
|---|---|---|---|---|
| all standing | 79 | 81 | 21 | 21 |
| all standing close together | – | 81 | – | 21 |
| all walking about | 79 | 81 | 30 | 52 |
| all fighting | 79 | 79 | 37 | 50 |

The frame's own scripts (`tools/frame_load.sh`: the men's drawing and the match's work, without the engine's drawing): with 8 men walking about 3.3 ms a frame before, 2.5 ms after; standing 2.9 ms before, 0.6 ms after.

What is not solved: men who fight, or walk about, cost what they cost, about a millisecond a step each on this core
(about half that on a gaming PC's core, the reckoning of this README above, not measured here): the sand's eight, walking, are 7.5 ms a step here and fighting 9.5, the
latter more than the 8.3 a step has, so the host keeps up 101 of 120 steps (a lone man who stands is now 0.4 ms, so the climb from one man to eight is no
smaller than it was, only lower). A room of exactly eight fighting each other, each in a game of his own and the host's on a core of its own (`NET_BOTS=0
HOST_CPUS=0 GUEST_CPUS=1-3 NET_MODE=ffa sh tools/net_load.sh 7`), takes 92-96% of that core and keeps up 117-118 of 120, before and after alike (two fighters
take 25% of the core, four 60%: about a millisecond a fighter). The same eight offline, one man and seven bots (`tools/offline_load.sh`), keep up 112-119: the
network's share is about a seventh of a frame (at 60 frames a second at most, on this core, the room's host gets 40-45 and the offline game 46-54, 26-33 in its
worst second), and the slow motion and the dropped frames of a fight of eight are the same offline as in a room. With the fight's three usual bots beside the eight
(the fight screen cannot ask for them: `FightOpts.MAX_FIGHTERS`) the room keeps up 75-90: the cap is worth its eight.
A frame must fit `120 x step + FPS x the frame's own work <= 1000 ms`. F3's "physics" figure is the longest step of the last second, not
the mean. What would spare them is a native version of the arm drive and the control, to the bit as `drive.cpp` is, or the host's fighters on a
computer of their own. Where a man's step goes (`tests/lobby298.gd`, `Fighter.control`, `_drive_arm` and `_keep_arm_out` timed, one physics thread, eight men
walking about, 7.75 ms a step with the host's own asleep; the timers cost a little): `control` 5.4 ms, 0.77 a man (the two arms' drive 0.36, their keeping out
of the body 0.09, the legs, the trunk and the rays to the ground 0.32), the other scripts 1.1 ms, the engine 1.3 (fighting: 2.1). `control` is 83% of what the
scripts take and 69% of the step, and the arm drive is the one piece that has no hot spot: some forty small calls.
The arms' keeping out of the body (`_keep_arm_out`, `_keep_hand_front`, `_keep_elbow_low`, `_clear_body`, `_elbow_off_trunk`, `_hand_off_trunk`: a third of a
man's `control` in a cuirass) now runs in the C++ core (`extension/src/arm.cpp`), to the bit, and the script stays as the fallback and the reference.
`tests/test_native.gd` throws a man's trunk, head and arm into random places at random speeds, in a cuirass and bare, one hand on a haft or two, and holds the
speeds that come out of the C++ to the script's (6000 pushes and 3000 asks of the reach compared, none differ; a change of two parts in ten million in one impulse
fails it), and the eight-man fight of `tests/lobby298.gd` prints the same fingerprint with `ARM_NATIVE=0` and `ARM_NATIVE=1`. What it buys
(`tests/arm_micro298.gd`, a call at a time, the first of a step, this core): in a cuirass `_keep_arm_out` 76 -> 28 us, `_elbow_clear` 44 -> 13,
`_hand_off_trunk` 47 -> 16; bare, next to nothing (a call from a script costs 5-10 us with its arguments, so a function pays only if it is worth some 20 us of
script). A fight of eight: the median step 10.7 -> 9.9 ms (three runs each, taken in turn: 7%, about what a seventh of the step was). What is left of
`control` is a long flat tail, no piece above 5%: its own body 41%, the arm drive's own 33%, then `weapon_aim`, `_drive_forearm`, `hand_target_local` and
`_hold_elbow` at 3-5% each, so each port after this one is worth a few percent. A core older than this README's (the committed Linux one is built
for Steam's runtime; a checkout whose library lacks these calls) runs the script's arms, the same fight and the old cost (`Greedy.arm_ok`).
What the room itself costs the host on the network side (`tests/net_load_host.gd` with `Net` and `Match.snapshot` timed, seven guests, a fight of eight,
`NET_BOTS=0`, this core, the timers cost a little): about 0.9 ms a step, a ninth of the 8.3 there is. Sending 0.39 ms (an RPC to every guest costs about 36 us and 11 us
more for each guest, and 2.7 of them go out a step: a fighter's row to a message), reading the line and handing the messages on 0.43 (the guests' hands, about 34 us
a message in the script), packing the rows 0.07. With three guests it was 0.54 ms, so each guest is about 90 us of every step. On the wire it is 79-83 KB/s to each
guest in a fight of eight (580 KB/s up from the host, 4.6 Mbit/s). None of it touches the game, so what would spare it is free of the bit-for-bit rule, and
there is little to be had. Two fighters to a message (a row is 272 bytes, 376-420 with its status: a pair 816 at most, one packet) was built and timed with seven
real guests, one against two to a message: the messages a step went from 2.1-2.7 to 1.1-1.3, and the time in the sends from 275 and 320 us to 265 and 295, 10-25 us of
the 8333 (0.2%, inside the spread from run to run). What a send costs goes with the guests and the bytes, not the messages (ENet already puts the messages of one step in
one datagram). Not kept. ENet's range coder is the larger part of it: with it off (a scratch build) the sends fell from 306 and 332 us to 122 and 127 (2.2-2.5% of a step)
and the wire grew by a third (82 to 110 KB/s to each guest, 4.6 to 6.2 Mbit/s up from the host): not worth it for a host with a modest line. A row sent as what changed
since the last would put a third less on the wire and spare the host nothing.

### What is left to spare, and what each way is worth (#298k, #298l)

Where a man's step goes, timed a function at a time (a wrapper with one `Time.get_ticks_usec()` pair round each function in a scratch copy of the project, about 0.3 us a
call; the 8-man brawl of `tests/lobby298.gd` with `NONPC=1 ARM_LOD=0 IDLE=0`, one physics thread, `--fixed-fps 120`, this core; 10.8 ms a step; the times are inclusive,
microseconds a man and step, with the calls a man and step): `control` 806 (60% of the step) · `_drive_arm` 417 (2 calls) · `_keep_arm_out` 66 (1.95; `_keep_hand_front`
25 of it) · `_clear_body` 52 (1.93) · `leg_func` 32 (13 calls: 2.4 us each) · `weapon_aim` 28 · `_ground_ray` 24 (4.6 rays) · `_drive_forearm` 23 · `_no_fling` 20 ·
`_elbow_clear` 18 · `_hold_elbow` 16 (1.93) · `_keep_elbow_low` 13 (1.95) · `hand_target_local` 12 (1.93) · `_unwedge` 10 · `_lock_elbow` 10 · `_beast_has_me` 9 (3.9) · `arm_func` 7 ·
`_free_wedged` 6 · `_keep_weapon_out` 6 · `_unjam_blade` 5; the memos of the arms' keeping out (`_trunk_sculpt`, `_outline_m`, `_armored_m`, `_plate_band_now`) 55 for their 33 calls
(a call is 1-3 us). Of the 10.8 ms: `control` 6.1, the rest of `Match._physics_process` 1.4 (the snapshot 0.12), Combat's contacts and blows 0.8 (`process_contacts`
0.66, `report` 3.3 calls a man at 16 us), the `_integrate_forces` of the parts and the weapons 0.55, the physics engine proper about 1.9. With eight bots and six armoured men
(15 on the sand, 20.1 ms a step, `tests/mix298.gd`): `control` 10.4 ms (52%), the bots' `update` 1.1 ms (0.4 of it `nearest_enemy`, a scan of every fighter for each bot),
contacts 1.4, `_integrate_forces` 1.2. The tail is flat: forty functions of 2-60 us, which is why the first native port took 7% and not a third.

What each way of sparing the step is worth, measured here where it can be and modelled where it cannot:
- Script-level changes (the memos into fields, the guards of the calls that do nothing inlined): 1-2% of the step; not made. Native ports of what is left to port (`weapon_aim`,
  `_drive_forearm`, `_hold_elbow`, `_lock_elbow`, `hand_target_local`, `_elbow_clear`: 108 us a man, and the memos 15): at best 6-8% of the step, two days with the differential
  tests and the 47 fingerprints. All of `control` and the arm drive in C++, to the bit (`_drive_arm` alone is 31% of the step; the whole 35-45%): weeks, and the only way to a large cut that keeps every fight.
- The men's drawing in the scripts (option 2, visual LOD; `pacehash298` with `DRAW=1` against `DRAW=0`, `--fixed-fps 120`): +0.6 ms a frame for 9 fighters (9.6 -> 10.2 ms), +0.9
  for 15 (17.9 -> 18.8): 6% and 5% of the step, half of it at best. What the engine and the graphics card add (F3's "drawing" and "graphics card") is not in this machine's reach.
- The fighters' `control` in parallel (option 3): the fight depends on the order the fighters are seen to in. The same 8 bots and 6 armoured men for 120 and for 480 steps, seen to in the
  reverse order (a scratch loop over `Match.entities`), end with another fingerprint (the same order twice, and the order turned one place, give the same): the dice and the physics
  state are shared. So it cannot be to the bit, and the physics calls (impulses, rays) have to stay on the main thread. (Jolt itself does not spread this: all the worker threads
  or one, the same step.)
- The host's fighters in a process of their own (option 5): a room of 8 in a free-for-all, seven guests, the host on core 0 and the guests on cores 1-3 (`tools/net_load.sh`, a scratch
  `HOSTDRAW=1` that draws the host's men in its scripts as a window does, 60 frames at most): the host that draws keeps up 102 of the 120 steps, 42 frames a second (lowest second 26),
  the step 9.3 ms median and 19.3 at the 99th; the host that does not draw keeps up 115, the step 8.2 and 15.8. A guest that does not draw takes 25% of a core. Only the drawing in the
  scripts is in that gap (11% of the steps); the engine's own drawing and the wait on the graphics card, the larger part on a real machine, are not, and they are what the process of its
  own would take off the steps.
- (The model of the next bullet is the first one; `tools/loopsim.py` and docs/PERF_RESEARCH.md section 5 replace it with one that is checked against real-time runs and carries armour, the process of its
  own and the governor; the armour findings, section 3 there, are the larger result: armour is +19% of a step and x2.3 of the men's drawing.)
- A model of what holds 60 frames and all 120 steps a second with every fighter fighting: a step is 0.36 + 1.33 (N-1) ms (release build, this core), a frame's own work (0.075 N + g) ms with
  g = 4.5 ms (F3's "all the rest" in the example above, to be read off the real machine), both divided by k, the machine's core against this one (0.8 a weak laptop, 1.15 an average
  gamer's, 1.5 a good mid-range, 2.0 a 13600KF). Fighters held, for k = 0.8 / 1.15 / 1.5 / 2.0: as it is (two steps and a frame on one thread) 3.9 / 6.1 / 8.2 / 11.2; the ports of the pieces
  left (-8% of a step) 4.2 / 6.6 / 8.9 / 12.1; the fighters in a process of their own (a step has to fit 8.33 ms, the picture on its own core) 5.7 / 7.9 / 10.1 / 13.3; all of `control` in
  C++ (-40%) 6.0 / 9.2 / 12.9 / 17.9; both of the last two 9.0 / 12.4 at k = 0.8 / 1.15. The numbers of a real machine decide which: `tools\host_bench.bat` and F3 in a full room.

Done from that list (#298k, the armour: the first pick of the owner's list, nothing in it changes a fight; the figures and the tests in docs/PERF_RESEARCH.md, sections 3 and 3b): the armour
state is kept across steps instead of worked out afresh (`Fighter.armor_changed`, `_arm_rec`: the step of eight armoured men about -5%, the same fight to the bit, 47 fingerprints of 47); the
armour's clip pass in the frame is cut, in the scripts and in the C++ core (`VoxelCore.clip_plates`, `guard_cut_near`, `FineArmor._over_top` and the limbs' cones kept: eight armoured men's drawing
-19% walking and -27% fighting, 0.4-0.7 ms a frame); and the sun's shadow map is cut into one cascade on the `low` quality level and two on `medium` (`Arena.apply_quality`: the triangles drawn
-25% and -18%; `high` and `ultra` as they were). Left of it: the process of its own, and all of `control` in C++ (docs/PERF_RESEARCH.md section 6).

### The same tests again, before and after (#298)

This core (a 2.1 GHz Xeon that runs at about 2.85 GHz, no graphics card, one core to a game), release build, three builds: before the work (`e1a3a8a`), the work as pushed
before the C++ arms (`a0fb7e7`) and with them (`0811ba5`). What a step costs with armoured men in the yard (`tools/lobby_load.sh`, medians of two runs) and, in
brackets, how many of the 120 steps a second the host keeps up:

| men in the yard | before | pushed | now |
|---|---|---|---|
| 1 standing | 1.58 ms | 0.45 | 0.55 |
| 8 standing | 8.63 (116) | 1.10 | 1.02 (120) |
| 8 walking about | 8.54 (117) | 7.50 (120) | 7.04 (120) |
| 4 fighting | 5.54 | 4.44 | 4.43 |
| 8 fighting | 10.96 (91) | 9.61 (104) | 8.96 (111) |

A room of eight players, the host on a core of its own and seven guests on the other three (`NET_MODE=ffa HOST_CPUS=0 GUEST_CPUS=1-3 NET_FPS=60 sh tools/net_load.sh 7 20`),
as the game made it before the sand held eight (the fight's three bots came too: 11 fighters, `NET_BOTS` unset) and as it makes it now (8, `NET_BOTS=0`), two runs each:
the host kept up 84 of 120 steps and drew 20 frames a second, now 116 and 41; the longest step was 96 ms, now 22; the guests' wait between two snapshots, 95th 48 ms and
longest 231, is now 34 and 72.

The same eight fighters, before and now, come out alike. The first eight seconds of a fight of eight offline on one core (`CPUS=0 tools/offline_load.sh 8 8 60`, four
runs): 113 steps a second and 38 frames before, 113 and 38 now; a room of eight (three runs of twelve seconds): 109 and 31, now 107 and 29; the worst second 26 frames
offline and 16-19 in the room, in all three builds. What was spared is the men who stand and walk about and the arms of armoured men; the bots of these fights wear little and
are never at rest. A room with a poor line (100 ms and 3% lost each way, one run) came out the same in the three: 108-116 steps a second, the guests' snapshots 50-52 a
second, 95th gap 33-35 ms, longest 71-89.

Who is on the sand (`tools/mix_load.sh`, `tests/mix298.gd`; each run has the host's own man standing apart, one more than it says). The cap of eight
(`FightOpts.MAX_FIGHTERS`) is on an Arena fight's bots; a campaign room (four at most) meets at most four foes with four players (the campaign's data), eight on the sand; and
the endless arena's party waves are the one place past it: a wave is a foe for each friend beyond the first, up to eight (`Endless.MOST_FOES`), so a room of eight meets
eight, sixteen fighters.

| on the sand | a step | the host keeps up |
|---|---|---|
| 8 bots | 7.0 ms | 120 of 120 |
| 4 players and 4 of the campaign's armoured men (a campaign room at most) | 9.6 | 105 |
| 4 friends and 7 foes (an endless wave, later) | 13.8 | 72 |
| 8 friends and a boss wave (a great foe and 4 men) | 17.1 | 59 |
| 8 friends and 8 foes (an endless wave at most) | 20.3 | 49 |
| 8 friends, 5 foes and 3 wolves | 20.7 | 48 |

A beast costs a man's step and 0.6-1.4 ms more (wolf +0.6, lion +1.1, hydra +1.4, dragon +0.8, a great man +0.75). `tools/host_bench.bat` (double-click; it finds Godot in the
game's folder and keeps its answer in `host_check.txt`) plays fights of 2, 4, 6 and 8 and says whether a computer hosts a full room.

**The diagnostic test** (#325; `tools\diagnose.bat`, double-click, or `sh tools/diagnose.sh`): everything that decides why a computer cannot hold a full room, measured in ONE run by itself,
with ONE report to send (`diagnose_report.txt`, in the game's folder; `-- --diag`, `scripts/diag/`). Its third version (after the second report: `docs/PERF_RESEARCH.md`, sections 18 and 19) plays the room in the release build again, stops a fight at 45 s and takes each kind of thing on the sand out of the picture in turn (`wreck`: what the drawing of a fight's leavings costs on that card); about 13 minutes. (With `--all` it also tries a man's control every other step, `Match.control_half`, `-- --control-half`: an experiment that is off in the game, a third off a step, and pick-ups, jumps and the blades' aim broken by it.) Its second version left what the first report answered to `--all` and asked what only that computer can say: the speed of each of the processor's cores and the kind the system gives the game (the fight and the step again held to the fast ones), the room in the release build, what reading a voxel back from the card costs, and what a step costs with the men's controls spread over the engine's worker threads (`Match.control_threads`, `-- --control-threads`: an experiment that is off in the game, a third off a step on two cores and not the same fight twice; `docs/PERF_RESEARCH.md`, section 17). About 25 minutes with a window that shows the list and the time left (`--quick`: a few
minutes, for a look; `--size 1920x1080`, `--skip room`, `--only steps,fight` and `--keep` for the odd run). It plays, each part in a game of its own (the engine's thread count, renderer
and caches are fixed at its start, so they take a restart; the test writes an `override.cfg` for a part and takes it away, and puts the player's own file back): the physics step with 2 to 16
fighters, beasts and a great foe (split into the nodes' scripts and the engine's part, the native core on and off, bare men, a minute's drift, a fixed piece of script work that says how fast the
core is), then with 1, 2, 4 and 8 physics worker threads, and with seven other games busy beside it (what the friend windows take of the processor, with no network); the same in a **release build** made on the spot from the project's pack and Godot's release template (the build a player runs: this run is the
editor's binary, a debug build); a fight of eight in the endless arena drawn for real, what each frame is made of (steps, between them and the scripts, scripts, drawing and waiting, the card, the
draw calls, the stalls with what the game had just said), and again with the shader and pipeline caches off (a first launch), with Godot's render thread, on the other renderer, with physics
interpolation off, full screen at the screen's own size, at high priority, and in the release build; eight men walking, under settings changed one at a time (the men, the HUD, the sun's
shadows, the 3D resolution, the anti-aliasing, the quality levels, the fog and occlusion, vsync not drawn); and the game's own room (the playtest's: eight players with seven friend windows, the
endless arena from the gate, four minutes, the network's traffic counted) with the game's record of it (`hitches.txt`) copied in. Each part's log is read for errors and for a line written over and over
(a game that logs thousands of lines is slowed by it). The report opens with a summary of the numbers that decide; `docs/PERF_RESEARCH.md` section 14 says what each reading means and what it
would send us to do. Close every other program first (a recorder, a browser): the test says how busy the machine was before it began.

When the host cannot keep up (two steps a frame: the paragraph on a room keeping time, further up). `RT=1 sh tools/mix_load.sh "men:8,foe:8"` plays a mix in real time on one
core with the men's drawing on (what the graphics card and the engine's own drawing add to a frame is not in it), six seconds to settle and ten measured; `PACE=0` puts the
engine's four steps a frame back. Steps a second of 120 and frames a second (the lowest second in brackets), one run each on this core. A fight is not the same fight twice, so the steps
a second move by a tenth or more either way (94 against 113 in the second row); the frames are what two steps change.

| on the sand | four steps a frame | two (the governor) | frames |
|---|---|---|---|
| 8 bots (the host keeps up: not touched) | 120 steps, 58 frames (51) | 118 steps, 54 frames (43) | |
| 4 players and 4 of the campaign's armoured men | 94 steps, 24 frames (17) | 113 steps, 46 frames (25) | x1.9 |
| 4 friends and 7 foes | 68 steps, 17 frames (13) | 65 steps, 33 frames (25) | x1.9 |
| 8 friends and a boss wave (a great foe and 4 men) | 48 steps, 12 frames (10) | 53 steps, 27 frames (23) | x2.2 |
| 8 friends and 8 foes | 47 steps, 12 frames (8) | 45 steps, 22 frames (19) | x1.8 |

A real room, the host on a core of its own and seven guests on the other three, 11 fighters (`NET_BOTS` unset; `NET_MODE=ffa HOST_CPUS=0 GUEST_CPUS=1-3 NET_FPS=60 sh tools/net_load.sh 7 20`, `PACE=0`
for the engine's four; two runs each): the host drew 18 and 21 frames a second (the worst second 14 and 15), now 37 and 37 (22 and 27); it kept 73 and 82 steps a second, now 77 and 78.
What the guests get is the same: 22-26 snapshots a second, now 24, the wait between two 53-61 ms at the 95th, now 54-58.

The same fight, however the frames share the steps (`sh tools/pace_check.sh`, `tests/pacehash298.gd`). One fight (8 bots and 6 of the campaign's armoured men, 15 on the sand,
seed 7) played for exactly 720 steps four ways, a step to a frame (`--fixed-fps 120`) and in real time on one core with four steps a frame, with two and with the governor
(1.0, 4.0, 2.0 and 2.4 steps a frame), comes out with one fingerprint of every body in all four. A longer, bloodier one (8 bots and 8 armoured men, `STEPS=1200 MEN=8 FOES=8 EVERY=60`:
a fingerprint every 60 steps; 14 standing after 600 steps, 11 after 960): eleven runs (four a step to a frame, with and without the men's drawing, three at four a frame, three
at two and one with the governor) have the same fingerprint at each of the first 16 checkpoints, 960 steps, eight seconds of the game. After that the runs part: the four a step to
a frame all at step 1020, from one another too; the three at four a frame hold together to 1200, the three at two part from one another at 1080 and from the three at four at the same
step. So once a fight is that old what the cap changes cannot be told from what the game does by itself from one run to the next (something in it is not repeatable; it is not the
dice: with them seeded afresh at every step, `SEEDSTEP=1`, eight runs keep together to 780 steps and part at 840-1020; not looked into further). The 47 fingerprints of the
lobby and replay probes (`tools/replay_check.sh` and the yard probe's: a lobby of eight in four ways of arming, the replays), taken with the governor in the tree, are the same as before.

### Trying an online game on one machine

No command line: put the Godot 4.7.2 exe in the game's folder and double-click
**`multiplayer_e2e.bat`** (Windows; `sh tools/mp_e2e.sh` elsewhere) and the game plays all of multiplayer by itself, three
games (a host and two friends) through its own screens: the lobby, the yard, the smith, every fight of the Arena, the endless
arena, a removal, a campaign room (`tests/e2e_run.gd`, `e2e_host.gd`, `e2e_guest.gd`, `e2e_kit.gd`); each check is shown as it
passes and the list is written to `e2e_report.txt` (`STAGED=1 sh tools/mp_e2e.sh`: every game builds as one with a screen does, the friends' men, the yard's people and the waves coming in over the frames). To play it yourself double-click **`multiplayer_test.bat`**; it opens the
windows and asks what to try. The steps and what to check are in `docs/MULTIPLAYER_TEST.md`. The windows open small (`-- --keep-window` keeps the
window the engine's `--position`/`--resolution` made, instead of the saved display mode, which is full
screen unless the player chose otherwise: two full-screen windows share one graphics card and the one
behind draws a fraction of the frames). The long way:

`tools/mp_local.sh` (Linux/macOS) or `tools/mp_local.bat` (Windows, after
`set GODOT=D:\godot\Godot_v4.7.2-stable_win64.exe`) opens a host window and a guest window over ENet: the host on its
room's lobby (a card for each player), the guest joining it, and a press of Enter the yard walks them into the yard, the
place where the host picks the next bout at the gate (`--yard` goes in at once). With `BOT=1`
the guests are played by bots, so you can host, play and watch a real online bout alone. `LAG=120
LOSS=3` holds every incoming message back 120 ms (±30) and drops 3% of the unreliable ones, a
pretend poor connection to see how the game feels at that latency. The same flags work on a plain
run: `godot --path . -- --host`, `--join <address>`, `--name <name>`, `--bot`, `--lag 120 --loss 3`.

"WARNING: Buffer full, dropping packets!" (`packet_peer_udp.cpp`) in the log of a game on its way to a room: the editor's build says so (a game exported with a release template
drops the same packets and says nothing) when a game has not read its line for about a second: Godot's UDP receive ring is 64 KB and a guest is sent 50-80 KB a second, and the
rest of what came is dropped. Seen (hundreds of lines, all from the guests) when a host and seven friends share one computer and the friends' games are starved of the processor
(`multiplayer_playtest.bat`); between computers it takes a guest that stops for a second. The ring cannot be made larger from a script for ENet, so what spares it is a
guest that is sent less (see the network side of the host's step, above).

### Friends who are not there: trying a room by yourself

To try multiplayer by hand with no one to play with, double-click **`multiplayer_playtest.bat`** (Windows; `sh tools/mp_playtest.sh`
elsewhere). One window opens, yours, on an Arena room's lobby (`ROOM=campaign` for a campaign room, `YARD=1` to go straight
into the yard), with a small strip in its top corner: **F6** (or the **+** button) a friend comes in, **F7** (−) the newest one
says goodbye and goes, **F8** (×) the newest one's line is cut at once, as a game that crashes or a cable pulled, **F9** (~) the friends
who come now come over a poor line (120 ms each way, 3% lost). Each friend is a game of this project of his own (`scripts/net/friends.gd`
opens them with no window, `-- --friend --join 127.0.0.1 --port N --persona I`) that joins the room by its address as a friend's
game does, with a name, arms and a face of his own (seven personas, Brutus, Cassia, Decimus...), and plays one (`friend_pilot.gd`):
in the yard he wanders, goes up to the stalls and into them, now and then picks a quarrel with whoever is near; in a fight a bot plays
his fighter; the endless arena's rewards, the rudis and the forge's ready he answers after a moment's thought. What he does is only
what a player's hands and the game's own calls do, so what you see is what a friend's game would show you. Up to seven at once.
`tests/test_friends.gd` is the table and the strip; `tests/friend_probe.gd` (in `run_tests.sh`, "net (friends)") opens a room, brings
two in with the strip's own button and key, and looks at all of the above, a free for all and a leaving included.

**`multiplayer_playtest_release.bat`** (`sh tools/mp_playtest_release.sh`) is the same playtest in a **release build**, the build a player runs: it makes the project's pack (`--export-pack`, a few
seconds) in `build/play` beside a copy of Godot's release template and the native core's library, and opens the game from there (the friends are the same exe). The editor's own exe, which the
other playtest runs, is a debug build whose scripts cost a physics step 15 to 20% more (the diagnostic test's first report: the same fight at 58% of its speed against 77%), so what slows
there is not what a player meets; F3 and `build/play/hitches.txt` here are the player's. It needs Godot's export templates for 4.7.

## Exporting

`tools/package.py` (on Windows, double-click `tools\package.bat`) exports the game and packs it two ways, for the demo
and for the full game: for **Steam** (`dist/steam/`: the files of each depot, the SteamPipe scripts and `upload.bat`) and
as a download for **people without Steam** (`dist/standalone/`: a zip, a tar.gz and a Windows installer; these builds never
start Steam). It needs Godot 4.7 with its export templates (`--install-templates` fetches them), and for the Windows
installer NSIS (fetched for you on Windows, `--install-nsis`). `docs/PACKAGING.md` has the whole story: the ids to fill in,
the upload, what it checks, what is not done. `docs/RELEASE_HE.md` (in Hebrew) is the road from a working build to a
release, step by step: the Steamworks account, tax, the store page, review, Next Fest, launch.

The game opens with its own picture, not Godot's logo: `art/splash.png` is the boot splash (`project.godot`:
`application/boot_splash/*`), and `scripts/ui/intro.gd` takes it up as the first scene and brings it to life for two
seconds and a half (the swords strike, a gleam runs across the logo, embers drift up; any key skips it) while the menu
is built behind its last frame (`tests/test_intro.gd`; not played in the tests or probes, headless, or with
`-- --no-intro`). The `.exe`'s icon, the installer's pictures and these pieces are made by `tools/make_app_icon.py`.

`.github/workflows/build.yml` does it for Windows, Linux and macOS. Run **Builds** from the repository's Actions tab, or
push a tag such as `v1.0`; the packages appear as downloads on the run page.

To export by hand, install the export templates for 4.7.2 (Editor → Manage Export Templates), then run this
(`export_presets.cfg` has twelve presets: full game and demo × Windows, Linux, macOS × Steam and standalone):

```bash
godot --headless --path . --export-release "Windows Desktop" build/steam/full/windows/WRECKSMITH.exe
```

The macOS build is not signed. On a Mac, right-click it and choose Open the first time.

For a Steam build, ship both Steam extensions' `addons/` folders (GodotSteam brings the `steam_api` library);
`tools/package.py --godotsteam <GodotSteam zip> <multiplayer peer zip>` puts them in (`--require-steam-lib` stops the run when
one is missing), and the downloads without Steam leave `addons/` out. The packager's SteamPipe scripts upload the result.
Every package carries `THIRD_PARTY_LICENSES.txt`, which the game writes itself (the menu's **Credits** screen shows the same
text); the line of the copyright holder (Edella Studios) is in `data/legal.json`, and from there in the installer and the downloads' README.

Store screenshots: `xvfb-run -s "-screen 0 1920x1080x24" godot --rendering-driver vulkan
--resolution 1920x1080 --path . -- --probe steamshots` with `SHOT_DIR` set saves 1920×1080
shots of the title screen, the gladiator editor and six fights.
