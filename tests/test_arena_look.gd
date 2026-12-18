extends Node
## The colosseum's look, upgraded (drawing only): the Emperor's box is a pulvinar of its own (columns, pediment, eagle, hangings, a light in it), the sand is painted with a star of coloured sands in the middle, a gilded
## Colossus of the Sun stands over the arcade, doves turn in the sky, the arcade has a gilt shield over every column, the podium has four barred cages in it. None of it is solid: the colliders of an arena built with
## the look and one built without it are the same, to the metre; and the other arenas (the maps) have none of it.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## What a man or a blade can meet in an arena: each static body's place and shape.
func _colliders(a: Node) -> Array:
	var out := []
	for c in a.get_children():
		if c is StaticBody3D:
			for cs in c.get_children():
				if cs is CollisionShape3D and cs.shape is BoxShape3D:
					out.append("%s %s %s" % [str((c as Node3D).global_position.snapped(Vector3.ONE * 0.001)), str((c as Node3D).global_basis.get_euler().snapped(Vector3.ONE * 0.001)), str(((cs as CollisionShape3D).shape as BoxShape3D).size.snapped(Vector3.ONE * 0.001))])
	out.sort()
	return out

func test_the_models_the_look_is_made_of_are_there() -> void:
	for m in ["arena", "pulvinar", "sol_colossus", "throne", "statue"]:
		var n := VoxelArt.make(m)
		t.check(n != null, "%s is made" % m)
		if n != null:
			n.free()

func test_the_colosseums_sand_has_no_mark_in_the_middle() -> void:
	# (The owner: "you can take the marking out of the middle of the colosseum": the star of coloured sands that was laid in the sand is gone, from the shader and from the material.)
	var sand := Arena.sand_material() as ShaderMaterial
	t.check(sand != null and sand.get_shader_parameter("emblem") == null, "the colosseum's sand is asked for no emblem")
	var sh := load("res://shaders/sand.gdshader") as Shader
	t.check(not sh.code.contains("emblem") and not sh.code.contains("star"), "and the shader has no star in it to paint")

func test_the_look_adds_nothing_a_man_can_touch() -> void:
	var a := Arena.new()
	add_child(a)
	a.build("colosseum", true, "noon")
	var b := Arena.new()
	add_child(b)
	b.build("colosseum", false, "noon")
	await _steps(2)
	var ca := _colliders(a)
	var cb := _colliders(b)
	t.check(ca.size() > 30 and ca == cb, "the same %d colliders with the look and without it (%d without)" % [ca.size(), cb.size()])
	for nm in ["Doves", "PulvinarLight", "Landmark_sol_colossus", "Bowl"]:
		t.check(a.get_node_or_null(nm) != null and b.get_node_or_null(nm) == null, "%s is in the drawn arena and not in the other" % nm)
	# The pulvinar is a model among the others, nothing in it a body.
	var bodies := 0
	var stack := [a.get_node("Bowl")]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionObject3D:
			bodies += 1
		for c in n.get_children():
			stack.append(c)
	t.check(bodies == 0, "and the bowl, with the box in it, has no body (%d)" % bodies)
	a.queue_free()
	b.queue_free()
	await _steps(2)

## The crowd's fine grain and its boxes meet at one line with nothing between them, so a stand at any distance from the eye is shown by the one or the other (with a margin on each side of the line, a stand 24.5 to 27.5 m
## off was shown by neither and sat empty until the camera moved).
func test_every_stand_of_the_crowd_is_drawn_at_any_distance() -> void:
	var a := Arena.new()
	add_child(a)
	a.build("colosseum", true, "noon")
	await _steps(2)
	var near := {}
	var far := {}
	for n in a.find_children("*", "MultiMeshInstance3D", true, false):
		var mi := n as MultiMeshInstance3D
		if mi.visibility_range_end > 0.0:
			near[str(mi.position.snapped(Vector3.ONE * 0.01))] = mi
		if mi.visibility_range_begin > 0.0:
			far[str(mi.position.snapped(Vector3.ONE * 0.01))] = mi
	t.check(near.size() >= 12 and near.size() == far.size(), "a pair for every stand of the bowl (%d fine, %d boxes)" % [near.size(), far.size()])
	var gaps := 0
	for k in near:
		var nr: MultiMeshInstance3D = near[k]
		var fr = far.get(k)
		if fr == null or not is_equal_approx(nr.visibility_range_end, (fr as MultiMeshInstance3D).visibility_range_begin) or nr.visibility_range_end_margin != 0.0 or (fr as MultiMeshInstance3D).visibility_range_begin_margin != 0.0:
			gaps += 1
	t.eq(gaps, 0, "every pair meets at one line, no margin either side")
	a.queue_free()
	await get_tree().process_frame

func test_circus_shares_detailed_spectators_without_sharing_animation_state() -> void:
	var old := Physique.forced
	Physique.forced = "human"
	var court := Arena.new()
	add_child(court)
	ArenaMap._circus_crowd(court, ArenaMap.half_of("hippodrome"))
	var near := {}
	var far := {}
	for mi: MultiMeshInstance3D in court.find_children("*", "MultiMeshInstance3D", true, false):
		var key := mi.position.snapped(Vector3.ONE * 0.001)
		if mi.visibility_range_end > 0:
			near[key] = mi
			t.check(mi.material_override == court.crowd_mat, "the nearby detailed crowd has its own material")
		else:
			far[key] = mi
			t.check(mi.material_override == court.crowd_far_mat, "a cheaper version across the track")
	t.eq(near.size(), 12, "one near section per bay")
	t.eq(far.size(), 12, "one far section per bay")
	for k in near:
		t.check(far.has(k), "each nearby bay also has a distant version")
		if not far.has(k):
			continue
		var n: MultiMeshInstance3D = near[k]
		var f: MultiMeshInstance3D = far[k]
		t.eq(n.visibility_range_end, f.visibility_range_begin, "no missing distance")
		t.eq(n.multimesh.instance_count, f.multimesh.instance_count, "no spectators disappear")
		for i in n.multimesh.instance_count:
			t.eq(n.multimesh.get_instance_transform(i), f.multimesh.get_instance_transform(i), "same seat")
			t.eq(n.multimesh.get_instance_custom_data(i), f.multimesh.get_instance_custom_data(i), "same identity and animation")
	for mesh: ArrayMesh in [Arena._fine_mesh, Arena._box_mesh]:
		t.check(mesh.surface_get_array_index_len(0) > mesh.surface_get_array_len(0), "the crowd reuses vertices")
	var other := Arena.new()
	add_child(other)
	ArenaMap._circus_crowd(other, ArenaMap.half_of("hippodrome"))
	court.set_excitement(1.0)
	court._physics_process(0.01)
	t.check(court.crowd_mat != other.crowd_mat, "the fight has a separate reaction from the preview")
	t.eq(court.crowd_mat.get_shader_parameter("excitement"), court.crowd_far_mat.get_shader_parameter("excitement"), "near and far cheer together")
	Physique.forced = "strong"
	var low := Arena.new()
	add_child(low)
	ArenaMap._circus_crowd(low, ArenaMap.half_of("hippodrome"))
	t.eq(low.get_child_count(), 12, "one lightweight batch per bay")
	t.check(low.crowd_far_mat == null, "no extra distance pass for low graphics")
	var seats := 0
	var low_seats := 0
	for mi: MultiMeshInstance3D in near.values():
		seats += mi.multimesh.instance_count
	for mi: MultiMeshInstance3D in low.get_children():
		t.check(mi.multimesh.mesh == Arena._box_mesh, "no fine geometry for low graphics")
		low_seats += mi.multimesh.instance_count
	t.eq(low_seats, seats, "every spectator drawn once on low graphics")
	Physique.forced = old
	for a in [court, other, low]:
		a.queue_free()
	await get_tree().process_frame
