extends Camera3D
## The west gate, in the actual bowl. Only the rendering of the seated
## party moves. No teleports, temporary physics bodies or duplicate meshes.
const SPEED := 4.55
const STEP := 1.12
var door: Node3D
var party: Array = []
var previous: Camera3D
var last_step := -1
var hidden_rivals: Array[Node3D] = []

func begin(m: Match) -> void:
	door = m.arena.gates[-1]
	# The normal wave can spawn an opponent right beside this door.
	# Exclude it from this shot, without changing its spawn or behaviour.
	for e in m.enemies():
		if not is_instance_valid(e.f):
			continue
		for node in [e.f, e.f.weapons.R, e.f.weapons.L]:
			if is_instance_valid(node) and node.visible:
				hidden_rivals.append(node)
				node.hide()
	# The round sand mesh ends at the threshold. Continue the floor
	# below the actors in the recessed passage, without a collider.
	var floor_mesh := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(4.1, .14, 2.78)
	var lining: StandardMaterial3D = Arena.surface_material("stone", .55, .94).duplicate()
	lining.albedo_color = Color(.43, .32, .23)
	slab.material = lining
	floor_mesh.mesh = slab
	floor_mesh.top_level = true
	add_child(floor_mesh)
	floor_mesh.global_position = Vector3(-16.79, -.077, 0.)
	previous = get_viewport().get_camera_3d()
	party = m.humans()
	party.sort_custom(func(a, b): return a.id < b.id)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = 50
	make_current()
	Sfx.ui("portcullis", 0.43)

func direct(t: float) -> void:
	door.rotation.y = 1.53 * smoothstep(0.02, 0.48, t)
	var run := maxf(0.0, t - 0.08) * SPEED
	var spread := smoothstep(2.8, 6.9, run)
	var group := party.size() > 1
	for i in party.size():
		var f = party[i].f
		if not is_instance_valid(f):
			continue
		var row := floori(i * .5)
		var lane := (1.0 if i % 2 == 0 else -1.0) if group else 0.0
		var travel := run - 1.27 * row - 0.21 * (i % 2)
		var widen := smoothstep(2.7, 6.1, travel)
		var offset := lane * (.54 + widen * (.18 + row * (1.15 if lane > 0. else 1.65)))
		var at := Vector3(-16.98 + travel, 0., offset)
		var heading := PI * .5 - lane * (.06 + row * .52) * sin(PI * widen)
		_stride(f, at, heading, run / STEP + .45 * i)
	var step := floori(run / STEP)
	if step != last_step and step > 0:
		var surface := "step_stone" if run < 2.2 else "step_sand"
		var foot := Vector3(-16.98 + run, .03, 0.)
		if Sfx.campaign_clip(surface):
			Sfx.foley(surface, foot, .52 + .21 * spread)
		else:
			Sfx.play("thud", foot, .18)
	last_step = step
	# Track backwards from the threshold and arc off the runners' line.
	var orbit := smoothstep(.38, 2.1, t)
	var azimuth := orbit * (.2 if group else .85) + .1
	var focus := Vector3(-15.0 + maxf(0., run - 2.55), 1.28 - .28 * spread, 0.)
	var distance := 5.55 - smoothstep(.0, 1.35, t) * (1.05 if group else 2.53)
	global_position = focus + Vector3(cos(azimuth) * distance, -.37 + (1.4 if group else .38) * orbit, sin(azimuth) * distance)
	look_at(focus)

# Two-link leg IK. During support, foot speed exactly cancels travel.
# During recovery the heel kicks up and the knee drives forward.
static func _stride(f: Fighter, at: Vector3, heading: float, phase: float) -> void:
	var turn := Basis(Vector3.UP, heading)
	var swing := cos(PI * phase)
	var hip := at + turn * Vector3(.026 * swing, .81 + .045 * cos(TAU * (phase + .18)), 0.) * f.S
	var chest := turn * Basis.from_euler(Vector3(.18, -.13 * swing, .035 * swing))
	var body := Transform3D(chest, hip + chest.y * .3025 * f.S)
	_draw(f.torso, body)
	_joint(f.head, body, turn * Basis(Vector3.RIGHT, .04))
	for side in ["R", "L"]:
		var sign_x := -1.0 if side == "R" else 1.0
		var s := fposmod(phase + (0. if side == "R" else 1.), 2.)
		var recover := maxf(0., (s - .66) / 1.34)
		var dz := (.33 - minf(.66, s)) * STEP + .66 * STEP * smoothstep(0., 1., recover) - .19 * sin(TAU * recover)
		var lift := .015 + .31 * pow(sin(PI * recover), 2.) * (1.3 - .7 * recover)
		var thigh: VoxelPart = f.by_name["thigh" + side]
		var height := (body * thigh.pa).y / f.S - lift
		var bend := acos(clampf(Vector2(height, dz).length() / .88, 0., 1.))
		var angle := -atan2(dz, height)
		var knee := _joint(thigh, body, turn * Basis(Vector3.RIGHT, angle - bend))
		_joint(f.by_name["shin" + side], knee, turn * Basis(Vector3.RIGHT, angle + bend))
		var w: Weapon = f.weapons[side]
		var shield := is_instance_valid(w) and w.is_shield
		var pump := -sign_x * swing * (.19 if shield else .39)
		var elbow := _joint(f.by_name["upperArm" + side], body, turn * Basis.from_euler(Vector3(.28 + pump, 0., sign_x * .19)))
		var fore := _joint(f.by_name["forearm" + side], elbow, turn * Basis.from_euler(Vector3(-1.24 + pump * .65, 0., -sign_x * .12)))
		if is_instance_valid(w) and is_instance_valid(w.vis):
			var weapon := turn * Basis(Vector3.UP, sign_x * .34) if shield else fore.basis * Basis(f.hold_q(side, w))
			w.vis.global_transform = Transform3D(weapon, fore * f.hand_point - weapon * w.grip_main)
	f._draw_joint_caps(false)
	f._bend_drawing(false)
	f._foot_drawing(false)
	# Don't carry presentation offsets into the next simulation pass.
	for p in f.parts:
		p.draw_turn = Transform3D.IDENTITY

static func _joint(p: VoxelPart, parent: Transform3D, basis: Basis) -> Transform3D:
	var pose := Transform3D(basis, parent * p.pa - basis * p.ca)
	_draw(p, pose)
	return pose

static func _draw(p: VoxelPart, pose: Transform3D) -> void:
	p.draw_turn = pose * p.global_transform.affine_inverse()
	p.draw_shift = Vector3.ZERO
	p._draw_at(p.global_transform)

func _restore_rivals() -> void:
	for node in hidden_rivals:
		if is_instance_valid(node):
			node.show()

	hidden_rivals.clear()

func _exit_tree() -> void:
	_restore_rivals()

func finish() -> void:
	_restore_rivals()
	if is_instance_valid(door):
		door.rotation.y = 0.
	if is_instance_valid(previous):
		previous.make_current()
	for member in party:
		if is_instance_valid(member.f):
			member.f.draw_now()
			for w in member.f.weapons.values():
				if is_instance_valid(w):
					w.draw_now()
	queue_free()
