extends Node
## Exercise the player's F input, arm motion and actual Jolt transforms, including
## the gap between releasing F and the equipment leaving the hand.

var t

func _launch(kind: String, gap: float, target := false, strength := 1.0, power := 1.0) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "headless":true, "training":{"enemy":"none"}, "decrees":[], "hazards":[], "seed":5, "mods":{"strength":strength}, "loadout":{"main":kind, "off":""}})
	var at := Vector3(0, 1.3, gap - 6.0)
	var inp := {"look":{"yaw":0.0, "pitch":0.0}, "aimFrom":Vector3(0, 2, -8), "aimAt":at}
	m.me.drive = func(_e): return inp
	var impacts := []
	var w: Weapon = m.me.f.weapons.R
	if target:
		var e = m.spawn_fighter({"kind":"bot", "name":"Target", "team":1, "pos":Vector3(0, 0.1, at.z), "yaw":PI, "loadout":{}})
		e.erase("bot")
		e.drive = func(_e): return {}
		m.combat.hit.connect(func(h):
			if h.char == e.f and h.get("weapon") == w and h.get("thrown", false):
				impacts.append(h.J))
	for i in 150:
		var charge := power - (149 - i) / 132.0
		if charge > 0.0:
			inp.charging = charge
		await get_tree().physics_frame
	inp.erase("charging")
	inp.throw = true
	inp.throwPower = power
	seed(18)
	for i in 26:
		await get_tree().physics_frame
		inp.erase("throw")
		if w.thrown_t > 0.0:
			break
	t.check(w.holder == null and w.thrown_t > 0.0, "%s released" % kind)
	return [m, w, at, impacts]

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

func test_heavy_throw_charge_changes_reach_and_actual_impact() -> void:
	var previous_speed := 0.0
	var previous_lift := 0.0
	var previous_impact := 0.0
	for power in [0.30, 0.65, 1.0]:
		var sample := await _launch("warhammer", 6, true, 1.87, power)
		var w: Weapon = sample[1]
		var impacts: Array = sample[3]
		var speed := w.linear_velocity.length()
		t.check(speed > previous_speed and w.direct_flight > previous_lift, "charging increases speed and duration of flat flight")
		previous_speed = speed
		previous_lift = w.direct_flight
		for i in 140:
			await get_tree().physics_frame
			if not impacts.is_empty():
				break
		var impact := float(impacts.front()) if not impacts.is_empty() else 0.0
		t.check(impact > previous_impact and impact <= 90.0, "a stronger throw hits harder at 6 m (%.2f vs %.2f)" % [impact, previous_impact])
		previous_impact = impact
		sample[0].queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
