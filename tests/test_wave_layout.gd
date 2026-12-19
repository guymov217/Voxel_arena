extends Node
## Check independently built and preloaded skin at the scales of real waves.
var t

func _actor(build: String, size: float) -> Fighter:
	var f := Fighter.new()
	f.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(f)
	f.build(Vector3.ZERO, 0.0, {}, {"build":build, "mods":{"bodyScale":size}})
	return f

func _shapes(p: VoxelPart) -> Array:
	var result := []
	for child in p.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			result.append([child.position, child.shape.size, child.disabled])
	return result

func test_prepared_wave_uses_the_same_geometry_and_damage_as_a_direct_spawn() -> void:
	var previous := Physique.forced
	Physique.forced = "human"
	var source := _actor("hero", 1.0)
	var slots := FineBody.wave_builds()
	t.eq(slots.size(), FineBody.BUILDS.size() + 2, "do not precompute the full matrix on room entry")
	for build in FineBody.BUILDS:
		t.check(slots.has({"bn":build,"scale":1.0}), "all ordinary builds prepared")
	# Remove a voxel from the donor. New fighters still have all their voxels.
	source.torso.remove_voxels([0], false)
	for profile in [{"bn":"brute", "scale":1.15}, {"bn":"champion", "scale":1.25}]:
		t.check(slots.has({"bn":"champion","scale":profile.scale}), "the common build is warmed at this size")
		var direct := _actor(profile.bn, profile.scale)
		var layouts := {}
		for p: VoxelPart in direct.parts:
			if p == direct.head:
				continue
			var key := FineBody._layout_key(p, FineBody.part_data(profile.bn, p.part_name), profile.bn, "", false)
			layouts[key] = FineBody._layouts[key]
			FineBody._layouts.erase(key)
		var n := await FineBody.prewarm_wave(source, [profile, profile])
		t.eq(n, layouts.size(), "the same build requested twice is made once")
		t.eq(await FineBody.prewarm_wave(source, [profile]), 0, "a warm build needs no job")
		for key in layouts:
			if t.check(FineBody._layouts.has(key), "same drawing key"):
				for prop in ["vxf","xf","na","buf","par","code","hid","of","shade","over"]:
					t.check(layouts[key][prop] == FineBody._layouts[key][prop], key + " same " + prop)
		var next := _actor(profile.bn, profile.scale)
		for p: VoxelPart in direct.parts:
			var q: VoxelPart = next.by_name[p.part_name]
			t.check(_shapes(p) == _shapes(q) and p.mass == q.mass and p.global_transform == q.global_transform, "unchanged colliders, mass and pose")
			t.check(p.alive == q.alive and p.colors == q.colors and p.fine.get("own") == q.fine.get("own"), "same skin and complete body")
		direct.torso.remove_voxels([1,2,3,4], false)
		t.check(next.torso.alive[1] == 1 and source.torso.alive[0] == 0, "wounds are local to the actor")
		next.torso.remove_voxels([1,2,3,4], false)
		t.check(direct.torso.alive == next.torso.alive and direct.torso.fit_mask == next.torso.fit_mask and _shapes(direct.torso) == _shapes(next.torso), "same loss and collision after a cut")
		next.free()
		direct.free()
	source.free()
	Physique.forced = previous

func test_cancelled_job_does_not_publish_and_other_looks_do_no_work() -> void:
	var previous := Physique.forced
	Physique.forced = "human"
	var source := _actor("hero", 1.0)
	var slots := [{"bn":"champion", "scale":1.0}]
	for p: VoxelPart in source.parts:
		if p != source.head:
			FineBody._layouts.erase(FineBody._layout_key(p, FineBody.part_data("champion", p.part_name), "champion", "", false))
	var n := FineBody._layouts.size()
	var count := await FineBody.prewarm_wave(source, slots, func():return false)
	t.eq(count, 0, "cancelled load")
	t.eq(FineBody._layouts.size(), n, "no partial entries")
	Physique.forced = "strong"
	t.eq(await FineBody.prewarm_wave(source, slots), 0, "alternate look skips the detailed drawings")
	source.free()
	Physique.forced = previous

func test_room_prepares_before_the_clock_starts_without_reserving_enemies() -> void:
	var previous := Physique.forced
	Physique.forced = "human"
	var m := Match.new()
	add_child(m)
	m.hold_always = true
	m.stage_always = true
	var players := []
	for i in 7:
		players.append({"id": 2+i, "name": "Guest%d" % i, "loadout": {"main":"gladius"}})
	var start := []
	m.released.connect(func(): start.append([m.tick, m.time, m.humans().size(), m.entities.size(), m.coming, m._wave_warmed, m._warming_wave]))
	m.setup({"mode":"endless", "role":"host", "headless":true, "peers":players, "seed":9, "decrees":[], "hazards":[], "endless":{"seed":11}})
	t.check(m.hold and Net.sim_held, "the room is still assembling")
	while m.hold:
		await get_tree().process_frame
	t.eq(start, [[0, 0.0, 8, 8, 0, true, false]], "all players present on release with no early enemy")
	t.eq(m.hold_stats.why, "everyone is in", "normal release, not the timeout")
	t.check(not Net.sim_held and Physique.budget_us == 0, "normal simulation budget restored")
	var state := m.rng.state
	t.eq(await FineBody.prewarm_wave(m.me.f, FineBody.wave_builds()), 0, "the full batch is cached")
	t.eq(m.rng.state, state, "preparing a body must not roll the next enemy")
	m.queue_free()
	await get_tree().physics_frame
	Physique.forced = previous
