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
