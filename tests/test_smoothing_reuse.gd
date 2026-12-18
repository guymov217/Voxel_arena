extends Node
## Reuse of smoothing inside one wave job never carries over to another joint
## or to a change in the player's graphics settings.
const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
var t

func test_only_identical_joint_cells_share_normals_and_corners() -> void:
	var cells := PackedInt32Array()
	for x in 2:
		for y in 2:
			for z in 2:
				cells.append_array(PackedInt32Array([x, y, z, 0, 0, 0, 200, 0, 0]))
	var d := {"cells": cells, "sub": PackedInt32Array([0])}
	var p := {"grid": Vector3i.ONE, "part_name": "forearmL", "fx": [0], "fy": [0], "fz": [0]}
	var cache := {}
	var own := FineBody._smooth_solid(p, d, "hero", 0.0275, cache)
	var larger := FineBody._smooth_solid(p, d, "hero", 0.0275 * 1.25, cache)
	t.check(is_same(own, larger), "same fine lattice despite a different world scale")
	var left := FineSmooth.joined(own, [[own, Vector3i(-2, 0, 0), Vector3.ZERO, 6.0]])
	var right := FineSmooth.joined(own, [[own, Vector3i(2, 0, 0), Vector3.ZERO, 6.0]])
	t.check(left.added.size() == right.added.size() and left.added != right.added, "same count on opposite sides")
	var a := FineBody._surface_data(cells, own, left, 3, true, {})
	var b := FineBody._surface_data(cells, larger, left.duplicate(true), 3, true, a)
	t.check(is_same(a, b), "same coverage reuses the previous calculation")
	var c := FineBody._surface_data(cells, own, right, 3, true, b)
	var fresh := FineBody._surface_data(cells, own, right, 3, true, {})
	t.check(not is_same(c, b) and c.na == fresh.na and c.corners == fresh.corners, "different joint rebuilt exactly")
	var flat := FineBody._surface_data(cells, own, right, 3, false, c)
	t.check(flat.corners.is_empty() and not c.corners.is_empty(), "no corners copied onto flat skin")
	var other := FineBody._smooth_solid(p, d, "brute", 0.0275, cache)
	t.check(not is_same(own, other), "separate sculpts keep their own solid")

func test_same_settings_skip_rewrites_and_changes_reach_old_and_new_skins() -> void:
	var was_on := VoxelPart.ao_strength > 0.0
	var previous := FineSmooth.k
	var cd := PackedFloat32Array()
	cd.resize(32)
	VoxelPart.set_ao(true)
	var first := FineSmooth.skin(cd, FineHead.material())
	FineHead.material()
	var skins := FineSmooth._skins
	FineHead.material()
	t.check(is_same(skins, FineSmooth._skins), "unchanged settings skip the global pass")
	VoxelPart.set_ao(false)
	FineSmooth.k = 0.0
	var second := FineSmooth.skin(cd, FineHead.material())
	for mat in [first, second]:
		t.check(float(mat.get_shader_parameter("ao_strength")) == 0.0 and float(mat.get_shader_parameter("smooth_shade")) == 0.0, "both materials reflect disabled shading")
	FineSmooth.k = previous
	VoxelPart.set_ao(true)
	for mat in [first, second]:
		t.check(is_equal_approx(float(mat.get_shader_parameter("ao_strength")), VoxelPart.AO_ON * FineHead.AO_K * FineSmooth.AO), "both follow the restored shading")
		t.check(is_equal_approx(float(mat.get_shader_parameter("smooth_shade")), previous if FineSmooth.live() else 0.0), "both follow the restored smoothing")
	VoxelPart.set_ao(was_on)
