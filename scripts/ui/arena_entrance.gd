extends Camera3D
## Both teams move on screen in the actual bowl while Match holds physics.
## All poses are in draw space. Never move colliders or duplicate fighters.
const SPEED := 4.55
const STEP := 1.12
const HEAVY_STEP := .74
const CUT := 1.36
const RIVALS_START := .87
var door: Node3D
var east: Node3D
var party: Array = []
var rivals: Array = []
var previous: Camera3D
var last_step := -1
var last_impact := -1
var called := false
var dust: MultiMeshInstance3D
var impact_time := -1.
var impact_scale := 1.

func begin(m: Match) -> void:
	door = m.arena.gates[-1]
	east = m.arena.gates[1]
	previous = get_viewport().get_camera_3d()
	party = m.humans()
	party.sort_custom(func(a, b): return a.id < b.id)
	rivals = m.enemies().filter(func(e): return is_instance_valid(e.f))
	rivals.sort_custom(func(a, b): return a.boss if a.boss != b.boss else a.id < b.id)
	# The sand ends at the threshold. Continue it under both tunnels.
	var slab := BoxMesh.new()
	slab.size = Vector3(4.1, .14, 2.78)
	var lining: StandardMaterial3D = Arena.surface_material("stone", .55, .94).duplicate()
	lining.albedo_color = Color(.43, .32, .23)
	slab.material = lining
	for side in [-1., 1.]:
		var floor_mesh := MeshInstance3D.new()
		floor_mesh.mesh = slab
		floor_mesh.top_level = true
		add_child(floor_mesh)
		floor_mesh.global_position = Vector3(side * 16.79, -.077, 0.)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = 50
	make_current()
	Sfx.ui("portcullis", .43)

func direct(t: float) -> void:
	door.rotation.y = 1.53 * smoothstep(.02, .48, t)
	east.rotation.y = -1.53 * smoothstep(.72, 1.18, t)
	_players(t)
	_opponents(t)

func _players(t: float) -> void:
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
	if t >= CUT and not rivals.is_empty():
		return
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

# The first two ranks separate once they clear the posts. Large creatures
# already stand on the apron at the cut, well clear of the 2.5 m lintel.
func _opponents(t: float) -> void:
	var elapsed := maxf(0., t - RIVALS_START)
	var reveal := smoothstep(CUT, 2.6, t)
	var group := rivals.size() > 1
	for i in rivals.size():
		var f: Fighter = rivals[i].f
		if not is_instance_valid(f):
			continue
		var beast := f is Beast
		var heavy: bool = f.height > 1.65 or not f.wings.is_empty() if beast else f.S > 1.3
		var size_y := maxf(.85, f.height * 1.65) if beast else 1.84 * f.S
		var speed := clampf(f.S * 1.29, 2.6, 4.3) if heavy else (5.4 if beast else SPEED)
		var row := floori(i * .5)
		var lane := (1. if i % 2 else -1.) if group else 0.
		var travel := speed * elapsed - row * 1.65 - .18 * (i % 2)
		var spread := smoothstep(2.6, 5.9, travel)
		var offset := lane * (.53 + (.28 + 1.17 * row) * spread)
		var at := Vector3(17.32 - travel, 0., offset)
		if heavy:
			var clearance := 1.05 * f.S if beast else .48 * f.S
			at.x = 14.2 - clearance - speed * maxf(0., t - CUT)
			at.z = lane * (.55 * f.S + .35)
		var yaw := -PI * .5 + lane * (.1 + .39 * row) * sin(PI * spread)
		var phase := travel / ((HEAVY_STEP if heavy else STEP) * f.S)
		if beast:
			phase = travel / maxf(.48, f.height * .8)
			_gallop(f, at, yaw, phase, t)
		else:
			_stride(f, at, yaw, phase, reveal)
		if i != 0 or t < CUT:
			continue
		var contact := floori(phase)
		if contact != last_impact:
			last_impact = contact
			if heavy and (not beast or f.wings.is_empty()):
				var foot := at + Vector3(-.5 * HEAVY_STEP * f.S, 0., (.11 if contact % 2 else -.11) * f.S)
				_impact(t, foot, f.S)
			elif not heavy:
				Sfx.foley("step_sand", at, .6, 1.12 if beast else .98)
		if not called and t >= CUT + .22:
			called = true
			if f.boss_key != "" and Sfx.campaign_clip("call_" + f.boss_key):
				Sfx.foley("call_" + f.boss_key, at + Vector3.UP * size_y * .6, .85, .92, true)
			elif beast:
				Sfx.play("growl", at, .46)
		_track_rival(at, size_y, t, reveal, group, beast)
	if dust:
		_scatter(t - impact_time)

func _track_rival(at: Vector3, h: float, t: float, reveal: float, group: bool, beast: bool) -> void:
	var focus := Vector3(minf(14.98, at.x), .53 * h, 0.)
	var dist := maxf(5.2 if group else 3.05, h * (2.12 if beast else 1.64)) + 1.65 * (1. - reveal)
	var angle := .06 + (.15 if group else .65) * reveal
	var y := maxf(.48, h * (.32 if h < 2.65 else .19))
	if group:
		y += reveal * 1.65
	global_position = focus + Vector3(-cos(angle) * dist, y - focus.y, -sin(angle) * dist)
	look_at(focus)
	# Camera-only impulse decays before the next footfall.
	var age := t - impact_time
	v_offset = .025 * impact_scale * sin(47. * age) * exp(-12. * age)

func _impact(t: float, at: Vector3, scale_: float) -> void:
	impact_time = t
	impact_scale = minf(scale_, 3.5)
	Sfx.play("thump", at, 1.2)
	if not dust:
		dust = MultiMeshInstance3D.new()
		dust.top_level = true
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var grains := MultiMesh.new()
		grains.transform_format = MultiMesh.TRANSFORM_3D
		grains.use_colors = true
		var cube := BoxMesh.new()
		var sand := StandardMaterial3D.new()
		sand.vertex_color_use_as_albedo = true
		sand.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cube.material = sand
		grains.mesh = cube
		grains.instance_count = 64
		dust.multimesh = grains
		add_child(dust)
	dust.global_position = at

func _scatter(age: float) -> void:
	for i in dust.multimesh.instance_count:
		var a := i * 2.4
		var k := clampf(age / (.3 + .035 * (i % 8)), 0., 1.)
		var r := (.09 + (.31 + .08 * (i % 3)) * k) * impact_scale
		var y := (.07 + .025 * (i % 5)) * impact_scale * sin(k * PI)
		var radius := .018 * impact_scale * (1. + .38 * (i % 5))
		var basis := Basis(Vector3.UP, a + k).scaled(Vector3.ONE * radius)
		dust.multimesh.set_instance_transform(i, Transform3D(basis, Vector3(cos(a)*r, y, sin(a)*r)))
		dust.multimesh.set_instance_color(i, Color(.85, .61, .34, .68 * (1. - k)))

# Follow the animal's own hierarchy and bind orientations, including
# multi-headed creatures and flyers. Bend each limb about its actual joint.
static func _gallop(f: Beast, at: Vector3, heading: float, phase: float, t: float) -> void:
	var turn := Basis(Vector3.UP, heading)
	var call := sin(PI * smoothstep(1.47, 2.8, t))
	var flying := not f.wings.is_empty()
	var beat := sin(phase * PI)
	var lift := 0.0
	if flying:
		lift += .23 + .14 * beat
	var root := Transform3D(turn * Basis(Vector3.RIGHT, .046 * beat), at + Vector3.UP * f.height * (1. + lift))
	var floor_y := INF
	var poses := {f.torso: root}
	for p: VoxelPart in f.parts:
		if p == f.torso:
			continue
		var parent: Transform3D = poses.get(p.parent_part, root)
		var pose: Basis = parent.basis * p.get_meta("rest_on", Basis.IDENTITY)
		var name_ := p.part_name
		if f.legs.has(p) or f.legs.has(p.parent_part):
			var upper := p if f.legs.has(p) else p.parent_part
			var side := 0. if upper.part_name.ends_with("L") else PI
			var hind := 0. if Beast._foreleg(upper) else PI * .78
			var stride := phase * PI + side + hind
			var swing := -.56 * cos(stride)
			var fold := .92 * maxf(0., -sin(stride))
			var pitch := swing + (.62 if p != upper else -.38) * fold
			if flying:
				pitch = .7 + .13 * sin(stride)
			pose = turn * Basis(Vector3.RIGHT, pitch) * (p.get_meta("rest_basis") as Basis)
		elif f.heads.has(p):
			var index := f.heads.find(p)
			var snarl := call * sin(index * 2.4 + t * 4.)
			pose *= Basis.from_euler(Vector3(-.21 * call, .16 * snarl, .04 * beat))
			p.set_gape(.12 + .46 * call, 1.)
		elif f.wings.has(p):
			var side := -1. if name_.ends_with("L") else 1.
			pose *= Basis(Vector3.BACK, side * (.38 * beat + .18 * call))
		elif name_.begins_with("trunk"):
			pose *= Basis(Vector3.RIGHT, -.54 * call)
		elif name_.begins_with("neck"):
			pose *= Basis.from_euler(Vector3(-.14 * call, .13 * sin(t * 5. + p.pa.x), 0.))
		elif name_.begins_with("tail") or name_.begins_with("coil"):
			pose *= Basis.from_euler(Vector3(.17 * call, .23 * beat, 0.))
		var joint := Transform3D(pose, parent * p.pa - pose * p.ca)
		poses[p] = joint
		if not flying and p.def.get("leg", false) and f.lower_of(p) == null:
			# Match paw_level's contact plane, including splayed legs.
			var low := joint.origin.y - pose.transposed().y.abs().dot(p.half_ext)
			floor_y = minf(floor_y, low)
	# Translate the entire skeleton together so every hinge stays seated.
	var shift := Vector3.DOWN * floor_y if is_finite(floor_y) else Vector3.ZERO
	for p: VoxelPart in f.parts:
		var pose: Transform3D = poses[p]
		pose.origin += shift
		_draw(p, pose)
	f._bend_drawing(false)
	f._foot_drawing(false)
	for part in f.parts:
		part.draw_turn = Transform3D.IDENTITY

# Two-link leg IK. During support, foot speed exactly cancels travel.
# During recovery the heel kicks up and the knee drives forward.
static func _stride(f: Fighter, at: Vector3, heading: float, phase: float, reveal := 0.) -> void:
	var turn := Basis(Vector3.UP, heading)
	var swing := cos(PI * phase)
	var heavy := f.S > 1.3
	var ride := .78 - .032 * cos(TAU * phase) if heavy else .81 + .045 * cos(TAU * (phase + .18))
	var hip := at + turn * Vector3(.026 * swing, ride, 0.) * f.S
	var cue := sin(PI * reveal)
	var lean := .23 * cue if f.boss_key == "minotaur" else 0.
	var brace := .18 * cue if f.boss_key == "talos" else 0.
	var chest := turn * Basis.from_euler(Vector3(.18 + lean, -.13 * swing + brace, .035 * swing))
	var body := Transform3D(chest, hip + chest.y * .3025 * f.S)
	_draw(f.torso, body)
	var tilt := .3 * cue if f.boss_key == "cyclops" else .04 + lean
	var gaze := -.42 * cue if f.boss_key == "medusa" else 0.
	_joint(f.head, body, turn * Basis.from_euler(Vector3(tilt, gaze, 0.)))
	for side in ["R", "L"]:
		var sign_x := -1.0 if side == "R" else 1.0
		var s := fposmod(phase + (0. if side == "R" else 1.), 2.)
		var support := 1.04 if heavy else .66
		var recover := maxf(0., (s - support) / (2. - support))
		var dz := (support * .5 - minf(support, s) + support * smoothstep(0., 1., recover)) * (HEAVY_STEP if heavy else STEP)
		dz -= (.05 if heavy else .19) * sin(TAU * recover)
		var lift := .01 + (.19 if heavy else .31) * pow(sin(PI * recover), 2.) * (1.3 - .7 * recover)
		var thigh: VoxelPart = f.by_name["thigh" + side]
		var height := (body * thigh.pa).y / f.S - lift
		var bend := acos(clampf(Vector2(height, dz).length() / .88, 0., 1.))
		var angle := -atan2(dz, height)
		var knee := _joint(thigh, body, turn * Basis(Vector3.RIGHT, angle - bend))
		_joint(f.by_name["shin" + side], knee, turn * Basis(Vector3.RIGHT, angle + bend))
		var w: Weapon = f.weapons[side]
		var shield := is_instance_valid(w) and w.is_shield
		var pump := -sign_x * swing * (.19 if shield or heavy else .39)
		if f.boss_key == "giant" or (f.boss_key == "titan" and shield):
			pump -= .84 * cue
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

func finish() -> void:
	for gate in [door, east]:
		if is_instance_valid(gate):
			gate.rotation.y = 0.
	if is_instance_valid(previous):
		previous.make_current()
	for member in party + rivals:
		if is_instance_valid(member.f):
			if member.f is Beast:
				for head in member.f.heads:
					head.set_gape(0., 1.)
			member.f.draw_now()
			for p in member.f.parts:
				p.draw_now()
			for w in member.f.weapons.values():
				if is_instance_valid(w):
					w.draw_now()
	queue_free()
