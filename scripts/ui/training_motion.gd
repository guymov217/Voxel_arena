extends RefCounted
## Animate the settled rig, not the rigid bodies. All rotations are relative
## to the same rest pose so the hands, armour and weapons never drift apart.
var fighter: Fighter
var side: int
var rest := {}
var weapon_rest := {"R": {}, "L": {}}
var time := 0.0
var tempo: float
var axis: Vector3
var roles := {}
var _tooth_boxes := {}
var _threat := 0.0
var _guard_height := 0.0
var _gaze := 0.0
var _live_time := 0.0
var _start_weight := 0.0
var _drive := 0.0
var _brace := 0.0
var _legs := []

func _init(f: Fighter, slot: int) -> void:
	fighter = f
	side = slot
	axis = Vector3.RIGHT if slot == 0 else Vector3.LEFT
	tempo = clampf(1.0 / sqrt(f.S), 0.72, 1.15)
	for p: VoxelPart in f.parts:
		var pose := p.draw_turn * p.global_transform
		pose.origin += p.draw_shift
		rest[p] = pose
	if f is Beast:
		for link in f.anim:
			roles[link.part] = link
			var head: VoxelPart = link.part
			if head.jaw_pivot:
				# The combat rig adds extra box teeth sized for the coarse
				# collider. They protrude past narrow sculpted snouts. Leave
				# the actual jaw, gums, tusks and sculpted teeth intact.
				var boxes := []
				for child in head.jaw_mouth.get_children() + head.jaw_pivot.get_children():
					if child is MeshInstance3D and child.mesh is BoxMesh:
						boxes.append(child)
				_tooth_boxes[head] = boxes
	else:
		for hand in ["R", "L"]:
			var thigh: VoxelPart = f.by_name["thigh" + hand]
			var shin: VoxelPart = f.by_name["shin" + hand]
			# Measure the settled pose. Armour and giant scale can both
			# change the knee angle and the distance between the soles.
			_legs.append({"thigh":thigh, "shin":shin, "hip":rest[thigh] * thigh.ca,
				"knee":rest[shin] * shin.ca, "foot":rest[shin] * (Vector3.DOWN * 4.0 * Fighter.V * f.S)})
			var weapon: Weapon = f.weapons[hand]
			if not weapon:
				continue
			# A flail's links are meshes on separate rigid bodies. Capture
			# all visible pieces once, including the head and chain.
			for piece in weapon.bodies():
				for child in piece.get_children():
					if child is MeshInstance3D or child is MultiMeshInstance3D:
						weapon_rest[hand][child] = child.global_transform

static func _turn(point: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis, point - basis * point)

func _draw(p: VoxelPart, delta: Transform3D) -> void:
	p.draw_turn = delta * rest[p] * p.global_transform.affine_inverse()
	p.draw_shift = Vector3.ZERO
	p._draw_at(p.global_transform)
	# set_gape toggles these overlays each time the mouth opens.
	if _tooth_boxes.has(p):
		for box: MeshInstance3D in _tooth_boxes[p]:
			box.hide()

# A quick raise and slower recovery. Leave a beat between the tell and
# the other fighter's answer. Neither actor steps off the contact marks.
static func cue(t: float) -> float:
	return smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(0.46, 1.22, t))

# The opening guard is sampled offline from the same articulated model.
# The real-time rig can resume at any sample, including the return stroke.
const STEPS := 12
func opening(step: int) -> void:
	var amount := float(step) / STEPS
	if fighter is Beast and fighter.species == "dragon":
		amount = smoothstep(0.0, 1.0, amount)
	_start_weight = amount
	time = 0.32 * amount
	_threat = 0.87 * amount
	var phase := time * tempo * 2.35 + side * 1.14
	if fighter is Beast:
		_animal(fighter, phase, amount, _threat, 0)
	else:
		_guard(phase, amount, _threat, 0, 0)
	fighter._bend_drawing(false)

func advance(dt: float, threaten: float, answer: float, gaze: float) -> void:
	time += dt
	_live_time += dt
	var fade := lerpf(_start_weight, 1.0, smoothstep(0.0, 0.32, _live_time))
	var phase := time * tempo * 2.35 + side * 1.14 + 0.18 * sin(_live_time * 1.3)
	# Lead with the shoulders. The hips catch up a moment later and take
	# longer to settle than the hands, especially under a heavy weapon.
	_drive = lerpf(_drive, _threat, 1.0 - exp(-9.0 * tempo * dt))
	_brace = lerpf(_brace, _guard_height, 1.0 - exp(-12.0 * dt))
	# Changing the selection mid-exchange should never snap the arms or neck.
	_threat = move_toward(_threat, threaten, 4.5 * dt)
	_guard_height = move_toward(_guard_height, answer, 4.5 * dt)
	_gaze = move_toward(_gaze, gaze, 0.82 * dt)
	if fighter is Beast:
		_animal(fighter, phase, fade, _threat, _guard_height)
	else:
		_guard(phase, fade, _threat, _guard_height, _gaze)
	fighter._bend_drawing(false)

# Two-link inverse kinematics in the leg's original plane. Rotate the
# shin about the sole and the thigh about the knee, never the physics bodies.
func _plant(leg: Dictionary, shift: Vector3) -> void:
	var hip: Vector3 = leg.hip
	var knee: Vector3 = leg.knee
	var foot: Vector3 = leg.foot
	var reach := hip + shift - foot
	var along := reach.normalized()
	var lower := knee - foot
	var upper := hip - knee
	var d := maxf(0.001, reach.length())
	var h := clampf((d * d + lower.length_squared() - upper.length_squared()) / (2.0 * d), 0.0, lower.length())
	var forward := axis.cross(Vector3.UP)
	var pole := (lower.slide((hip - foot).normalized()) + forward * 0.012 * fighter.S).slide(along).normalized()
	var bent := along * h + pole * sqrt(maxf(0.0, lower.length_squared() - h * h))
	var shin := _turn(foot, Basis(Quaternion(lower.normalized(), bent.normalized())))
	var thigh := _turn(knee, Basis(Quaternion(upper.normalized(), (reach - bent).normalized())))
	thigh.origin += bent - lower
	_draw(leg.shin, shin)
	_draw(leg.thigh, thigh)

func _guard(phase: float, weight: float, threaten: float, answer: float, gaze: float) -> void:
	var f := fighter
	var chest: Transform3D = rest[f.torso]
	var hips := chest * ((f.by_name.thighL.pa + f.by_name.thighR.pa) * 0.5 as Vector3)
	var inhale := sin(phase)
	var sway := sin(phase * 0.63)
	var lean := weight * (0.067 + 0.038 * inhale + 0.082 * threaten - 0.056 * answer)
	var twist := weight * (0.052 * sway + 0.07 * threaten)
	var live := smoothstep(0.0, 0.36, _live_time)
	var weight_shift := 0.026 * sway + 0.063 * _drive - 0.046 * _brace
	var depth := 0.02 + 0.013 * sin(phase - 0.54) + 0.038 * _drive + 0.065 * _brace
	var shift := (axis.cross(Vector3.UP) * weight_shift + Vector3.DOWN * depth) * f.S * live
	if live > 0.0:
		for leg in _legs:
			_plant(leg, shift)
		f._foot_drawing(false)
	# Wind up across the body, then lean into the feint. Keep the eyes up.
	lean += live * (0.18 * _drive - 0.13 * threaten + 0.085 * _brace)
	twist += live * (0.23 * threaten - 0.36 * _drive + 0.12 * _brace)
	var torso := _turn(hips, Basis(axis, lean) * Basis(Vector3.UP, twist))
	torso.origin += shift
	_draw(f.torso, torso)
	var neck: Vector3 = chest * f.head.pa
	var look := Basis(axis, -lean * 0.68 + weight * (gaze + 0.026 * sin(phase + 0.8)))
	_draw(f.head, torso * _turn(neck, look * Basis(Vector3.UP, -twist * 0.76)))
	# Both hands turn about the common shoulder line on a two-handed
	# weapon. With independent hands a shield can come up to cover a feint.
	var right: Vector3 = chest * f.arm.R.upper.pa
	var left: Vector3 = chest * f.arm.L.upper.pa
	var hinge := (left - right).normalized()
	for hand in ["R", "L"]:
		var upper: VoxelPart = f.arm[hand].upper
		var fore: VoxelPart = f.arm[hand].fore
		var w: Weapon = f.weapons[hand]
		var main: bool = f.two_handed or hand == f.two_side
		var shield := is_instance_valid(w) and w.is_shield
		var lift := 0.075 * sin(phase - 0.45) + 0.045 * sway
		if shield:
			lift = 0.035 * inhale + 0.21 * answer + 0.042 * threaten
		elif main:
			lift += 0.21 * threaten + 0.30 * answer
		else:
			lift = -0.058 * sway + 0.11 * answer
		if main:
			lift += live * (0.33 * threaten - 0.43 * _drive + 0.12 * _brace)
		elif shield:
			lift += live * (0.14 * _brace - 0.06 * _drive)
			# Keep a giant's tower shield below his eyes in the low camera.
			if side == 1 and f.S > 1.4:
				lift -= live * 0.79
		var arm := torso * _turn(chest * upper.pa, Basis(hinge, -lift * weight))
		_draw(upper, arm)
		var wrist := arm
		if not f.two_handed:
			var elbow: Vector3 = rest[fore] * fore.ca
			wrist *= _turn(elbow, Basis(axis, -weight * (0.042 * inhale + 0.12 * answer)))
		_draw(fore, wrist)
		var held: Dictionary = weapon_rest[hand]
		for mesh: Node3D in held:
			mesh.global_transform = wrist * held[mesh]
	f._draw_joint_caps(false)

func _animal(f: Beast, phase: float, weight: float, threaten: float, answer: float) -> void:
	var transforms := {}
	var root: Transform3D = rest[f.torso]
	var beat := sin(phase)
	var dragon := f.species == "dragon"
	var body := _turn(root.origin, Basis(axis, weight * (0.028 * beat + 0.047 * threaten - 0.038 * answer)))
	# Lower the shoulders before the head darts out. Leave the paws planted.
	var live := smoothstep(0.0, 0.36, _live_time)
	body.origin += live * root.origin.y * (Vector3.DOWN * (0.032 * threaten + 0.018 * _brace)
		+ axis.cross(Vector3.UP) * (0.043 * _drive - 0.026 * _brace))
	transforms[f.torso] = body
	_draw(f.torso, body)
	for p: VoxelPart in f.parts:
		if p == f.torso or not p.parent_part:
			continue
		var motion: Transform3D = transforms.get(p.parent_part, body)
		if p.def.get("leg", false):
			motion = Transform3D.IDENTITY
		elif roles.has(p):
			var link: Dictionary = roles[p]
			var wave := sin(phase * 0.85 - int(link.i) * 0.56)
			var offset := Vector3.ZERO
			match link.role:
				"head":
					offset = Vector3(0.075 * beat - 0.18 * threaten + 0.14 * answer, 0.12 * wave, 0)
					offset.x += live * (0.26 * threaten - 0.15 * _drive)
					offset.y += live * 0.08 * sin(phase * 0.56 + int(link.i))
					var gape := 0.055 + 0.045 * beat + 0.35 * threaten + live * 0.17 * _drive
					if f.heads.size() > 1 and p.sculpted_teeth:
						# Follow the neck ripple, with the lead head most alert.
						gape *= 0.76 if p == f.head else 0.43 + 0.28 * wave
						if f.species == "cerberus":
							offset.y += 0.15 if p.part_name == "headL" else (-0.15 if p.part_name == "headR" else 0.0)
							offset.x += 0.08
					p.stage_gape(weight * gape)
				"neck":
					offset = Vector3(0.043 * beat - 0.05 * threaten, 0.053 * wave + 0.036 * answer, 0)
				"tail", "coil":
					offset.y = wave * (0.055 if link.role == "coil" else 0.105)
				"trunk", "claw", "arm":
					offset.x = wave * 0.07 - 0.12 * threaten
				"wing":
					# A smaller, slower roll at the shoulder keeps long tips steady.
					var roll := sin(phase * 2) * 0.12 + 0.13 * threaten
					if dragon:
						roll = 0.058 * sin(phase - 0.9) + 0.045 * threaten
					offset.z = (-1.0 if p.part_name.ends_with("L") else 1.0) * roll
			if dragon and link.role in ["neck", "head"]:
				offset *= 0.58
			var pose: Transform3D = rest[p]
			var local := pose.basis * Basis.from_euler(offset * weight) * pose.basis.inverse()
			motion *= _turn(pose * p.ca, local)
		transforms[p] = motion
		_draw(p, motion)
