extends RefCounted
## The school between bouts. The canopy is carried by the perimeter wall,
## and the market shades by their stalls. Every surface is display only.
## Cache the geometry once for every return through the gate.
## No physics nodes or shared random state.

const LINEN := Color("cfc5ad")
const MADDER := Color("8b3528")
const OAK := Color("62412b")
const ROPE := Color("a17e52")
const BRASS := Color("c19552")
const SHADE := {"smith": Color("803726"), "market": Color("45635f"),
	"physician": Color("d6c7a9"), "trainer": Color("91502c")}

static var _court: ArrayMesh
var _timber := SurfaceTool.new()
var _linen := SurfaceTool.new()
var _stone := SurfaceTool.new()
var _standards := SurfaceTool.new()
var _unit := BoxMesh.new().get_mesh_arrays()

static func dress(parent: Node3D) -> void:
	if _court == null:
		_court = new()._build()
	var drawing := MeshInstance3D.new()
	drawing.name = "LudusCourt"
	drawing.mesh = _court
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(drawing)

func _build() -> ArrayMesh:
	for batch: SurfaceTool in [_timber, _linen, _stone, _standards]:
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_timber.set_material(VoxelArt.material("wood@5"))
	_stone.set_material(VoxelArt.material("stone@5"))
	# Thin double-sided linen casts a shadow on the men below. Receiving
	# its own moving shadow produced a dense moiré on the underside.
	var sail := StandardMaterial3D.new()
	sail.cull_mode = BaseMaterial3D.CULL_DISABLED
	sail.disable_receive_shadows = true
	sail.vertex_color_use_as_albedo = true
	sail.roughness = 0.95
	sail.backlight_enabled = true
	sail.backlight = Color(0.21, 0.19, 0.15)
	_linen.set_material(sail)
	var drape := ShaderMaterial.new()
	drape.shader = preload("res://shaders/cloth.gdshader")
	drape.set_shader_parameter("cells", 22.0)
	drape.set_shader_parameter("hanging", true)
	drape.set_shader_parameter("field", MADDER)
	drape.set_shader_parameter("trim", BRASS)
	drape.set_shader_parameter("wave", 0.10)
	_standards.set_material(drape)
	_forecourt()
	for id in SHADE:
		_stall(Yard.STATIONS[id], SHADE[id])
	_gate()
	var mesh := _timber.commit()
	_linen.generate_normals()
	_linen.commit(mesh)
	_stone.commit(mesh)
	_standards.commit(mesh)
	return mesh

func _block(st: SurfaceTool, xf: Transform3D, size: Vector3, color: Color) -> void:
	var points: PackedVector3Array = _unit[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = _unit[Mesh.ARRAY_NORMAL]
	st.set_color(color.srgb_to_linear())
	for i in _unit[Mesh.ARRAY_INDEX]:
		st.set_normal(xf.basis * normals[i])
		st.add_vertex(xf * (points[i] * size))

func _beam(a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var up := Vector3.RIGHT if absf(axis.y) > 0.99 else Vector3.UP
	_block(_timber, Transform3D(Basis.looking_at(axis, up), (a + b) * 0.5),
		Vector3(thickness, thickness, a.distance_to(b)), color)

## Tensioned linen panels. Tie the corners together at both spars and
## draw a few selvedges in between them for tapered patches of sunlight.
func _panel(frame: Transform3D, span: float, length: float, fall: float, col: Color, opening := 0) -> void:
	var rows := []
	for i in 8:
		var u := minf(1.0, i / 6.0)
		var row := []
		var width := span
		if opening > 0:
			width -= 0.22 * maxf(0.0, 1.0 - absf(i - opening) * 0.5)
		for j in 7:
			var v := j / 6.0
			var sag := sin(PI * u) * length * minf(0.045, length * 0.0045) + sin(PI * v) * span * 0.055
			if i == 7:
				sag += 0.26 + 0.07 * sin(PI * v)
			row.append(frame * Vector3((v - 0.5) * width, -fall * u - sag, length * u))
		rows.append(row)
	var dye := col.srgb_to_linear()
	for i in (6 if length > 4.0 else 7):
		for j in 6:
			var corners := [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]]
			_linen.set_color(dye.darkened(0.13 if j in [0, 5] or i == 6 else 0.0))
			for k in [0, 1, 2, 0, 2, 3]:
				_linen.add_vertex(corners[k])

func _forecourt() -> void:
	# Two hawsers on pairs of bollards, well above the camera and the
	# throwing targets. Leave gaps between the sails for slivers of daylight.
	var rear := Vector3(10.6, 6.6, -11.0)
	var front := Vector3(15.0, 5.4, 2.6)
	for p in [rear, front]:
		_beam(Vector3(-p.x, p.y, p.z), p, 0.074, ROPE)
		for side in [-1.0, 1.0]:
			var top := Vector3(side * p.x, p.y, p.z)
			_beam(Vector3(top.x, 1.8, top.z), top + Vector3.UP * 0.4, 0.21, OAK)
			_beam(top - Vector3.UP * 0.14, top + Vector3.UP * 0.14, 0.24, ROPE)
	for j in 7:
		var x := (j - 3) * 2.48
		var color := MADDER if j == 0 or j == 6 else LINEN.darkened(0.04 * (j % 2))
		var start := Transform3D(Basis.IDENTITY, Vector3(x, rear.y, rear.z))
		_panel(start, 2.48, front.z - rear.z, rear.y - front.y, color, [2, 0, 4, 0, 0, 3, 5][j])
	for j in 8:
		var end := Vector3((j - 3.5) * 2.48, front.y, front.z)
		_beam(end - Vector3.FORWARD * 0.08, end + Vector3.FORWARD * 0.12, 0.09, ROPE)

func _stall(station: Dictionary, color: Color) -> void:
	var p := Yard.furniture_at(station)
	var frame := Transform3D(Basis(Vector3.UP, VoxelArt.facing_centre(p)), p)
	# The posts are in the existing furniture footprint, leaving the front
	# open to the merchant and the player. Keep the lowest brace well
	# above shoulder height even when the camera swings up behind a man.
	var roof := frame.translated_local(Vector3.UP * 0.90)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.75
		_beam(frame * Vector3(x, 0, -0.05), roof * Vector3(x, 4.05, -0.05), 0.13, OAK)
		_beam(roof * Vector3(x, 3.05, -0.05), roof * Vector3(x, 3.73, 1.20), 0.09, OAK)
		_beam(roof * Vector3(x, 4.05, -0.05), roof * Vector3(x, 3.39, 2.68), 0.11, OAK)
	for edge in [Vector2(4.05, -0.05), Vector2(3.39, 2.68)]:
		_beam(roof * Vector3(-2.07, edge.x, edge.y), roof * Vector3(2.07, edge.x, edge.y), 0.1, OAK)
		for side in [-1.0, 1.0]:
			var end := roof * Vector3(side * 2.02, edge.x, edge.y)
			_block(_timber, Transform3D(frame.basis, end), Vector3(0.13, 0.16, 0.16), BRASS)
	for j in 5:
		var start := roof.translated_local(Vector3((j - 2) * 0.78, 4.19, -0.32))
		_panel(start, 0.78, 3.15, 0.79, LINEN if j in [1, 3] else color)

func _gate() -> void:
	# A paved threshold recessed flush with the sand. Small variations in
	# the stone and a double terracotta border lead to the sunlit gate.
	var p: Vector3 = Yard.STATIONS.gate.p
	for row in 19:
		for col in range(-3, 4):
			var pos := p + Vector3(col * 0.5, -0.015, -0.25 - row * 0.46)
			var shade := Color("bfa682").darkened((row * 3 + col * 7 + 31) % 11 * 0.009)
			if absi(col) == 3:
				shade = Color("935341") if row % 3 else Color("bb8e5c")
			_block(_stone, Transform3D(Basis.IDENTITY, pos), Vector3(0.491, 0.05, 0.452), shade)
	var cloth := Arena._cloth_strip(1.16, 2.75, 4, 9)
	for side in [-1.0, 1.0]:
		var cap := p + Vector3(side * 1.6, 4.29, -0.35)
		_beam(cap, cap + Vector3.UP * 0.75, 0.12, OAK)
		var rod := cap + Vector3.UP * 0.66
		_beam(rod, rod + Vector3.RIGHT * side * 1.67, 0.09, BRASS)
		var flag := Transform3D(Basis(Vector3.UP, PI), rod + Vector3.RIGHT * side * 0.94)
		_standards.append_from(cloth, 0, flag)
