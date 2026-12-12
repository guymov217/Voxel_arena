extends RefCounted
## Small costume pieces assigned by the host when the fighter enters. They follow the
## existing torso drawing and lose their blocks with the live voxels they are attached to.

const Art := preload("res://scripts/fighter/model_art.gd")
const MEDIC := 1
const FLANKER := 2
const CAPTAIN := 4
const LEATHER := Color("67432e")
const CUFF := Color("876046")
const LINEN := Color("f0d9a4")
const SCARF := Color("476777")
const SCARF_EDGE := Color("88a2a2")
const BRASS := Color("d2a454")

static var _box: BoxMesh

## The scarf marks a designated flanker. A shield carrier may circle
## a newly wounded ally, but that order must never change their clothes.
static func at_spawn(e: Dictionary, roster: Array) -> int:
	const Tactics := preload("res://scripts/units/enemy_tactics.gd")
	if e.kind != "bot" or not Tactics.eligible(e):
		return 0
	var mask := MEDIC if e.bot.p.get("ability", "") == "heal" else 0
	if Tactics.flanker_kind(e) and not Tactics._shield(e) and not e.bot.p.get("bow", false):
		mask |= FLANKER
	if e.spec.get("tactical_kind", "") in ["champion", "praetorian"]:
		for ally in roster:
			if ally.team == e.team and Tactics.standing(ally) and (int(ally.f.get_meta("role_costume", 0)) & CAPTAIN):
				return mask
		mask |= CAPTAIN
	return mask

static func set_markers(f, mask: int) -> void:
	mask &= MEDIC | FLANKER | CAPTAIN
	if int(f.get_meta("role_costume", 0)) == mask:
		return
	f.set_meta("role_costume", mask)
	refresh(f)

static func refresh(f) -> void:
	var torso: VoxelPart = f.torso
	if not is_instance_valid(torso):
		return
	var old = torso.get_meta("role_drawing") if torso.has_meta("role_drawing") else null
	if is_instance_valid(old):
		torso.draw_with.erase(old)
		old.hide()
		old.queue_free()
	for key in ["role_drawing", "role_slots", "role_alive", "role_transforms"]:
		if torso.has_meta(key):
			torso.remove_meta(key)
	var mask := int(f.get_meta("role_costume", 0))
	if mask == 0 or not Art.enabled() or torso.missing:
		return
	var pieces := _pieces(mask, torso.fine.has("body"))
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
		_box.material = VoxelPart.body_material()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _box
	mm.instance_count = pieces.size()
	var slots := PackedInt32Array()
	var transforms: Array[Transform3D] = []
	for i in pieces.size():
		var piece: Array = pieces[i]
		var center: Vector3 = piece[0] * torso.half_ext
		var dimensions: Vector3 = piece[1] * torso.half_ext
		var basis := Basis.from_scale(dimensions)
		if piece.size() > 4:
			basis = Basis(Vector3.BACK, piece[4]) * basis
		var xf := Transform3D(basis, center)
		transforms.append(xf)
		slots.append(_anchor(torso, center))
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, piece[2])
		mm.set_instance_custom_data(i, VoxelPart.kind_data(piece[3], 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.top_level = true
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	torso.add_child(node)
	torso.draw_with.append(node)
	node.transparency = torso.see_through
	torso.set_meta("role_drawing", node)
	torso.set_meta("role_slots", slots)
	torso.set_meta("role_transforms", transforms)
	torso.draw_now()
	update_damage(torso)

static func update_damage(torso: VoxelPart) -> void:
	if not is_instance_valid(torso) or not torso.has_meta("role_drawing"):
		return
	var node: MultiMeshInstance3D = torso.get_meta("role_drawing")
	node.visible = not torso.missing
	if not node.visible or int(node.get_meta("damage_ver", -1)) == torso._fn_ver:
		return
	node.set_meta("damage_ver", torso._fn_ver)
	var slots: PackedInt32Array = torso.get_meta("role_slots")
	var transforms: Array = torso.get_meta("role_transforms")
	var last: PackedByteArray = torso.get_meta("role_alive", PackedByteArray())
	var first := last.is_empty()
	if first:
		last.resize(slots.size())
	var changed := false
	for i in slots.size():
		var alive := int(slots[i] >= 0 and torso.alive[slots[i]] != 0)
		if not first and last[i] == alive:
			continue
		last[i] = alive
		changed = true
		var xf: Transform3D = transforms[i]
		node.multimesh.set_instance_transform(i, xf if alive else Transform3D(Basis.from_scale(Vector3.ZERO), xf.origin))
	if changed:
		torso.set_meta("role_alive", last)

static func _anchor(torso: VoxelPart, center: Vector3) -> int:
	# A full torso grid lets each fold follow the original supporting cell
	# directly. Keep that cell even if it has been removed by damage.
	var grid := torso.grid
	var local := center / (torso.vf * torso.part_scale) + Vector3(grid) * 0.5
	var cell := Vector3i(local.floor()).clamp(Vector3i.ZERO, grid - Vector3i.ONE)
	var slot := torso.cell_map()[(cell.x * grid.y + cell.y) * grid.z + cell.z] - 1
	if slot >= 0 and torso.kinds[slot] < 6:
		return slot
	var best := -1
	var min_distance := INF
	var positions := torso.local_positions()
	for i in positions.size():
		if torso.kinds[i] >= 6:
			continue
		var distance: float = positions[i].distance_squared_to(center)
		if distance < min_distance:
			min_distance = distance
			best = i
	return best

## Each entry gives the centre and dimensions in the torso's half extents, plus material
## and optional tilt. Profiles are little raised cloth and leather shapes on top of gear.
static func _pieces(mask: int, detailed: bool) -> Array:
	var boxes := []
	if mask & MEDIC:
		boxes.append_array([
			[Vector3(-0.43, 0.12, -1.52), Vector3(0.85, 1.20, 0.93), LEATHER, 2],
			[Vector3(-0.43, 0.57, -1.85), Vector3(0.97, 0.46, 0.49), CUFF, 2],
			[Vector3(-0.43, 0.18, -2.02), Vector3(0.18, 0.30, 0.15), BRASS, 4],
			[Vector3(-0.42, 0.28, 1.33), Vector3(0.18, 1.48, 0.13), LINEN, 1, -0.37],
			[Vector3(-0.64, 0.85, 0.24), Vector3(0.20, 0.13, 2.16), LINEN, 1]
		])
	if mask & FLANKER:
		_scarf(boxes, detailed)
	if mask & CAPTAIN:
		for z in [-1.45, 1.45]:
			boxes.append([Vector3(0.47, 0.41, z), Vector3(0.56, 0.45, 0.13), LEATHER, 2])
			boxes.append([Vector3(0.47, 0.41, z * 1.06), Vector3(0.26, 0.26, 0.10), BRASS, 4, PI / 4.0])
			boxes.append([Vector3(0.47, 0.61, z * 1.04), Vector3(0.13, 0.13, 0.10), LINEN, 1])
	return boxes

## Fine cloth along the slope of both collarbones, over the shoulders and
## down the back. The economical body has a higher, squarer chest.
static func _scarf(boxes: Array, detailed: bool) -> void:
	for column in range(-8, 9):
		var x := column * 0.071
		var rise := absf(x + 0.065) * 0.38
		for row in 5:
			var y := 0.80 + rise + row * 0.052
			var z := maxf(0.54, 0.98 - (y - 0.80) * 1.94) if detailed else 1.09 - rise * 0.77
			var fold := 0.04 if row == 2 else 0.0
			var dye := SCARF_EDGE if row == 0 else SCARF.darkened(0.13 if row == 1 else 0.0)
			boxes.append([Vector3(x, y, z + fold), Vector3(0.072, 0.053, 0.24), dye, 1])
		for row in 4:
			var y := 0.93 + absf(x) * 0.17 + row * 0.052
			var z := -0.97 if detailed else -1.1
			boxes.append([Vector3(x, y, z + row * 0.028), Vector3(0.072, 0.053, 0.20), SCARF_EDGE if row == 0 else SCARF, 1])
	for side in [-1.0, 1.0]:
		for part in 9:
			var z := -0.85 + part * 0.21
			var y := (1.20 if detailed else 1.10) - 0.10 * z * z
			boxes.append([Vector3(side * 0.50, y, z), Vector3(0.215, 0.109, 0.222), SCARF, 1])
	for i in 8:
		var drop := float(i) / 7.0
		var z := -1.06 if detailed else -1.17
		boxes.append([Vector3(0.34 + 0.18 * drop, 0.98 - 0.48 * drop, z), Vector3(0.23, 0.075, 0.135), SCARF_EDGE if i == 6 else SCARF, 1])
