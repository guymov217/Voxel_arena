extends Node
## A bot who can fight goes for the place his foe's armour is gone from (the owner's pick: "aim by armour and by what has fallen off it"): the head of a man in a cuirass and greaves, the trunk of a man in a
## helmet and greaves, a plate knocked off a man's trunk opens it. A man with no armour anywhere gets the aim bots have always had. And a weak arm's heavy weapon is back later than a strong arm's: the recovery
## of a blow follows the arm's share of what it carries (Fighter.carry_share, Bot.tempo_of).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.state = "dead"
	return m

func _man(m: Match, armor: Array, main := "", mods := {}, pos := Vector3(0, 0, 0), diff := 0.9) -> Dictionary:
	var e = m.spawn_fighter({"kind": "bot", "name": "M", "loadout": {"main": main, "off": "", "armor": armor}, "team": 1, "pos": pos, "yaw": 0.0, "diff": diff})
	for k in mods:
		e.f.mods[k] = mods[k]
	return e

func test_a_man_is_open_where_his_armour_is_not() -> void:
	var m := _match()
	var a := _man(m, ["lorica", "greaves"], "", {}, Vector3(0, 0, 0))
	var b := _man(m, ["helmet", "lorica", "greaves"], "", {}, Vector3(4, 0, 0))
	var c := _man(m, [], "", {}, Vector3(8, 0, 0))
	var d := _man(m, ["helmet", "lorica"], "", {}, Vector3(12, 0, 0))
	await _steps(120)
	var ra := Bot.open_regions(a.f)
	t.check(ra.has("head") and not ra.has("chest"), "a cuirass and greaves: open at the head, closed at the trunk (%s)" % str(ra))
	t.check(Bot.open_regions(c.f).is_empty(), "no armour anywhere: nothing to choose by (%s)" % str(Bot.open_regions(c.f)))
	var rb := Bot.open_regions(b.f)
	t.check(rb == ["legs"], "helmet, cuirass and greaves: the thighs are bare, the one open place (%s)" % str(rb))
	var rd := Bot.open_regions(d.f)
	t.check(rd == ["legs"], "helmet and cuirass: open at the legs (%s)" % str(rd))
	m.queue_free()

func test_a_plate_knocked_off_opens_the_place_it_covered() -> void:
	var m := _match()
	var a := _man(m, ["helmet", "lorica", "greaves"], "", {}, Vector3(0, 0, 0))
	await _steps(120)
	var f: Fighter = a.f
	f.shed_armor(f.by_name["thighL"], Vector3.DOWN)
	f.shed_armor(f.by_name["thighR"], Vector3.DOWN)
	t.check(Bot.open_regions(f).is_empty() or not Bot.open_regions(f).has("head"), "(the helmet on, the head is closed: %s)" % str(Bot.open_regions(f)))
	f.shed_armor(f.head, Vector3.UP)
	await _steps(4)
	var r := Bot.open_regions(f)
	t.check(r.has("head"), "the helmet off, his head is open (%s)" % str(r))
	f.shed_armor(f.torso, Vector3.FORWARD)
	await _steps(4)
	r = Bot.open_regions(f)
	t.check(r.is_empty() or r.size() >= 2, "and with the cuirass gone too nothing is open more than the rest (%s)" % str(r))
	m.queue_free()

func test_a_skilled_bot_aims_at_the_open_head_and_a_novice_does_not_care() -> void:
	var m := _match()
	var foe := _man(m, ["lorica", "greaves"], "", {}, Vector3(0, 0, 2))
	var e := _man(m, [], "gladius", {}, Vector3(0, 0, 0), 0.95)
	var n := _man(m, [], "gladius", {}, Vector3(6, 0, 0), 0.1)
	await _steps(120)
	var heads := {"skilled": 0, "novice": 0, "skilled_off": 0}
	var runs := 120
	var me: Vector3 = e.f.torso.global_position
	for k in runs:
		var b: Bot = e.bot
		b.stab_at = "chest"
		b._aim_for(foe.f, me, false)
		if b.aim_pick != null and float(b.aim_pick) > 0.3:
			heads.skilled += 1
		var nb: Bot = n.bot
		nb.stab_at = "chest"
		nb._aim_for(foe.f, n.f.torso.global_position, false)
		if nb.aim_pick != null and float(nb.aim_pick) > 0.3:
			heads.novice += 1
	Bot.open_on = false
	for k in runs:
		var b: Bot = e.bot
		b.stab_at = "chest"
		b._aim_for(foe.f, me, false)
		if b.aim_pick != null and float(b.aim_pick) > 0.3:
			heads.skilled_off += 1
	Bot.open_on = true
	print("   head aimed at in %d picks: skilled %d, novice %d, skilled without the rule %d" % [runs, heads.skilled, heads.novice, heads.skilled_off])
	t.check(heads.skilled >= int(runs * 0.6), "a skilled bot aims at the open head in most picks (%d of %d)" % [heads.skilled, runs])
	t.check(heads.skilled >= heads.skilled_off + int(runs * 0.25), "(against %d of %d with his old coin)" % [heads.skilled_off, runs])
	t.check(heads.novice <= int(runs * 0.1), "a novice does not look for it (%d of %d)" % [heads.novice, runs])
	m.queue_free()

func test_a_weak_arm_with_a_heavy_weapon_is_ready_later_than_a_strong_one() -> void:
	var m := _match()
	var weak := _man(m, [], "zweihander", {"strength": 0.6}, Vector3(0, 0, 0))
	var strong := _man(m, [], "zweihander", {"strength": 1.4}, Vector3(6, 0, 0))
	var light := _man(m, [], "gladius", {"strength": 0.6}, Vector3(12, 0, 0))
	await _steps(60)
	var ws: float = weak.f.carry_share(weak.f.weapons.R)
	var ss: float = strong.f.carry_share(strong.f.weapons.R)
	var ls: float = light.f.carry_share(light.f.weapons.R)
	t.check(ws < ss and ls >= 0.99, "a weak arm carries a zweihander with a smaller share (%.2f) than a strong one (%.2f), a gladius with all of it (%.2f)" % [ws, ss, ls])
	t.check(is_equal_approx(Bot.tempo_of(1.0), 1.0) and Bot.tempo_of(0.5) > 1.9 and Bot.tempo_of(0.1) <= 2.23, "the time to be ready again is as it was for an arm that carries all, up to 2.2 times for one that carries half and less (%.2f, %.2f)" % [Bot.tempo_of(0.5), Bot.tempo_of(0.1)])
	t.check(Bot.tempo_of(ws) > Bot.tempo_of(ss), "so the weak man is ready later (%.2f against %.2f)" % [Bot.tempo_of(ws), Bot.tempo_of(ss)])
	m.queue_free()
