extends RefCounted
## The honey pot and the mystery hive share one drawing. Coordinates in
## millimetres, head towards -Z. No per-bee nodes, colliders or timers.
const FUR := Color("bb7226")
const HONEY := Color("e5a537")
const PALE := Color("efc26a")
const UMBER := Color("492e1b")
const SHELL := Color("291e19")
const EYE := Color("171820")
const WING := Color("ddd9bf")
const VEIN := Color("a4987e")

static var _mesh: ArrayMesh
static var _unit := BoxMesh.new().get_mesh_arrays()
var _batch := SurfaceTool.new()
var _srgb := RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func mesh() -> ArrayMesh:
	if not _mesh:
		_mesh = new()._make()
	return _mesh

# Pitch into a dive, but keep the wings above the back when flying straight
# up or hovering. Phase and size vary without drawing combat random numbers.
static func pose(mm: MultiMesh, i: int, p: Vector3, velocity: Vector3, clock: float) -> void:
	var phase := float(i) * 2.399963
	mm.set_instance_transform(i, flight(p, velocity, clock, phase))
	mm.set_instance_custom_data(i, stroke(clock, phase))

static func flight(p: Vector3, velocity: Vector3, clock: float, phase: float) -> Transform3D:
	var drift := clock * 5.7 + phase
	var forward := Vector3(velocity.x, 0.0, velocity.z)
	if forward.length_squared() < 0.0025:
		forward = Vector3(cos(phase), 0, sin(phase))
	else:
		forward = forward.normalized()
	forward.y = clampf(velocity.y * 0.24, -0.92, 0.68) + 0.06 * cos(drift)
	var axes := Basis.looking_at(forward, Vector3.UP)
	axes = axes * Basis(Vector3.FORWARD, 0.22 * sin(drift))
	var size := 1.0 + sin(phase) * 0.065
	return Transform3D(axes.scaled(Vector3.ONE * size), p)

static func stroke(clock: float, phase: float) -> Color:
	var beat := 0.43 + 0.71 * sin(clock * (56.0 + 5.0 * sin(phase)) + phase)
	return Color(cos(beat), sin(beat), 0, 0)

func _paint(tint: Color, side := 0.0, rough := 0.78) -> void:
	_batch.set_color(tint if _srgb else tint.srgb_to_linear())
	_batch.set_uv(Vector2(side, rough))

func _box(at: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	var points: PackedVector3Array = _unit[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = _unit[Mesh.ARRAY_NORMAL]
	for i in _unit[Mesh.ARRAY_INDEX]:
		_batch.set_normal(axes * normals[i])
		_batch.add_vertex((at + axes * (points[i] * size)) * 0.001)

func _bar(a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var dir := (b-a).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.96 else Vector3.BACK
	_box((a+b) * 0.5, Vector3(width, depth, a.distance_to(b) + 0.5), Basis.looking_at(dir, up))

# Eight faces per band leave a broad, flat back and a stepped/chamfered
# silhouette. Join neighbouring bands so there are no hidden end caps.
func _body() -> void:
	# Z, centre Y, half width, half height, tint towards next ring
	var rings := [
		[-40, 1, 0, 0, UMBER], [-39, 1, 8, 7, SHELL], [-35, 2, 12, 11, UMBER],
		[-25, 2, 12, 11, SHELL], [-21, 1, 9, 9, PALE], [-18, 2, 14, 14, HONEY],
		[-12, 2, 16, 15, FUR], [-3, 2, 16, 15, HONEY], [2, 1, 13, 12, UMBER],
		[6, 0, 10, 10, SHELL], [9, 0, 14, 13, HONEY], [15, 0, 16, 15, PALE],
		[17, 0, 16, 15, SHELL], [22, -1, 16, 15, HONEY], [28, -2, 14, 13, SHELL],
		[32, -3, 12, 11, HONEY], [37, -4, 9, 8, SHELL], [41, -5, 5, 4, SHELL],
		[44, -6, 0, 0, SHELL]]
	var last := PackedVector3Array()
	for j in rings.size():
		var row: Array = rings[j]
		var ring := PackedVector3Array()
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			ring.append(Vector3(row[2] * cos(a), row[1] + row[3] * sin(a), row[0]) * 0.001)
		if j > 0:
			var tint: Color = rings[j-1][4]
			for i in 8:
				var k := (i + 1) % 8
				var a := last[i]
				var b := ring[i]
				var c := ring[k]
				var d := last[k]
				var normal := (c-a).cross(b-d).normalized()
				_paint(tint.darkened(maxf(0.0, -normal.y) * 0.18))
				_batch.set_normal(normal)
				if b != c:
					_batch.add_vertex(a)
					_batch.add_vertex(b)
					_batch.add_vertex(c)
				if a != d:
					_batch.add_vertex(a)
					_batch.add_vertex(c)
					_batch.add_vertex(d)
		last = ring

func _wing(s: float) -> void:
	# The hinge is shared with bee.gdshader. Thin ivory plates keep their
	# contour against the sand without sorting dozens of transparent faces.
	_paint(WING, s, 0.4)
	for panel in [[10,19,-12,0], [19,29,-12,7], [29,42,-10,11], [42,51,-8,10], [51,57,-5,6]]:
		var x: float = (panel[0] + panel[1]) * 0.5
		var z: float = (panel[2] + panel[3]) * 0.5
		_box(Vector3(s*x, 13, z), Vector3(panel[1] - panel[0], 1.45, panel[3] - panel[2]))
	_paint(VEIN, s, 0.45)
	_bar(Vector3(s*11,13,-10), Vector3(s*52,13,-4), 1.3, 1.8)
	_bar(Vector3(s*23,13,-8), Vector3(s*43,13,8), 1, 1.8)
	_bar(Vector3(s*34,13,1), Vector3(s*47,13,-4), 1, 1.8)

func _features(s: float) -> void:
	_paint(EYE, 0, 0.24)
	_box(Vector3(s*10, 3, -33), Vector3(7, 14, 10), Basis(Vector3.UP, -s*0.36))
	_paint(Color("aba494"))
	_box(Vector3(s*12, 6, -37), Vector3(2.2, 2.2, 2.2))
	_paint(SHELL)
	_bar(Vector3(s*4,7,-36), Vector3(s*6,14,-43), 2, 2)
	_bar(Vector3(s*6,14,-43), Vector3(s*12,17,-46), 2, 2)
	# Folded legs with the amber pollen baskets on the hind pair.
	for j in 3:
		var z := float(j) * 10.0 - 18.0
		var joint := Vector3(s*(14+j*2), -13, z+(j-1)*5)
		var tip := Vector3(s*(10+j*3), -20, z+j*6)
		_bar(Vector3(s*8, -5, z), joint, 3, 3)
		_bar(joint, tip, 2.5, 2.5)
	_paint(FUR)
	_box(Vector3(s*18, -15, 9), Vector3(5, 5, 7), Basis(Vector3.RIGHT, 0.45))

func _make() -> ArrayMesh:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bee.gdshader")
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_batch.set_material(mat)
	_body()
	for side in [-1.0, 1.0]:
		_features(side)
		_wing(side)
	_batch.index()
	return _batch.commit()

# The mystery amphora has one travelling cloud, then just a timer on each
# target. Only those purely visual bees get an orbit here. Honey-pot bees
# always use their actual positions, including dives and shield transport.
static func cloud(mm: MultiMesh, start: int, count: int, center: Vector3, radius: float, clock: float) -> void:
	for j in count:
		var phase := float(start+j) * 2.399963
		var angle := phase + clock * (4.3 + 0.8 * sin(phase))
		var r := radius * (0.75 + 0.19 * cos(2.0 * phase + clock * 2.0))
		var climb := 1.7 * angle + phase
		var offset := Vector3(cos(angle) * r, 0.74 * radius * sin(climb), sin(angle) * r)
		var direction := Vector3(-sin(angle), 1.5 * cos(climb), cos(angle))
		pose(mm, start+j, center + offset, direction, clock)
