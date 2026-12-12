extends Node
## Real contacts from arena pickups, separate from projectiles in the bag.
var t

func _grove() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "arena":"twilight_forest", "seed":11, "headless":true,
		"loadout":{"main":"", "off":""}, "decrees":[], "hazards":[], "training":{"enemy":"none", "respawn":false}})
	m.time = 6.0
	return m

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func test_throwing_a_pickup_chips_a_marked_trunk_once() -> void:
	for kind in ["amphora", "chunk", "pitchfork", "plank"]:
		var m := _grove()
		var tree := ArenaMap.breakable(m.arena, 0)
		var hits := []
		tree.hit.connect(func(_prop, at, _power, _dir): hits.append(at))
		var f: Fighter = m.me.f
		f.teleport(tree.global_position - Vector3(0, 0, 4))
		var aim := {"look":{"yaw":0.0, "pitch":0.0}, "aimAt":tree.global_position + Vector3.UP * 1.2}
		m.me.drive = func(_e): return aim
		await _steps(30)
		var w := m.spawn_loose_weapon(MapProps.design(kind), f.hand_world("R") + Vector3.UP * 0.1)
		t.check(f.pick_up("R", w, true), "%s picked up" % kind)
		aim.charging = 1.0
		await _steps(70)
		t.eq(tree.timber.mask, 0, "%s still in hand" % kind)
		aim.erase("charging")
		aim.throwPower = 1.0
		aim.throw = true
		await _steps(1)
		aim.erase("throw")
		await _steps(14)
		t.check(is_instance_valid(w) and w.holder == null and w.thrown_t > 0, "%s released" % kind)
		await _steps(90)
		t.eq(hits.size(), 1, "%s has just one impact" % kind)
		t.check(tree.timber.mask != 0 and tree.hp < tree.hp_max and not tree.broken, "%s chips solid wood" % kind)
		t.eq(ArenaMap.breakable(m.arena, 1).timber.mask, 0, "the other tree is intact")
		m.queue_free()
		await _steps(2)

func test_a_light_tap_and_rest_do_not_damage_the_trunk() -> void:
	var m := _grove()
	var tree := ArenaMap.breakable(m.arena, 0)
	var w := m.spawn_loose_weapon(MapProps.design("chunk"), tree.global_position + Vector3(0, 0.45, -0.73))
	w.gravity_scale = 0.0
	w.linear_velocity = Vector3(0, 0, 0.5)
	w.contact_monitor = true
	var touched := []
	w.body_entered.connect(func(body): touched.append(body))
	await _steps(80)
	t.check(touched.has(tree), "the slow chunk touches the trunk")
	w.gravity_scale = 1.0
	await _steps(100)
	t.check(w.linear_velocity.length() < 0.1, "the loose chunk settles")
	t.eq(tree.timber.mask, 0, "a brush and rest cannot carve the tree")
