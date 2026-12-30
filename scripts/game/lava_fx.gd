extends Node3D
## Visuals only. Terrain owns the vent sequence, including cancelled warnings.
## All moving parts can be sought directly from the host clock on a late join.

const GROUND := preload("res://shaders/lava_ground.gdshader")
const CINDERS := preload("res://shaders/lava_cinders.gdshader")
const PLUME := preload("res://shaders/lava_plume.gdshader")
const PHASE_SECONDS := 2.0
const RELEASE := Vector3(0.96, 11.32, -0.66)
const IMPACT := Vector3(0, 0.48, 0)

static var _field: Texture2D
var _eruption: Node3D
var _bomb: MultiMeshInstance3D
var _light: OmniLight3D
var _surface: ShaderMaterial
var _air: Array[ShaderMaterial] = []
var _warning := false
var _reduced := false

# Immutable noise shared by the magma and the airborne dust.
static func flow_field() -> Texture2D:
	if _field == null:
		var noise := FastNoiseLite.new()
		noise.seed = 601
		noise.frequency = 0.078
		noise.fractal_octaves = 3
		var image := noise.get_seamless_image(128, 128)
		image.generate_mipmaps()
		_field = ImageTexture.create_from_image(image)
	return _field

func build(vents: Array, radius: float) -> void:
	_reduced = Save.get_value("settings", {}).get("reduced_flashes", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 64321
	var mouth := PlaneMesh.new()
	mouth.size = Vector2.ONE * 3.1
	var openings := _batch(self, "VentMouths", mouth, GROUND, vents.size())
	var motes := _batch(self, "DriftingSparks", BoxMesh.new(), CINDERS, vents.size() * 12)
	var vapor := _batch(self, "Fumaroles", QuadMesh.new(), PLUME, vents.size() * 5)
	for i in vents.size():
		var p: Vector2 = vents[i]
		var centre := Vector3(p.x, 0.024, p.y)
		openings.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, centre))
		for j in 12:
			_seed(motes, i * 12 + j, centre, rng)
		for j in 5:
			_seed(vapor, i * 5 + j, centre, rng)
	_eruption = Node3D.new()
	_eruption.name = "Eruption"
	# The rock and its shader-driven wake must use the same clock. In particular,
	# never interpolate the marker from the previous vent across the arena.
	_eruption.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eruption.hide()
	add_child(_eruption)
	var plate := PlaneMesh.new()
	plate.size = Vector2.ONE * radius * 2.0
	var pool := _batch(_eruption, "HotGround", plate, GROUND, 1)
	pool.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3.UP * 0.041))
	_surface = pool.material_override
	_surface.render_priority = -1
	_bomb = _make_bomb(rng)
	var spray := _batch(_eruption, "Spatter", BoxMesh.new(), CINDERS, 206)
	var plume := _batch(_eruption, "Ash", QuadMesh.new(), PLUME, 34)
	for batch in [spray, plume]:
		for i in batch.multimesh.instance_count:
			_seed(batch, i, Vector3.ZERO, rng)
		_air.append(batch.material_override)
		batch.material_override.set_shader_parameter("radius", radius)
		batch.custom_aabb = AABB(Vector3(-radius, -0.5, -radius), Vector3(radius * 2.0, 17.0, radius * 2.0))
	_light = OmniLight3D.new()
	_light.name = "Radiance"
	_light.light_color = Color("#ff8736")
	_light.omni_attenuation = 0.68
	_light.light_specular = 0.82
	_light.omni_range = radius * 2.12
	_light.shadow_enabled = false
	_eruption.add_child(_light)

func _batch(parent: Node3D, title: String, mesh: Mesh, shader: Shader, count: int) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var timed := parent == _eruption
	if shader != CINDERS:
		mat.set_shader_parameter("flow_field", flow_field())
	if shader == GROUND:
		mat.render_priority = -2
	mat.set_shader_parameter("timed", timed)
	mat.set_shader_parameter("reduced", _reduced)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var batch := MultiMeshInstance3D.new()
	batch.name = title
	batch.multimesh = mm
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.extra_cull_margin = 2.0 if not timed else 0.1
	parent.add_child(batch)
	return batch

func _seed(batch: MultiMeshInstance3D, i: int, p: Vector3, rng: RandomNumberGenerator) -> void:
	batch.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	batch.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _make_bomb(rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	# Coarse incandescent core with a broken, cooler shell of angular basalt.
	var rock := _batch(_eruption, "FallingBasalt", BoxMesh.new(), CINDERS, 343)
	rock.material_override.set_shader_parameter("bomb", true)
	var index := 0
	for x in range(-3, 4):
		for y in range(-3, 4):
			for z in range(-3, 4):
				var cell := Vector3(x, y, z)
				var depth := cell.length() / 3.0
				if depth > rng.randf_range(0.86, 1.16) or depth < 0.55:
					continue
				var size := Vector3(0.144, 0.164, 0.135)
				var basis := Basis.from_euler(cell * 0.044).scaled_local(size * rng.randf_range(0.89, 1.17))
				rock.multimesh.set_instance_transform(index, Transform3D(basis, cell * size))
				var heat := clampf(1.85 - depth * 2.12 + rng.randf_range(-0.2, 0.33), 0, 1)
				rock.multimesh.set_instance_custom_data(index, Color(heat, rng.randf(), rng.randf(), 0))
				index += 1
	rock.multimesh.visible_instance_count = index
	return rock

func show_event(event: Dictionary, left: float) -> void:
	if event.get("kind") != "lava" or left <= 0:
		_eruption.hide()
		return
	var at: Vector2 = event.at
	_warning = event.phase == "warn"
	_eruption.position = Vector3(at.x, 0, at.y)
	_eruption.show()
	_bomb.visible = _warning
	seek(left)

static func offset_at_height(y: float) -> Vector3:
	var u := sqrt(clampf((RELEASE.y - y) / (RELEASE.y - IMPACT.y), 0.0, 1.0))
	return Vector3(lerpf(RELEASE.x, IMPACT.x, u), y, lerpf(RELEASE.z, IMPACT.z, u))

func seek(left: float) -> void:
	if left <= 0:
		_eruption.hide()
		return
	var elapsed := clampf(PHASE_SECONDS - left, 0, PHASE_SECONDS)
	var age := elapsed - PHASE_SECONDS if _warning else elapsed
	if _warning:
		# A tumbling fragment drops from the vault. Impact is precisely phase zero.
		var u := elapsed / PHASE_SECONDS
		_bomb.position = offset_at_height(lerpf(RELEASE.y, IMPACT.y, u * u))
		_bomb.rotation = Vector3(2.4, -1.67, 1.4) * elapsed
		_light.position = _bomb.position
		_light.light_energy = 0.82 if _reduced else 1.2 + u
	else:
		_light.position = IMPACT + Vector3.UP * (0.46 if _reduced else 0.35 + 0.26 * exp(-2.6 * elapsed))
		var cooling := 1.0 - smoothstep(0.28, PHASE_SECONDS, elapsed)
		_light.light_energy = cooling * (1.35 if _reduced else 3.18 + 1.8 * exp(-4.0 * elapsed))
	_surface.set_shader_parameter("age", age)
	for mat in _air:
		mat.set_shader_parameter("age", age)
		if _warning:
			mat.set_shader_parameter("source", _bomb.position)
