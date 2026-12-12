extends Node
## Use real marked trees, including on a host without graphics. Pack and
## unpack the messages so the top ring exercises the full 54-bit cut mask.
var t

const GROVE := "twilight_forest"

func _grove(role: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "role": role, "arena": GROVE, "seed": 11, "headless": true,
		"training": {"enemy": "none"}, "decrees": [], "hazards": []})
	m.set_physics_process(false)
	return m

func _wire(value):
	return bytes_to_var(var_to_bytes(value))

func _pose(step: int, pose: Transform3D, settled := false) -> Dictionary:
	return {"k": "timber", "map": GROVE, "row": [0, step, pose, settled]}

func test_rejoin_restores_two_logs_after_the_original_props_are_freed() -> void:
	var host := _grove("host")
	if not t.eq(host._timber.size(), 2, "headless host registers both controllers"):
		return
	for pid in 2:
		var prop := ArenaMap.breakable(host.arena, pid)
		var at := prop.global_position + Vector3.UP * (2.18 if pid == 0 else 0.7)
		prop.struck(at, 140.0, Vector3.RIGHT)
		if not t.check(prop.broken and is_instance_valid(host._timber[pid].log), "a cut starts the physical fall"):
			return
	t.check(host._evolution_terrain.event.is_empty(), "no warning or active terrain event is required")
	await get_tree().process_frame
	await get_tree().physics_frame
	host.tick = 128
	for pid in 2:
		t.check(ArenaMap.breakable(host.arena, pid) == null, "standing prop removed")
		var body: RigidBody3D = host._timber[pid].log
		body.global_transform = Transform3D(Basis(Vector3.FORWARD, 0.85 + pid * 0.7), Vector3(2 + pid, 2 - pid, 0))
		body.freeze = pid == 1
	var packet: Dictionary = _wire(host._evolution_prop_snapshot())
	t.eq(packet.timber.size(), 2, "both moving and resting trunks travel in the snapshot")
	t.check(host._timber[0].mask > (1 << 44), "the cut uses the high bits")
	var guest := _grove("guest")
	guest.guest_message("mapb_all", packet)
	for pid in 2:
		var tree = guest._timber[pid]
		t.eq(tree.mask, host._timber[pid].mask, "preserves cut cells")
		t.eq(tree.band, host._timber[pid].band, "preserves cut height")
		if not t.check(is_instance_valid(tree.log), "section was applied before the pose"):
			return
		t.check(tree.log.freeze and tree.log.collision_layer == 0 and tree.log.collision_mask == 0, "the guest never simulates another falling body")
		t.check(tree.log.global_transform.is_equal_approx(host._timber[pid].log.global_transform), "a late join snaps to the host's pose")
	t.check(not guest._timber_last[0][3] and guest._timber_last[1][3], "a join snap does not finalize a moving trunk")
	guest.guest_message("mapb_all", packet)
	t.eq(guest._timber_last.size(), 2, "a duplicate snapshot adds no trunk")

func test_live_poses_are_ordered_and_the_reliable_final_pose_wins() -> void:
	var host := _grove("host")
	var guest := _grove("guest")
	var prop := ArenaMap.breakable(host.arena, 0)
	var tree = guest._timber[0]
	var pos := Transform3D(Basis(Vector3.RIGHT, 0.92), Vector3(-5.0, 2.2, 1.0))
	guest.guest_message("mapb", _pose(80, pos))
	t.check(tree.log == null and guest._timber_last.is_empty(), "motion cannot fell a standing tree")
	var at := prop.global_position + Vector3.UP
	prop.struck(at, 10.0, Vector3.BACK)
	var chip: Dictionary = _wire({"k": "section", "map": GROVE, "row": prop.map_state()})
	guest.guest_message("mapb", chip)
	t.check(tree.mask == host._timber[0].mask and tree.mask != 0 and tree.log == null, "a partial cut is visible before release")
	prop.struck(at, 140.0, Vector3.BACK)
	guest.guest_message("mapb", _wire({"k": "section", "map": GROVE, "row": prop.map_state()}))
	if not t.check(is_instance_valid(tree.log), "the reliable release creates one proxy"):
		return
	var log_node: RigidBody3D = tree.log
	guest.guest_message("mapb", chip)
	guest.guest_message("mapb", _wire(_pose(16, pos)))
	t.check(tree.is_physics_processing(), "the live proxy interpolates")
	guest.guest_message("mapb", _pose(8, Transform3D.IDENTITY, true))
	guest.guest_message("mapb", _pose(16, Transform3D.IDENTITY, true))
	for i in 10:
		await get_tree().physics_frame
	t.check(log_node.global_transform.is_equal_approx(pos), "duplicates and earlier packets cannot rewind the tree")
	var final := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-5.0, 0.4, 2.0))
	guest.guest_message("mapb", _wire(_pose(48, final, true)))
	guest.guest_message("mapb", _pose(40, pos))
	guest.guest_message("mapb", _pose(56, pos))
	t.check(log_node.global_transform.is_equal_approx(final) and not tree.is_physics_processing(), "resting pose is exact and terminal")
	t.eq(guest._timber_last[0][1], 48, "the last sequence belongs to the reliable update")

func test_invalid_pose_cannot_poison_the_next_sequence() -> void:
	var host := _grove("host")
	var guest := _grove("guest")
	var prop := ArenaMap.breakable(host.arena, 0)
	prop.struck(prop.global_position + Vector3.UP, 140.0, Vector3.RIGHT)
	guest.guest_message("mapb", _wire({"k": "section", "map": GROVE, "row": prop.map_state()}))
	var p := Transform3D.IDENTITY
	var far := Transform3D(Basis.IDENTITY, Vector3(800, 0, 0))
	var invalid := Transform3D(Basis.IDENTITY, Vector3(0, NAN, 0))
	var mirror := Transform3D(Basis.FLIP_X, Vector3.ZERO)
	var scale := Transform3D(Basis.from_scale(Vector3(0.5, 1, 2)), Vector3.ZERO)
	for row in [null, [], [0, 20, p], [1, 20, p, true], [0, -1, p, true], [0, 20.0, p, true],
			[0, 20, p, 1], [0, 20, 1, true], [0, 20, far, true], [0, 20, invalid, true],
			[0, 20, mirror, true], [0, 20, scale, true], [0, 1 << 48, p, true]]:
		guest.guest_message("mapb", {"k": "timber", "map": GROVE, "row": row})
	guest.guest_message("mapb_all", {"map": "marsh", "timber": [[0, 20, p, true]]})
	t.check(guest._timber_last.is_empty(), "malformed or unrelated packets have no side effects")
	guest.guest_message("mapb", _pose(8, p, true))
	t.eq(guest._timber_last.get(0), [0, 8, p, true], "a legitimate pose still applies")

func test_host_sends_only_moving_trunks_then_stops_at_rest() -> void:
	var host := _grove("host")
	var prop := ArenaMap.breakable(host.arena, 0)
	prop.struck(prop.global_position + Vector3.UP, 140.0, Vector3.BACK)
	var tree = host._timber[0]
	var pose: Transform3D = tree.log.global_transform
	# Count the actual serialized map messages with a simulated peer, without
	# advancing the engine or letting another match see the test transport.
	var old := [Net.transport, Net.peers, Net.stats, Net.stats_on]
	Net.transport = "test"
	Net.peers = {2: {}}
	Net.stats = {}
	Net.stats_on = true
	for step in range(1, 121):
		host.tick = step
		tree.log.position.x += 0.01
		host._sync_timber()
	var moving := int(Net.stats.get("mapb", 0))
	for step in range(121, 361):
		host.tick = step
		host._sync_timber()
	var still := int(Net.stats.get("mapb", 0))
	tree.log.rotate_x(0.1)
	host.tick = 368
	host._sync_timber()
	var resumed := int(Net.stats.get("mapb", 0))
	tree.log.freeze = true
	for step in range(369, 489):
		host.tick = step
		host._sync_timber()
	var stopped := int(Net.stats.get("mapb", 0))
	Net.transport = old[0]
	Net.peers = old[1]
	Net.stats = old[2]
	Net.stats_on = old[3]
	var size := var_to_bytes(_pose(8, pose)).size()
	t.eq(moving, size * 15, "one moving trunk sends 15 poses per second")
	t.eq(still - moving, 2 * size, "a supported trunk refreshes only once per second")
	t.eq(resumed - still, size, "rotating in place resumes updates")
	t.eq(stopped - resumed, var_to_bytes(_pose(376, pose, true)).size(), "one last pose, then silence")
	t.eq(host._evolution_prop_snapshot().timber.size(), 1, "a resting log still reaches new arrivals")
