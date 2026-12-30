extends Node
var t

func test_shared_goods_are_drawings_without_collision() -> void:
	var types := ["bandage", "wine", "bread", "waterskin", "tomato", "coin", "pot_anvil"]
	for type in Items.TYPES:
		if Items.TYPES[type].has("pot"):
			types.append(type)
	var defs := Items.TYPES.duplicate(true)
	for type in types:
		var a := Items.visual(type)
		var b := Items.visual(type)
		var valid := a.get_child_count() == (2 if type == "bread" else 1)
		for j in a.get_child_count():
			var mi := a.get_child(j) as MeshInstance3D
			valid = valid and mi != null and mi.mesh is ArrayMesh and mi.mesh == b.get_child(j).mesh
			if not valid:
				break
			var box := mi.mesh.get_aabb()
			valid = valid and box.has_volume() and box.size.length() < 0.6 and mi.mesh.get_surface_count() == 1
			var rows := mi.mesh.surface_get_arrays(0)
			for normal: Vector3 in rows[Mesh.ARRAY_NORMAL]:
				valid = valid and normal.is_normalized()
		t.check(valid, str(type) + " valid cached geometry")
		t.eq(a.find_children("*", "CollisionObject3D", true, false).size(), 0, str(type) + " no added physics")
		a.free()
		b.free()
	t.check(Items.TYPES == defs, "projectile data unchanged")

func test_arena_prop_surface_is_cosmetic() -> void:
	for key in MapProps.kinds():
		var design := MapProps.design(key)
		var copy := design.duplicate(true)
		var plain := Weapon.mesh_of(design.voxels, Data.weapon_voxel)
		var decorated := Weapon.mesh_of(design.voxels, Data.weapon_voxel, key)
		t.check(plain[1] == decorated[1] and plain[2] == decorated[2], key + " sharp edges and stamps unchanged")
		t.eq(decorated[0].instance_count, design.voxels.size(), key + " one instance per cell")
		var visible := false
		for v in design.voxels:
			var tint := Weapon.voxel_color(v[3], v[4])
			visible = visible or Weapon.Finish.prop_color(key, v, tint) != tint
		t.check(visible, key + " a finish exists")
		t.check(design == copy, key + " original design intact")
