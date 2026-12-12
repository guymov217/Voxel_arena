extends Node

const Geometry := preload("res://scripts/game/evolution_arenas.gd")
const Impact := preload("res://scripts/game/lava_impact.gd")
const Vent: Vector2 = Geometry.LAVA_VENTS[0]
const Centre := Vector3(Vent.x, 0.0, Vent.y)
var t

func _arena(role := "local", armor := []) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "arena":"lava_cave", "seed":301, "role":role,
		"training":{"enemy":"none", "immortal":false}, "loadout":{"main":"", "off":"", "armor":armor},
		"headless":true, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	return m

func _place(f: Fighter, offset: Vector3) -> void:
	f.teleport(Centre + offset, true)
	f.on_ground = true

func _land(m: Match) -> void:
	var area = m._evolution_terrain
	m.time = 12.0
	area.advance(m, 0.0)
	t.eq(area.event.get("phase"), "warn", "warning emitted")
	m.time += area.left
	area.advance(m, area.left)
	t.eq(area.event.get("phase"), "active", "the rock lands")

func _check_skin(f: Fighter) -> void:
	for p: VoxelPart in f.parts:
		for i in p.dead_voxels():
			t.check(not p.bone[i] and p.organ[i] == Anatomy.NONE, "local surface damage spares organs and bones")
		t.check(p.integrity >= Impact.KEEP and not p.severed and p.bleed == 0.0, "body stays functional")
	t.eq(Body.snapshot(f).eyes_lost, [], "no lost eye from surface damage")

func test_overhead_strike_and_ground_burst_leave_separate_local_patches() -> void:
	var m := _arena()
	var f: Fighter = m.me.f
	_place(f, Vector3.ZERO)
	_land(m)
	var holes: Dictionary = Body.snapshot(f).holes
	t.check(holes.has("head") and holes.size() == 2, "one high contact and one vent-facing contact")
	for p: VoxelPart in f.parts:
		for i in p.dead_voxels():
			var world := p.to_global(p.local_of(i))
			if p == f.head:
				t.check(world.y > f.head.global_position.y, "rock strikes the top of the head")
			else:
				t.check(world.distance_to(Centre + Impact.LavaFX.IMPACT) < 0.55, "blast hits the low side next to the vent")
	_check_skin(f)
	t.check(is_equal_approx(f.blood, 88.0), "two patches share one damage charge")
	# Include a complete Jolt step even when the test starts mid-frame.
	for i in 2:
		await get_tree().physics_frame
	var push := f.torso.linear_velocity
	t.check(push.is_finite() and push.length() > 1.0, "centred hit has a defined impulse")
	f.state = "stand"
	f.on_ground = true
	m._evolution_terrain.advance(m, 0.1)
	t.eq(Body.snapshot(f).holes, holes, "neither patch repeats on the hot ground")
	t.eq(f.torso.linear_velocity, push, "no second push")

func test_explosion_hits_the_near_side_and_pushes_away_on_either_side() -> void:
	for sign_x in [-1.0, 1.0]:
		var m := _arena()
		var f: Fighter = m.me.f
		var side: Vector3 = Vector3.RIGHT * sign_x
		_place(f, side * 1.85)
		_land(m)
		var holes: Dictionary = Body.snapshot(f).holes
		t.check(not holes.has("head") and holes.size() == 1, "only one blast patch away from the rock")
		for p: VoxelPart in f.parts:
			for i in p.dead_voxels():
				t.check((p.to_global(p.local_of(i)) - f.torso.global_position).dot(side) < 0, "near side, never across the body")
		_check_skin(f)
		for i in 2:
			await get_tree().physics_frame
		var speed := f.torso.linear_velocity.dot(side)
		t.check(speed > 0.5 and speed < 3.0 and f.torso.linear_velocity.y > 0.0, "weaker push outwards and slightly up (%.3f, %.3f)" % [speed, f.torso.linear_velocity.y])
		t.eq(f.state, "stand", "no forced knockdown at the edge")
		m.queue_free()
		await get_tree().process_frame

func test_heat_warning_and_protected_fighters_never_trigger_a_second_rock() -> void:
	var m := _arena()
	var f: Fighter = m.me.f
	_place(f, Vector3.ZERO)
	m.time = 12.0
	m._evolution_terrain.advance(m, 0.0)
	t.eq(Body.snapshot(f).holes, {}, "warning has no contact")
	_place(f, Vector3.RIGHT * (Geometry.VENT_RADIUS + 0.02))
	m.time = 14.0
	m._evolution_terrain.advance(m, 2.0)
	t.eq(Body.snapshot(f).holes, {}, "escaping beyond the rim avoids all voxels")
	t.eq(f.torso.linear_velocity, Vector3.ZERO, "outside receives no impulse")
	_place(f, Vector3.ZERO)
	m._evolution_terrain.advance(m, 0.3)
	t.eq(f.blood, 98.0, "normal hot ground remains active")
	t.eq(Body.snapshot(f).holes, {}, "late entry does not carve the body")
	t.eq(f.torso.linear_velocity, Vector3.ZERO, "late entry has no shockwave")

func test_fighter_already_down_is_protected_even_during_the_landing() -> void:
	var m := _arena()
	var f: Fighter = m.me.f
	_place(f, Vector3.ZERO)
	m.time = 12.0
	m._evolution_terrain.advance(m, 0.0)
	f.fall(1.0)
	m.time += 2.0
	m._evolution_terrain.advance(m, 2.0)
	t.eq(Body.snapshot(f).holes, {}, "no carving on a grounded opponent")
	t.eq(f.torso.linear_velocity, Vector3.ZERO, "no launch during a fall")
	t.eq(f.down_timer, 1.0, "existing knockdown duration unchanged")

func test_headgear_chips_only_over_the_contact() -> void:
	var m := _arena("local", ["helmet", "lorica"])
	var f: Fighter = m.me.f
	_place(f, Vector3.ZERO)
	var plates: Array = f.head.get_meta("armor", [])
	if not t.check(not plates.is_empty(), "helmet present"):
		return
	var before: int = plates[0].alive
	_land(m)
	t.check(plates[0].alive > 0 and plates[0].alive < before, "helmet loses local plates")
	_check_skin(f)

func test_real_solver_moves_the_fighter_and_lets_them_get_up() -> void:
	var m := _arena()
	m.set_physics_process(true)
	var f: Fighter = m.me.f
	m.time = 10.5
	_place(f, Vector3.RIGHT * 0.38)
	var start := Vector3.ZERO
	var dir := Vector3.ZERO
	var hit := -1
	var blood_at_impact := 100.0
	for step in 850:
		await get_tree().physics_frame
		if hit < 0 and f.blood < 100.0:
			hit = step
			blood_at_impact = f.blood
			t.check(blood_at_impact >= 88.0, "a direct hit cannot cost more than twelve blood")
			start = f.torso.global_position
			dir = (start - Centre) * Vector3(1, 0, 1)
			dir = dir.normalized()
			t.eq(f.state, "down", "immediate knockdown")
			t.check(not Body.snapshot(f).holes.is_empty(), "collision changed the body")
		if hit >= 0 and step - hit == 45:
			var distance := (f.torso.global_position - start).dot(dir)
			t.check(distance > 0.5 and distance < 2.5, "shock displacement after 375 ms is %.2f m" % distance)
	t.check(hit > 0 and f.state == "stand" and f.alive, "the fighter recovers normally")
	t.check(is_equal_approx(f.blood, blood_at_impact), "no extra blood loss from the voxel damage, fall or heat")

func test_large_creature_can_take_both_contacts_on_its_trunk() -> void:
	var m := _arena()
	var boar: Beast = m.spawn_beast({"beast":"boar", "team":1, "pos":Centre + Vector3.UP * 0.1}).f
	boar.teleport(Centre)  # keep its own four-legged stance
	_land(m)
	var high := false
	var low := false
	var body := boar.torso
	for i in body.dead_voxels():
		var y := body.to_global(body.local_of(i)).y - body.global_position.y
		high = high or y > 0.1
		low = low or y < -0.1
	t.check(high and low, "upper impact and underside scorch remain separate")
	t.check(boar.alive and is_equal_approx(boar.blood, 88.0), "one total blood loss on a creature")
	t.check(not body.severed and body.integrity >= Impact.KEEP, "large trunk still has support")

func test_replayed_contact_is_idempotent_and_skips_restored_cells() -> void:
	var host := _arena("host", ["helmet"])
	var f: Fighter = host.me.f
	_place(f, Vector3.ZERO)
	_land(host)
	var guest := _arena("guest")
	guest.guest_spawn(host._spawn_msg(host.me))
	var copy: Fighter = guest.entity_by_id(host.me.id).f
	var packets := Impact.replay(f, host.me.id)
	t.check(not packets.is_empty(), "host retains local damage for rejoin")
	for message in packets:
		guest.guest_vox(bytes_to_var(var_to_bytes(message)))
		var part: VoxelPart = copy.parts[message.part]
		var tint := part.colors.duplicate()
		guest.guest_vox(message)
		t.eq(part.colors, tint, "a replay cannot darken the same edge twice")
		t.eq(part.dead_voxels(), f.parts[message.part].dead_voxels(), "replica has the same missing cells")
	t.eq(copy.armor_wear(), f.armor_wear(), "armour chips match after replay")
	t.eq(copy.blood, 100.0, "a voxel packet never applies blood damage")
	if not packets.is_empty():
		var old: Dictionary = packets[0]
		f.parts[old.part].restore_voxels(old.idx)
		var updated := Impact.replay(f, host.me.id)
		t.check(updated.all(func(msg): return msg.part != old.part), "no stale patch after regrowth")
