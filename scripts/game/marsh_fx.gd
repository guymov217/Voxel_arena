extends Node3D
## Local presentation only. Water and ripples both use the exact movement
## rectangles. Slots are recycled so a whole crowd can wade without spawning
## new nodes, materials, or tweens during a fight.

const CAPACITY := 24
const DROPS := 9
const SURFACE := 0.028
var _zones: Array[Rect2]
var _wet := {}
var _rings: MultiMesh
var _spray: MultiMesh
var _clock := 0.0
var _last := 0.0
var _slot := 0

func build(zones: Array[Rect2], rocks: Array, dimensions: Vector3) -> void:
	_zones = zones
	for zone in zones:
		var pool := MeshInstance3D.new()
		pool.name = "ShallowWater"
		var mesh := PlaneMesh.new()
		mesh.size = zone.size
		pool.mesh = mesh
		pool.position = Vector3(zone.get_center().x, SURFACE, zone.get_center().y)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var water := ShaderMaterial.new()
		water.shader = preload("res://shaders/marsh_water.gdshader")
		water.set_shader_parameter("metres", zone.size)
		# Repeat a solitary boulder. Keep the proxy off the plane when absent.
		var anchors := PackedVector2Array()
		for rock: Vector3 in rocks:
			var p := Vector2(rock.x, rock.z)
			if zone.has_point(p):
				anchors.append(p)
		if anchors.is_empty():
			anchors.append(zone.end + zone.size)
		water.set_shader_parameter("rocks", Vector4(anchors[0].x, anchors[0].y, anchors[-1].x, anchors[-1].y))
		water.set_shader_parameter("rock_half", 0.5 * Vector2(dimensions.x, dimensions.z))
		pool.material_override = water
		get_parent().add_child(pool)
	_rings = _pool("Ripples", PlaneMesh.new(), preload("res://shaders/marsh_wake.gdshader"), CAPACITY)
	_rings.mesh.material.set_shader_parameter("limits", Vector2(zones[0].position.x, zones[0].end.x))
	_spray = _pool("Spray", BoxMesh.new(), preload("res://shaders/marsh_spray.gdshader"), CAPACITY * DROPS)
	set_process(false)

func _pool(title: String, mesh: PrimitiveMesh, shader: Shader, count: int) -> MultiMesh:
	var material := ShaderMaterial.new()
	material.shader = shader
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = title
	# Recycled slots jump between unrelated footfalls. Their motion is
	# animated by the shader, so never blend their old and new positions.
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.multimesh = mm
	node.extra_cull_margin = 1.6
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm

func sample(m, grounded: Callable) -> void:
	var next := {}
	for e in m.entities:
		var f = e.f
		if not grounded.call(f):
			continue
		var pos: Vector3 = f.torso.global_position
		var point := Vector2(pos.x, pos.z)
		for zone in _zones:
			if not zone.has_point(point):
				continue
			var scale_ := clampf(f.S, 0.75, 1.55)
			var entry := not _wet.has(e.id)
			var state: Dictionary = {"point": point, "planted": {}} if entry else _wet[e.id]
			var distance := point.distance_to(state.point)
			var contact := point
			var touched := false
			var low := INF
			for pair in f.soles():
				var foot: VoxelPart = pair[0]
				var sole: Vector3 = pair[1]
				var p := Vector2(sole.x, sole.z)
				if not zone.has_point(p):
					continue
				var id := foot.get_instance_id()
				var height := sole.y - foot.half_ext.y * 0.10
				if height > 0.085 * scale_:
					state.planted[id] = false
				elif height < 0.045 * scale_:
					var landing := not bool(state.planted.get(id, true))
					state.planted[id] = true
					if landing or (not touched and height < low):
						contact = p
						low = height
						touched = landing
			# A dragging sole (or a remote pose between snapshots) still trails a wake.
			if entry or distance > (0.18 if touched else 0.74) * scale_:
				_splash(contact, zone, scale_ * (1.0 if entry else 0.79))
				state.point = point
			if entry:
				m.sfx("slap", Vector3(point.x, 0.15, point.y), 0.43)
			next[e.id] = state
			break
	_wet = next

func _splash(at: Vector2, zone: Rect2, power: float) -> void:
	var transform_ := Transform3D(Basis.IDENTITY, Vector3(at.x, SURFACE + 0.012, at.y))
	var data := Color(_clock, power, zone.position.y, zone.end.y)
	_rings.set_instance_transform(_slot, transform_)
	_rings.set_instance_custom_data(_slot, data)
	for i in DROPS:
		var index := _slot * DROPS + i
		_spray.set_instance_transform(index, transform_)
		_spray.set_instance_custom_data(index, data)
	_rings.visible_instance_count = maxi(_rings.visible_instance_count, _slot + 1)
	_spray.visible_instance_count = _rings.visible_instance_count * DROPS
	_slot = (_slot + 1) % CAPACITY
	_last = _clock
	set_process(true)

func _process(delta: float) -> void:
	_clock += delta
	if _clock - _last >= 1.0:
		_rings.visible_instance_count = 0
		_spray.visible_instance_count = 0
		_slot = 0
		_clock = 0.0
		set_process(false)
	_rings.mesh.material.set_shader_parameter("clock", _clock)
	_spray.mesh.material.set_shader_parameter("clock", _clock)
