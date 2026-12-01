extends Node
## A giant whose weapon has fallen takes it up again (user's video: "why do the giants get stuck when their weapon falls? look how it turns round himself"). A titan's hand hangs a metre and
## more off the line his chest goes along, so the take (Fighter.takeable: the hand within a man's 0.75 m of the grip) never began for him: he went over the weapon and round it, a full turn
## and more, for as long as ten seconds. The reach to it is in his own size now (a man's, as it was).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _arena() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "decrees": [], "hazards": [], "seed": 11})
	m.me.f.teleport(Vector3(0, 0, -14))
	m.me.drive = func(_e): return {}
	return m

## A man across the sand to fight, still (the titan has someone to face).
func _man(m: Match, z: float) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "Man", "loadout": {"main": "gladius", "off": "roundShield"}, "team": 0, "pos": Vector3(0, 0.1, z), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

## The campaign's titan (Atlas the Lesser: a warhammer and a scutum, three and a bit times a man) at the middle of the sand, facing the man.
func _titan(m: Match) -> Fighter:
	var spec: Dictionary = m.enemy_spec({"e": "titan"}, 0, 1)
	spec.pos = Vector3(0, 0.1, 0)
	spec.yaw = PI
	return m.spawn_fighter(spec).f

## He drops his weapon at `spot` (x to his left, z ahead of him, metres): the seconds until it is in a hand again (-1: not in `secs`), how many full turns he made about himself till then
## (or in all of `secs`), and how far he walked.
func _drop(spot: Vector2, secs: float) -> Dictionary:
	var m := _arena()
	_man(m, -7.0)
	var f := _titan(m)
	await _steps(120)
	var w: Weapon = f.release("R")
	var fwd := Vector3(sin(f.yaw), 0, cos(f.yaw))
	var side := Vector3(cos(f.yaw), 0, -sin(f.yaw))
	w.global_position = f.torso.global_position * Vector3(1, 0, 1) + Vector3(0, 0.3, 0) + fwd * spot.y + side * spot.x
	w.linear_velocity = Vector3.ZERO
	var turned := 0.0
	var wound := 0.0
	var wind := 0.0
	var last := f.yaw
	var p0 := f.torso.global_position
	var far := 0.0
	var at := -1.0
	for i in int(secs * 120.0):
		await get_tree().physics_frame
		var dy := wrapf(f.yaw - last, -PI, PI)
		turned += absf(dy)
		wound += dy
		wind = maxf(wind, absf(wound))
		last = f.yaw
		far = maxf(far, f.torso.global_position.distance_to(p0))
		if f.weapons.R == w or f.weapons.L == w:
			at = float(i) / 120.0
			break
	m.queue_free()
	return {"at": at, "turns": turned / TAU, "wind": wind / TAU, "far": far}

func test_a_giant_who_drops_his_weapon_takes_it_up_again_without_going_round_it() -> void:
	for spot in [Vector2(0, 1.5), Vector2(0, 0.5), Vector2(1.5, 0.5), Vector2(-1.5, 1.0), Vector2(0, 3.0)]:
		var r: Dictionary = await _drop(spot, 6.0)
		print("   giant pick-up spot %s: in hand at %.2f s, %.2f turns (%.2f round the same way at most), walked %.2f m" % [str(spot), r.at, r.turns, r.wind, r.far])
		t.check(r.at >= 0.0 and r.at < 3.5, "the weapon dropped at %s is in his hand again within 3.5 s (%s)" % [str(spot), "at %.1f s" % r.at if r.at >= 0.0 else "not in 6 s"])
		t.check(r.wind < 1.1, "and he does not go round himself for it: %.2f turns the same way at %s" % [r.wind, str(spot)])

## The reach is a hand's breadth in the size of whoever has the hand: a giant's hand finds a weapon a giant's breadth off it, and a man's finds what it did (0.75 m, no more).
func test_the_reach_for_a_weapon_is_in_the_size_of_the_hand() -> void:
	var m := _arena()
	var man := _man(m, 6.0)
	var g := _titan(m)
	await _steps(120)
	for f in [man, g]:
		var w: Weapon = m.spawn_loose_weapon(Data.preset("gladius"), Vector3(0, 0.1, 0))
		var hand: Vector3 = f.hand_world("R")
		var out: Array = []
		for d in [0.5, 1.0, 1.5, 3.0]:
			w.freeze = true
			w.global_position = Vector3(hand.x + d, 0.1, hand.z)
			w.linear_velocity = Vector3.ZERO
			out.append(f.takeable([w], "R", true) == w)
		print("   takeable at 0.5/1/1.5/3 m off the hand: S %.2f %s" % [f.S, str(out)])
		if f == man:
			t.check(out[0] and not out[1] and not out[2] and not out[3], "a man's hand takes what is within 0.75 m of it, not more: %s" % str(out))
		else:
			t.check(out[0] and out[1] and out[2] and not out[3], "a giant's hand, in his size, takes what is within %.1f m of it: %s" % [0.75 * f.S, str(out)])
		w.queue_free()
	m.queue_free()
