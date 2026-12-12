extends RefCounted
## Wind runs west to east across the keep. The burned breaches on the walls
## feed sparks and ash into this draft, well above the dragon's landing space.

const FIRE := preload("res://shaders/lair_fire.gdshader")
const HAZE := preload("res://shaders/lair_haze.gdshader")
const TRACKS := preload("res://shaders/lair_talons.gdshader")
const NoiseSource := preload("res://scripts/game/lava_fx.gd")
# Centres of the broken courses in court_caldera._masonry, just behind the lip.
const BREACHES := [Vector3(7.5, 3.39, 20.35), Vector3(6.9, 3.39, -20.35), Vector3(-24.35, 4.64, -6.9)]
const SCARS := [Vector3(4.1, 0.018, 11.2), Vector3(4.5, 0.018, -11.6), Vector3(-11.9, 0.018, 2.2)]

static func install(arena: Node3D) -> void:
	var holder := arena.get_node_or_null("Map_dragon_lair")
	if holder == null or holder.has_node("LairFX"):
		return
	var fx := Node3D.new()
	fx.name = "LairFX"
	holder.add_child(fx)
	var settings: Dictionary = Save.get_value("settings", {})
	var reduced := bool(settings.get("reduced_flashes", false))
	var low: bool = settings.get("quality") == "low"
	var count := 48 if low else 84
	var smoke := 10 if low else 19
	var rng := RandomNumberGenerator.new()
	rng.seed = 73731
	var fire := _batch(fx, "ParapetFires", BoxMesh.new(), FIRE, count * BREACHES.size())
	var clouds := _batch(fx, "WindblownAsh", QuadMesh.new(), HAZE, smoke * BREACHES.size() + 6 * SCARS.size())
	for batch in [fire, clouds]:
		batch.material_override.set_shader_parameter("reduced", reduced)
		batch.extra_cull_margin = 10.0
	for i in BREACHES.size():
		var centre: Vector3 = BREACHES[i]
		var along := Vector3.RIGHT if i < 2 else Vector3.BACK
		for j in count:
			var p := centre + along * rng.randf_range(-0.89, 0.89)
			_seed(fire, i * count + j, p, rng, j % 3 == 0)
		for j in smoke:
			_seed(clouds, i * smoke + j, centre + along * rng.randf_range(-0.68, 0.68), rng, false)
		if not low:
			var light := OmniLight3D.new()
			light.position = centre + Vector3.UP * 0.66 - Vector3(centre.x, 0, centre.z).normalized() * 0.69
			light.omni_range = 5.1
			light.omni_attenuation = 0.79
			light.light_color = Color("#ff9239")
			light.light_energy = 1.95 if reduced else 3.0
			light.shadow_enabled = false
			fx.add_child(light)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.83, 4.84)
	var talons := _batch(fx, "LandingScars", plane, TRACKS, SCARS.size())
	talons.material_override.render_priority = -2
	for i in SCARS.size():
		var p: Vector3 = SCARS[i]
		var yaw := atan2(p.x, p.z) - 0.41
		talons.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), p))
		for j in 6:
			var base := p + Vector3.BACK * rng.randf_range(-1.19, 1.19)
			_seed(clouds, smoke * BREACHES.size() + 6 * i + j, base, rng, true)

static func _batch(parent: Node3D, title: String, mesh: Mesh, shader: Shader, count: int) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if shader != FIRE:
		mat.set_shader_parameter("flow_field", NoiseSource.flow_field())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = shader != TRACKS
	mm.mesh = mesh
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func _seed(batch: MultiMeshInstance3D, i: int, at: Vector3, rng: RandomNumberGenerator, alternate: bool) -> void:
	batch.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	batch.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 1.0 if alternate else 0.0))
