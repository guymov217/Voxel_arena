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
	if not right and not f.weapons.R:
		# Barehanded, rest the off hand against the side of the belt.
		upper_basis = chest.basis * Basis(Vector3.BACK, 0.448 + 0.015 * sway) * Basis(Vector3.RIGHT, 0.345 + 0.012 * swing)
		fore_basis = chest.basis * Basis(Vector3.UP, -0.776 - 0.014 * sway) * Basis(Vector3.RIGHT, -1.204 + 0.012 * swing)
	if w and right:
		# Parade guard. Keep the pommel clear of the cuirass and the point
		# to the side of his face even at the top of an inhalation.
		upper_basis = chest.basis * Basis(Vector3.RIGHT, -0.73 + 0.038 * swing)
		fore_basis = chest.basis * Basis(Vector3.UP, 1.23) * Basis(Vector3.RIGHT, -1.82 + 0.06 * swing)
	var arm := _at(chest * upper.pa, upper, upper_basis)
	var wrist := _at(arm * fore.pa, fore, fore_basis)
	_seat(upper, arm)
	_seat(fore, wrist)
	if w:
		var blade := chest.basis * Basis(Vector3.FORWARD, 0.75 - 0.045 * swing) if right else chest.basis
		var grip := Transform3D(blade, wrist * f.hand_point - blade * w.grip_main)
		w.draw_turn = grip * w.global_transform.affine_inverse()
		w.draw_shift = Vector3.ZERO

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
		_arm(f, chest, side, inhale, sway)
