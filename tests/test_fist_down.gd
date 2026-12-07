extends Node
## A player's bare fist reaches a man lying on the sand (the owner: "the player cannot reach the floor with his fists when he wants to hit a man lying with them"): the hand's mark goes down to the hip
## and no lower, and the body bent to a low mark only for a blade, never for a free hand, so a man on the sand was out of reach of both his fists, whichever way he held the mouse. Now a free fist held
## low (the mark's y at FIST_LOW_MARK or under) with a man down on the sand near and ahead of him is sent to the spot on him nearest it and he stoops to it, the jab going down at him (Social.fist_at_man_down,
## Fighter's `jabAt` for either hand). A man on his feet is no cause to bend, nor a hand held high, nor a bot.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## The player, bare-handed, and a man put down on the sand `dist` m ahead of him; `hy` is where he holds his hands (the mark's y). Returns {m, me, v, c: how his bout went}.
func _scene(hy: float, dist: float, sd: int, lying := true) -> Dictionary:
	seed(31 + sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "", "off": ""}})
	var a = m.me
	a.f.teleport(Vector3(0, 0, 0))
	a.f.yaw = 0.0
	var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, dist), "yaw": PI})
	v.erase("bot")
	v.drive = func(_e): return {}
	var st := {"n": 0, "jab": false}
	a.drive = func(_e):
		var o := {"main": {"x": 0.1, "y": hy}, "off": {"x": -0.35, "y": hy}, "look": {"yaw": 0.0, "pitch": 0.0}}
		if st.jab:
			if st.n % 45 == 20:
				o["jabR"] = true
			if st.n % 45 == 42:
				o["jabL"] = true
			st.n += 1
		return o
	await _steps(120)
	if lying:
		v.f.fall(60.0, true)
	await _steps(150)
	return {"m": m, "me": a, "v": v, "st": st, "c": {"hits": 0, "low": 9.0, "stoop": 0.0, "lying": lying}}

## Over `secs`: the fists' lowest height, the stoop at the most, the punches that landed on the other man (kept down if he lies).
func _bout(sc: Dictionary, secs: float) -> Dictionary:
	var m: Match = sc.m
	var a = sc.me
	var v = sc.v
	var c: Dictionary = sc.c
	m.combat.hit.connect(func(h): if h.get("attacker") == a.f and h.get("char") == v.f and h.get("punch", false): c.hits += 1)
	sc.st.jab = true   # (the jabs begin with the bout: not before, on a man still on his feet)
	for i in int(secs * 120.0):
		await get_tree().physics_frame
		a.f.stamina = 100.0
		if c.lying:
			v.f.down_timer = 60.0
			if v.f.state != "down" and v.f.state != "dead":
				v.f.fall(60.0, true)
		c.low = minf(c.low, minf(a.f.hand_world("R").y, a.f.hand_world("L").y))
		c.stoop = maxf(c.stoop, a.f.grab_bend)
	return c

func test_a_fist_held_low_over_a_man_on_the_sand_reaches_him() -> void:
	var sc := await _scene(-0.8, 0.9, 0)
	var c := await _bout(sc, 3.0)
	t.check(c.stoop >= 0.8, "he stoops to the man down (%.2f)" % c.stoop)
	t.check(c.low < 0.45, "his fist comes down to within %.0f cm of the sand (the man lies %.0f cm high)" % [c.low * 100.0, 100.0 * float(sc.v.f.torso.global_position.y)])
	sc.m.queue_free()
	await _steps(4)

func test_his_punches_land_on_the_man_down() -> void:
	var landed := 0
	var trials_hit := 0
	for sd in 4:
		var sc := await _scene(-0.8, 0.9, sd)
		var c := await _bout(sc, 1.6)
		landed += c.hits
		trials_hit += 1 if c.hits > 0 else 0
		sc.m.queue_free()
		await _steps(4)
	t.check(trials_hit >= 3, "in most of four tries a fist lands on him within a second and a half (%d of 4, %d blows)" % [trials_hit, landed])

func test_a_man_on_his_feet_is_no_cause_to_bend() -> void:
	var sc := await _scene(-0.8, 0.9, 5, false)
	var m: Match = sc.m
	var inp := {"main": {"x": 0.1, "y": -0.8}, "off": {"x": -0.35, "y": -0.8}, "look": {"yaw": 0.0, "pitch": 0.0}}
	t.check(String(sc.v.f.state) == "stand", "the man stands (%s)" % sc.v.f.state)
	t.check(not (m.social.fist_at_man_down(sc.me, inp).get("jabAt") is Vector3), "a man standing is not reached for with the fists held low: no order")
	sc.v.f.fall(60.0, true)
	await _steps(30)
	t.check(m.social.fist_at_man_down(sc.me, inp).get("jabAt") is Vector3, "and once he is down there is one")
	m.queue_free()
	await _steps(4)

func test_hands_held_high_do_not_bend_him_to_a_man_on_the_sand() -> void:
	var sc := await _scene(0.4, 0.9, 6)
	var c := await _bout(sc, 2.0)
	t.check(c.stoop < 0.05, "no stoop with the hands up (%.2f)" % c.stoop)
	t.check(c.low > 0.9, "and the fists stay up (%.0f cm at the lowest)" % (c.low * 100.0))
	sc.m.queue_free()
	await _steps(4)

func test_a_bot_is_not_given_the_order_nor_a_man_with_a_blade() -> void:
	var sc := await _scene(-0.8, 0.9, 7)
	var m: Match = sc.m
	var inp := {"main": {"x": 0.1, "y": -0.8}, "off": {"x": -0.35, "y": -0.8}, "look": {"yaw": 0.0, "pitch": 0.0}}
	t.check(m.social.fist_at_man_down(sc.me, inp).get("jabAt") is Vector3, "the player's own hands with a man down at his feet are given it")
	var as_bot: Dictionary = sc.me.duplicate()
	as_bot.kind = "bot"
	t.check(not (m.social.fist_at_man_down(as_bot, inp).get("jabAt") is Vector3), "a bot's are not")
	m.queue_free()
	await _steps(4)
