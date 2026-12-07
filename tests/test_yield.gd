extends Node
## A bot on his feet with no hand that works (both arms broken) gives himself up (the owner's pick, "option A"): after three seconds of it, one with his blood low after one, he crouches with his hands low and open,
## says so, and is harmless from then on, so that the bots leave him be and the bout is won when none else is left. A man with one hand that works fights on; a boss does not give in; and a bot with a dead hand
## does not reach for a weapon with it or jab with it.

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

func _bot(m: Match, pos: Vector3, lo: Dictionary, team: int, boss := false) -> Dictionary:
	return m.spawn_fighter({"kind": "bot", "name": "B%d" % team, "loadout": lo, "team": team, "pos": pos, "yaw": 0.0, "diff": 0.7, "boss": boss})

## Both his arms broken (a break under the skin: a hand that does not work).
func _break_arms(f: Fighter, sides := ["R", "L"]) -> void:
	for sd in sides:
		f.arm[sd].upper.fractured = true

func test_a_man_with_no_hand_that_works_gives_himself_up_after_three_seconds() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 6), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(e.f)
	t.check(not e.f.hand_works("R") and not e.f.hand_works("L"), "both his hands are out")
	await _steps(int(Social.YIELD_T * 120.0) - 60)
	t.check(not e.get("yielded", false), "not yet, before the three seconds are out")
	await _steps(120)
	t.check(e.get("yielded", false) and e.get("harmless", false), "after them he has given himself up, harmless")
	var inp: Dictionary = m.social.before(e, {"mz": 1.0, "jabR": true, "kick": true, "main": {"x": 0.5, "y": 0.5}}, 1.0 / 120.0)
	t.check(not inp.get("jabR", false) and not inp.get("kick", false) and float(inp.get("mz", 1.0)) == 0.0 and inp.get("crouch", false) and float(inp.main.y) < 0.0, "he stands crouched with his hands low, and does none of what the bot asks")
	t.check(not m.enemies().any(func(x): return x == e) or e.get("harmless", false), "(the others have no use for him: he is not an enemy to go for)")
	m.queue_free()

func test_one_who_is_bleeding_out_gives_in_sooner() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 6), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(e.f)
	e.f.blood = 30.0
	await _steps(int(Social.YIELD_BLEED_T * 120.0) + 20)
	t.check(e.get("yielded", false), "with his blood at 30 he gives in within the second")
	m.queue_free()

func test_a_man_with_one_good_hand_a_boss_and_a_giant_fight_on() -> void:
	var m := _match()
	var one := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var boss := _bot(m, Vector3(4, 0, 0), {"main": "gladius", "off": ""}, 1, true)
	var foe := _bot(m, Vector3(0, 0, 8), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(one.f, ["R"])
	_break_arms(boss.f)
	await _steps(int(Social.YIELD_T * 120.0) + 60)
	t.check(not one.get("yielded", false), "one hand that works is a man who can fight")
	t.check(not boss.get("yielded", false), "a boss does not give in")
	m.queue_free()

func test_a_hand_that_works_again_ends_it() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 6), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(e.f)
	await _steps(int(Social.YIELD_T * 120.0) + 60)
	t.check(e.get("yielded", false), "he has given in")
	e.f.arm["R"].upper.fractured = false
	m.social.before(e, {}, 1.0 / 120.0)
	t.check(not e.get("yielded", false) and not e.get("harmless", false), "the arm mended, he is a man to be fought as before")
	m.queue_free()

func _scene_hands() -> Array:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 0.7), {"main": "gladius", "off": ""}, 0)
	return [m, e, foe]

func test_a_bot_with_a_dead_hand_does_not_jab_with_it() -> void:
	var r := _scene_hands()
	var m: Match = r[0]
	var e: Dictionary = r[1]
	var foe: Dictionary = r[2]
	await _steps(60)
	var b: Bot = e.bot
	var jabs := 0
	for k in 600:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		jabs += 1 if (inp.get("jabR", false) or inp.get("jabL", false)) else 0
	t.check(jabs > 0, "(a man with hands jabs: %d in five seconds)" % jabs)
	_break_arms(e.f)
	jabs = 0
	for k in 600:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		jabs += 1 if (inp.get("jabR", false) or inp.get("jabL", false)) else 0
	t.check(jabs == 0, "with his hands out he jabs none (%d)" % jabs)
	m.queue_free()

func test_a_bot_with_a_dead_hand_does_not_go_for_a_weapon_on_the_sand() -> void:
	var r := _scene_hands()
	var m: Match = r[0]
	var e: Dictionary = r[1]
	var foe: Dictionary = r[2]
	var sword := m.spawn_loose_weapon(Data.preset("gladius").duplicate(true), Vector3(0.6, 0.1, 0.0))
	await _steps(60)
	var b: Bot = e.bot
	e.f.release("R")
	var reached := false
	for k in 240:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		reached = reached or (inp.has("faceAt") and (inp.faceAt as Vector3).distance_to(sword.global_position) < 0.5)
	t.check(reached, "(a man with hands, empty-handed, turns to the sword on the sand)")
	_break_arms(e.f)
	reached = false
	for k in 240:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		reached = reached or (inp.has("faceAt") and (inp.faceAt as Vector3).distance_to(sword.global_position) < 0.5)
	t.check(not reached, "with his hands out he does not")
	m.queue_free()
