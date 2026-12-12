extends Node
## Advance only the orders, with the fighters kept in reach. A contact
## deliberately supplied between release and recovery stands for a block.

var t
const DT := 1.0 / 120.0

func _fight(kind: String, boss := true) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "headless": true, "training": {"enemy": "none"}, "seed": 5, "decrees": [], "hazards": []})
	var e: Dictionary = m.spawn_fighter(m.enemy_spec({"e": kind, "boss": boss}, 0, 1))
	var f: Fighter = e.f
	var bot: Bot = e.bot
	var man: Fighter = m.me.f
	man.teleport(Vector3.ZERO)
	f.teleport(Vector3(0, 0, f.S * 0.8))
	f.yaw = PI
	bot.grab_cool = 30.0
	bot.think = 0.0
	return {"f": f, "bot": bot, "man": man}

func _step(sc: Dictionary) -> Dictionary:
	sc.f.boss_step(DT, false)
	return sc.bot.update(DT, sc.man)

func test_a_missed_mace_leaves_talos_open_even_at_point_blank_range() -> void:
	var sc := _fight("talos")
	var f: Fighter = sc.f
	var bot: Bot = sc.bot
	_step(sc)
	t.check(f.boss_warn_t >= 0.5 and f.boss_warn_kind == bot.giant_kind, "a real wind-up before the announced blow")
	var draw := 0.0
	var pose := 0.0
	for i in 480:
		var inp := _step(sc)
		if bot.key == 0:
			draw += DT
			pose = maxf(pose, maxf(absf(inp.main.x), absf(inp.main.y)))
		if f.boss_open_t > 0.0:
			break
	t.check(draw >= 0.48 and pose > 0.6, "the arm makes a visible draw before release")
	t.check(f.boss_open_t >= 1.2 and f.boss_warn_t == 0.0, "missing leaves more than a second to reach Talos's heel")
	sc.man.teleport(Vector3(0, 0, f.S * 0.6))
	bot.grab_cool = 0.0
	var quiet := true
	for i in 120:
		var inp := _step(sc)
		quiet = quiet and bot.state != "attack" and not inp.power and inp.mx == 0.0 and inp.mz == 0.0
		for action in ["shove", "kick", "grab", "jabR", "jabL", "ability"]:
			quiet = quiet and not inp.get(action, false)
	t.check(quiet, "no grab, jab, shove, retreat or next attack during the opening")
	for i in 40:
		_step(sc)
	t.check(f.boss_open_t <= 0.0 and f.boss_warn_kind == "shove", "only afterwards does the boss draw the hands in for a spacing shove")

func test_a_minotaur_follows_a_block_but_never_a_miss() -> void:
	var sc := _fight("minotaur")
	var bot: Bot = sc.bot
	var f: Fighter = sc.f
	var first := bot._boss_draw_time(0.8)
	t.check(first > 0.8, "a slightly longer draw for the Minotaur")
	for phase in [1, 2, 3]:
		f.boss_phase = phase
		f.boss_open_t = 0.0
		bot.think = 0.0
		bot.recover_t = 0.0
		var releases := 0
		for i in 1400:
			var before := bot.key
			_step(sc)
			if before == 0 and bot.key == 1:
				releases += 1
				if releases < phase or phase == 1:
					f.boss_contact += 1
			if releases > 0 and bot.state != "attack":
				break
		t.eq(releases, phase, "phase %d has a bounded series of confirmed attacks" % phase)
		t.eq(f.boss_open_t > 0.0, phase > 1, "a block does not count as a miss")
	t.check(bot._boss_draw_time(0.8) < first and f.boss_open_t >= 1.0, "faster last phase with a longer opening")

func test_the_titan_varies_the_line_of_attack() -> void:
	var sc := _fight("titan")
	var bot: Bot = sc.bot
	for cycle in 2:
		var seen := {}
		for i in Bot.GIANT.size():
			var previous := bot.giant_kind
			var blow := bot._giant_pick()
			t.check(previous != bot.giant_kind and blow == Bot.GIANT[bot.giant_kind], "the next stroke changes angle")
			seen[bot.giant_kind] = true
		t.eq(seen.size(), Bot.GIANT.size(), "a mix of chops, lateral sweeps, low blows and thrusts")

func test_polyphemus_lifts_both_hands_before_releasing_a_boulder_once() -> void:
	var sc := _fight("giant")
	var f: Fighter = sc.f
	var bot: Bot = sc.bot
	f.teleport(Vector3(0, 0, 8))
	bot.boulder_t = 0.0
	var raised := false
	var thrown := 0
	var release := 0.0
	for i in 190:
		var inp := _step(sc)
		if f.boss_warn_kind == "boulder":
			raised = raised or (inp.main.y > 1.0 and inp.off.y > 1.0)
		if inp.get("ability", {}).get("type") == "boulder":
			thrown += 1
			release = i * DT
			t.check(f.boss_warn_t == 0.0 and f.boss_open_t >= 1.0, "recovery starts at release")
	t.check(raised and release > 0.8, "the two-handed lift precedes the throw")
	t.eq(thrown, 1, "one throw per warning")

func test_a_sparring_partner_keeps_the_usual_attack_and_medusa_waits_for_her_gaze() -> void:
	var ordinary := _fight("cyclops", false)
	_step(ordinary)
	t.check(ordinary.bot.state == "attack" and ordinary.f.boss_warn_t == 0.0 and ordinary.bot.boss_draw == 0.0, "a giant outside a boss bout uses ordinary attacks")
	var sc := _fight("medusa")
	sc.f.boss_warn("gaze", 0.5)
	_step(sc)
	t.check(sc.bot.state != "attack" and sc.f.boss_warn_kind == "gaze", "a melee attack cannot replace the warning for a gaze")
	sc.f.boss_warn("gaze", 0.0)
	sc.f.set_meta("gaze_held", true)
	_step(sc)
	t.check(sc.bot.state != "attack", "the first strike waits for the gaze to end")
	sc.f.remove_meta("gaze_held")
	_step(sc)
	t.check(sc.bot.state == "attack" and sc.f.boss_warn_t > 0.0, "her next hit has its own warning")
