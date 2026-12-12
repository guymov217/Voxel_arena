extends Node3D
## Wind on the sand and two fresh ruts behind the racing chariot. All coordinates
## are local to this match. No contact queries, simulated bodies or global RNG.
const PAIRS := 48
const SPACING := 0.26
const LIFE := 1.25
# Tyre contacts in tools/gen_circus_art.py, chariot_body.
const AXLE := Vector3(0.98, 0.0, -0.75)

var _ruts: MultiMesh
var _clock := 0.0
var _last := 0.0
var _previous := Transform3D.IDENTITY
var _following := false
var _slot := 0
var _hazards

static func install(arena: Node3D) -> void:
	if arena.theme not in ["colosseum", "hippodrome"] or arena.has_node("CircusAir"):
		return
	var quality := str(Save.get_value("settings", {}).get("quality", "high"))
	if quality == "low":
		return
	var air = new()
	air.name = "CircusAir"
	arena.add_child(air)
	air._build(arena.theme == "hippodrome", quality)

func _build(circus: bool, quality: String) -> void:
	set_process(false)
	var count := int({"medium": 7, "high": 12, "ultra": 16}.get(quality, 12))
	_drift(circus, count, quality != "medium")
	for child in get_parent().get_children():
		if child is Atmosphere and child.petals != null:
			_petals(child.petals, circus)
	if circus:
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.34, 1.0)
		_ruts = _batch("WheelTracks", plane, preload("res://shaders/circus_tracks.gdshader"), PAIRS * 2)
		_ruts.visible_instance_count = 0
		# Match adds its hazards after the arena. A menu preview has no team.
		_connect_race.call_deferred()

func _batch(title: String, mesh: PrimitiveMesh, shader: Shader, amount: int) -> MultiMesh:
	var material := ShaderMaterial.new()
	material.shader = shader
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = amount
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.extra_cull_margin = 5.0
	add_child(node)
	return mm

# The same gust carries the fine streaks at ground level and a few small,
# individually lit grains. Nothing to update per frame on the CPU.
func _drift(circus: bool, count: int, grit: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6001 if circus else 4109
	var veil := PlaneMesh.new()
	veil.size = Vector2(3.6, 1.25)
	var wind := _batch("SandVeils", veil, preload("res://shaders/circus_drift.gdshader"), count)
	var grains: MultiMesh
	const PER_GUST := 8
	if grit:
		grains = _batch("Grains", BoxMesh.new(), preload("res://shaders/circus_drift.gdshader"), count * PER_GUST)
		grains.mesh.material.set_shader_parameter("grit", true)
	for i in count:
		var p: Vector3
		if circus:
			p = Vector3(rng.randf_range(-10.6, 10.6), 0, rng.randf_range(4.4, 7.4) * (-1 if i % 2 else 1))
		else:
			p = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * rng.randf_range(2.0, 10.4)
		var pose := Transform3D(Basis(Vector3.UP, -0.34 + rng.randf_range(-0.11, 0.11)), p)
		var seed_ := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		wind.set_instance_transform(i, pose)
		wind.set_instance_custom_data(i, seed_)
		if grit:
			for j in PER_GUST:
				var k := i * PER_GUST + j
				grains.set_instance_transform(k, pose)
				grains.set_instance_custom_data(k, seed_)

# Keep Atmosphere's existing emitter, excitement threshold, lifespan and budget.
# Fold the petals along a rib so they still catch the light when seen edge on.
func _petals(ps: GPUParticles3D, circus: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0.048, -0.011)
	var base := Vector3(0, -0.045, 0.0)
	for side in [-1.0, 1.0]:
		var shoulder := Vector3(0.036 * side, 0.026, 0.017)
		var edge := Vector3(0.031 * side, -0.013, 0.016)
		for v in [base, tip, shoulder, base, shoulder, edge]:
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, ps.draw_pass_1.material)
	ps.draw_pass_1 = mesh
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ps.process_material as ParticleProcessMaterial
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.72
	pm.scale_max = 1.18
	if circus:
		# In the long arena fans sit in two banks, never above the gates.
		var points := Image.create(64, 1, false, Image.FORMAT_RGBF)
		for i in 64:
			points.set_pixel(i, 0, Color(float(i % 32) - 15.5, 0, 11.9 if i < 32 else -11.9))
		pm.emission_point_texture = ImageTexture.create_from_image(points)
		pm.emission_point_count = 64
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS

func _connect_race() -> void:
	if not is_inside_tree():
		return
	var host = get_parent().get_parent()
	if is_instance_valid(host) and "hazards" in host and is_instance_valid(host.hazards):
		_hazards = host.hazards
		set_process(true)

func _process(dt: float) -> void:
	if is_instance_valid(_hazards):
		for h in _hazards.list:
			if h.type == "race" and h.state == "run" and is_instance_valid(h.w):
				_advance(dt, true, global_transform.affine_inverse() * h.w.global_transform)
				return
	_advance(dt, false, Transform3D.IDENTITY)

func _advance(dt: float, rolling: bool, pose: Transform3D) -> void:
	if _ruts.visible_instance_count > 0:
		_clock += dt
		if _clock - _last > LIFE:
			_ruts.visible_instance_count = 0
			_slot = 0
			_clock = 0.0
		_ruts.mesh.material.set_shader_parameter("age", _clock)
	if not rolling or absf(pose.origin.x) > 18.0 or absf(pose.origin.z) > 11.0 or absf(pose.origin.y) > 0.5:
		_following = false
		return
	pose.origin.y = 0.0
	if _following:
		var step := pose.origin.distance_to(_previous.origin)
		if step < SPACING:
			return
		if step < 1.8: # never bridge a corrected guest pose or a new lap
			_mark(pose)
	_previous = pose
	_following = true

func _mark(pose: Transform3D) -> void:
	_last = _clock
	for i in 2:
		var local := Vector3(AXLE.x if i == 0 else -AXLE.x, 0, AXLE.z)
		var a := _previous * local
		var b := pose * local
		var delta := b - a
		var length_ := delta.length()
		if length_ < 0.001:
			continue
		var frame := Basis.looking_at(-delta, Vector3.UP)
		frame.z *= length_ + 0.008
		var k := 2 * _slot + i
		_ruts.set_instance_transform(k, Transform3D(frame, (a + b) * 0.5))
		_ruts.set_instance_custom_data(k, Color(_clock, 0, 0, 1))
	_ruts.visible_instance_count = maxi(_ruts.visible_instance_count, 2 * (_slot + 1))
	_slot = (_slot + 1) % PAIRS
