extends Node
## Firebombs and fire breath as liquids: a pot of Greek fire bursts along the way it flew, the
## pool spreads, burns what stands in it, and burns out; a dragon's breath is a stream of
## burning globs that sets alight the man it reaches, and not the man behind a wall.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _man(m: Match, pos: Vector3) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": pos, "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

func _fuel(m: Match) -> float:
	var f := 0.0
	for k in m.throwables.wet:
		f += m.throwables.wet[k].f
	return f

func test_a_firebomb_pools_spreads_burns_and_burns_out() -> void:
	seed(9)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true})
	m.me.f.teleport(Vector3(0, 0, -8))
	var v := _man(m, Vector3(0.4, 0.1, 3.2))
	await _steps(20)
	m.items.spawn("pot_fire", Vector3(0, 1.4, -1.5), Vector3(0, 0.5, 8.0), m.me.f)
	await _steps(150)
	var cells: int = m.throwables.wet.size()
	var lo := Vector2(INF, INF)
	var hi := -Vector2(INF, INF)
	for k in m.throwables.wet:
		lo = lo.min(Vector2(k.x, k.z)); hi = hi.max(Vector2(k.x, k.z))
	t.check(cells > 40, "the pot bursts into a pool, not a spot (%d cells)" % cells)
	t.check((hi - lo).length() * Throwables.CELL > 2.0, "spread out over metres (%.1f m)" % ((hi - lo).length() * Throwables.CELL))
	t.check(Fire.is_burning(v), "the man standing in its way catches")
	var f1 := _fuel(m)
	await _steps(120 * 4)
	t.check(_fuel(m) < f1 * 0.8, "it burns its fuel away (%.2f -> %.2f)" % [f1, _fuel(m)])
	await _steps(120 * 16)
	t.check(m.throwables.wet.is_empty(), "and in the end it is out")
	m.queue_free()

func test_fire_breath_is_a_stream_a_wall_stops() -> void:
	seed(10)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true})
	m.me.f.teleport(Vector3(0, 0, -12))
	var e = m.spawn_beast({"beast": "dragon", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "harmless": true})
	var b: Beast = e.f
	b.sp = b.sp.duplicate(); b.sp.speed = 0.0; b.sp.lunge = 0.0; b.sp.flies = false
	b.target = null
	var open_man := _man(m, Vector3(0.0, 0.1, 6.0))
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(4.0, 5.0, 0.3)   # wide and high enough that the long neck cannot look round it
	cs.shape = bx
	wall.add_child(cs)
	await _steps(90)
	# (The man behind the wall, and the wall, are put up now, on the side of the dragon the neck is not swung to: which way the long neck is left swinging when the dragon has settled is the
	# physics' own, and changes with any change to a beast's collision boxes; the wall used to be added at the arena's middle, on the dragon, and what its shoving left the neck doing is
	# what the test turned on, the head coming at the man in the open round the wall's end, or into it.)
	var side := 1.0 if b.breath_part().global_position.x >= b.torso.global_position.x else -1.0
	var hid := _man(m, Vector3(-3.5 * side, 0.1, 6.0))
	m.add_child(wall)
	# (The wall stands in front of the man it hides, between him and the dragon: grown, and its
	# long neck out in front of it, the dragon's head swung round where a wall halfway to its jaws
	# stood, and the wall held the head off the man in the open.)
	wall.global_position = hid.torso.global_position.lerp(b.torso.global_position, 0.3) + Vector3(0, 0.8, 0)
	wall.look_at(hid.torso.global_position + Vector3(0, 0.8, 0), Vector3.UP)
	m.stream(b, "fire", open_man.torso.global_position, 7.0, 0.9, open_man)
	await _steps(180)
	t.check(Fire.is_burning(open_man), "the man in the open is set alight by the stream")
	m.stream(b, "fire", hid.torso.global_position, 7.0, 0.9, hid)
	await _steps(200)
	t.check(not Fire.is_burning(hid), "the man behind the wall is not")
	m.queue_free()

# A pool of fire as wide as the thing standing in it, and one tick of its harm on what is there now.
func _pool(m: Match, at: Vector3, kind := "fire", fuel := 0.6, wide := 12) -> void:
	m.throwables.wet.clear()
	for x in range(-wide, wide + 1):
		for z in range(-wide, wide + 1):
			m.throwables.add_liquid(kind, Vector3(at.x + x * Throwables.CELL, 0.0, at.z + z * Throwables.CELL), fuel)

func _raise(f: Fighter, by: float) -> void:
	for p in f.parts:
		p.global_position.y += by

func _tick_costs(m: Match, f: Fighter) -> float:
	var before := f.blood
	m.throwables._wet_burns()
	return before - f.blood

func test_a_burning_pool_spares_what_breathes_fire() -> void:
	seed(11)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true})
	m.me.f.teleport(Vector3(0, 0, -12))
	for species in ["dragon", "phoenix", "chimera"]:
		var b: Beast = m.spawn_beast({"beast": species, "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "harmless": true}).f
		b.sp = b.sp.duplicate(); b.sp.speed = 0.0; b.sp.lunge = 0.0; b.sp.flies = false
		b.target = null
		await _steps(60)
		_pool(m, b.torso.global_position)
		t.eq(_tick_costs(m, b), 0.0, "the %s standing in its own fire loses no blood to it" % species)
		t.check(not Fire.is_burning(b), "nor does the %s catch from it" % species)
		b.teleport(Vector3(60, 0, 0))
	m.queue_free()

func test_a_burning_pool_takes_blood_only_from_a_body_in_it() -> void:
	seed(12)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true})
	m.me.f.teleport(Vector3(0, 0, -12))
	var man := _man(m, Vector3(0, 0.1, 0))
	await _steps(60)
	_pool(m, man.torso.global_position)
	t.check(absf(_tick_costs(m, man) - 0.4) < 0.0001, "a man with his feet in it pays its price")
	_pool(m, man.torso.global_position, "fire", 0.02)
	t.eq(_tick_costs(m, man), 0.0, "a film dying out, too thin to set him alight, takes nothing")
	_pool(m, man.torso.global_position, "acid")
	t.eq(_tick_costs(m, man), 0.0, "acid does its harm through what it eats, not by the pool")
	# Over the pool, out of its flames: carried up in a giant's hands, or on the wing.
	_raise(man, 2.5)
	_pool(m, man.torso.global_position)
	t.eq(_tick_costs(m, man), 0.0, "a man held up over it is not in it")
	man.teleport(Vector3(0, 0, 60))
	var bird: Beast = m.spawn_beast({"beast": "griffin", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "harmless": true}).f
	bird.target = null
	await _steps(40)
	_pool(m, bird.torso.global_position)
	t.check(absf(_tick_costs(m, bird) - 0.4) < 0.0001, "a griffin on its feet in it burns like any beast")
	_raise(bird, 2.0 * bird.S)
	_pool(m, bird.torso.global_position)
	t.eq(_tick_costs(m, bird), 0.0, "a griffin flying over it does not")
	m.queue_free()
