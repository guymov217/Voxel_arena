extends Node
## Exercise the player's F input, arm motion and actual Jolt transforms, including
## the gap between releasing F and the equipment leaving the hand.

var t

func _launch(kind: String, gap: float, target := false) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "headless":true, "training":{"enemy":"none"}, "decrees":[], "hazards":[], "seed":5, "loadout":{"main":kind, "off":""}})
	var at := Vector3(0, 1.3, gap - 6.0)
	var inp := {"look":{"yaw":0.0, "pitch":0.0}, "aimFrom":Vector3(0, 2, -8), "aimAt":at, "charging":1.0}
	m.me.drive = func(_e): return inp
	if target:
		var e = m.spawn_fighter({"kind":"bot", "name":"Target", "team":1, "pos":Vector3(0, 0.1, at.z), "yaw":PI, "loadout":{}})
		e.erase("bot")
		e.drive = func(_e): return {}
	for i in 140:
		await get_tree().physics_frame
	var w: Weapon = m.me.f.weapons.R
	inp.erase("charging")
	inp.throw = true
	inp.throwPower = 1.0
	seed(18)
	for i in 26:
		await get_tree().physics_frame
		inp.erase("throw")
		if w.thrown_t > 0.0:
			break
	t.check(w.holder == null and w.thrown_t > 0.0, "%s released" % kind)
	return [m, w, at]

func _check_flight(kind: String, gap: float, ceiling: float, turns: float) -> void:
	var sample := await _launch(kind, gap)
	var w: Weapon = sample[1]
	var at: Vector3 = sample[2]
	var start := w.global_transform * w.center_of_mass
	var previous := start
	var axis := w.global_basis.y
	var turn := 0.0
	var rise := 0.0
	var reached := false
	for i in 160:
		await get_tree().physics_frame
		var p := w.global_transform * w.center_of_mass
		turn += axis.angle_to(w.global_basis.y) / TAU
		axis = w.global_basis.y
		rise = maxf(rise, p.y - lerpf(start.y, at.y, (p.z - start.z) / (at.z - start.z)))
		if p.z >= at.z:
			var crossing := previous.lerp(p, (at.z - previous.z) / (p.z - previous.z))
			reached = crossing.distance_to(at) < 0.25
			break
		previous = p
	t.check(reached, "%s reaches the crosshair at %.1f m" % [kind, gap])
	t.check(rise < ceiling, "%s rises only %.2f m above the direct path" % [kind, rise])
	t.check(turn >= turns and turn < 2.0, "%s visibly spins (%.2f turns)" % [kind, turn])
	sample[0].queue_free()
	await get_tree().process_frame

func test_equipment_spins_on_a_direct_line_at_close_and_medium_range() -> void:
	await _check_flight("gladius", 3, 0.10, 0.20)
	await _check_flight("axe", 6, 0.10, 0.50)
	await _check_flight("gladius", 12, 0.19, 0.50)
	await _check_flight("warhammer", 6, 0.25, 0.50)

func test_first_contact_restores_ordinary_physics() -> void:
	var sample := await _launch("gladius", 6, true)
	var w: Weapon = sample[1]
	t.check(w.direct_flight > 0.0, "direct flight begins on release")
	# Even if a collider reports a contact, an airborne blade must not stick to empty space.
	var target: Fighter = sample[0].entities.back().f
	var start := w.global_transform
	var attached := w.impale(target, target.torso, w.global_position, Vector3.UP)
	t.check(not attached and w.stuck == null and w.global_transform == start, "no joint without voxel contact")
	var contact := false
	for i in 54:
		await get_tree().physics_frame
		for other in w.get_colliding_bodies():
			if is_instance_valid(other) and other is VoxelPart and other.fighter != sample[0].me.f:
				contact = true
		if contact:
			break
	t.check(contact, "the weapon meets the target's physical body")
	t.eq(w.direct_flight, 0.0, "normal gravity resumes on contact")
	sample[0].queue_free()
