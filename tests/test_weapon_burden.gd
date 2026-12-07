extends Node
## What a man's arm carries, and what it does with what it cannot (the owner, weight C+D: "training with the trainer must really change how heavy a weapon a gladiator can lift and how fast he
## can swing it"). A weapon asks of the hand its weight times how far its centre is from the grip; an ordinary man's arm carries two kilogram metres of it (both hands on the haft 1.7 times that), and
## that goes with his strength, the trainer's Vis in it (Fighter.carry_share, CARRY_MOMENT). A weapon that asks no more than 0.6 of that is carried exactly as it always was: a gladius, an axe, a longsword
## or a zweihander in an ordinary hand. What it asks over, the share of itself the arm keeps with it falls (the war hammer, the ram, the sceptre, the golden spork and the two-person sword are over it for
## an ordinary man, the mace a little), and that share is taken from the strength the arm is told (Fighter.arm_str) and from its function (_drive_arm's af): the heavy weapon is held and swung worse by a weak
## man, and better by a trained one. (That the core's drive and the script's come to the same with it is tests/test_native.gd's, whose war hammer and zweihander are over and under the line.)

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## A match with one man holding `main` (and `off`), of `strength` times a man.
func _man(main: String, strength: float, off := "") -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 1, "decrees": [], "hazards": [], "loadout": {"main": main, "off": off}})
	var f: Fighter = m.me.f
	f.mods.strength = strength
	m.me.drive = func(_e): return {}
	await _steps(30)
	return {"m": m, "f": f}

func _done(man: Dictionary) -> void:
	(man.m as Match).queue_free()
	await get_tree().process_frame

## One man of `strength` swings `design` (the guard, the weapon raised, then the stroke with the button down): how fast the far end of it goes (m/s) before it touches anything, the sand included, and the
## time its head takes to come down to a man's middle (s; 1.25 is never).
func _swing(design: String, strength: float) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 1, "decrees": [], "hazards": [], "loadout": {"main": design, "off": ""}})
	var f: Fighter = m.me.f
	f.mods.strength = strength
	var inp := {"main": {"x": 0.0, "y": 0.2}, "power": false}
	m.me.drive = func(_e): return inp
	await _steps(60)
	var w: Weapon = f.weapons[f.two_side]
	inp.main = {"x": 0.0, "y": -0.6}
	await _steps(120)
	inp.main = {"x": 0.0, "y": 1.4}
	await _steps(150)
	inp.main = {"x": 0.0, "y": -1.0}
	inp.power = true
	var best := 0.0
	var touched := false
	var td := 1.25
	for i in 150:
		await get_tree().physics_frame
		var tip: Vector3 = w.global_transform * Vector3(0, w.reach, 0)
		if td >= 1.25 and tip.y < 0.9:
			td = float(i + 1) / 120.0
		if w.get_contact_count() > 0 or tip.y < 0.12:
			touched = true
		if not touched:
			best = maxf(best, (w.linear_velocity + w.angular_velocity.cross(tip - w.global_position)).length())
	m.queue_free()
	await get_tree().process_frame
	return {"td": td, "tip": best}

func test_the_arm_is_as_it_was_until_the_weapon_asks_more_than_it_carries() -> void:
	var out := {}
	for design in ["dagger", "gladius", "axe", "longsword", "zweihander", "mace", "ram", "twoPersonSword", "scepter", "warhammer"]:
		var man: Dictionary = await _man(design, 1.0)
		var f: Fighter = man.f
		out[design] = f.carry_share(f.weapons[f.two_side])
		await _done(man)
	var line := ", ".join(PackedStringArray(out.keys().map(func(k): return "%s %.3f" % [k, out[k]])))
	# (A greatsword, 4.6 kg and 1.48 m, asks as much of the end of his arm as a war hammer, 8.9 kg and 0.83 m: Fighter.CARRY_REACH, the owner's "a gladiator who swings a greatsword swings it so fast even when he is untrained": a quarter of it
	# is not kept by an ordinary man, and a longsword's is all but.)
	t.check(out.dagger == 1.0 and out.gladius == 1.0 and out.axe == 1.0 and out.longsword > 0.97, "an ordinary man's arm keeps all of itself with a dagger, a gladius or an axe, to the bit, and all but a hundredth of it with a longsword (%s)" % line)
	t.check(out.zweihander > 0.65 and out.zweihander < 0.8, "and a quarter less of itself with a zweihander (%.2f)" % out.zweihander)
	t.check(out.mace > 0.9 and out.mace < 0.99, "a mace asks nearly all it carries and takes a twentieth of it")
	t.check(out.warhammer < 0.7 and out.scepter < 0.72 and out.twoPersonSword < 0.78 and out.ram < 0.78, "a war hammer, a sceptre, a two-person sword and a ram ask more than it carries, and it keeps under four fifths of itself with them (%.2f, %.2f, %.2f, %.2f)" % [out.warhammer, out.scepter, out.twoPersonSword, out.ram])
	var man2: Dictionary = await _man("gladius", 1.0, "scutum")
	var f2: Fighter = man2.f
	var shield: Weapon = f2.weapons[f2.two_off()]
	t.check(shield != null and shield.is_shield and f2.carry_share(shield) == 1.0 and f2.carry_share(null) == 1.0, "a shield, or an empty hand, is not weighed")
	await _done(man2)

func test_what_the_trainer_teaches_is_what_the_arm_carries() -> void:
	var trained := float(Training.mods_of({"vis": 30}).get("strength", 1.0))
	var got := {}
	var share := {}
	for s in [0.6, 1.0, trained]:
		var man: Dictionary = await _man("warhammer", s)
		var f: Fighter = man.f
		var w: Weapon = f.weapons[f.two_side]
		got[s] = f.arm_str(w)
		share[s] = f.carry_share(w)
		await _done(man)
	t.check(trained > 1.25, "the trainer's Vis at its limit makes a man %.2f times as strong" % trained)
	t.check(share[0.6] < share[1.0] and share[1.0] < share[trained], "the share of itself the arm keeps with the war hammer: %.2f of a weak man (0.6), %.2f of an ordinary one, %.2f of one trained to the limit" % [share[0.6], share[1.0], share[trained]])
	t.check(got[trained] / got[1.0] > 1.5, "the strength of that arm: %.2f, %.2f and %.2f: the trained man gains x%.2f with the war hammer, more than the x%.2f of his strength" % [got[0.6], got[1.0], got[trained], got[trained] / got[1.0], trained])
	t.check(share[0.6] < 0.5, "while a weak man's arm keeps under half of itself with it (%.2f)" % share[0.6])

func test_both_arms_of_a_two_handed_hold_and_each_of_two_one_handed_ones_carry_what_they_hold() -> void:
	var man: Dictionary = await _man("warhammer", 1.0)
	var f: Fighter = man.f
	var sh: float = f.carry_share(f.weapons[f.two_side])
	t.check(f.two_handed and f.arm_burden(f.two_side) == sh and f.arm_burden(f.two_off()) == sh and sh < 0.7, "both arms of a man holding the war hammer in both hands share its load (%.2f each)" % sh)
	await _done(man)
	var man2: Dictionary = await _man("scepter", 1.0, "dagger")
	var f2: Fighter = man2.f
	t.check(not f2.two_handed and f2.arm_burden(f2.two_side) < 0.72 and f2.arm_burden(f2.two_off()) == 1.0, "one-handed, the sceptre's arm (%.2f) carries it and the dagger's arm (%.2f) is as it was" % [f2.arm_burden(f2.two_side), f2.arm_burden(f2.two_off())])
	await _done(man2)

func test_a_heavy_weapon_is_swung_slower_by_a_weaker_arm_and_a_light_one_the_same() -> void:
	var trained := float(Training.mods_of({"vis": 30}).get("strength", 1.0))
	var weak: Dictionary = await _swing("warhammer", 0.6)
	var plain: Dictionary = await _swing("warhammer", 1.0)
	var strong: Dictionary = await _swing("warhammer", trained)
	print("   war hammer, the head's free-air top speed %.1f / %.1f / %.1f m/s, its downswing %.2f / %.2f / %.2f s (strength 0.6 / 1.0 / %.2f)" % [weak.tip, plain.tip, strong.tip, weak.td, plain.td, strong.td, trained])
	t.check(weak.tip < 0.85 * strong.tip and plain.tip < 0.97 * strong.tip and plain.tip > 1.1 * weak.tip, "the war hammer's head goes at %.1f m/s at the most in a weak man's hands, %.1f in an ordinary man's and %.1f in the hands of one trained to the limit" % [weak.tip, plain.tip, strong.tip])
	t.check(weak.td > 1.3 * strong.td and plain.td > 1.05 * strong.td, "and it takes %.2f s to come down to a man's middle in a weak man's hands, %.2f in an ordinary man's, %.2f in a trained man's" % [weak.td, plain.td, strong.td])
	var sw: Dictionary = await _swing("scepter", 0.6)
	var sp: Dictionary = await _swing("scepter", 1.0)
	var ss: Dictionary = await _swing("scepter", trained)
	t.check(sw.tip < 0.8 * ss.tip and sp.tip < 0.92 * ss.tip, "the sceptre, in one hand: %.1f, %.1f and %.1f m/s" % [sw.tip, sp.tip, ss.tip])
	var gw: Dictionary = await _swing("gladius", 0.6)
	var gs: Dictionary = await _swing("gladius", trained)
	t.check(gw.tip > 0.9 * gs.tip, "while a gladius, which asks under half of what a weak man's arm carries, is swung at %.1f m/s by a weak man and %.1f by a trained one: the strength it always made" % [gw.tip, gs.tip])
	var man: Dictionary = await _man("gladius", 0.6)
	var f: Fighter = man.f
	t.check(f.carry_share(f.weapons[f.two_side]) == 1.0 and f.arm_str(f.weapons[f.two_side]) == 0.6, "and the arm keeps all of itself with it")
	await _done(man)

## What a weapon's length asks of the arm besides its hang (Fighter.CARRY_REACH, the owner: "a gladiator who swings a greatsword swings it so fast even when he is untrained", "he manages it in one hand, which is
## not logical at the start of the campaign", "why is swinging a hammer harder than swinging a giant sword"): a greatsword's weight is near its hilt and the hang said it was as easy to carry as a gladius, and
## its far end went round at 40 m/s (a gladius' 22). The weight times the length, over what a light weapon has, is a second ratio, and the share is taken from the larger: a greatsword asks of the end of the
## arm what a war hammer does, a longsword, a falx, an executioner's axe, an axe and a mace no more than they did, a gladius nothing.
func test_a_greatsword_asks_of_an_untrained_arm_what_a_war_hammer_does() -> void:
	var trained := float(Training.mods_of({"vis": 30}).get("strength", 1.0))
	var share := {}
	for entry in [["zweihander", 1.0, ""], ["zweihander", trained, ""], ["zweihander", 1.0, "roundShield"], ["zweihander", trained, "roundShield"], ["warhammer", 1.0, ""], ["longsword", 1.0, ""], ["longsword", 1.0, "roundShield"], ["falx", 1.0, ""], ["executionerAxe", 1.0, ""], ["gladius", 0.6, ""]]:
		var man: Dictionary = await _man(entry[0], entry[1], entry[2])
		var f: Fighter = man.f
		share["%s %.2f %s" % [entry[0], entry[1], entry[2]]] = f.carry_share(f.weapons[f.two_side])
		await _done(man)
	var gs_u: float = share["zweihander 1.00 "]
	var gs_t: float = share["zweihander %.2f " % trained]
	var gs_1: float = share["zweihander 1.00 roundShield"]
	var gs_1t: float = share["zweihander %.2f roundShield" % trained]
	var hammer: float = share["warhammer 1.00 "]
	print("   the arm keeps of itself, untrained / trained: greatsword in two hands %.2f / %.2f, in one %.2f / %.2f; war hammer %.2f; longsword %.2f (one hand %.2f); falx %.2f; executioner's axe %.2f; gladius of a weak man %.2f" % [gs_u, gs_t, gs_1, gs_1t, hammer, share["longsword 1.00 "], share["longsword 1.00 roundShield"], share["falx 1.00 "], share["executionerAxe 1.00 "], share["gladius 0.60 "]])
	t.check(gs_u < 0.8 and gs_u > 0.6 and absf(gs_u - hammer) < 0.15, "an untrained man's arm keeps %.2f of itself with a greatsword in both hands and %.2f with a war hammer: of a kind, a greatsword not the one twice as easy" % [gs_u, hammer])
	t.check(gs_t > gs_u + 0.08 and gs_t < 0.95, "a trained one's keeps more of itself with it (%.2f), and not all" % gs_t)
	t.check(gs_1 < 0.6 and gs_1 < gs_u - 0.15 and gs_1t > gs_1, "in one hand, a shield on the other, it keeps %.2f (trained %.2f): a greatsword is not carried like a gladius" % [gs_1, gs_1t])
	t.check(share["longsword 1.00 "] > 0.97 and share["falx 1.00 "] > 0.97 and share["executionerAxe 1.00 "] > 0.97, "and the longsword, the falx and the executioner's axe in both hands are as they were (%.2f, %.2f, %.2f)" % [share["longsword 1.00 "], share["falx 1.00 "], share["executionerAxe 1.00 "]])
	t.check(share["longsword 1.00 roundShield"] > 0.8, "a longsword in one hand with a shield loses a tenth (%.2f)" % share["longsword 1.00 roundShield"])
	t.check(share["gladius 0.60 "] == 1.0, "a gladius asks nothing of even a weak arm")

func test_a_greatsword_goes_round_slower_in_an_untrained_hand() -> void:
	var trained := float(Training.mods_of({"vis": 30}).get("strength", 1.0))
	Fighter.swing_burden_on = false
	var free_u: Dictionary = await _swing("zweihander", 1.0)
	Fighter.swing_burden_on = true
	var held_u: Dictionary = await _swing("zweihander", 1.0)
	var held_t: Dictionary = await _swing("zweihander", trained)
	var gl: Dictionary = await _swing("gladius", 1.0)
	print("   the greatsword's far end, untrained: %.1f m/s (%.1f without the length's burden), trained %.1f, a gladius %.1f" % [held_u.tip, free_u.tip, held_t.tip, gl.tip])
	t.check(held_u.tip < 0.9 * free_u.tip, "an untrained man's greatsword goes round at %.1f m/s at the most, not %.1f" % [held_u.tip, free_u.tip])
	t.check(held_t.tip > held_u.tip * 1.05, "a trained man's at %.1f" % held_t.tip)
