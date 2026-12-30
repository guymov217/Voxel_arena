extends Node
## A mask in the bake controls drawing only. Each head keeps its own physical
## damage slots, including when a bite is animated on an adjacent head.

var t

func test_cerberus_jaws() -> void:
	await _check_beast("cerberus", ["beastHead", "headL", "headR"])

func test_hydra_jaws() -> void:
	await _check_beast("hydra", ["beastHead", "head1", "head2", "head3", "head4"])

func test_manticore_jaw() -> void:
	await _check_beast("manticore", ["beastHead"])

func test_dragon_jaw() -> void:
	await _check_beast("dragon", ["beastHead"])

func _check_beast(species: String, names: Array) -> void:
	var world := TestWorld.new()
	add_child(world)
	world.ready_arena()
	var b := Beast.new()
	world.add_child(b)
	var previous := Physique.forced
	Physique.forced = "human"
	b.build_beast(species, Vector3.UP, 0.0, {"seed": 27})
	Physique.forced = previous
	for part: VoxelPart in b.parts:
		part.freeze = true
	t.eq(b.heads.size(), names.size(), species + " head count")
	var baked: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fine_beasts/%s.json" % species))
	if names.size() > 1:
		_check_pose(b)
	for name_ in names:
		var label := "%s/%s " % [species, name_]
		var p: VoxelPart = b.by_name.get(name_)
		if not t.check(p != null and p in b.heads and p.jaw_pivot != null and not p.jaw_slot.is_empty(), label + "has a biting jaw"):
			continue
		var source: Dictionary = baked.parts[name_]
		var mask := Marshalls.base64_to_raw(source.get("jaw", ""))
		if not t.check(mask.size() == source.cells.size() / FineBody.CELL and mask.has(1) and mask.has(0), label + "one flag per cell, both chin and skull present"):
			continue
		t.eq(mask.count(0) + mask.count(1), mask.size(), label + "binary mask")
		if not t.check(p.fine.get("d", {}).get("jaw") == mask, label + "baked mask preserved in detailed model"):
			continue
		await _check_head(p, mask, label)
		for other: VoxelPart in b.heads:
			t.check(is_zero_approx(other.jaw_angle), label + "closes without disturbing " + str(other.part_name))

func _ensure_mesh(p: VoxelPart) -> void:
	# Headless builds skip the renderer. Supply just the empty source buffer
	# so the real mesh partition, hinge transform and teeth suppression run.
	if not FineBody._drawing() and not p.fine.has("jaw_mi"):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = FineBody._box(p.fine.fsz)
		mm.instance_count = p.fine.par.size()
		p.fine.mm = mm
		FineBody._jaw_on(p)

func _check_pose(b: Beast) -> void:
	for p: VoxelPart in b.heads:
		_ensure_mesh(p)
	for attacker: VoxelPart in b.heads:
		b.strikes[attacker] = 0.6
		b.wind[attacker] = 0.25
		b._pose_jaws(0.6, 1.0)
		for p: VoxelPart in b.heads:
			var label := "%s/%s " % [b.species, p.part_name]
			if not t.check(p.fine.has("jaw_display"), label + "split pose"):
				continue
			p._draw_at(p.global_transform)
			var mesh: Transform3D = p.fine.jaw_mi.global_transform
			var drawn := p.head_drawing(p.global_transform)
			t.check((drawn * p.ca).is_equal_approx(p.global_transform * p.ca), label + "neck stays attached")
			var local := drawn.affine_inverse() * mesh
			var angle := local.basis.get_euler().x
			t.check(angle > 0.3 if p == attacker else angle < 0.12, label + "only the attacking jaw draws back")
			t.check(local.origin.is_equal_approx(p.jaw_pivot.position), label + "hinge stays attached")
			t.check(is_equal_approx(p.jaw_angle, 0.6), label + "combat pose unchanged")
		b.wind.erase(attacker)
		b._pose_jaws(0.7, 1.0)
		var struck := attacker.head_drawing(attacker.global_transform)
		t.check(struck.is_equal_approx(attacker.global_transform), "lunge follows physical head")
		b.strikes.erase(attacker)
	# A remote boss warning identifies the biting head even without local AI.
	b.boss_warn_t = 0.4
	b.boss_warn_kind = "bite"
	b.set_meta("cue_part", b.heads[1].part_name)
	b._pose_jaws(0.0, 1.0)
	t.check(b.heads[1].fine.jaw_display > 0.3 and b.heads[0].fine.jaw_display < 0.1, "remote lead opens")
	b.boss_warn_t = 0.0
	b.boss_warn_kind = ""
	b.remove_meta("cue_part")
	for p: VoxelPart in b.heads:
		p.stage_gape(0.0)
		t.check(not p.fine.has("jaw_display") and not p.fine.has("watch"), "staging clears combat pose")

func _check_head(p: VoxelPart, mask: PackedByteArray, label: String) -> void:
	_ensure_mesh(p)
	var fine := p.fine
	if not t.check(fine.has("jaw_mi") and p.sculpted_teeth, label + "uses sculpted mandible"):
		return
	var cells: PackedInt32Array = fine.jaw_cell
	var parents: PackedInt32Array = fine.par
	if not t.check(cells.size() == mask.size() and parents.size() == mask.size(), label + "live cell count"):
		return
	var moving := 0
	for i in mask.size():
		if cells[i] != (moving if mask[i] else -1):
			t.check(false, label + "incorrect jaw partition at cell " + str(i))
			return
		if mask[i]:
			if ((fine.cells[i * FineBody.CELL + 8] >> 24) & 63) == 12:
				t.check(false, label + "a glowing eye moved with the jaw")
				return
			moving += 1
	t.eq(fine.jaw_mm.instance_count, moving, label + "every flagged cell has a moving instance")
	var slots := p.jaw_slot.duplicate()
	var alive := p.alive.duplicate()
	var body := p.global_transform
	p.set_gape(0.0, 1.0)
	p._draw_at(body)
	var rest: Transform3D = fine.jaw_mi.global_transform
	p.set_gape(0.6, 1.0)
	p._draw_at(body)
	var open: Transform3D = fine.jaw_mi.global_transform
	t.check(open.is_equal_approx(rest.rotated_local(Vector3.RIGHT, 0.6)), label + "mandible rotates about hinge")
	t.check(not p.jaw_mesh.visible and not p.jaw_mouth.visible, label + "no duplicate coarse jaw or upper teeth")
	for child in p.jaw_pivot.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			t.check(not child.visible, label + "no duplicate lower teeth")
	p.set_gape(0.0, 1.0)
	p._draw_at(body)
	t.check(rest.is_equal_approx(fine.jaw_mi.global_transform), label + "jaw returns to rest")
	t.check(p.can_bite() and p.jaw_slot == slots and p.alive == alive and body == p.global_transform, label + "bite and physical body unchanged")

	# Break off enough of the jaw that the rest must fall as a piece.
	var cut := ceili(slots.size() * 0.7)
	p.remove_voxels(slots.keys().slice(0, cut), false, false)
	var fallen := p.drop_jaw(Vector3.DOWN)
	t.eq(fallen.get("voxels", []).size(), slots.size() - cut, label + "remaining jaw detaches")
	t.check(p.jaw_off and not fine.jaw_mi.visible, label + "no floating chin on skull")
	await FineBody.build(p.fighter, p, fine.build)
	_ensure_mesh(p)
	t.check(not p.fine.jaw_mi.visible, label + "redressing keeps detached jaw hidden")
	p.restore_voxels(slots.keys())
	t.check(p.fine.jaw_mi.visible, label + "replay rewind restores the jaw")
