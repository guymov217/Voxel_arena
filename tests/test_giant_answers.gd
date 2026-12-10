extends Node
## A giant has an answer to whatever a man does (the owner's #137: "review their behaviours, make sure there are no holes in their combat at all, that they have an answer to everything, and that
## they fight even better"). Each was a hole found by setting a man to do one thing for thirty seconds before every giant (still, down, behind him, in against his legs, round him, a spear held out
## backing off, a shield up, standing off): a man backing off at a giant's own walk a step outside his blow was never caught (a Titan, 0 voxels of him in 30 s: Bot RUN_DOWN_GAP, he strides out
## after him); one in against a giant's belly was under every swing (shoved, kicked and grabbed off now: GIANT_SHOVE_IN, GIANT_CLOSE_KICK_RATE, GRAB_CLOSE_RATE, GRAB_STOOP_IN); Polyphemus, who has no
## weapon, took next to nothing of a man who kept out of his reach (he throws rocks now: BOULDER_FROM, a boulder, Throwables.BOULDER_J).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _count(f: Fighter) -> int:
	var n := 0
	for p in f.parts:
		n += p.alive_count
	return n

## The player (a gladius) driven by `drive` (given the giant), before a giant of `kind` (its own bot) `gap` metres beyond its size off.
func _setup(kind: String, gap: float) -> Array:
	seed(5)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false, "immortal": false}, "decrees": [], "hazards": [], "headless": true, "seed": 5, "loadout": {"main": "gladius", "off": ""}})
	var me: Fighter = m.me.f
	me.teleport(Vector3(0, 0.1, 0))
	var ge = m.spawn_fighter(m.enemy_spec({"e": kind, "boss": true}, 0, 1))
	var g: Fighter = ge.f
	g.teleport(Vector3(0, 0.1, gap + g.S))
	g.yaw = PI
	return [m, me, g, ge]

## Runs `secs` with the man kept alive; returns the voxels he lost.
func _run(m: Match, me: Fighter, secs: float) -> int:
	var n0 := _count(me)
	for k in int(secs * 120.0):
		me.blood = 100.0
		for p in me.parts:
			p.bleed = 0.0
			p.artery = 0.0
		if me.state != "stand" and me.down_timer > 1.0:
			me.down_timer = 1.0
		await get_tree().physics_frame
	return n0 - _count(me)

func test_a_giant_runs_down_a_man_who_backs_off_before_him() -> void:
	var s: Array = await _setup("titan", 4.0)
	var m: Match = s[0]
	var me: Fighter = s[1]
	var g: Fighter = s[2]
	# (He backs off whenever the giant is nearer than 3.5 m and his size's share more: a step outside the Titan's blow.)
	m.me.drive = func(_e):
		var d := Vector2(g.torso.global_position.x - me.torso.global_position.x, g.torso.global_position.z - me.torso.global_position.z).length()
		var inp := {"faceAt": g.torso.global_position}
		if d < 3.5 + 0.4 * g.S:
			inp.mz = -1.0
		return inp
	var lost := await _run(m, me, 20.0)
	t.check(lost > 200, "the Titan catches a man backing off before him and lands on him (%d voxels in twenty seconds; none in thirty before)" % lost)
	m.queue_free()
	await _steps(4)

func test_a_giant_puts_off_a_man_in_against_his_belly() -> void:
	var s: Array = await _setup("cyclops", 2.0)
	var m: Match = s[0]
	var me: Fighter = s[1]
	var g: Fighter = s[2]
	var put_off := {"n": 0}
	m.me.drive = func(_e):
		var gp: Vector3 = g.torso.global_position
		var to_g: Vector3 = gp - me.torso.global_position
		to_g.y = 0.0
		var want: Vector3 = gp - to_g.normalized() * (0.35 * g.S)
		var go: Vector3 = want - me.torso.global_position
		go.y = 0.0
		var inp := {"faceAt": gp}
		if go.length() > 0.2:
			var loc: Vector3 = Quaternion(Vector3.UP, me.yaw).inverse() * go.normalized()
			inp.mx = loc.x
			inp.mz = loc.z
			inp.sprint = go.length() > 1.5
		return inp
	for k in 12 * 120:
		me.blood = 100.0
		await get_tree().physics_frame
		if g.shove_t > 0.0 or g.kick_timer > 0.0 or g.holding != null:
			put_off.n += 1
			if put_off.n > 1:
				break
	t.check(put_off.n > 1, "a Cyclops with a man pressed in at his belly shoves, kicks or takes hold of him (%d frames of it in twelve seconds)" % put_off.n)
	m.queue_free()
	await _steps(4)

func test_polyphemus_throws_rocks_at_a_man_who_keeps_away() -> void:
	var s: Array = await _setup("giant", 6.0)
	var m: Match = s[0]
	var me: Fighter = s[1]
	var g: Fighter = s[2]
	m.me.drive = func(_e):
		var d := Vector2(g.torso.global_position.x - me.torso.global_position.x, g.torso.global_position.z - me.torso.global_position.z).length()
		var inp := {"faceAt": g.torso.global_position}
		if d < 8.0:
			inp.mz = -1.0
			inp.sprint = true
		return inp
	var thrown := {"n": 0}
	for k in 10 * 120:
		me.blood = 100.0
		await get_tree().physics_frame
		for it in m.items.list:
			if String(it.get("type", "")) == "boulder" and it.get("owner") == g:
				thrown.n = 1
		if thrown.n > 0:
			break
	t.check(thrown.n > 0, "Polyphemus throws a rock at a man who keeps out of his reach")
	m.queue_free()
	await _steps(4)

func test_a_boulder_strikes_hard() -> void:
	t.check(Throwables.BOULDER_J >= 30.0, "a giant's rock strikes as a heavy weapon does (J %.0f)" % Throwables.BOULDER_J)
	t.check(Items.TYPES.has("boulder") and float(Items.TYPES.boulder.size) > float(Items.TYPES.rock.size) * 2.0, "and it is a great lump, not a pebble")
