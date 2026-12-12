extends RefCounted
## Small costume pieces assigned by the authoritative tactics controller. They follow the
## existing torso drawing and lose their blocks with the live voxels they are attached to.

const Art := preload("res://scripts/fighter/model_art.gd")
const MEDIC := 1
const FLANKER := 2
const CAPTAIN := 4
const LEATHER := Color("67432e")
const CUFF := Color("876046")
const LINEN := Color("f0d9a4")
const SCARF := Color("416188")
const SCARF_EDGE := Color("86a7b0")
const BRASS := Color("d2a454")

static var _box: BoxMesh

static func from_order(order: Dictionary, heals_allies := false) -> int:
	var role := String(order.get("role", ""))
	var mask := MEDIC if heals_allies or role == "medic" else 0
	if role in ["shield_flank", "wolf_flank", "assassin"]:
		mask |= FLANKER
	if bool(order.get("captain", false)):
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
	var pieces := _pieces(mask)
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
	if not node.visible:
		return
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
static func _pieces(mask: int) -> Array:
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
		boxes.append_array([
			[Vector3(0, 0.89, 0.61), Vector3(0.87, 0.33, 1.43), SCARF, 1],
			[Vector3(0.38, 0.64, -1.32), Vector3(0.31, 0.78, 0.19), SCARF, 1, 0.24],
			[Vector3(0.52, 0.53, -1.40), Vector3(0.21, 0.61, 0.18), SCARF_EDGE, 1, 0.24]
		])
	if mask & CAPTAIN:
		for z in [-1.45, 1.45]:
			boxes.append([Vector3(0.47, 0.41, z), Vector3(0.56, 0.45, 0.13), LEATHER, 2])
			boxes.append([Vector3(0.47, 0.41, z * 1.06), Vector3(0.26, 0.26, 0.10), BRASS, 4, PI / 4.0])
			boxes.append([Vector3(0.47, 0.61, z * 1.04), Vector3(0.13, 0.13, 0.10), LINEN, 1])
	return boxes
