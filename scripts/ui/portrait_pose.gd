extends RefCounted
## The menu champion. Local +Z faces the viewer. Everything is placed from the
## same joint anchors used in combat, without driving any body or changing the rig.
## Keep only the clock across changes of clothing, never a reference to the old man.

var turn := 0.0
var time := 0.0
var _hold := 0.0
var _blink := false

func look_from(angle: float) -> void:
	turn = angle
	_hold = 0.3

func _seat(p: VoxelPart, target: Transform3D) -> void:
	p.draw_turn = target * p.global_transform.affine_inverse()
	p.draw_shift = Vector3.ZERO

func _at(joint: Vector3, part: VoxelPart, basis: Basis) -> Transform3D:
	return Transform3D(basis, joint - basis * part.ca)

func _leg(f: Fighter, root: Transform3D, chest: Transform3D, side: String) -> void:
	var thigh: VoxelPart = f.by_name["thigh" + side]
	var shin: VoxelPart = f.by_name["shin" + side]
	var hip := chest * thigh.pa
	# The rear sandal carries more weight. Feet stay on their own marks
	# while the pelvis moves between them. Bend the knee toward the toes.
	var right := side == "R"
	var foot := root * (Vector3(-0.2, 0, 0.096) if right else Vector3(0.19, 0, -0.104))
	var toe := root.basis * Basis(Vector3.UP, -0.24 if right else 0.16)
	var reach := hip - foot
	var upper := thigh.ca.distance_to(shin.pa)
	var lower := shin.ca.y + 4.0 * Fighter.V
	var along := reach.normalized()
	var h := (lower * lower - upper * upper + reach.length_squared()) / (2.0 * reach.length())
	var pole := toe.z.slide(along).normalized()
	var knee := foot + along * h + pole * sqrt(maxf(0.0, lower * lower - h * h))
	_seat(thigh, _at(hip, thigh, Basis(Quaternion(Vector3.UP, (hip - knee).normalized())) * toe))
	_seat(shin, _at(knee, shin, Basis(Quaternion(Vector3.UP, (knee - foot).normalized())) * toe))

func _arm(f: Fighter, chest: Transform3D, side: String, breath: float, sway: float) -> void:
	var upper: VoxelPart = f.arm[side].upper
	var fore: VoxelPart = f.arm[side].fore
	var right := side == "R"
	var w: Weapon = f.weapons[side]
	# One hand hangs a little forward, the other rests by the hip. The
	# shoulders lead the breath and the hands follow a fraction later.
	var swing := sin(1.69 * time - 0.52)
	var lift := (0.10 if right else 0.18) - 0.04 * swing
	var out := (-0.165 if right else 0.12) * (1.0 + 0.15 * breath)
	var bend := -0.29 + 0.04 * sway if right else -0.51 - 0.04 * sway
	var upper_basis := chest.basis * Basis(Vector3.FORWARD, -out) * Basis(Vector3.RIGHT, lift)
	var fore_basis := upper_basis * Basis(Vector3.RIGHT, bend) * Basis(Vector3.BACK, -1.42 * out)
	if not right and not f.weapons.R and not w:
		# Barehanded, rest the off hand against the side of the belt.
		upper_basis = chest.basis * Basis(Vector3.BACK, 0.448 + 0.015 * sway) * Basis(Vector3.RIGHT, 0.345 + 0.012 * swing)
		fore_basis = chest.basis * Basis(Vector3.UP, -0.776 - 0.014 * sway) * Basis(Vector3.RIGHT, -1.204 + 0.012 * swing)
	if w and right and not w.is_shield:
		# Parade guard, or a lower guard when a shield occupies his left.
		upper_basis = chest.basis * Basis(Vector3.RIGHT, -0.73 + 0.038 * swing)
		fore_basis = chest.basis * Basis(Vector3.UP, 1.23) * Basis(Vector3.RIGHT, -1.82 + 0.06 * swing)
		if f.weapons.L or Fighter.is_bow(w) or w.chain_head:
			fore_basis = chest.basis * Basis(Vector3.UP, 0.58) * Basis(Vector3.RIGHT, -1.55 + 0.045 * swing)
	elif w:
		upper_basis = chest.basis * Basis(Vector3.BACK, 0.32) * Basis(Vector3.RIGHT, -0.20)
		fore_basis = chest.basis * Basis(Vector3.UP, -0.28) * Basis(Vector3.RIGHT, -1.15 + 0.035 * swing)
	var arm := _at(chest * upper.pa, upper, upper_basis)
	var wrist := _at(arm * fore.pa, fore, fore_basis)
	_seat(upper, arm)
	_seat(fore, wrist)
	if w:
		var blade := chest.basis
		if w.is_shield:
			blade *= Basis(Vector3.UP, -0.16 + 0.04 * sway)
		elif Fighter.is_bow(w):
			blade *= Basis(Vector3.FORWARD, -0.32 + 0.035 * swing)
		elif right and (f.weapons.L or w.chain_head):
			blade *= Basis(Vector3.FORWARD, -0.52 + 0.04 * swing)
		else:
			blade *= Basis(Vector3.FORWARD, 0.75 - 0.045 * swing)
		_weapon(w, blade, wrist * f.hand_point, swing)

func _weapon(w: Weapon, blade: Basis, point: Vector3, swing: float) -> void:
	var grip := Transform3D(blade, point - blade * w.grip_main)
	w.draw_turn = grip * w.global_transform.affine_inverse()
	w.draw_shift = Vector3.ZERO
	if not w.chain_head:
		return
	# Only the meshes of these frozen chain bodies hang from the grip.
	var top := grip * w.chain_anchor
	var down := Vector3(0.055 * swing, -1, 0.04).normalized()
	for link in w.chain_links:
		for child in link.get_children():
			if child is MeshInstance3D:
				child.global_position = top + down * w.chain_len * 0.5
		top += down * w.chain_len
	var basis := Basis(Quaternion(Vector3.UP, down))
	var head := Transform3D(basis, top - basis * w.head_anchor)
	w.chain_head.draw_turn = head * w.chain_head.global_transform.affine_inverse()

# Two fists on the actual handle, including a smith's offset grips. The
# elbow pole is to the outside so neither arm cuts through the torso.
func _reach(f: Fighter, chest: Transform3D, side: String, point: Vector3) -> void:
	var upper: VoxelPart = f.arm[side].upper
	var fore: VoxelPart = f.arm[side].fore
	var shoulder := chest * upper.pa
	var reach := point - shoulder
	var along := reach.normalized()
	var a := fore.pa.distance_to(upper.ca)
	var b := f.hand_point.distance_to(fore.ca)
	var h := (a*a - b*b + reach.length_squared()) / (2.0 * maxf(0.001, reach.length()))
	var pole := (chest.basis * Vector3(-0.6 if side == "R" else 0.6, -1, -0.2)).slide(along).normalized()
	var joint := shoulder + along * h + pole * sqrt(maxf(0.0, a*a - h*h))
	var elbow := Basis(Quaternion(chest.basis * (fore.pa - upper.ca).normalized(), (joint - shoulder).normalized())) * chest.basis
	var wrist := Basis(Quaternion(chest.basis * (f.hand_point - fore.ca).normalized(), (point - joint).normalized())) * chest.basis
	_seat(upper, _at(shoulder, upper, elbow))
	_seat(fore, _at(joint, fore, wrist))

func _two_hands(f: Fighter, w: Weapon, chest: Transform3D, inhale: float) -> void:
	var gap := w.grip_off - w.grip_main
	var angle := 1.06 + 0.045 * inhale
	var axis := Vector3(sin(angle), cos(angle), -0.11).normalized()
	var blade := chest.basis * Basis(Quaternion(gap.normalized(), axis))
	var centre := chest * Vector3(-0.03, -0.08 + 0.016 * inhale, 0.39)
	var half := blade * gap * 0.5
	_reach(f, chest, "R", centre - half)
	_reach(f, chest, "L", centre + half)
	_weapon(w, blade, centre - half, inhale)

static func frame_angle(f: Fighter) -> float:
	var angle := 43.0
	for w: Weapon in f.weapons.values():
		if w == null:
			continue
		var box := w.local_box()
		var high := maxf(box.end.y - w.grip_main.y, w.grip_main.y - box.position.y)
		var span := high * (0.80 if f.two_handed else 1.0) + 0.4 * maxf(box.size.x, box.size.z)
		angle = maxf(angle, clampf(43.0 + 39.0 * (span - 0.78), 43.0, 75.0))
	return angle

func draw(f: Fighter, dt: float) -> void:
	# Hold the current sample through the whole drag, then ease time back
	# in. A redress and a second draw in the same frame cost no time.
	_hold = maxf(0.0, _hold - dt)
	time += dt * (1.0 - smoothstep(0.0, 0.2, _hold))
	var inhale := sin(1.69 * time)
	var sway := sin(1.03 * time + 0.3)
	var glance := smoothstep(0.85, 1.6, fmod(time, 7.4)) - smoothstep(2.55, 3.44, fmod(time, 7.4))
	var title := not bool(f.get_meta("still", false))
	var floor_at := f.torso.global_position - Vector3.UP * f.torso_y
	var root := Transform3D(Basis(Vector3.UP, f.yaw + turn + (0.54 if title else 0.0)), floor_at)
	var pelvis := root * Vector3(0.045 + 0.027 * sway, 0.852 + 0.004 * inhale, -0.008 * sway)
	var spine := root.basis * Basis.from_euler(Vector3(-0.025 - 0.024 * inhale, -0.13 + 0.036 * sway, 0.073 + 0.028 * sway))
	var chest := Transform3D(spine, pelvis + spine.y * (Fighter.TORSO_H * 0.5))
	f.torso.draw_scale = Vector3(1.0 + 0.007 * inhale, 1.0, 1.0 + 0.022 * inhale)
	_seat(f.torso, chest)
	var face := root.basis * Basis.from_euler(Vector3(0.04 + 0.026 * inhale - 0.072 * glance,
		(0.02 if title else 0.135) - 0.25 * glance + 0.047 * sway, 0.015 * sway))
	_seat(f.head, _at(chest * f.head.pa, f.head, face))
	var shut := absf(fmod(time, 4.35) - 2.67) < 0.058 and _hold <= 0.0
	if shut != _blink:
		FineHead.mood(f.head, shut, false, 0)
		_blink = shut
	for side in ["R", "L"]:
		_leg(f, root, chest, side)
	var w: Weapon = f.weapons.R
	if f.two_handed and w and not Fighter.is_bow(w) and not w.grip_main.is_equal_approx(w.grip_off):
		_two_hands(f, w, chest, inhale)
	else:
		for side in ["R", "L"]:
			_arm(f, chest, side, inhale, sway)
