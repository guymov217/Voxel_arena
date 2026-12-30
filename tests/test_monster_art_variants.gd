extends Node

const Art := preload("res://scripts/fighter/model_art.gd")
const Motion := preload("res://scripts/fighter/monster_art_motion.gd")
const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
var t

func _actor(species: String) -> Beast:
	var world := TestWorld.new()
	add_child(world)
	world.ready_arena()
	var b := Beast.new()
	world.add_child(b)
	b.build_beast(species, Vector3(0, 0.1, 0), 0.0, {"seed": 27})
	for p: VoxelPart in b.parts:
		p.freeze = true
	return b

func _physical_state(p: VoxelPart) -> Array:
	return [p.global_transform, p.mass, p.half_ext, p.grid, p.alive.duplicate(), p.cellmap.duplicate(),
		p.bone.duplicate(), p.organ.duplicate(), p.joint, p.get_shape_owners()]

func _same_grid(a: PackedInt32Array, b: PackedInt32Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if i % FineBody.CELL != 8 and a[i] != b[i]:
			return false
	return true

func test_dragon_membrane_relief_preserves_physics_and_wound_ownership() -> void:
	var style := Physique.forced
	Physique.forced = "human"
	Save.data.settings["campaignModelArt"] = false
	var b := _actor("dragon")
	var wing: VoxelPart = b.by_name.wingL
	var old := wing.fine.duplicate()
	var physical := _physical_state(wing)
	Save.data.settings["campaignModelArt"] = true
	FineBody.dress_beast(b)
	t.eq(_physical_state(wing), physical, "a rendered membrane uses its original colliders, joint, mass and tissue")
	t.eq(wing.fine.par, old.par, "the relief keeps original voxel ownership")
	t.eq(wing.fine.code, old.code, "the relief keeps original depth for cuts")
	t.check(_same_grid(wing.fine.cells, old.cells), "the physical fine grid is identical")
	t.check(wing.fine.own != old.own, "wing ribs and membranes pick up different colors")
	var margin: float = wing.fine.fsz * 0.49
	var moved := -1
	var legal := true
	for i in old.xf.size():
		var j: int = wing.fine.par[i]
		var from: Vector3 = old.xf[i].origin
		var to: Vector3 = wing.fine.xf[i].origin
		if from.is_equal_approx(to) or j < 0:
			continue
		moved = j
		var anchor: Vector3 = wing.local_of(j)
		var bounds := Vector3.ONE * margin
		var minimum := anchor + (-bounds).min(from - anchor)
		var maximum := anchor + bounds.max(from - anchor)
		if not to.is_equal_approx(to.clamp(minimum, maximum)) or to.distance_to(from) > wing.fine.fsz * 0.29:
			legal = false
	t.check(moved >= 0 and legal, "rendered corrugation never extends beyond its original voxel's allowance")
	if moved >= 0:
		wing.remove_voxels([moved], false)
		FineBody.dress_beast(b)
		t.eq(wing.alive[moved], 0, "restyling never restores a torn cell")
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = style

func test_hydra_uses_distinct_palettes_and_the_same_native_and_fallback_geometry() -> void:
	var style := Physique.forced
	var native := Greedy.use_native
	var smooth := FineSmooth.k
	Physique.forced = "human"
	Save.data.settings["campaignModelArt"] = true
	# The native-only smooth skin intentionally shades these voxels differently.
	FineSmooth.k = 0.0
	Greedy.use_native = false
	var b := _actor("hydra")
	var before := {}
	var profiles := {}
	for part: VoxelPart in b.heads:
		before[part.part_name] = part.fine.duplicate()
		profiles[Art._profile("hydra", part.part_name, true, true)] = true
	t.eq(profiles.size(), 5, "each live head has its own jaw and brow colors")
	t.check(b.heads.all(func(p): return not p.fine.get("d", {}).get("relief", "").is_empty()), "the new profiles use shaped relief")
	Greedy.use_native = true
	FineBody.dress_beast(b)
	for part: VoxelPart in b.heads:
		var old: Dictionary = before[part.part_name]
		t.eq(part.fine.xf, old.xf, "the render paths agree on the shape of " + String(part.part_name))
		t.eq(part.fine.par, old.par, "the render paths agree on ownership of " + String(part.part_name))
		var colors: PackedColorArray = part.fine.own
		var stable: bool = colors.size() == old.own.size()
		if stable:
			for i in colors.size():
				if not colors[i].is_equal_approx(old.own[i]):
					stable = false
					break
		t.check(stable, "the render paths agree on the colors of " + String(part.part_name))
	Greedy.use_native = native
	FineSmooth.k = smooth
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = style

func test_classic_wing_has_readable_colors_and_restyles_without_painting_over_blood() -> void:
	var style := Physique.forced
	Physique.forced = "strong"
	Save.data.settings["campaignModelArt"] = false
	var b := _actor("dragon")
	var wing: VoxelPart = b.by_name.wingL
	var horn: VoxelPart = b.by_name.hornL
	var ivory := horn.colors.duplicate()
	var physical := _physical_state(wing)
	Save.data.settings["campaignModelArt"] = true
	FineBody.dress_beast(b, false)
	t.check(horn.colors != ivory, "classic horns get the same amber growth rings")
	var painted: Dictionary = wing.get_meta("campaign_art", {})
	t.check(painted.size() > 12, "classic voxels show the wing's ribs and membrane")
	if painted.size() > 1:
		var blood: int = painted.keys()[0]
		var surface: int = painted.keys()[1]
		wing.colors[blood] = VoxelPart.SMEAR
		Save.data.settings["campaignModelArt"] = false
		FineBody.dress_beast(b, false)
		t.eq(horn.colors, ivory, "the original horn material can be restored")
		t.eq(wing.colors[blood], VoxelPart.SMEAR, "turning the art off preserves a wound smear")
		t.eq(wing.colors[surface], painted[surface][0], "the unchanged patch restores its original color")
	t.eq(_physical_state(wing), physical, "the economical look keeps the same wing collisions")
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = style

func test_rest_motion_does_not_advance_on_attack_warning_or_move_the_physical_joints() -> void:
	var b := _actor("elephant")
	var motion := Motion.new()
	motion.actor = b
	motion.species = "elephant"
	b.ai.mode = "stalk"
	var trunk: VoxelPart = b.by_name.trunk
	var physical := _physical_state(trunk)
	motion._process(0.3)
	var idle := motion.clock
	t.check(idle > 0.0, "an intact idle elephant plays a trunk and head motion")
	t.eq(_physical_state(trunk), physical, "the trunk never leaves its physical transform")
	b.jaw_t = 0.13
	motion._process(0.3)
	t.eq(motion.clock, idle, "a bite suppresses the idle display even without a boss warning")
	b.jaw_t = 0.0
	b.boss_warn_t = 0.6
	motion._process(0.3)
	t.eq(motion.clock, idle, "the attack-warning pose owns the display until release")
	b.boss_warn_t = 0.0
	trunk.severed = true
	t.check(not Motion._whole(trunk), "detached parts cannot receive an idle transform")
	motion.free()

func test_dragon_coat_changes_only_the_surface() -> void:
	var style := Physique.forced
	Physique.forced = "human"
	Save.data.settings["campaignModelArt"] = false
	var dragon := _actor("dragon")
	var original := {}
	for p: VoxelPart in dragon.parts:
		original[p] = [_physical_state(p), p.fine.duplicate()]
	Save.data.settings["campaignModelArt"] = true
	FineBody.dress_beast(dragon)
	for p: VoxelPart in dragon.parts:
		var old: Dictionary = original[p][1]
		var label := String(p.part_name)
		t.eq(_physical_state(p), original[p][0], label + " physics and tissue")
		t.eq(p.fine.par, old.par, label + " voxel ownership")
		t.eq(p.fine.code, old.code, label + " wound depth")
		t.check(_same_grid(p.fine.cells, old.cells), label + " geometry")
		if label in ["beastBody", "neck", "legFL", "wingL", "tail"]:
			t.check(p.fine.own != old.own, label + " new finish")
			t.check(p.fine.d.get("matte_scales", false), label + " matte scales")
		var kinds_ok := true
		for i in range(8, old.cells.size(), FineBody.CELL):
			var code: int = old.cells[i]
			var painted: int = p.fine.cells[i]
			if (code >> 24) != (painted >> 24) or ((code >> 24) & 63) == 12 and painted != code:
				kinds_ok = false
				break
		t.check(kinds_ok, label + " preserve materials and fire")
	t.check("dragon" not in Motion.TYPES, "dragon joint animation owns the idle pose")
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = style

func test_classic_dragon_distinguishes_red_scales_from_later_blood() -> void:
	var style := Physique.forced
	Physique.forced = "strong"
	Save.data.settings["campaignModelArt"] = true
	var dragon := _actor("dragon")
	var body: VoxelPart = dragon.torso
	var coat: PackedColorArray = body.get_meta("spawn_coat", PackedColorArray())
	var paints: Dictionary = body.get_meta("campaign_art", {})
	var reds := []
	for i in paints:
		var c := coat[i]
		if c.r > c.g * 2.2 and c.r > c.b * 2.2 and c.g < 0.18:
			reds.append(i)
	if t.check(reds.size() >= 2, "natural red scales receive the finish"):
		var hit: int = reds[0]
		var intact: int = reds[1]
		body.colors[hit] = VoxelPart.SMEAR
		Art.classic(body, "dragon", false, true)
		t.eq(body.colors[hit], VoxelPart.SMEAR, "removing the surface preserves the mark")
		t.eq(body.colors[intact], coat[intact], "unmarked scale returns to its natural shade")
		Art.classic(body, "dragon", true, true)
		t.eq(body.colors[hit], VoxelPart.SMEAR, "reapplying the surface leaves blood alone")
		t.eq(body.colors[intact], paints[intact][1], "unmarked scale gets its new finish again")
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = style

func test_wound_marks_survive_a_round_trip_to_the_strong_coat() -> void:
	var previous := Physique.forced
	Physique.forced = "human"
	Save.data.settings["campaignModelArt"] = true
	var bull := _actor("bull")
	var p: VoxelPart = bull.torso
	var original := _physical_state(p)
	var tested := false
	for i in p.fine.of:
		if not p.alive[i] or p.kinds[i] not in Art.SKIN:
			continue
		var slot: int = p.fine.of[i][0]
		var clean := FineBody._color(p, slot, i)
		p.colors[i] = VoxelPart.SMEAR
		var red := FineBody._color(p, slot, i)
		t.check(not clean.is_equal_approx(red), "a fresh smear changes the coat")
		FineBody.dress_beast(bull, false)
		FineBody.dress_beast(bull, true)
		t.check(FineBody._color(p, slot, i).is_equal_approx(red), "detailed coat still shows the same mark")
		if p.fine.has("mm"):
			var actual: Color = p.fine.mm.get_instance_color(slot)
			t.check(FineBody._near(actual, red), "the rebuilt renderer shows the mark")
		tested = true
		break
	t.check(tested, "a living coat voxel was checked")
	t.eq(_physical_state(p), original, "style changes do not affect the body")
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = previous

func test_dragon_sculpt_owns_its_teeth_and_jaw() -> void:
	var style := Physique.forced
	Physique.forced = "human"
	var dragon := _actor("dragon")
	var head := dragon.head
	var d := FineBody.beast_data("dragon", "beastHead")
	var jaw: PackedByteArray = d.jaw
	var cells: PackedInt32Array = d.cells
	t.eq(jaw.size(), cells.size() / FineBody.CELL, "one hinge flag per sculpted cell")
	var teeth := 0
	var wrong := 0
	for i in jaw.size():
		var kind := (cells[i * FineBody.CELL + 8] >> 24) & 63
		if kind == 6 and cells[i * FineBody.CELL + 1] < head.grid.y:
			teeth += 1
		if jaw[i] and kind in [6,12]:
			wrong += 1
	t.check(teeth > 0 and jaw.has(1), "upper fangs and articulated chin present")
	t.eq(wrong, 0, "upper teeth and glow stay with the skull")
	var slots := head.jaw_slot.duplicate()
	head.use_sculpted_teeth(true)
	head.set_gape(0.45, 1.0)
	var i: int = slots.keys()[0]
	head.set_shown([i], false)
	head.set_shown([i], true)
	t.check(head.can_bite() and head.jaw_angle > 0.4, "normal jaw motion and bite remain")
	t.eq(head.jaw_slot, slots, "drawing cannot modify jaw damage slots")
	t.check(not head.jaw_mouth.visible, "upper fallback boxes stay hidden")
	for child in head.jaw_pivot.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			t.check(not child.visible, "no lower fallback box after repaint")
	head.use_sculpted_teeth(false)
	t.check(head.jaw_mouth.visible, "classic teeth return on a style change")
	Physique.forced = style

func test_dragon_coat_on_staged_and_direct_builds() -> void:
	var staged := {}
	for p in Data.beasts.dragon.parts:
		var part := str(p.name)
		var grid := Vector3i(int(p.grid[0]), int(p.grid[1]), int(p.grid[2]))
		var d := FineBody.beast_data("dragon", part)
		var source: PackedInt32Array = d.cells.duplicate()
		var direct := Art.detail(d, "dragon", part, grid, true, "beast:dragon")
		var worker := Art.paint_detail(d, "dragon", part, grid, true, "beast:dragon", staged)
		t.eq(d.cells, source, part + " leaves the unpainted skin untouched")
		t.eq(worker.cells, direct.cells, part + " staged paint agrees with direct paint")
		var swatches: PackedInt32Array = d.scales
		var ok := swatches.size() * FineBody.CELL == source.size()
		for i in swatches.size():
			var slot := i * FineBody.CELL + 8
			if not ok or (worker.cells[slot] & 0xffffff) != swatches[i]:
				ok = false
				break
		t.check(ok, part + " reads the baked coat in cell order")

func test_creature_finishes_preserve_contact_and_materials() -> void:
	var checked := 0
	var worker := {}
	for species: String in Data.beasts:
		var changed := false
		for p in Data.beasts[species].parts:
			var part := String(p.name)
			var src := FineBody._beast_drawing(species, part, true)
			if src.is_empty():
				continue
			var id := "beast:" + species
			var grid := Vector3i(int(p.grid[0]), int(p.grid[1]), int(p.grid[2]))
			var direct := Art.detail(src, species, part, grid, true, id)
			var staged := Art.paint_detail(src, species, part, grid, true, id, worker)
			var cells: PackedInt32Array = direct.cells
			var original: PackedInt32Array = src.cells
			var valid: bool = cells.size() == original.size() and cells == staged.cells and direct.sub == src.sub
			if valid:
				for slot in cells.size():
					if cells[slot] == original[slot]:
						continue
					if slot % FineBody.CELL != 8 or ((cells[slot] ^ original[slot]) & ~0xffffff) != 0:
						valid = false
						break
					changed = true
			t.check(valid, id + "/" + part + " render paths change RGB only")
			checked += 1
		t.check(changed, species + " has a distinct detailed finish")
	t.check(checked > 370, "tested the complete creature roster")

func test_mythic_pigments_keep_each_heads_eyes_and_supports() -> void:
	for species in Physique.GIANTS + Physique.MAN_HEADS:
		var cells: Array = FineHead.giant_template(species).cells
		var source := cells.duplicate(true)
		var valid := true
		var changes := 0
		for cell in cells:
			var base := FineHead._giant_color(cell)
			var shade := Art.monster_face(species, cell, base)
			if shade != base:
				changes += 1
				if int(cell[11]) == 12:
					valid = false
		t.check(valid and changes > 0 and cells == source, species + " keeps original face/eye/owner data")

func test_cyclops_relief_keeps_shared_corners_together() -> void:
	for species in ["cyclops", "polyphemus"]:
		var cells: Array = FineHead.giant_template(species).cells
		var at := PackedInt32Array()
		for c in cells:
			at.append_array(PackedInt32Array([c[0], c[1], c[2]]))
		var offsets := PackedFloat32Array()
		offsets.resize(32 * cells.size())
		Art.cyclops_relief(at, offsets)
		var known := {}
		var closed := true
		var deepest := 0.0
		var highest := 0.0
		for i in cells.size():
			var origin := Vector3i(at[i * 3], at[i * 3 + 1], at[i * 3 + 2])
			for k in 8:
				var point := origin + Vector3i(k & 1, (k >> 1) & 1, k >> 2)
				var dz := offsets[32 * i + 4 * k + 2]
				closed = closed and known.get(point, dz) == dz
				known[point] = dz
				deepest = minf(deepest, dz)
				highest = maxf(highest, dz)
		t.check(closed, species + " no gaps at the orbital rim, jaw or cheek")
		t.check(deepest < -0.40 and highest > 0.45 and deepest > -0.6 and highest < 0.6, species + " recessed eye and projecting brow, both subcell")

# Redressing a giant rebuilds its skin shapes. Compare the actual contact
# boxes, their hosts and the live tissue rather than transient owner IDs.
func _giant_state(p: VoxelPart) -> Array:
	var shapes := []
	for child in p.get_children():
		if child is CollisionShape3D and not child.is_queued_for_deletion():
			shapes.append([child.transform, child.disabled, child.get_meta("host", ""), child.shape.get_debug_mesh().get_aabb()])
	return [p.global_transform, p.mass, p.half_ext, p.grid, p.alive.duplicate(), p.cell_map().duplicate(),
		p.bone.duplicate(), p.organ.duplicate(), p.joint, p.fit_slabs.duplicate(), p.fit_mask.duplicate(), shapes]

func test_giant_finishes_leave_the_same_body_under_the_skin() -> void:
	var old := Physique.forced
	Physique.forced = "human"
	for species in ["cyclops", "polyphemus", "minotaur", "troll", "medusa"]:
		var kind: String = "cyclops" if species == "polyphemus" else species
		var mods := {"look": kind, "voice": "giant" if species == "polyphemus" else ""}
		var f := Fighter.new()
		add_child(f)
		Save.data.settings["campaignModelArt"] = false
		f.build(Vector3.UP, 0.0, {"armor": []}, {"mods": mods, "skin": MonsterLook.SKIN[kind]})
		# Fighter.build fits the giant's slabs after the first dress. Redress
		# on both sides of the comparison so skin boxes follow those slabs.
		Physique.dress(f, "human")
		var original := {}
		var detail: VoxelPart = f.by_name.upperArmL if species == "medusa" else f.torso
		for part: VoxelPart in [f.head, detail]:
			original[part] = [_giant_state(part), part.fine.duplicate()]
		Save.data.settings["campaignModelArt"] = true
		Physique.dress(f, "human")
		for part: VoxelPart in original:
			var before: Dictionary = original[part][1]
			var label := str(species, " ", part.part_name)
			t.check(_giant_state(part) == original[part][0], label + " retained body and organs")
			t.check(before.par == part.fine.par and before.xf == part.fine.xf, label + " same owners and transforms")
			t.check(before.own != part.fine.own, label + " receives its finish")
			if part != f.head:
				t.check(before.code == part.fine.code and _same_grid(before.cells, part.fine.cells), label + " same cut depths")
		if species == "medusa":
			f.draw_now()
			var cap: MeshInstance3D = f.joint_caps.get(f.head)
			t.check(cap == null or not cap.visible, "Medusa's sculpted neck needs no block under the chin")
		f.free()
	Save.data.settings.erase("campaignModelArt")
	Physique.forced = old
