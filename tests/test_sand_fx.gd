extends Node
## The arena answers a blow (the owner: the world should throw up what is struck, as in Teardown). Blood, sparks, sand grains, embers and chips already fly as cubes, and what a weapon, a body or a plate
## sheds is made of real voxels; what had no answer was the sand under a blade that found no man, the sand a man comes down on, and the stone that is struck (sparks and a grey puff only). Drawing only: it
## is thrown by every peer from where the bodies are (Match._sand_strikes, the slam in Match._alive_and_marked, Match.stone_hit_fx), nothing in it touches the fight, and a headless match throws nothing.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match(headless := false) -> Match:
	Save.reset()
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": headless, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}})
	m.me.f.teleport(Vector3(0, 0.1, -14))
	m.me.drive = func(_e): return {}
	return m

## The particle systems thrown so far: every burst is one node under the effects.
func _bursts(m: Match) -> int:
	var n := 0
	if m.fx == null:
		return 0
	for c in m.fx.get_children():
		if c is GPUParticles3D:
			n += 1
	return n

## The man's weapon, held still with its tip at `tip` (the blade stands straight up, so the tip is a blade's length over its origin).
func _tip_to(w: Weapon, tip: Vector3) -> void:
	w.freeze = true
	w.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	w.global_transform = Transform3D(Basis.IDENTITY, tip - Vector3(0, w.reach, 0))

## The tip comes from `from` to `to` over `frames` physics frames, the sand's answer asked for at each end.
func _sweep(m: Match, w: Weapon, from: Vector3, to: Vector3, frames: int) -> void:
	_tip_to(w, from)
	await _steps(1)
	m._sand_strikes()
	for i in frames - 1:
		await _steps(1)
	_tip_to(w, to)
	await _steps(1)
	m._sand_strikes()

func test_a_blade_that_comes_down_on_the_sand_throws_it_up() -> void:
	var m := _match()
	var w: Weapon = m.me.f.weapons.R
	await _steps(30)
	var b0 := _bursts(m)
	await _sweep(m, w, Vector3(0, 0.7, 4), Vector3(0, 0.03, 4), 3)
	var b1 := _bursts(m)
	t.check(b1 >= b0 + 3, "a blade's tip brought down on the sand at speed throws grains and a puff up (%d burst nodes, %d before)" % [b1, b0])
	m.queue_free()
	await get_tree().process_frame

func test_nothing_is_thrown_by_a_blade_held_high_slow_or_going_up() -> void:
	var down := Match.sand_strike(Vector3(0, 0.7, 4), Vector3(0, 0.03, 4), 3, 1.0)
	t.check(down > 2.0 and down <= 14.0, "a tip that falls 67 cm onto the sand in three frames strikes it (%.1f m/s)" % down)
	t.check(Match.sand_strike(Vector3(0, 1.4, 4), Vector3(0, 0.9, 4), 3, 1.0) == 0.0, "a blade that comes down high over the sand throws none")
	t.check(Match.sand_strike(Vector3(0, 0.45, 4), Vector3(0, 0.3, 4), 3, 1.0) == 0.0, "nor one still a hand's breadth and more over it")
	t.check(Match.sand_strike(Vector3(0, 0.06, 4), Vector3(0, 0.03, 4), 6, 1.0) == 0.0, "nor one that creeps down onto it")
	t.check(Match.sand_strike(Vector3(0, 0.03, 4), Vector3(0, 0.6, 4), 3, 1.0) == 0.0, "nor one that is lifted off it")
	t.check(Match.sand_strike(Vector3(-0.05, 0.04, 4), Vector3(0.05, 0.04, 4), 6, 1.0) == 0.0, "nor one that is dragged along it slowly (2 m/s)")
	t.check(Match.sand_strike(Vector3(-1.2, 0.04, 4), Vector3(0.9, 0.04, 4), 6, 1.0) > 2.0, "but one swept along it at 42 m/s does")
	t.check(Match.sand_strike(Vector3(0, 0.7, 4), Vector3(0, 0.03, 4), 12, 1.0) == 0.0, "frames far apart (a stall, a jump) say nothing of a speed")
	var small := Match.sand_strike(Vector3(0, 0.5, 4), Vector3(0, 0.02, 4), 3, 0.5)
	var big := Match.sand_strike(Vector3(0, 0.5, 4), Vector3(0, 0.02, 4), 3, 1.0)
	t.check(small > 0.0 and big > 0.0, "a small man's blade and a big man's both strike")
	t.check(Match.sand_strike(Vector3(0, 0.5, 4), Vector3(0, 0.09, 4), 3, 0.5) == 0.0 and Match.sand_strike(Vector3(0, 0.5, 4), Vector3(0, 0.09, 4), 3, 1.0) > 0.0, "the zone goes with the man's size: 9 cm is near the sand to a big man and not to a small one")

func test_a_blade_swept_fast_over_the_sand_throws_a_little_and_not_twice_at_once() -> void:
	var m := _match()
	var w: Weapon = m.me.f.weapons.R
	await _steps(30)
	var b0 := _bursts(m)
	await _sweep(m, w, Vector3(-1.2, 0.04, 4), Vector3(0.9, 0.04, 4), 6)
	var b1 := _bursts(m)
	t.check(b1 >= b0 + 3, "a blade swept along the sand at 20 m/s throws it (%d nodes more)" % (b1 - b0))
	# (the same weapon again within the gap: not again)
	await _sweep(m, w, Vector3(-1.2, 0.04, 4), Vector3(0.9, 0.04, 4), 6)
	t.check(_bursts(m) == b1, "and not again within the same moment (%d nodes more)" % (_bursts(m) - b1))
	await _steps(40)
	await _sweep(m, w, Vector3(-1.2, 0.04, 4), Vector3(0.9, 0.04, 4), 6)
	t.check(_bursts(m) >= b1 + 3, "but again a moment after")
	m.queue_free()
	await get_tree().process_frame

func test_a_man_who_comes_down_hard_on_the_sand_kicks_it_up() -> void:
	var m := _match()
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	var v: Fighter = e.f
	await _steps(30)
	v.fall(6.0)
	await _steps(220)   # (his own fall left its hollow and its sand on the way down: the next is not made for a second and a half)
	t.check(v.state != "stand", "the man is down (%s)" % v.state)
	m.drag_t = 0.0
	var b0 := _bursts(m)
	var vel: Vector3 = v.torso.linear_velocity
	v.torso.linear_velocity = Vector3(vel.x, -6.0, vel.z)
	m._alive_and_marked(0.2)
	t.check(_bursts(m) >= b0 + 3, "a man down who comes onto the sand at 6 m/s throws grains and a puff up (%d nodes more)" % (_bursts(m) - b0))
	m.drag_t = 0.0
	var b1 := _bursts(m)
	v.torso.linear_velocity = Vector3(vel.x, -6.0, vel.z)
	m._alive_and_marked(0.2)
	t.check(_bursts(m) == b1, "and once in a while, not at every step of the same fall")
	m.queue_free()
	await get_tree().process_frame

func test_struck_stone_throws_its_own_chips() -> void:
	var m := _match()
	await _steps(5)
	var b0 := _bursts(m)
	m.stone_hit_fx(Vector3(0, 1.0, 4), Vector3(0, 0, 1), 30.0)
	t.check(_bursts(m) >= b0 + 5, "stone struck at J 30 throws sparks, dust and two kinds of chips (%d nodes more)" % (_bursts(m) - b0))
	m.queue_free()
	await get_tree().process_frame

func test_a_headless_match_throws_nothing() -> void:
	var m := _match(true)
	var w: Weapon = m.me.f.weapons.R
	await _steps(30)
	await _sweep(m, w, Vector3(0, 0.7, 4), Vector3(0, 0.03, 4), 3)
	t.check(_bursts(m) == 0, "no match without a screen draws anything")
	m.queue_free()
	await get_tree().process_frame
