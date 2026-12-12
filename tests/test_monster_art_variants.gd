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
	var physical := _physical_state(wing)
	Save.data.settings["campaignModelArt"] = true
	FineBody.dress_beast(b, false)
	var painted: Dictionary = wing.get_meta("campaign_art", {})
	t.check(painted.size() > 12, "classic voxels show the wing's ribs and membrane")
	if painted.size() > 1:
		var blood: int = painted.keys()[0]
		var surface: int = painted.keys()[1]
		wing.colors[blood] = VoxelPart.SMEAR
		Save.data.settings["campaignModelArt"] = false
		FineBody.dress_beast(b, false)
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
