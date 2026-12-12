extends Node3D
## Accent the existing sacred fires without changing the mosaic, sky, lights
## or combat. Use the actual lamp positions, including the high ruin arches.
const FLAME := preload("res://shaders/temple_fire.gdshader")
const HAZE := preload("res://shaders/temple_incense.gdshader")

static func install(arena: Arena) -> void:
	var air := new()
	air.name = "TempleAir"
	arena.add_child(air)
	air._build(arena)

func _build(arena: Arena) -> void:
	var settings: Dictionary = Save.get_value("settings", {})
	var low: bool = settings.get("quality", "high") == "low"
	var reduced: bool = settings.get("reduced_flashes", false)
	var ruins := arena.theme == "ruined_temple"
	var sources := []
	for lamp: OmniLight3D in arena.torches:
		var p := lamp.position
		var width := 0.22
		if not ruins and p.y < 2.5:
			width = 0.39 if p.y < 1.0 else 0.32
			p.y = 0.3 if p.y < 1.0 else 1.35
		else:
			p.y -= 0.3
		sources.append(Vector4(p.x, p.y, p.z, width))
	if sources.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1259
	_batch("Hearth", sources, 8 if low else 15, FLAME, reduced, rng)
	_batch("Incense", sources, 3 if low else 6, HAZE, reduced, rng)
	if ruins:
		# The landing of a crumbling column releases a low puff along the
		# same line. The effect follows the replicated clock on joining too.
		var dust := _batch("MarbleDust", [Vector4(0,0,0,1)], 12 if low else 26, HAZE, reduced, rng)
		dust.material_override.set_shader_parameter("marble", true)
		dust.visible = false
		dust.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 4, 12))

func _batch(title: String, sources: Array, count: int, shader: Shader, reduced: bool, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = BoxMesh.new() if shader == FLAME else QuadMesh.new()
	batch.instance_count = count * sources.size()
	for i in sources.size():
		var p: Vector4 = sources[i]
		for j in count:
			var idx := i * count + j
			batch.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(p.x, p.y, p.z)))
			batch.set_instance_custom_data(idx, Color(float(j) / count, rng.randf(), rng.randf(), p.w))
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("reduced", reduced)
	var draw := MultiMeshInstance3D.new()
	draw.name = title
	draw.multimesh = batch
	draw.material_override = mat
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.extra_cull_margin = 3.25
	add_child(draw)
	return draw

func impact(at: Vector2, to: Vector2, age: float) -> void:
	var dust := get_node_or_null("MarbleDust") as MultiMeshInstance3D
	if dust == null:
		return
	dust.position = Vector3(at.x, 0.0, at.y)
	dust.reset_physics_interpolation()
	dust.material_override.set_shader_parameter("axis", to - at)
	dust.material_override.set_shader_parameter("elapsed", age)
	dust.visible = true
	var fade := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fade.tween_method(_advance.bind(dust), age, 1.42, 1.42 - age)
	fade.tween_callback(dust.hide)

func _advance(age: float, dust: MultiMeshInstance3D) -> void:
	dust.material_override.set_shader_parameter("elapsed", age)
