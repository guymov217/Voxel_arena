extends Node
## Frame-loop shortcuts must preserve the current pose when geometry changes.

var t

func _fighter(style: String, armor := []) -> Fighter:
	var world := TestWorld.new()
	add_child(world)
	world.ready_arena()
	var saved := Physique.forced
	Physique.forced = style
	var f := world.fighter(Vector3.UP, 0.0, {"armor": armor})
	Physique.forced = saved
	return f

func test_hidden_boxes_restore_the_latest_seated_pose() -> void:
	var f := _fighter("human")
	var p: VoxelPart = f.by_name.shinR
	if not p.fine.has("mi"):
		# Headless skips the fine drawing. Give it a stand-in for this test.
		var stand_in := MultiMeshInstance3D.new()
		stand_in.top_level = true
		p.add_child(stand_in)
		p.fine.mi = stand_in
		p.draw_with.append(stand_in)
		p.mmi.visible = false
	var fine: MultiMeshInstance3D = p.fine.mi
	var parked := p.mmi.global_transform
	var body := [p.global_transform, p.alive_count, p.mass, p.hp, p.bleed]
	p._draw_at(Transform3D.IDENTITY)
	p.draw_turn = Transform3D(Basis(Vector3.UP, 0.3), Vector3.RIGHT)
	p.draw_shift = Vector3(0.5, 0.1, 0.3)
	p.draw_scale = Vector3(0.95, 1.1, 1.03)
	p._draw_at(Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(3, 4, 5)))
	var pose := fine.global_transform
	t.check(not p.mmi.visible and pose != parked, "only the fine body moved")
	t.eq(p.mmi.global_transform, parked, "the coarse mesh stayed parked")
	t.eq([p.global_transform, p.alive_count, p.mass, p.hp, p.bleed], body, "the body did not change")
	FineBody.clear(p)
	t.check(p.mmi.visible, "the boxes are back")
	t.eq(p.mmi.global_transform, pose, "the latest pose is visible before the next frame")
	p._draw_at(Transform3D.IDENTITY)
	t.check(p.mmi.global_transform != pose, "the visible boxes move as usual")

func test_a_bend_reuses_its_nodes_until_a_drawing_changes() -> void:
	var f := _fighter("classic")
	var p: VoxelPart = f.by_name.shinR
	var plate := MultiMeshInstance3D.new()
	var wound := MultiMeshInstance3D.new()
	var arrow := Node3D.new()
	for n in [plate, wound, arrow]:
		p.add_child(n)
	p.draw_with.append(plate)
	var at := Vector4(3, 2, 1, 0.085)
	var turn := Vector4(1, 0, 0, 0.32)
	f._bend_set(p, at, turn)
	var first: Array = f._bent[p]
	f._bend_set(p, -at, -turn)
	t.check(is_same(first, f._bent[p]), "the same list follows a moving joint")
	t.eq(plate.get_instance_shader_parameter(&"bend_at"), -at, "the bend still moves")
	p.draw_with.erase(plate)
	p.draw_with.append(wound)
	p.draw_with.append(arrow)
	f._bend_set(p, at, turn)
	t.eq(plate.get_instance_shader_parameter(&"bend_at"), Vector4.ZERO, "a detached plate straightens")
	t.eq(wound.get_instance_shader_parameter(&"bend_turn"), turn, "a new wound follows the bend")
	t.check(not f._bent[p].has(arrow), "an embedded projectile is not a skin layer")
	f._bend_set(p, Vector4.ZERO, Vector4.ZERO)
	t.eq(wound.get_instance_shader_parameter(&"bend_turn"), Vector4.ZERO, "the bend ends")
	t.check(not f._bent.has(p), "no stale list")

func test_the_moving_locks_follow_a_new_helmet_hole() -> void:
	var f := _fighter("strong", ["helmet", "hair_curly"])
	var hair := {}
	var helm := {}
	for ad in f.head.get_meta("armor", []):
		if ad.id == "hair_curly":
			hair = ad
		elif ad.id == "helmet":
			helm = ad
	if not t.check(hair.has("moving_locks") and not helm.is_empty(), "hair under a helmet"):
		return
	t.check(hair.moving_locks.is_empty(), "covered locks are skipped")
	var hole: int = helm.cells.find(hair.cells[0])
	if not t.check(hole >= 0, "plate over a lock"):
		return
	f._knock_plate(f.head, helm, hole, Vector3.RIGHT, 30.0)
	var expected := PackedInt32Array()
	for i in hair.sway.size():
		if hair.sway[i] > 0.0:
			expected.append(i)
	t.check(not expected.is_empty(), "some hair is exposed")
	t.eq(hair.moving_locks, expected, "all and only the exposed locks animate")
	f._sway_hair(1.0 / 60.0)
