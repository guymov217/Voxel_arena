extends Node

const ModelArt := preload("res://scripts/fighter/model_art.gd")
const SmoothSkin := preload("res://scripts/fighter/fine_smooth.gd")
const RoleCostume := preload("res://scripts/fighter/role_costume.gd")

var t

func test_nemean_sculpt_keeps_the_same_body_and_wound_depth() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	Physique.forced = "human"
	Save.data.settings["campaignModelArt"] = false
	t.check(not ModelArt.enabled(), "the art setting can disable only the campaign finish")
	var original := _beast(w, "nemean", -4.0)
	Save.data.settings["campaignModelArt"] = true
	var revised := _beast(w, "nemean", 4.0)
	Physique.forced = ""
	t.check(revised.head.fine.cells != original.head.fine.cells, "Nemean has a separate fine sculpt")
	t.check(is_same(FineBody.beast_data("nemean", "beastHead"), FineBody.beast_data("lion", "beastHead")), "physical fitting uses the lion's original sculpt")
	for i in revised.parts.size():
		var a: VoxelPart = original.parts[i]
		var b: VoxelPart = revised.parts[i]
		var name := String(a.part_name)
		t.check(_body(a) == _body(b), name + " retains its physical body")
		t.check(a.fine.code == b.fine.code, name + " retains wound-depth lookup")
		t.check(not (b.fine.par as PackedInt32Array).has(-1), name + " has a physical parent for every visible cell")
	var head: VoxelPart = revised.head
	var affected: Array = (head.fine.of as Dictionary).values()[0]
	var index: int = head.fine.par[affected[0]]
	head.remove_voxels([index], false)
	FineBody.dress_beast(revised, true)
	t.check(head.alive[index] == 0, "rebuilding the drawing never restores a removed voxel")
	for s in affected:
		t.eq(head.fine.par[s], index, "the removed skin stays attached to its missing parent")
	Save.data.settings.erase("campaignModelArt")

func test_classic_nemean_mane_has_no_unpainted_red_fur() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	Physique.forced = "strong"
	Save.data.settings["campaignModelArt"] = true
	var b := _beast(w, "nemean", 0.0)
	var red_fur := 0
	var exposed_after_cut := 0
	var skipped := 0
	for p: VoxelPart in b.parts:
		var spawn: PackedColorArray = p.get_meta("nemean_coat", PackedColorArray())
		var painted: Dictionary = p.get_meta("campaign_art", {})
		for i in spawn.size():
			var c := spawn[i]
			if p.kinds[i] not in [8, 9] or c.r <= c.g * 2.2 or c.g >= 0.18:
				continue
			if p.organ[i] != 0 or p.bone[i] != 0 or not ModelArt._outside(Vector3i(p.fx[i], p.fy[i], p.fz[i]), p.grid, p.cell_map()):
				if painted.has(i):
					exposed_after_cut += 1
				continue
			# The animated jaw separately paints the inside of the mouth after setup.
			if p == b.head and p.kinds[i] == 8 and not painted.has(i) and p.colors[i] != c:
				continue
			red_fur += 1
			if not painted.has(i) or p.colors[i].r > 2.2 * p.colors[i].g:
				skipped += 1
	t.check(red_fur > 1200, "the test covers the intact head and back in the old palette")
	t.eq(exposed_after_cut, 0, "no internal cells, organs or bones receive surface paint")
	t.eq(skipped, 0, "every intact dark coat cell gets the new natural palette")
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = ""

func test_nemean_classic_switch_preserves_a_later_mark() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	Physique.forced = "strong"
	var b := _beast(w, "nemean", 0.0)
	var p: VoxelPart = b.head
	var paints: Dictionary = p.get_meta("campaign_art", {})
	if t.check(not paints.is_empty(), "Classic model art is installed at spawn"):
		var index: int = paints.keys()[0]
		var other: int = paints.keys()[1]
		p.colors[index] = VoxelPart.SMEAR
		Save.data.settings["campaignModelArt"] = false
		Physique.restyle_all(w)
		t.eq(p.colors[index], VoxelPart.SMEAR, "switching to original Classic preserves blood")
		t.eq(p.colors[other], paints[other][0], "switching to original Classic restores the old paint")
		Save.data.settings["campaignModelArt"] = true
		Physique.restyle_all(w)
		t.eq(p.colors[index], VoxelPart.SMEAR, "reapplying Classic art keeps blood")
		t.eq(p.colors[other], paints[other][1], "reapplying Classic art restores the new paint")
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = ""

func test_talos_uses_a_cast_finish_without_changing_skin_geometry() -> void:
	var source := FineBody.part_data("titan", "torso")
	var native_on := Greedy.use_native
	var smooth_amount := SmoothSkin.k
	# Compare the common voxel layout. Smooth lighting is separately covered by test_smooth.
	SmoothSkin.k = 0.0
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var painted := {}
	for native in [false, true]:
		Greedy.use_native = native
		for art in [false, true]:
			Save.data.settings["campaignModelArt"] = art
			var f := Fighter.new()
			w.add_child(f)
			Physique.forced = "human"
			f.build(Vector3(0, 1, 0), 0.0, {"main": {}, "off": {}, "armor": []},
				{"mods": {"look": "talos", "plug": "shinR", "bodyScale": 3.0}, "skin": MonsterLook.SKIN.talos})
			var torso: VoxelPart = f.torso
			var nail: VoxelPart = f.by_name.shinR
			var body := _body(torso)
			var cells: PackedInt32Array = torso.fine.cells
			var d: Dictionary = torso.fine.d
			var hits := MonsterLook.plug_cells(nail)
			if not art:
				t.check(d.cells == source.cells, "original art uses the original Titan body")
				painted.body = body
				painted.heel = hits
			else:
				t.check(cells != source.cells, "Talos uses a distinct bronze finish")
				t.check(_xyz_and_owners(cells) == _xyz_and_owners(source.cells), "Talos paint leaves all visible cell positions and parents unchanged")
				t.check(body == painted.body, "Talos paint leaves shell/physical boxes unchanged")
				t.eq(hits, painted.heel, "Talos nail indices stay unchanged")
				var own: PackedColorArray = torso.fine.own
				if native:
					var fallback: PackedColorArray = painted.fallback
					t.check(_colors_near(own, fallback), "native and fallback packs agree on Talos colors")
				else:
					painted.fallback = own
			f.free()
			await get_tree().process_frame
	Greedy.use_native = native_on
	SmoothSkin.k = smooth_amount
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = ""

func test_costumes_follow_actual_tactical_roles_and_torso_damage() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var f := w.fighter(Vector3(0, 1, 0), 0.0, {"main": "", "off": "", "armor": ["lorica"]})
	var torso: VoxelPart = f.torso
	var mass := torso.mass
	var armor := f.armor_kg
	RoleCostume.set_markers(f, RoleCostume.MEDIC)
	var node: MultiMeshInstance3D = torso.get_meta("role_drawing")
	t.check(torso.draw_with.has(node), "the pack follows the torso render")
	t.eq(node.multimesh.instance_count, 5, "pack and strap use the authored pieces")
	t.eq(torso.mass, mass, "the costume adds no mass")
	t.eq(f.armor_kg, armor, "the costume adds no armor")
	var slots: PackedInt32Array = torso.get_meta("role_slots")
	torso.remove_voxels([slots[0]], false)
	RoleCostume.update_damage(torso)
	var live: PackedByteArray = torso.get_meta("role_alive")
	t.eq(live[0], 0, "pack piece disappears with its supporting voxel")
	if DisplayServer.get_name() != "headless":
		t.eq(node.multimesh.get_instance_transform(0).basis.get_scale(), Vector3.ZERO, "displayed pack piece collapses")
	Save.data.settings["campaignModelArt"] = false
	RoleCostume.refresh(f)
	t.check(not torso.has_meta("role_drawing"), "art toggle hides costume geometry")
	Save.data.settings.erase("campaignModelArt")
	RoleCostume.refresh(f)
	t.check(torso.has_meta("role_drawing"), "reenabling art keeps the current tactical assignment")

func _beast(w: TestWorld, species: String, x: float) -> Beast:
	var b := Beast.new()
	w.add_child(b)
	b.build_beast(species, Vector3(x, 1.0, 0.0), 0.0, {"seed": 7})
	for p: VoxelPart in b.parts:
		p.freeze = true
	return b

func _body(p: VoxelPart) -> Array:
	var colliders := []
	for c in p.get_children():
		if c is CollisionShape3D and not c.disabled and c.shape is BoxShape3D and not c.is_queued_for_deletion():
			colliders.append([c.position, c.shape.size])
	return [p.mass, p.bone, p.organ, p.hp, p.pa, p.ca, colliders, p.alive.duplicate()]

func _xyz_and_owners(cells: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(0, cells.size(), FineBody.CELL):
		for j in 6:
			out.append(cells[i + j])
	return out

func _colors_near(a: PackedColorArray, b: PackedColorArray) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if absf(a[i].r - b[i].r) + absf(a[i].g - b[i].g) + absf(a[i].b - b[i].b) > 0.006:
			return false
	return true

func test_scarf_is_fine_and_only_loses_the_pieces_that_were_hit() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var original := Physique.forced
	for style in ["human", "strong"]:
		Physique.forced = style
		var f := w.fighter(Vector3(0, 1, 0), 0.0, {"main": "", "off": "", "armor": []})
		RoleCostume.set_markers(f, RoleCostume.FLANKER)
		var chest: VoxelPart = f.torso
		var slots: PackedInt32Array = chest.get_meta("role_slots")
		var used := {}
		for slot in slots:
			used[slot] = true
		t.check(not used.has(-1) and used.size() > 20, style + " cloth follows separate supports")
		var max_size := 0.0
		for xf: Transform3D in chest.get_meta("role_transforms"):
			var scale := xf.basis.get_scale()
			max_size = maxf(max_size, scale[scale.max_axis_index()])
		t.check(max_size < 0.06, style + " no broad box sticking out of the chest")
		chest.remove_voxels([slots[0]], false)
		RoleCostume.update_damage(chest)
		var left: PackedByteArray = chest.get_meta("role_alive")
		t.eq(left.count(0), slots.count(slots[0]), style + " only the unsupported cloth is removed")
		RoleCostume.refresh(f)
		t.eq(chest.get_meta("role_alive"), left, style + " a style refresh preserves damage")
		f.free()
	Physique.forced = original
