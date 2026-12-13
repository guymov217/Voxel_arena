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

# Count just the blast patch, separate from the overhead strike. A wider
# scorch alone or extra damage on an unrelated limb must not satisfy this.
func test_blast_carves_into_the_contact_and_keeps_blood_on_its_own_curve() -> void:
	for sample in [[0.0, 65, 12.0], [1.25, 48, 8.0], [1.85, 40, 6.08], [2.5, 28, 4.0]]:
		var m := _arena()
		var f: Fighter = m.me.f
		_place(f, Vector3.RIGHT * float(sample[0]))
		var source := Centre + Impact.LavaFX.IMPACT
		var hit := Impact._contacts(f, source)
		var part: VoxelPart = hit.blast
		var face: Vector3 = hit.face
		var direction := (part.to_global(face) - source).normalized()
		var cell := part.vf * part.part_scale
		_land(m)
		var lost := part.dead_voxels()
		t.check(lost.size() >= sample[1] and lost.size() <= Impact.BLAST_CELLS, "%s m shock removes a visible patch of %d cells" % [sample[0], lost.size()])
		var depth := 0.0
		var extent := 0.0
		for i in lost:
			var delta := part.global_basis * (part.local_of(i) - face) / cell
			depth = maxf(depth, delta.dot(direction))
			extent = maxf(extent, delta.length())
		t.check(depth > 1.8 and depth <= 3.01 and extent <= 6.25, "compact, recessed impact near the vent-facing point")
		if hit.rock != null:
			t.check(hit.rock != part and hit.rock.dead_voxels().size() <= Impact.ROCK_CELLS, "upper strike retains its own cap")
		t.check(is_equal_approx(100.0 - f.blood, float(sample[2])), "blood unaffected by the number of cells")
		_check_skin(f)
		m.queue_free()
		await get_tree().process_frame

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
	_place(f, Vector3.RIGHT * (Geometry.VENT_RADIUS + 0.65))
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

func test_blast_chips_the_facing_vambrace_and_leaves_the_other_one_intact() -> void:
	var m := _arena("local", ["vambraces"])
	var f: Fighter = m.me.f
	_place(f, Vector3.FORWARD * 1.85)
	var hit := Impact._contacts(f, Centre + Impact.LavaFX.IMPACT)
	var right: VoxelPart = f.by_name.forearmR
	var left: VoxelPart = f.by_name.forearmL
	t.check(hit.blast == right and hit.rock == null, "forearm nearest the burst, no direct strike")
	var near: Dictionary = right.get_meta("armor")[0]
	var far: Dictionary = left.get_meta("armor")[0]
	var previous: int = near.alive
	var other: int = far.alive
	_land(m)
	t.check(near.alive > 0 and near.alive < previous, "only some plates over the patch are gone")
	t.eq(far.alive, other, "opposite arm keeps all its plates")
	t.check(right.dead_voxels().size() >= 20 and left.dead_voxels().is_empty(), "only one arm is chipped")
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

func test_warning_edge_matches_the_whole_ground_burst() -> void:
	# Translating the same radius around an off-centre vent rounds world
	# coordinates in opposite directions on different sides of the decal.
	for extra in [0.0, 0.01]:
		for angle in [0, 30, 45, 60, 90, 135, 180, 225, 270, 315]:
			var m := _arena()
			var f: Fighter = m.me.f
			var dir := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(angle)))
			_place(f, dir * (Geometry.VENT_RADIUS + extra))
			var at := Vector2(f.torso.global_position.x, f.torso.global_position.z)
			_land(m)
			var removed := 0
			for p: VoxelPart in f.parts:
				removed += p.dead_voxels().size()
			var loss := 100.0 - f.blood
			if extra == 0.0:
				t.check(is_equal_approx(loss, 4.0), "full rim damage at %d degrees" % angle)
				t.check(removed >= 20, "the shock leaves a visible mark at %d degrees" % angle)
			else:
				t.check(loss > 0.0 and loss < 4.0, "partial contact at %d degrees" % angle)
				t.check(removed > 0, "grazing the rim chips the touching limb")
			t.eq(m._evolution_terrain.surface(at) != Vector2.ONE, extra == 0.0, "hot ground ends at the same rim")
			for i in 2:
				await get_tree().physics_frame
			var outward := f.torso.linear_velocity.dot(dir)
			t.check(outward > 2.0 and outward < 3.0, "the edge pushes out at %d degrees" % angle)
			t.eq(f.state, "stand", "the outer blast never forces a knockdown")
			m.queue_free()
			await get_tree().process_frame

func test_edge_shock_moves_a_standing_player() -> void:
	var m := _arena()
	var f: Fighter = m.me.f
	m.time = 12.0
	_place(f, Vector3.RIGHT * (Geometry.VENT_RADIUS - 0.05))
	m._evolution_terrain.advance(m, 0.0)
	m._evolution_terrain.left = 0.5
	m.time = 13.5
	m.set_physics_process(true)
	var hit := -1
	var x0 := 0.0
	var blood := 0.0
	for step in 120:
		await get_tree().physics_frame
		if hit < 0 and f.blood < 100.0:
			hit = step
			x0 = f.torso.global_position.x
			blood = f.blood
		if hit >= 0 and step - hit == 30:
			var dx := f.torso.global_position.x - x0
			t.check(dx > 0.12 and dx < 0.65, "standing shock displacement after 250 ms is %.3f m" % dx)
			t.eq(f.state, "stand", "can remain on feet")
			t.eq(f.map_ground_brake, 1.0, "normal footing is restored promptly")
			t.eq(f.blood, blood, "no second charge on the way out")
			return
	t.check(false, "player at the edge was never hit")

# Solve the +X translation at which the last visible leg cell touches
# the ring. Test just inside and outside that contact, not the torso pivot.
func _touching_x(f: Fighter) -> float:
	var last := 0.0
	for side in ["shinL", "shinR", "thighL", "thighR"]:
		var p: VoxelPart = f.by_name[side]
		var r := Geometry.VENT_RADIUS + 0.5 * p.vf * p.part_scale
		var cells := p.local_positions()
		for i in cells.size():
			var world := p.to_global(cells[i])
			if world.y > Impact.LavaFX.IMPACT.y + Impact.ROCK_RADIUS or not p.alive[i] or p.veiled(i) or not p.drawn_at(cells[i]):
				continue
			var offset := world - f.torso.global_position
			last = maxf(last, sqrt(r * r - offset.z * offset.z) - offset.x)
	return last

func test_one_centimetre_either_side_of_the_last_attached_cell() -> void:
	for margin in [-0.01, 0.01]:
		var m := _arena()
		var f: Fighter = m.me.f
		_place(f, Vector3.ZERO)
		var at: float = _touching_x(f) + margin
		t.check(at > Geometry.VENT_RADIUS, "the body centre is already out")
		_place(f, Vector3.RIGHT * at)
		_land(m)
		for i in 2:
			await get_tree().physics_frame
		if margin < 0.0:
			t.check(f.blood < 100.0 and f.blood > 99.0, "a sliver of exposed skin receives only a glancing hit")
			t.check(f.torso.linear_velocity.x > 0.0 and not Body.snapshot(f).holes.is_empty(), "grazing hit still has feedback")
			var removed := 0
			for part: VoxelPart in f.parts:
				removed += part.dead_voxels().size()
			t.check(removed <= 12, "only a small chip when the very last centimetre touches")
		else:
			t.eq(f.blood, 100.0, "a full escape is safe")
			t.eq(Body.snapshot(f).holes, {}, "no scorch past the last cell")
			t.check(absf(f.torso.linear_velocity.x) < 0.01, "no blast after escape")
		m.queue_free()
		await get_tree().process_frame

func test_disconnected_parts_and_held_items_never_extend_the_footprint() -> void:
	var m := _arena()
	var f: Fighter = m.me.f
	_place(f, Vector3.RIGHT * (Geometry.VENT_RADIUS + 0.65))
	f.equip("R", Data.preset("longsword"))
	f.weapons.R.global_position = Centre + Impact.LavaFX.IMPACT
	f.by_name.shinL.global_position = Centre + Impact.LavaFX.IMPACT
	t.check(not Impact.graze(f, Vent, Geometry.VENT_RADIUS).is_empty(), "a live shin would touch the circle")
	f.by_name.shinL.severed = true
	t.check(Impact.graze(f, Vent, Geometry.VENT_RADIUS).is_empty(), "a lost shin or held weapon cannot count as a foot")
	f.by_name.shinL.severed = false
	f.by_name.thighL.severed = true
	t.check(Impact.graze(f, Vent, Geometry.VENT_RADIUS).is_empty(), "a shin attached to a severed thigh is not connected")
	_land(m)
	t.eq(f.blood, 100.0, "no transmitted hit to its former owner")
	t.eq(Body.snapshot(f).holes, {}, "no scorching")
