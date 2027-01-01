extends Node
## A single MultiMesh spanning the whole arena always reached the camera.
## Sample both directions of view, including the space needed for a raised sign.

var t

func _seats(circus: bool) -> Array:
	var rows := []
	for tier in 6:
		for k in (12 if circus else 16):
			var a := TAU * (k + 0.25 + tier * 0.1) / 16.0
			var p := Vector3(sin(a) * (16.4 + tier), 2.6 + tier * 0.7, cos(a) * (16.4 + tier))
			if circus:
				p = Vector3(-15.0 + (k % 6) * 6.0, p.y, (14.0 + tier) * (-1.0 if k < 6 else 1.0))
			var seat := Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 1.25), p)
			rows.append([seat, Color(0.5, tier / 6.0, 0.1, 0.5), Color(0.8, 0.6, 0.3, rows.size() / 100.0)])
	return rows

func test_sectors_keep_the_same_spectators_and_animation_inputs() -> void:
	var shader := preload("res://shaders/crowd.gdshader")
	t.check(not shader.code.contains("INSTANCE_ID"), "neither crowd style depends on a spectator's index in a batch")
	for circus in [false, true]:
		var seats := _seats(circus)
		var original := {}
		for row in seats:
			original[row[0].origin] = row.duplicate()
		var sections := Arena._crowd_sections(seats, circus)
		t.eq(sections.size(), 12 if circus else 16, "one section per bay or bowl sector")
		for section: Array in sections:
			for row in section:
				t.eq(row, original.get(row[0].origin), "same position, scale, tint, skin and animation phase")
				original.erase(row[0].origin)
		t.check(original.is_empty(), "no missing seats")

func test_lightweight_sections_cull_offscreen_seats_without_a_second_pass() -> void:
	var old := Physique.forced
	for look in ["classic", "strong"]:
		Physique.forced = look
		for circus in [false, true]:
			var seats := _seats(circus)
			var sections := Arena._crowd_sections(seats, circus)
			var arena := Arena.new()
			arena._seat_crowd(seats, circus)
			t.eq(arena.get_child_count(), sections.size(), "one pass per section")
			var excluded_front := 0
			var excluded_back := 0
			var total := 0
			for i in sections.size():
				var node := arena.get_child(i) as MultiMeshInstance3D
				var mm := node.multimesh
				var section: Array = sections[i]
				t.eq(mm.instance_count, section.size(), "batch has only its seats")
				t.check(mm.mesh == Arena._box_mesh and node.material_override == arena.crowd_mat, "only shared lightweight geometry and material")
				t.check(mm.use_colors and mm.use_custom_data, "per-spectator shader inputs")
				t.check(node.visible and node.position == Vector3.ZERO and node.visibility_range_begin == 0 and node.visibility_range_end == 0, "unchanged coordinates and no camera-specific hiding")
				t.eq(node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if circus else GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "same shadow pass")
				t.check(node.extra_cull_margin >= 1.5, "room for the full cheering animation")
				# Reconstruct bounds from the submitted transforms even with a dummy renderer.
				var bounds: AABB = section[0][0] * mm.mesh.get_aabb()
				for row in section:
					bounds = bounds.merge(row[0] * mm.mesh.get_aabb())
				bounds = bounds.grow(node.extra_cull_margin)
				if bounds.position.z > 0.0:
					excluded_front += mm.instance_count
				if bounds.end.z < 0.0:
					excluded_back += mm.instance_count
				total += mm.instance_count
			t.eq(total, seats.size(), "no duplicate spectators or extra shadow proxies")
			t.check(excluded_front >= total / 4 and excluded_back >= total / 4, "at least a quarter of the seats entirely behind each camera")
			arena.free()
	Physique.forced = old

func test_bowl_omits_only_always_collapsed_faces() -> void:
	var old := Physique.forced
	Physique.forced = "human"
	var arena := Arena.new()
	arena.voxel = true
	var seats := arena._bowl_seats()
	arena._seat_crowd(seats)
	Physique.forced = old
	var full := Arena._fine_mesh.surface_get_arrays(0)
	var tags: PackedVector2Array = full[Mesh.ARRAY_TEX_UV2]
	for mesh: ArrayMesh in [Arena._fine_no_props, Arena._fine_plain]:
		var actual := mesh.surface_get_arrays(0)
		for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_COLOR, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV2]:
			t.check(full[field] == actual[field], "identical vertices, normals, tint, tags and baked shading")
		var expected := PackedInt32Array()
		for i in full[Mesh.ARRAY_INDEX]:
			var tag := tags[i].x
			if tag <= 10.5 and (mesh == Arena._fine_no_props or tag < 5.5 or tag > 6.5):
				expected.append(i)
		t.check(expected == actual[Mesh.ARRAY_INDEX], "every visible triangle in the original order")
	# A raised sign is possible even if the crowd is currently quiet. Include
	# the vendor role and phases immediately around both sides of fract().
	for guard in [0.0001, 0.08]:
		for phase in [0.0, 0.12 / 47.3, 0.999999 / 47.3, 1.000001 / 47.3]:
			t.check(Arena._bowl_mesh(1.0, phase, guard) == Arena._fine_mesh, "keep ambiguous sign")
		for row in seats:
			var ph: float = row[2].a
			var variant := Arena._bowl_mesh(row[1].a, ph, guard)
			if row[1].a < 0.35 or fposmod(ph * 47.3, 1.0) < 0.12:
				t.check(variant == Arena._fine_mesh, "baskets and possible signs retained")
			if fposmod(ph * 19.3, 1.0) < 0.24:
				t.check(variant != Arena._fine_plain, "wreath retained")
	var sections := Arena._crowd_sections(seats, false)
	var submitted := 0
	var draws := 0
	for section: Array in sections:
		var centre := Vector3.ZERO
		for row in section:
			centre += (row[0] as Transform3D).origin
		centre /= section.size()
		var bounds := AABB()
		for row in section:
			var xform: Transform3D = row[0]
			xform.origin -= centre
			var box := xform * Arena._fine_mesh.get_aabb()
			bounds = box if not bounds.has_volume() else bounds.merge(box)
		var count := 0
		for node: MultiMeshInstance3D in arena.get_children():
			if node.position != centre or node.visibility_range_end == 0:
				continue
			var mm := node.multimesh
			t.eq(node.custom_aabb, bounds, "same bounding box and distance centre for every batch")
			t.eq(node.visibility_range_end, Arena.CROWD_NEAR, "same detail transition")
			t.eq(node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no extra shadow draw")
			count += mm.instance_count
			submitted += mm.instance_count * mm.mesh.surface_get_array_index_len(0)
			draws += 1
		t.eq(count, section.size(), "full section in the near pass")
	var original := seats.size() * Arena._fine_mesh.surface_get_array_index_len(0)
	print("Bowl near pass (all %d seats), triangles %d -> %d, draws %d -> %d" % [seats.size(), original / 3, submitted / 3, sections.size(), draws])
	t.check(submitted < original and draws <= sections.size() * 3, "fewer triangles, at most two extra draws per visible near section")
	arena.free()

func test_both_crowd_meshes_keep_the_seat_under_the_lap_and_sandals_on_the_step() -> void:
	var fine := Arena._spectator_mesh_fine()
	for mesh: ArrayMesh in [Arena._spectator_mesh(), fine]:
		var surface := mesh.surface_get_arrays(0)
		var tags: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV2]
		var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var rim := -INF
		var sole_top := -INF
		var sole_bottom := INF
		for i in tags.size():
			if absf(tags[i].x - 4.49) < 0.005:
				rim = maxf(rim, points[i].y)
			elif absf(tags[i].x - 4.4) < 0.005:
				sole_bottom = minf(sole_bottom, points[i].y)
				sole_top = maxf(sole_top, points[i].y)
		t.check(absf(rim - 0.177) < 0.001, "both distances have a seat at the same height")
		if mesh == fine:
			t.check(sole_bottom <= 0.0 and sole_top > 0.0, "sandals meet the step")
			t.check(sole_top <= Arena.CROWD_V * 0.5 + 0.0001, "sole stays below the shader's knee lift")
