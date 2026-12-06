extends Node
## What a weapon weighs, and how fast it is swung, drive what it does (user, #442: check that mass and swing speed affect the damage and the destruction of players, and that the heavier a
## weapon is the harder it is to lift and to swing). Measured here on one man swinging one design of weapon, in three materials, at a man who stands where its head comes down: the heavier it
## is the harder the blow it lands and the more voxels it destroys, the slower the hand that swings it goes (the arm's handling falls; past what the arm carries, tests/test_weapon_burden.gd's, a good deal more), and the faster the same weapon is swung (by a stronger arm) the harder it lands.
## (Not measured here, because it is not so: how long the heavy weapon takes to be raised from the guard. A lead hammer came up as fast as a wooden one. What a stroke costs in breath, by what the
## weapon weighs, is tests/test_weapon_breath.gd's: see README, "Weapon weight".)

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## One man (as strong as `strength` times a man) swings `design` made of `material` (the preset's own if "") at a man who stands a weapon's length from him: the weapon's mass, the arm's
## handling of it (1 free, 0 a dead weight), the speed of his hand and of the weapon's far end at most (m/s), the hardest blow's J, the blows landed and the voxels destroyed.
func _swing(design: String, material: String, strength := 1.0) -> Dictionary:
	var kind: Variant = design
	if material != "":
		var d: Dictionary = Data.preset(design).duplicate(true)
		for v in d.voxels:
			if v[4] != "grip":
				v[3] = material
		kind = d
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": kind, "off": ""}})
	var me: Fighter = m.me.f
	if strength != 1.0:
		me.mods.strength = strength
	var inp := {"main": {"x": 0.0, "y": 0.2}, "power": false}
	m.me.drive = func(_e): return inp
	await _steps(60)
	var w: Weapon = me.weapons.R
	var mass: float = w.mass
	var handling: float = float(me.handling.get("R", 1.0))
	var dist := 0.45 + 0.8 * float(w.reach)
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": me.torso.global_position + Vector3(0, -0.9, 0) + Vector3(0, 0, dist), "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	var v: Fighter = e.f
	await _steps(60)
	var lost := [0]
	v.voxels_lost.connect(func(_f, _pi, idx, _o): lost[0] += idx.size())
	var hits := []
	m.combat.hit.connect(func(h):
		if h.get("char") == v and h.get("weapon") != null and is_instance_valid(h.weapon) and h.weapon.holder == me:
			hits.append(float(h.J)))
	# the guard, then the weapon raised, then the stroke
	inp.main = {"x": 0.0, "y": -0.6}
	await _steps(120)
	inp.main = {"x": 0.0, "y": 1.4}
	await _steps(150)
	inp.main = {"x": 0.0, "y": -1.0}
	inp.power = true
	var hand := 0.0
	var tip_speed := 0.0
	for i in 150:
		await get_tree().physics_frame
		hand = maxf(hand, w.linear_velocity.length())
		var tip: Vector3 = w.global_transform * Vector3(0, w.reach, 0)
		tip_speed = maxf(tip_speed, (w.linear_velocity + w.angular_velocity.cross(tip - w.global_position)).length())
	var jmax := 0.0
	for j in hits:
		jmax = maxf(jmax, j)
	m.queue_free()
	await get_tree().process_frame
	return {"mass": mass, "handling": handling, "hand": hand, "tip": tip_speed, "J": jmax, "blows": hits.size(), "voxels": lost[0]}

func _line(label: String, r: Dictionary) -> String:
	return "%s %.1f kg: handling %.2f, hand %.1f m/s, far end %.1f m/s, %d blows, J at most %.0f, %d voxels destroyed" % [label, r.mass, r.handling, r.hand, r.tip, r.blows, r.J, r.voxels]

func test_a_heavier_weapon_of_one_design_lands_harder_and_destroys_more() -> void:
	var wood: Dictionary = await _swing("hammer", "wood")
	var iron: Dictionary = await _swing("hammer", "iron")
	var lead: Dictionary = await _swing("hammer", "lead")
	print("   ", _line("wooden hammer", wood), "\n   ", _line("iron hammer", iron), "\n   ", _line("lead hammer", lead))
	t.check(wood.mass < iron.mass and iron.mass < lead.mass, "the same hammer is heavier in iron than in wood and heavier in lead than in iron (%.1f, %.1f, %.1f kg)" % [wood.mass, iron.mass, lead.mass])
	t.check(lead.blows >= 1 and wood.blows >= 1, "each of them lands a blow (%d, %d)" % [wood.blows, lead.blows])
	t.check(lead.J > 1.5 * wood.J, "the lead hammer lands a blow of %.0f and the wooden one of %.0f: the weight is the blow" % [lead.J, wood.J])
	t.check(lead.voxels > wood.voxels and lead.voxels >= 20, "and the lead one destroys %d voxels where the wooden one destroys %d" % [lead.voxels, wood.voxels])

func test_a_heavier_weapon_is_swung_by_a_slower_hand_the_arm_labouring_under_it() -> void:
	# (A strong man, 2.0 times as strong: the lead axe, 14.8 kg in one hand, is more than an ordinary arm carries, and what an arm does with what it does not carry is
	# tests/test_weapon_burden.gd's; here it is swung by an arm that can, slowly, and lands the harder for it.)
	var wood: Dictionary = await _swing("axe", "wood", 2.0)
	var lead: Dictionary = await _swing("axe", "lead", 2.0)
	print("   ", _line("wooden axe", wood), "\n   ", _line("lead axe", lead))
	t.check(lead.handling < 0.6 * wood.handling, "the arm handles the lead axe at %.2f and the wooden one at %.2f" % [lead.handling, wood.handling])
	t.check(lead.hand < 0.85 * wood.hand, "and the hand that swings the lead axe goes at %.1f m/s at most where the wooden one's goes at %.1f" % [lead.hand, wood.hand])
	t.check(lead.J > wood.J, "all the same the heavy one lands harder (%.0f against %.0f)" % [lead.J, wood.J])
	var wood1: Dictionary = await _swing("axe", "wood")
	var lead1: Dictionary = await _swing("axe", "lead")
	t.check(lead1.hand < 0.5 * wood1.hand, "in an ordinary man's hand the lead axe is more than the arm carries: it goes at %.1f m/s at most where the wooden one goes at %.1f" % [lead1.hand, wood1.hand])

func test_the_same_weapon_swung_faster_lands_harder() -> void:
	# (a weaker arm swings it slower: the same gladius in the hand of a man 0.4 as strong and of one 1.8 times)
	var slow: Dictionary = await _swing("gladius", "", 0.4)
	var fast: Dictionary = await _swing("gladius", "", 1.8)
	print("   ", _line("gladius, a weak arm", slow), "\n   ", _line("gladius, a strong arm", fast))
	t.check(fast.tip > 1.25 * slow.tip, "swung by the strong arm the far end of the blade goes at %.1f m/s at most, by the weak one at %.1f" % [fast.tip, slow.tip])
	t.check(fast.J > 1.4 * slow.J, "and the blow is %.0f against %.0f" % [fast.J, slow.J])
	t.check(fast.voxels > slow.voxels, "and it destroys %d voxels against %d" % [fast.voxels, slow.voxels])
