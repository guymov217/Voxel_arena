extends Node
## The fight's gauges (the owner: "change the breath according to the real maximum capacity", and "the health bar sometimes jumps between different life levels"): the breath gauge is full at the man's
## own most of breath (the trainer's wind: 100 and more) with the number he has, what torn lungs and broken ribs take off the top of it drawn dark; and the enemy plate keeps the man it settled on,
## where it showed whoever was nearest that frame, and so jumped between the lives of the men around him.

var t

func _hud(mods := {}) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 4, "decrees": [], "hazards": [], "mods": mods})
	var hud := Hud.new(m)
	add_child(hud)
	for i in 6:
		await get_tree().physics_frame
	await get_tree().process_frame
	return [m, hud]

func _shown(hud, key: String) -> float:
	return float(hud.bars[key].get_meta("shown"))

func _num(hud, key: String) -> String:
	return (hud.bars[key].get_meta("num") as Label).text

func test_the_breath_gauge_is_full_at_the_mans_own_most() -> void:
	for wind in [1.0, 1.4]:
		var mh: Array = await _hud({"wind": wind})
		var m = mh[0]
		var hud = mh[1]
		var f: Fighter = m.me.f
		var most: float = 100.0 * float(wind)
		f.stamina = f.breath_cap()
		hud._process(1.0)
		hud._process(1.0)
		t.check(is_equal_approx(f.breath_cap(), most), "wind x%.1f: his breath tops at %.0f" % [wind, f.breath_cap()])
		t.check(_shown(hud, "stamina") > 0.99 and _num(hud, "stamina") == str(roundi(most)), "wind x%.1f: the gauge is full at his own most and says %s (it says %s)" % [wind, str(roundi(most)), _num(hud, "stamina")])
		f.stamina = most * 0.5
		hud._process(1.0)
		hud._process(1.0)
		t.check(absf(_shown(hud, "stamina") - 0.5) < 0.02 and _num(hud, "stamina") == str(roundi(most * 0.5)), "wind x%.1f: half of his own most is half the gauge, %s" % [wind, _num(hud, "stamina")])
		f.stamina = most * 0.2
		hud._process(1.0)
		hud._process(1.0)
		t.check(int(hud.bars.stamina.get_meta("low")) == 1, "wind x%.1f: a fifth of his own most is winded" % wind)
		# the lungs: broken ribs take off the top of it (and the gauge shows how much)
		f.ribs_broken = 3
		f.stamina = minf(f.stamina, f.breath_cap())
		hud._process(1.0)
		var want: float = f.breath_cap() / most
		t.check(want < 0.9 and absf(float(hud.bars.stamina.get_meta("cap")) - want) < 0.001, "wind x%.1f: three ribs broken, and a fifth of the gauge's top is dark (%.2f of it left)" % [wind, float(hud.bars.stamina.get_meta("cap"))])
		hud.queue_free()
		m.queue_free()
		await get_tree().process_frame

func _idle(m: Match, who: String, pos: Vector3) -> Dictionary:
	var e = m.spawn_fighter({"kind": "bot", "name": who, "loadout": {"main": "gladius", "off": ""}, "team": Match.ENEMY_TEAM, "pos": pos, "yaw": 0.0, "diff": 0.8})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e

func test_the_enemy_plate_keeps_the_man_it_settled_on() -> void:
	var mh: Array = await _hud()
	var m = mh[0]
	var hud = mh[1]
	var me = m.me
	me.f.teleport(Vector3(0, 0, 0))
	var a := _idle(m, "A", Vector3(4.0, 0.1, 0))
	var b := _idle(m, "B", Vector3(-4.2, 0.1, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var first = hud._plate_enemy(me, 0.01)
	t.check(first != null, "the plate has a man")
	var holder = first
	# two men at much the same distance: whoever is nearer by a hair does not take the plate, however many times they trade places
	var flips := 0
	var raw_flips := 0   # (what showing the nearest each frame would have done: the premise of this)
	var raw_last = null
	var shown := {}
	for step in 40:
		var near_a := step % 2 == 0
		a.f.teleport(Vector3(3.9 if near_a else 4.3, 0.1, 0))
		b.f.teleport(Vector3(-4.3 if near_a else -3.9, 0.1, 0))
		await get_tree().physics_frame
		var raw = m.nearest_enemy(me)
		if raw_last != null and raw != raw_last:
			raw_flips += 1
		raw_last = raw
		var got = hud._plate_enemy(me, 0.1)
		shown[got.f.display_name] = true
		if got != holder:
			flips += 1
			holder = got
	t.check(raw_flips >= 35, "(the nearest of the two changes %d times in the 40 steps)" % raw_flips)
	t.check(flips == 0 and shown.size() == 1, "two men trading places by a hand's breadth (40 times in 4 s): the plate stays on one (%d changes, %s)" % [flips, str(shown.keys())])
	# one who comes clearly nearer (under 0.7 of the distance) takes it, once the hold is over
	var settled = hud._plate_enemy(me, 2.0)
	var other = b if settled == a else a
	var sign_o := -1.0 if other == b else 1.0
	var sign_s := 1.0 if other == b else -1.0
	other.f.teleport(Vector3(sign_o * 1.5, 0.1, 0))
	settled.f.teleport(Vector3(sign_s * 4.0, 0.1, 0))
	await get_tree().physics_frame
	var took = hud._plate_enemy(me, 0.1)
	t.check(took == other, "a man who comes far nearer (1.5 m against 4) takes it")
	# ... and does not give it up at once to the one who was keeping it, even when he comes nearer than he is
	settled.f.teleport(Vector3(sign_s * 1.0, 0.1, 0))
	await get_tree().physics_frame
	var held = hud._plate_enemy(me, 0.1)
	t.check(held == other, "just taken, the plate is held (the hold is %.1f s)" % hud.plate_hold)
	# a man who is out of the fight or dead is let go at once
	other.f.die("test")
	await get_tree().physics_frame
	var after = hud._plate_enemy(me, 0.1)
	t.check(after == settled, "he dies: the plate goes to the other at once")
	hud.queue_free()
	m.queue_free()
