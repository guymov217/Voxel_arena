extends Node
## The editor and the arena share a drawing. Cached swatches must stay with
## their owner, including after damage and a change of graphics settings.
var t

func _fighter(build: String, skin: int, color: Color, armor: Array = []) -> Fighter:
	var old := Physique.forced
	Physique.forced = "human"
	var f := Fighter.new()
	add_child(f)
	f.build(Vector3.UP, 0.0, {"armor": armor}, {"skin": skin, "build": build, "team_color": color})
	Physique.forced = old
	return f

func _same_cells(a: PackedInt32Array, b: PackedInt32Array) -> bool:
	if a.size() != b.size():
		return false
	# The ninth word selects paint. The rest identifies the shape and placement.
	for i in a.size():
		if i % FineBody.CELL != 8 and a[i] != b[i]:
			return false
	return true

func test_each_build_keeps_the_original_shape_and_depth() -> void:
	for build: String in FineBody.BUILDS:
		var f := _fighter(build, Fighter.SKINS[1], Color("8e231c"))
		t.check(f.torso.fine.d.has("gladiator"), build + " wears the new finish")
		for p: VoxelPart in f.parts:
			if p == f.head:
				continue
			var label := build + " " + String(p.part_name)
			var source: Dictionary = FineBody.template().builds[build].parts[p.part_name]
			t.check(_same_cells(p.fine.cells, PackedInt32Array(source.cells)), label + " original fine geometry")
			t.check(p.fine.sub == PackedInt32Array(source.sub), label + " original cut layers")
			var parent_ok := true
			for j in p.fine.par:
				if j < 0 or j >= p.alive.size():
					parent_ok = false
					break
			t.check(parent_ok and p.fine.par.size() == p.fine.own.size(), label + " each swatch has a damage owner")

func test_editor_and_arena_share_the_chosen_look() -> void:
	# The portrait editor calls Match.add_hero with still=true and no weapon.
	var stage := Match.new()
	add_child(stage)
	var pieces := ["hair_crop", "beard_short", "hc_ginger", "iris_blue", "nose_roman"]
	var gear := {"main": "", "off": "", "armor": pieces}
	var color := Color("1f4f8f")
	var skin: int = Fighter.SKINS[6]
	var old := Physique.forced
	Physique.forced = "human"
	var preview := stage.add_hero(Vector3.ZERO, 0.0, gear, color, skin, true, "hero")
	Physique.forced = old
	var f := _fighter("hero", skin, color, pieces)
	t.check(preview.torso.fine.d.has("gladiator"), "the dressing screen wears the finish")
	for key in ["head", "torso", "thighL", "forearmR"]:
		var a: VoxelPart = preview.by_name[key]
		var b: VoxelPart = f.by_name[key]
		t.check(a.fine.own == b.fine.own, key + " editor and arena colours agree")
	var look: Dictionary = preview.head.fine.look
	t.check(look.style == "hair_crop" and look.beard_id == "beard_short", "chosen hair and beard remain")
	t.check(look.hair == Physique.HAIR_DYES.hc_ginger and look.beard_c == look.hair, "hair dye is retained")
	t.check(look.iris == Physique.IRISES.iris_blue and "nose_roman" in look.ids, "eye colour and nose are retained")
	var cloth: PackedColorArray = f.by_name.thighL.fine.own.duplicate()
	var red := _fighter("hero", skin, Color("8a1c14"), pieces)
	var red_cloth: PackedColorArray = red.by_name.thighL.fine.own
	var colored := 0
	for i in mini(cloth.size(), red_cloth.size()):
		if cloth[i].b > cloth[i].r and red_cloth[i].r > red_cloth[i].b:
			colored += 1
	t.check(colored > 10, "cloth follows a new team colour on a warm cache")
	t.check(f.by_name.thighL.fine.own == cloth, "dressing another man never recolours the first")
	var fair := _fighter("hero", Fighter.SKINS[4], color, pieces)
	t.check(fair.by_name.upperArmL.fine.own != f.by_name.upperArmL.fine.own, "skin follows the selected complexion")
	t.check(fair.head.fine.own != f.head.fine.own, "face follows the selected complexion")

func _state(p: VoxelPart) -> Array:
	return [p.mass, p.hp, p.bleed, p.artery, p.shape_count(), p.half_ext, p.joint,
		p.alive.duplicate(), p.organ.duplicate(), p.bone.duplicate(), p.colors.duplicate()]

func test_finish_survives_a_cut_and_a_lost_plate_without_repairing_them() -> void:
	var f := _fighter("hero", Fighter.SKINS[2], Color("8e231c"), ["greaves", "manica"])
	var p := f.torso
	var par: PackedInt32Array = p.fine.par.duplicate()
	var depth: PackedInt32Array = p.fine.code.duplicate()
	var at := Vector3(0, -0.05, p.half_ext.z)
	var cut := Array(p.voxels_within(at, 0.06))
	t.check(p.wound(at, 0.095) > cut.size(), "blood reaches intact skin around the cut")
	p.remove_voxels(cut, false)
	t.check(not cut.is_empty() and not p.fine.wound.is_empty(), "damaged skin exposes tissue")
	var shin: VoxelPart = f.by_name.shinL
	var greave: Dictionary = shin.get_meta("armor", [])[0]
	if not t.check(greave.has("shell") and not greave.shell.of.is_empty(), "greave has a fine shell"):
		return
	var ci := int(greave.shell.of.keys()[0])
	f._knock_plate(shin, greave, ci, Vector3.DOWN, 30.0, false)
	var wear := f.armor_cells(["shinL", "shinR", "forearmR"])
	var torso_state := _state(p)
	var shin_state := _state(shin)
	Physique.dress(f, "strong")
	t.check(p.fine.is_empty() and not greave.has("shell"), "the alternate look still works")
	Physique.dress(f, "human")
	t.check(_state(p) == torso_state, "cut voxels, blood, health and collision stay unchanged")
	t.check(_state(shin) == shin_state, "the underlying shin remains intact")
	t.check(p.fine.par == par and p.fine.code == depth, "the same cells own the same cut depths")
	t.check(not p.fine.wound.is_empty(), "the wound remains visible")
	t.check(greave.has("shell") and FineArmor.taken(greave, ci).is_empty(), "the knocked plate stays gone")
	t.check(f.armor_cells(["shinL", "shinR", "forearmR"]) == wear, "the surviving plates keep their coverage")

func test_softer_cell_edges_are_local_to_the_gladiator() -> void:
	var corners := PackedFloat32Array()
	corners.resize(32)
	var base := FineHead.material()
	var beast := FineBody.FineSmooth.skin(corners, base)
	var man := FineBody.FineSmooth.skin(corners, base, true)
	t.check(FineBody.FineSmooth.is_skin(man), "smooth voxel corners are still drawn")
	t.check(float(man.get_shader_parameter("edge_dark")) < float(beast.get_shader_parameter("edge_dark")), "less dark edging than a creature")
	t.check(float(man.get_shader_parameter("grain_k")) < float(beast.get_shader_parameter("grain_k")), "less grain than a creature")
	t.check(is_equal_approx(float(beast.get_shader_parameter("grain_k")), FineBody.FineSmooth.GRAIN), "creature material remains independent")
	t.check(not is_same(VoxelPart.strong_material(), VoxelPart.body_material()), "alternate look does not retint weapons")

func test_patina_belongs_to_the_cached_equipment_and_follows_lost_plates() -> void:
	var gear := ["helmet", "lorica"]
	var wearer := _fighter("hero", Fighter.SKINS[1], Color("784523"), gear)
	var other := _fighter("hero", Fighter.SKINS[1], Color("784523"), gear)
	for name in ["head", "torso"]:
		var p: VoxelPart = wearer.by_name[name]
		var a: Dictionary = p.get_meta("armor")[0]
		var b: Dictionary = other.by_name[name].get_meta("armor")[0]
		if not t.check(a.has("shell") and b.has("shell"), name + " protective shell"):
			continue
		var ci := int(a.shell.of.keys()[0])
		t.check(a.shell.plate == b.shell.plate and a.shell.rel == b.shell.rel, name + " cache keeps the exact shell")
		t.check(not FineArmor.taken(a, ci).is_empty(), name + " plate initially on wearer")
		wearer._knock_plate(p, a, ci, Vector3.DOWN, 30.0, false)
		t.check(FineArmor.taken(a, ci).is_empty(), name + " knocked plate leaves the shell")
		t.check(not FineArmor.taken(b, ci).is_empty(), name + " second fighter keeps his plate")
