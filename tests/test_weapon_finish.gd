extends Node
## The finish belongs to the drawing only. It may neither change a design in
## the forge nor change how a real blade chips, even when it is stained.
const Forge := preload("res://scripts/ui/forge.gd")
const Finish := preload("res://scripts/fighter/weapon_finish.gd")
var t

func _custom_design() -> Dictionary:
	var d := ForgeLib.empty_design("Crosswise")
	ForgeLib.box(d, -11, 0, -2, -2, 2, 2, "wood", "grip")
	ForgeLib.box(d, 1, 5, -4, 1, 1, 3, "bronze", "blunt")
	ForgeLib.box(d, 6, 6, -4, 1, 1, 3, "steel", "edge")
	ForgeLib.fit_two_hands(d)
	d.twoHanded = true
	return d

func _state(w: Weapon) -> Array:
	var shapes := []
	for child in w.get_children():
		if child is CollisionShape3D and not child.is_queued_for_deletion():
			shapes.append([child.transform, child.shape.get_debug_mesh().get_aabb(), child.disabled])
	return [w.design, w.vox, w.alive, w.mass, w.center_of_mass, w.inertia, w.grip_main, w.grip_off, w.two_hand_off(), w.reach, w.stats, shapes, w.taper].duplicate(true)

func test_finished_arms_have_the_same_fit_and_break_as_plain_ones() -> void:
	for d: Dictionary in [Data.preset("gladius"), Data.preset("executionerAxe"), _custom_design()]:
		var original := d.duplicate(true)
		var plain := Weapon.new()
		var worn := Weapon.new()
		for w: Weapon in [plain, worn]:
			add_child(w)
			w.freeze = true
			w.setup(d)
		var before := _state(plain)
		for i in plain.vox.size():
			plain.mm.set_instance_custom_data(i, Weapon.custom_of(plain.vox[i][3], plain.taper[i]))
		var tip := worn.vox.size() - 1
		var stamp := worn._custom(tip)
		var v: Array = worn.vox[tip]
		worn.bloody(worn.to_global(Vector3(v[0], v[1], v[2]) * worn.vs), 1.0)
		var red := worn._custom(tip)
		t.check(red.g < 0.0 and red.a == stamp.a and red.r == stamp.r, "wetness keeps finish and taper")
		t.eq(_state(worn), before, "the finish and surface effects never affect combat")
		t.eq(plain.remove_voxels([tip]), worn.remove_voxels([tip]), "identical chip")
		t.eq(_state(worn), _state(plain), "identical fight state after chipping")
		t.eq(d, original, "the player's design has not been edited")
		plain.queue_free()
		worn.queue_free()

func test_forge_preview_and_held_weapon_agree_even_after_a_local_edit() -> void:
	var f := Forge.new()
	add_child(f)
	f.free_build = true
	f.open(_custom_design(), 99999, func(_d, _cost): pass)
	var contact := Vector3i(1, -2, 2)
	for pass_index in 2:
		if pass_index == 1:
			f.cells[Vector3i(0, -2, 2)] = ["bronze", "blunt", -1]
			f._rebuild()
			f._retaper()
		var design := f._design_now()
		var preview := Weapon.drawing_of(design)
		var forged: MultiMesh = f.vox_mi.multimesh
		var cut := (int(f.finish_of[contact]) >> 5) & 7
		t.eq(cut, Finish.Cut.SOCKET if pass_index == 0 else Finish.Cut.PLAIN, "only a real joint has a socket")
		t.eq(forged.instance_count, design.voxels.size(), "one pickable cell per voxel")
		for i in forged.instance_count:
			t.eq(forged.get_instance_custom_data(i), preview.multimesh.get_instance_custom_data(i), "finish and taper match")
			t.eq(forged.get_instance_transform(i), preview.multimesh.get_instance_transform(i), "picking stays aligned")
		preview.free()
	f.queue_free()

func test_finish_does_not_quantize_tips_on_half_float_multimeshes() -> void:
	var buffer := PackedByteArray()
	buffer.resize(2)
	for key in ["spear", "gladius", "axe", "executionerAxe"]:
		var d := Data.preset(key)
		var mesh := Weapon.mesh_of(d.voxels, Data.weapon_voxel)
		var tapers: PackedInt32Array = mesh[1]
		var stamps: PackedInt32Array = mesh[2]
		for i in tapers.size():
			var c := Weapon.custom_of(d.voxels[i][3], tapers[i], stamps[i])
			buffer.encode_half(0, c.a)
			var alpha := buffer.decode_half(0)
			t.eq(alpha, c.a, "stamps are representable even in Compatibility")
			t.eq(roundi(fmod(alpha, 1.0) * 1024.0), tapers[i] >> 16, "the renderer still sees every tip and corner")
