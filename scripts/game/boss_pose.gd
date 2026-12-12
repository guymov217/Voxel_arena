extends RefCounted
## Late render pass. Only VoxelPart drawing and cosmetic jaw nodes move.
## Contacts, attack rays, pose targets, cooldowns and the network all
## continue to use the unmodified physical transforms.

static func intact(p) -> bool:
	return is_instance_valid(p) and p.hp > 0 and not p.severed and not p.hanging and not p.fractured and not p.stone

static func _pose(p, angle := Vector3.ZERO, offset := Vector3.ZERO, width := 1.0) -> void:
	if not intact(p):
		return
	var pose := Transform3D(Basis.from_euler(angle).scaled(Vector3(width, 1, 1)), offset * p.fighter.S)
	p._draw_at(p.get_global_transform_interpolated() * pose)

static func _arm(f: Fighter, side: String, lift: float) -> void:
	if not f.hand_works(side):
		return
	_pose(f.by_name.get("upperArm" + side), Vector3(-0.08, 0, 0) * lift, Vector3.UP * (0.032 * lift))
	_pose(f.by_name.get("forearm" + side), Vector3(-0.12, 0, 0) * lift, Vector3.UP * (0.047 * lift))

static func heel(f: Fighter) -> void:
	var k := smoothstep(0.0, 0.22, f.boss_open_t)
	_pose(f.by_name.get("shinR"), Vector3(0, 0.19 * k, 0.035 * k))

static func salute(f: Fighter, k: float) -> void:
	if not f.alive or f.petrified or f.dying > 0.0 or not intact(f.head):
		return
	if f.state == "stand":
		for side in ["R", "L"]:
			if f.hand_works(side):
				_arm(f, side, k * 1.7)
				return
	elif f.state == "down" and f.torso.global_basis.y.y > 0.42:
		_pose(f.head, Vector3(0.17 * k, 0, 0))

static func signal_pose(f: Fighter, x: float, dt: float, entry := false) -> void:
	if not f.alive or f.petrified or not intact(f.torso):
		return
	var k := smoothstep(0.0, 0.42, x) * (1.0 - smoothstep(0.82, 1.0, x))
	var ripple := sin(x * TAU) * k
	var head := f.head
	match f.boss_key:
		"cyclops":
			_pose(f.torso, Vector3(-0.064 * k, 0, 0), Vector3.UP * (0.018 * k))
			_pose(head, Vector3(0.13 * k, 0.06 * ripple, 0), Vector3.DOWN * (0.015 * k))
		"lion", "nemean":
			_pose(f.torso, Vector3(0.074 * k, 0, 0), Vector3.DOWN * (0.04 * k))
			if intact(head):
				head.set_gape(0.48 * k, dt)
				_pose(head, Vector3(-0.12 * k, 0, ripple * 0.11), Vector3.DOWN * (0.027 * k), 1.0 + 0.045 * k)
		"elephant":
			# The ears share the head's surface.
			_pose(head, Vector3(-0.11 * k, 0.06 * ripple, 0), Vector3.ZERO, 1.0 + 0.09 * k)
			for part in ["trunk", "trunkTip"]:
				_pose(f.by_name.get(part), Vector3(-0.18 * k, 0, 0), Vector3.UP * (0.05 * k))
		"giant":
			_pose(f.torso, Vector3(0.08 * k, 0, 0))
			if entry or f.boss_warn_kind in ["boulder", "throw"]:
				for side in ["R", "L"]:
					_arm(f, side, 1.35 * k)
		"griffin", "phoenix", "dragon":
			for wing in f.wings:
				var side := -1.0 if String(wing.part_name).ends_with("L") else 1.0
				_pose(wing, Vector3(0, side * 0.085 * ripple, side * 0.13 * k), Vector3(side * 0.04 * k, 0, 0), 1.0 + 0.045 * k)
			_pose(head, Vector3(-0.09 * k, 0, 0), Vector3.UP * (0.023 * k))
		"cerberus", "hydra":
			var lead = f.by_name.get(f.get_meta("cue_part", ""), head)
			for i in f.heads.size():
				var p = f.heads[i]
				var turn := sin(clampf((x - i * 0.11) * 1.7, 0.0, 1.0) * PI) if f.boss_key == "cerberus" else 0.0
				_pose(p, Vector3(-0.07 * k, turn * 0.24, 0), Vector3.BACK * (0.062 * k if p == lead else 0.0))
		"talos":
			_pose(f.torso, Vector3(0, 0.075 * ripple, 0.044 * k))
			_arm(f, "R", k)
		"minotaur":
			_pose(head, Vector3(0.22 * k, 0.08 * ripple, 0), Vector3.DOWN * (0.034 * k))
			_pose(f.torso, Vector3(0.09 * k, 0, ripple * 0.047))
		"titan":
			var left := f.boss_warn_kind in ["sweepL", "shove", "grab"]
			_arm(f, "L" if left else "R", k)
			_pose(f.torso, Vector3(0, ripple * 0.06, 0.05 * k * (-1.0 if left else 1.0)))
		"medusa":
			_pose(head, Vector3(-0.06 * k, 0.06 * ripple, 0), Vector3.BACK * (0.023 * k))
			if intact(head):
				for ad in head.get_meta("armor", []):
					var node = ad.get("node")
					if is_instance_valid(node) and String(ad.get("id", "")).begins_with("mon_snake"):
						node.global_transform = node.global_transform * Transform3D(Basis.from_scale(Vector3(1.0 - k * 0.16, 1, 1)), Vector3.BACK * k * 0.045)
		"basilisk":
			_pose(f.by_name.get("neck"), Vector3(-0.08 * k, 0.078 * ripple, 0), Vector3.UP * (0.025 * k))
			_pose(f.by_name.get("crest"), Vector3(-0.13 * k, 0, 0), Vector3.UP * (0.045 * k))
			_pose(head, Vector3(-0.14 * k, 0, 0), Vector3.UP * (0.034 * k))
		"manticore":
			var links := ["tail", "tail2", "tail3", "stinger"]
			for i in links.size():
				var u := k * smoothstep(0.0, 0.42, x - i * 0.115)
				_pose(f.by_name.get(links[i]), Vector3(-0.14 * u, 0, 0), Vector3.UP * (0.015 * (i + 1) * u))

static func glow(f: Fighter, x: float, lamp: OmniLight3D) -> void:
	if not intact(f.head) or not intact(f.torso):
		return
	var start := f.torso.global_position
	var end := f.head.global_position + Vector3.UP * 0.22 * f.S
	if f.boss_key == "phoenix":
		for wing in f.wings:
			if intact(wing):
				end = wing.global_position
				break
	elif f.boss_key == "nemean":
		start = f.head.global_position - f.head.global_basis.x * 0.39 * f.S
		end += f.head.global_basis.x * 0.39 * f.S
	lamp.light_color = Color(1, 0.39, 0.09) if f.boss_key != "nemean" else Color(1, 0.72, 0.2)
	lamp.omni_range = 1.36 * f.S
	lamp.global_position = start.lerp(end, x) + Vector3.UP * 0.28 * f.S
	lamp.light_energy = sin(PI * x) * 1.6
	lamp.visible = true

## Medusa's snakes are separate accessories on Classic. In the detailed
## model they are part of the same sculpt as her face. Animate only the
## outer coils, and only the living voxels above the Cyclops' eye. Keep
## offsets independent of the model data shared by all fighters.
class FaceMotion:
	var head: VoxelPart
	var mesh: MultiMesh
	var slots := PackedInt32Array()
	var weights := PackedFloat32Array()
	var offsets := PackedVector3Array()
	var fine := false
	var moving := false

	func _bind(p: VoxelPart, key: String, mm: MultiMesh) -> void:
		clear_motion()
		head = p
		mesh = mm
		slots.clear()
		offsets.clear()
		weights.clear()
		fine = p.fine.get("mm") == mesh
		if not fine and key != "cyclops":
			return
		var scale := p.vf * p.part_scale
		var cells: Array = p.fine.get("cells", []) if fine else []
		for i in mesh.instance_count:
			var displacement := Vector3.ZERO
			var weight := 1.0
			if not fine:
				if p.fz[i] != p.grid.z - 1 or p.fy[i] != 9 or p.fx[i] < 2 or p.fx[i] > 7:
					continue
				displacement = Vector3(0, -0.55, 0.2) * scale
			else:
				var cell: Array = cells[i]
				if key == "cyclops":
					if cell[1] < 24 or cell[1] > 26 or cell[2] < 27 or cell[10] != 0x1d140d:
						continue
					displacement = Vector3(0, -0.56, 0.18) * scale
				else:
					var beyond := maxf(absf(float(cell[0]) - 14.5) - 14.5, float(cell[1]) - 35.0)
					if beyond <= 0.0:
						continue
					weight = smoothstep(0.0, 11.0, beyond)
					displacement = Vector3((14.5 - float(cell[0])) * 0.054, -0.31, 1.12) * scale
			slots.append(i)
			offsets.append(displacement)
			weights.append(weight)

	func show(f: Fighter, x: float) -> void:
		var p := f.head
		var selected: MultiMesh = p.fine.get("mm", p.mm)
		if selected == null or (p.fine.has("mm") and not p.fine.has("giant")):
			return
		if head != p or mesh != selected:
			_bind(p, f.boss_key, selected)
		_apply(smoothstep(0.0, 0.48, x) * (1.0 - smoothstep(0.8, 1.0, x)))

	func _apply(k: float) -> void:
		moving = k > 0.0
		# FineHead hides displaced and tucked cells individually. The
		# supporting coarse voxel alone cannot tell us which remain visible.
		var tucked: Dictionary = head.fine.get("tucked", {})
		var gone: Dictionary = head.fine.get("gone", {})
		for i in slots.size():
			var slot := slots[i]
			var support := int(head.fine.par[slot]) if fine else slot
			if support < 0 or head.alive[support] == 0 or tucked.has(slot) or gone.has(slot):
				continue
			var tr: Transform3D = head.fine.xf[slot] if fine else head.drawn_xf(slot)
			tr.origin += offsets[i] * weights[i] * k
			mesh.set_instance_transform(slot, tr)

	func clear_motion() -> void:
		if moving and is_instance_valid(head) and is_instance_valid(mesh) and mesh == head.fine.get("mm", head.mm):
			_apply(0.0)
		moving = false
