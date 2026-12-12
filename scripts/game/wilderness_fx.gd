extends Node3D
## Local wind and terrain responses. The lake follows the host's warning clock;
## the forest samples only the two real shafts while they're falling.

const Geometry := preload("res://scripts/game/evolution_arenas.gd")
const AIR_SHADER := preload("res://shaders/wilderness_air.gdshader")
const ICE_SHADER := preload("res://shaders/wilderness_ice.gdshader")
const WARNING := 1.5
enum Kind { LEAF, CANOPY, LITTER, SNOW, SHARD }

var _patches: Array[MeshInstance3D] = []
var _chips: Array[MultiMeshInstance3D] = []
var _warning := -1
var _falling := []

static func install(arena: Node3D) -> void:
	var terrain = arena.get_meta("evolution_terrain", null)
	if terrain == null or not terrain.visuals or terrain.map_id not in ["twilight_forest", "frozen_lake"]:
		return
	var holder: Node3D = terrain.holder
	if holder.has_node("WildernessFX"):
		return
	var lake: bool = terrain.map_id == "frozen_lake"
	var fx := new()
	fx.name = "WildernessFX"
	fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.add_child(fx)
	fx.set_process(false)
	var settings: Dictionary = Save.get_value("settings", {})
	var tier: int = {"low": 0, "medium": 1, "high": 2, "ultra": 3}.get(settings.get("quality"), 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4727 if lake else 3479
	if lake:
		terrain._surface_fx = fx
		fx._lake(rng, tier, settings.get("reduced_flashes", false))
	else:
		fx._forest(rng, tier, arena.get_meta("breakables", []))

func _forest(rng: RandomNumberGenerator, tier: int, props: Array) -> void:
	var leaf := _leaf()
	_batch("WindLeaves", Kind.LEAF, leaf, [32, 60, 98, 142][tier], rng)
	for prop in props:
		if not is_instance_valid(prop) or not is_instance_valid(prop.timber):
			continue
		var upper := _batch("Canopy%d" % prop.pid, Kind.CANOPY, leaf, [20, 36, 58, 76][tier], rng)
		var lower := _batch("Litter%d" % prop.pid, Kind.LITTER, leaf, [10, 16, 25, 36][tier], rng)
		prop.timber.child_entered_tree.connect(_watch.bind(upper, lower))

# The leaf folds along a central vein. Narrow petiole, stepped lobes and
# an upturned tip keep their silhouette as it turns edge-on to the camera.
static func _leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := [Vector3(-0.56, 0.02, 0.015), Vector3(-0.38, 0.0, 0.023),
			Vector3(-0.29, -0.03, 0.19), Vector3(-0.08, -0.06, 0.26),
			Vector3(0.21, -0.01, 0.18), Vector3(0.50, 0.10, 0.012)]
	for side in [-1.0, 1.0]:
		for i in sections.size() - 1:
			for index in [0, 1, 2, 2, 1, 3]:
				var row: int = i + int(index / 2)
				var p: Vector3 = sections[row]
				var z: float = side * (index % 2)
				st.set_normal(Vector3(0, 1, -side * 0.32).normalized())
				st.set_uv(Vector2(p.x + 0.56, 0.5 + z * 0.5))
				st.add_vertex(Vector3(p.x, p.y + absf(z) * p.z * 0.32, z * p.z))
	return st.commit()

func _batch(title: String, kind: int, shape: Mesh, count: int, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = shape
	mm.instance_count = count
	for i in count:
		var p := Vector3.ZERO
		if kind == Kind.SNOW:
			var h: Vector2 = Geometry.MAPS.frozen_lake.half
			p = Vector3(rng.randf_range(-h.x, h.x - 3.0), rng.randf_range(4.8, 9.0), rng.randf_range(-h.y, h.y))
		elif kind == Kind.LEAF:
			# Wind carries these from permanent crowns, never from empty
			# air above a stump after one of the marked trees falls.
			p = Geometry.FOREST_FIXED[i % Geometry.FOREST_FIXED.size()]
			p += Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(3.9, 6.4), rng.randf_range(-1.8, 1.8))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.extra_cull_margin = 7.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = AIR_SHADER
	material.set_shader_parameter("kind", kind)
	node.material_override = material
	node.visible = kind in [Kind.SNOW, Kind.LEAF]
	add_child(node)
	return node

func _watch(child: Node, upper: MultiMeshInstance3D, lower: MultiMeshInstance3D) -> void:
	if child is RigidBody3D and child.name == &"FallenTrunk":
		_falling.append({"body": child, "upper": upper, "lower": lower, "shed": false, "elapsed": 0.0})
		set_process(true)

func _process(dt: float) -> void:
	for i in range(_falling.size() - 1, -1, -1):
		var fall: Dictionary = _falling[i]
		if not is_instance_valid(fall.body) or fall.elapsed > 7.0:
			_falling.remove_at(i)
			continue
		var shaft: RigidBody3D = fall.body
		var axis := shaft.global_basis.y
		# A guest joining a finished bout already sees a downed log.
		if fall.elapsed == 0.0 and shaft.freeze and axis.y < 0.25:
			_falling.remove_at(i)
			continue
		fall.elapsed += dt
		var crown := shaft.get_node_or_null("Crown") as Node3D
		if crown == null or axis.y > 0.84:
			continue
		var tip := to_local(crown.global_position + axis * 0.74)
		var push := Vector2(axis.x, axis.z).normalized()
		if not fall.shed:
			_burst(fall.upper, tip, push, 3.6)
			fall.shed = true
		if tip.y < 1.25:
			_burst(fall.lower, Vector3(tip.x, 0.07, tip.z), push, 2.2)
			_falling.remove_at(i)
	if _falling.is_empty():
		set_process(false)

func _burst(node: MultiMeshInstance3D, at: Vector3, push: Vector2, duration: float) -> void:
	node.position = at
	var mat := node.material_override as ShaderMaterial
	mat.set_shader_parameter("push", push)
	mat.set_shader_parameter("age", 0.0)
	node.show()
	var tween := node.create_tween()
	tween.tween_property(mat, "shader_parameter/age", duration, duration)
	tween.tween_callback(node.hide)

func _lake(rng: RandomNumberGenerator, tier: int, reduced: bool) -> void:
	var crystal := BoxMesh.new()
	_batch("Snow", Kind.SNOW, crystal, [170, 330, 570, 820][tier], rng)
	for strip in Geometry.ICE_STRIPS.size():
		var patch := MeshInstance3D.new()
		patch.name = "Fracture%d" % strip
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 2.0
		patch.mesh = plane
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = ICE_SHADER
		mat.set_shader_parameter("seed", 2.7 + strip * 14.1)
		mat.set_shader_parameter("reduced", reduced)
		patch.material_override = mat
		patch.hide()
		add_child(patch)
		_patches.append(patch)
		_chips.append(_batch("IceChips%d" % strip, Kind.SHARD, crystal, [10, 16, 27, 34][tier], rng))

## Both transient and persistent patterns use the same cut lines. Even a
## snapshot containing both grip areas needs only the two original meshes.
func show_ice(event: Dictionary, left: float, rough: Dictionary, radius: float, cue: bool) -> void:
	var previous := _warning
	_warning = -1
	for i in _patches.size():
		var patch := _patches[i]
		var settled := rough.has(i)
		if not settled and (event.get("kind") != "ice" or event.get("strip") != i):
			patch.hide()
			_chips[i].hide()
			continue
		var p: Vector2 = rough[i] if settled else event.at
		patch.position = Vector3(p.x, 0.041, p.y)
		patch.scale = Vector3(radius, 1, radius)
		var mat := patch.material_override as ShaderMaterial
		mat.set_shader_parameter("settled", settled)
		if settled:
			mat.set_shader_parameter("progress", 1.0)
			patch.show()
			if cue and i == previous:
				_burst(_chips[i], patch.position, Vector2.ZERO, 0.85)
		else:
			_warning = i
	seek(left)

func seek(left: float) -> void:
	if _warning < 0:
		return
	var patch := _patches[_warning]
	patch.visible = left > 0.0
	patch.material_override.set_shader_parameter("progress", clampf(1.0 - left / WARNING, 0.0, 1.0))
