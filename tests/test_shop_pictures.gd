extends Node
## The smith's pictures are the weapons he sells (the owner: "the pictures in the smith's shop are not the weapon one gets": they were a likeness in plain cubes and a paint of its own, with
## no points and no edges, light wood where the weapon's is dark and grey iron where it is black). The picture's model, the model on his anvil and the one turned round to look at are all
## `Thumbs.model`, and that is the weapon's own drawing (`Weapon.drawing_of`, the mesh `Weapon._build_mesh` gives a weapon in a hand): the same cubes in the same places, the same colours, the
## same shaping of every edge and point, the same material.

var t

## The drawing of `d` as the shop makes it, and the weapon of `d` as the game makes it.
func _pair(d: Dictionary) -> Array:
	var root := Thumbs.model(d)
	add_child(root)
	var w := Weapon.new()
	w.freeze = true
	add_child(w)
	w.setup(d)
	return [root, root.get_child(0) as MultiMeshInstance3D, w]

func _same(d: Dictionary, what: String) -> void:
	var pr := _pair(d)
	var shop: MultiMeshInstance3D = pr[1]
	var w: Weapon = pr[2]
	var a: MultiMesh = shop.multimesh
	var b: MultiMesh = w.mm
	var n := w.vox.size()
	t.check(a.instance_count >= n and n > 0, "%s: a cube for every voxel of it (%d, the weapon %d)" % [what, a.instance_count, n])
	var off_place := 0
	var off_colour := 0
	var off_shape := 0
	for i in mini(n, a.instance_count):
		if not a.get_instance_transform(i).is_equal_approx(b.get_instance_transform(i)):
			off_place += 1
		if not a.get_instance_color(i).is_equal_approx(b.get_instance_color(i)):
			off_colour += 1
		if not a.get_instance_custom_data(i).is_equal_approx(b.get_instance_custom_data(i)):
			off_shape += 1
	t.eq(off_place, 0, "%s: every cube where the weapon's is" % what)
	t.eq(off_colour, 0, "%s: every cube the weapon's colour" % what)
	t.eq(off_shape, 0, "%s: every edge and point shaped as the weapon's, of the same stuff" % what)
	t.check(a.mesh is BoxMesh and b.mesh is BoxMesh and (a.mesh as BoxMesh).size.is_equal_approx((b.mesh as BoxMesh).size), "%s: cubes of the weapon's size" % what)
	t.check((a.mesh as BoxMesh).material == (b.mesh as BoxMesh).material and (a.mesh as BoxMesh).material == VoxelPart.body_material(), "%s: in the weapon's own material" % what)
	t.check(is_equal_approx(float(shop.get_instance_shader_parameter("held_item")), 1.0), "%s: its grip stitched as in a hand" % what)
	pr[0].queue_free()
	w.queue_free()

func test_every_weapon_on_sale_is_pictured_as_it_is() -> void:
	var bases := Arms.bases()
	t.check(bases.size() >= 12, "the smith has his wares (%d)" % bases.size())
	for b in bases:
		_same(Data.preset(String(b.key)), String(b.name))
	# A weapon with a shaped edge is not plain cubes in its picture: some of its cubes are tapered.
	var d: Dictionary = Data.preset("gladius")
	var root := Thumbs.model(d)
	var mm: MultiMesh = (root.get_child(0) as MultiMeshInstance3D).multimesh
	var tapers := Weapon.taper_of(d.voxels)
	var shaped := 0
	for i in tapers.size():
		if tapers[i] != 0:
			shaped += 1
	t.check(shaped > 0, "a gladius has shaped edges (%d of %d voxels)" % [shaped, tapers.size()])
	var plain := Weapon.custom_of("iron", 0)
	var drawn_shaped := 0
	for i in mm.instance_count:
		if tapers[i] != 0 and not mm.get_instance_custom_data(i).is_equal_approx(Weapon.custom_of(str(d.voxels[i][3]), 0)):
			drawn_shaped += 1
	t.eq(drawn_shaped, shaped, "and its picture draws every one of them shaped (%s is a plain cube's)" % str(plain))
	root.free()

func test_masterworks_and_designs_are_pictured_as_they_are() -> void:
	for stage in [1, 9, 20]:
		var stall := Arms.oddities(12345, stage)
		t.check(not stall.is_empty(), "bout %d: the masterworks' stall has wares" % stage)
		for d in stall:
			_same(d, "bout %d, %s" % [stage, str(d.get("name", "?"))])

## A coated weapon (the player's own, on the smith's list of his arms) shows its coating in the picture as it does in the hand.
func test_a_coated_weapon_is_pictured_coated() -> void:
	for coat in ["fire", "venom", "frost"]:
		var d: Dictionary = Data.preset("gladius").duplicate(true)
		d.imbue = coat
		var pr := _pair(d)
		var a: MultiMesh = (pr[1] as MultiMeshInstance3D).multimesh
		var w: Weapon = pr[2]
		var off := 0
		var tinted := 0
		for i in w.vox.size():
			if not a.get_instance_color(i).is_equal_approx(w.mm.get_instance_color(i)):
				off += 1
			if not a.get_instance_color(i).is_equal_approx(Weapon.voxel_color(w.vox[i][3], w.vox[i][4])):
				tinted += 1
		t.eq(off, 0, "%s: the picture's colours are the coated weapon's" % coat)
		t.check(tinted > 0, "%s: the coating shows on its edge (%d voxels)" % [coat, tinted])
		pr[0].queue_free()
		w.queue_free()

## The picture's frame: the model's box reaches the faces of its outermost voxels and no further (it is what the studio fits the picture to), and the model is one drawing under a root as the
## anvil and the viewer take it.
func test_the_picture_is_framed_by_the_weapon_itself() -> void:
	var d: Dictionary = Data.preset("spear")
	var root := Thumbs.model(d)
	t.eq(root.get_child_count(), 1, "one drawing under the root")
	var mi := root.get_child(0) as MultiMeshInstance3D
	var vs: float = Data.weapon_voxel
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for v in d.voxels:
		var q := Vector3(float(v[0]), float(v[1]), float(v[2])) * vs
		lo = lo.min(q)
		hi = hi.max(q)
	t.check(mi.custom_aabb.position.is_equal_approx(lo - Vector3.ONE * vs * 0.5) and mi.custom_aabb.size.is_equal_approx(hi - lo + Vector3.ONE * vs), "its box is the voxels' own")
	root.free()
