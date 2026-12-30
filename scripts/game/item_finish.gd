extends RefCounted
## A shared model for the stalls, hand, replay and projectile. Dimensions
## below are millimetres. Each finished drawing is built once per type.
## Nothing here chooses the weight, flight, collision or contents of an item.
const LEATHER := Color("784124")
const THREAD := Color("ce9d64")
const CORD := Color("a27643")
const SEAM := Color("56311f")
const LINEN := Color("e9dbbd")
const LIP := Color("c37c4f")
const CLAY := Color("ab6037")
const SLIP := Color("743b27")
const WAX := Color("8d3020")
const BRASS := Color("c5974d")
const IRON := Color("555258")

static var _models := {}
static var _unit := BoxMesh.new().get_mesh_arrays()
var _batch := SurfaceTool.new()
var _basis := Basis.IDENTITY
var _pos := Vector3.ZERO
# The scene shader reads raw vertex colours. Compatibility shades directly
# in sRGB; Forward+ and Mobile expect the paint in linear space.
var _srgb := RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func place(parent: Node3D, type: String, dye := -1) -> void:
	if not _models.has(type):
		_models[type] = new()._build(type, dye)
	for mesh: ArrayMesh in _models[type]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)

func _start(material: String) -> void:
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_batch.set_material(VoxelArt.material(material))

func _finish() -> ArrayMesh:
	_batch.index()
	return _batch.commit()

func _box(at: Vector3, size: Vector3, color: Color, axes := Basis.IDENTITY) -> void:
	var points: PackedVector3Array = _unit[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = _unit[Mesh.ARRAY_NORMAL]
	_batch.set_color(color if _srgb else color.srgb_to_linear())
	for i in _unit[Mesh.ARRAY_INDEX]:
		_batch.set_normal(axes * normals[i])
		_batch.add_vertex((at + axes * (points[i] * size)) * 0.001)

func _bar(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var up := Vector3.BACK if absf(axis.z) < 0.95 else Vector3.UP
	_box((a + b) * 0.5, Vector3(width, depth, a.distance_to(b) + 2), color, Basis.looking_at(axis, up))

## Join adjacent stepped rings, including the end faces. Each profile entry
## gives the height, radius and finish of the band that starts at that point.
func _turn(profile: Array, facets := 12) -> void:
	var prev := PackedVector3Array()
	var next := PackedVector3Array()
	prev.resize(facets)
	next.resize(facets)
	var dirs := PackedVector3Array()
	for i in facets:
		var angle := TAU * (i + 0.5) / facets
		dirs.append(Vector3(sin(angle), 0, cos(angle)))
	for j in profile.size():
		var row: Array = profile[j]
		for i in facets:
			next[i] = (_pos + _basis * (dirs[i] * float(row[1]) + Vector3.UP * float(row[0]))) * 0.001
		if j > 0:
			var c: Color = profile[j-1][2]
			_batch.set_color(c if _srgb else c.srgb_to_linear())
			for i in facets:
				var k := (i+1) % facets
				var a := prev[i]
				var b := prev[k]
				var d := next[i]
				var e := next[k]
				var normal := (e - a).cross(d - b).normalized()
				_batch.set_normal(normal)
				if a != b:
					_batch.add_vertex(a)
					_batch.add_vertex(e)
					_batch.add_vertex(b)
				if d != e:
					_batch.add_vertex(a)
					_batch.add_vertex(d)
					_batch.add_vertex(e)
		var swap := prev
		prev = next
		next = swap

func _build(type: String, dye: int) -> Array:
	match type:
		"bandage":
			_start("cloth@0.6")
			_bandage()
		"bread":
			_start("straw@1.2")
			_basis = Basis.from_scale(Vector3(1.0, 1.0, 0.65))
			_turn([[-50,0,SEAM],[-50,93,Color("904823")],[-30,126,Color("b26028")],
				[5,140,Color("ca7832")],[35,132,Color("d78a3b")],[56,110,Color("dc974c")],
				[75,78,Color("dea25a")],[75,0]], 16)
			var loaf := _finish()
			_start("straw@0.55")
			for i in range(-1, 2):
				var at := Vector3(44 * i, 75, 0)
				var skew := Basis(Vector3.UP, -0.36)
				_box(at, Vector3(17, 6, 64), Color("984820"), skew)
				_box(at + Vector3(-4, 3, 0), Vector3(8, 7, 57), Color("f6ce8c"), skew)
			return [loaf, _finish()]
		"waterskin":
			_start("wood@0.8")
			_waterskin()
		"wine":
			_start("terracotta@0.8")
			_wine()
		"coin":
			_start("gold@0.6")
			_turn([[-14,0,BRASS],[-14,55,Color("9f6827")],[-10,60,BRASS],[9,60,Color("ebbe69")],
				[14,55,BRASS],[14,47,Color("a27232")],[10,44,Color("d9a446")],[10,0]], 16)
			for i in 8:
				var rot := Basis(Vector3.UP, i * TAU / 8.0)
				_box(rot * Vector3(0, 11, 27), Vector3(8, 5, 19), Color("f2ca79"), rot)
			_box(Vector3(0,11,0), Vector3(21,6,21), Color("f2ca79"))
		"tomato":
			_start("cloth@0.65")
			_turn([[-49,0,WAX],[-49,22,WAX],[-34,44,Color("b53821")],[-13,53,Color("cb4328")],
				[22,53,Color("cf4a2c")],[44,34,Color("b43b23")],[46,0]])
			for i in 5:
				var rot := Basis(Vector3.UP, i * TAU / 5.0)
				_box(rot * Vector3(0, 46, 13), Vector3(12,6,28), Color("56703e"), rot)
			_box(Vector3(0,52,0),Vector3(8,20,8),Color("434926"))
		"pot_anvil":
			_start("iron@1.2")
			_box(Vector3(0,-35,0),Vector3(219,30,141),IRON)
			_box(Vector3(0,-10,0),Vector3(172,22,122),Color("494548"))
			_box(Vector3(0,34,0),Vector3(124,72,94),Color("413f44"))
			_box(Vector3(0,73,0),Vector3(183,30,121),IRON)
			_box(Vector3(-25,113,0),Vector3(249,55,141),Color("514e51"))
			_box(Vector3(-25,149,0),Vector3(249,20,141),Color("817d7b"))
			for i in 4:
				_box(Vector3(113+i*29,124+i*6,0),Vector3(30,67-i*14,108-i*22),IRON.lightened(i*0.025))
		_:
			_start("terracotta@0.84")
			_pot(type, Color.hex((dye << 8) | 255))
	return [_finish()]

func _bandage() -> void:
	# Tight linen roll around a hollow core. Bands on both ends trace
	# the individual layers. The loose end folds forward onto the table.
	_basis = Basis(Vector3.RIGHT, PI * 0.5)
	var face := Color("f5e8cb")
	var fold := Color("c3ad89")
	var rows := [[-60,0,SEAM],[-60,15,fold]]
	for r in [18,29,40,51]:
		rows.append([-62,r,face])
		rows.append([-62,r+7,fold])
	rows.append([-60,60,LINEN])
	rows.append([-54,62,fold])
	rows.append([-48,62,LINEN])
	rows.append([46,62,fold])
	rows.append([51,62,LINEN])
	rows.append([60,60,fold])
	for r in [58,47,36,25]:
		rows.append([62,r,face])
		rows.append([62,r-7,fold])
	rows.append([60,15,SEAM])
	rows.append([60,0])
	_turn(rows, 16)
	_box(Vector3(42,-60,0), Vector3(104,9,113), LINEN)
	_box(Vector3(93,-61,0),Vector3(10,12,113),face)
	_box(Vector3(76,-55,0),Vector3(5,3,113),WAX)
	_box(Vector3(68,-55,0),Vector3(3,3,113),WAX)
	_box(Vector3(6,-66,0),Vector3(100,6,115),fold)

func _waterskin() -> void:
	_basis = Basis.from_scale(Vector3(1.0, 1.0, 0.69))
	_turn([[-130,0,SEAM],[-130,49,LEATHER],[-109,74,Color("8e5130")],
		[-63,86,Color("965936")],[12,80,Color("8f5330")],[46,58,LEATHER],
		[68,27,SEAM],[110,22,CORD],[115,29,THREAD],[123,27,LEATHER],[124,19,LEATHER],[144,19,CORD],[144,0]])
	for s in [-1,1]:
		_bar(Vector3(s*60,39,0),Vector3(s*92,6,0),11,19,SEAM)
		_bar(Vector3(s*92,6,0),Vector3(s*94,98,0),11,19,LEATHER)
		_bar(Vector3(s*94,98,0),Vector3(s*17,90,0),11,19,LEATHER)
		_bar(Vector3(s*66,29,0),Vector3(s*75,-73,0),18,43,SEAM)
		for j in 7:
			_box(Vector3(s*(67+j*1.3),24-15*j,22),Vector3(7,5,4),THREAD)
		_box(Vector3(s*87,15,0),Vector3(12,13,22),BRASS)
	_box(Vector3(0,88,0),Vector3(59,18,44),CORD)
	_box(Vector3(0,90,0),Vector3(62,6,47),THREAD)

func _wine() -> void:
	_turn([[-99,0,SLIP],[-99,39,SLIP],[-86,42,CLAY],[-72,48,CLAY],[-33,72,SLIP],
		[-14,74,Color("62333a")],[14,74,LINEN],[22,74,SLIP],[50,66,CLAY],[72,47,CLAY],
		[99,25,SLIP],[135,24,LIP],[136,33,CLAY],[151,33,LIP],[151,21,WAX],[168,21,WAX],[168,0]])
	for s in [-1,1]:
		_bar(Vector3(24*s,116,0), Vector3(63*s,105,0), 13,21,SLIP)
		_bar(Vector3(63*s,105,0),Vector3(59*s,55,0), 13,21,CLAY)
	_box(Vector3(0,142,29), Vector3(17,22,12), WAX)

func _pot(type: String, dye: Color) -> void:
	var short := type in ["pot_thunder","pot_caltrops","pot_nail","pot_honey","pot_bees"]
	var dark := type in ["pot_thunder","pot_nail","pot_smoke","pot_caltrops"]
	var body := Color("694536") if dark else CLAY
	var trim := Color("dfbe83") if not dark else BRASS
	var paint := dye.lerp(body, 0.18)
	var brim := 58 if short else 38
	var foot := 64 if short else 47
	var belt := 95 if short else 88
	_turn([[-90,0,SEAM],[-90,foot,body],[-80,foot,SLIP],[-77,foot-5,body],
		[-56,belt-10,body],[-31,belt,SLIP],[-25,belt,trim],[-21,belt,paint],
		[12,belt,trim],[16,belt,SLIP],[23,belt,body],[45,belt-6,body],
		[72,brim+3,SLIP],[82,brim-6,body],[97,brim-6,CORD],
		[97,brim+4,body],[110,brim+4,trim],[113,brim+1,SEAM],[113,brim-4,paint],
		[121,brim-4,paint],[134,brim-12,paint],[134,0]])
	# Glaze and carved slip on the widest band. Tenon-like details
	# follow the facets. No detached icons or transparent labels.
	var radius := float(belt) * cos(PI/12.0)
	for i in 12:
		var rot := Basis(Vector3.UP, i * TAU / 12.0)
		if type in ["pot_honey","pot_bees"]:
			_box(rot * Vector3(0,-16,radius),Vector3(18,24 if i%2==0 else 12,4),paint.lightened(.17),rot)
		elif dark:
			_box(rot * Vector3(0,-4,radius),Vector3(10,10,5),trim,rot * Basis(Vector3.BACK, PI/4.0))
		else:
			_box(rot * Vector3(0,-4,radius),Vector3(7,24,4),trim,rot * Basis(Vector3.BACK, .52 if i%2==0 else -.52))
	for s in [-1,1]:
		var neck := Vector3(s*(brim-10),87,0)
		var ear := Vector3(93*s,71,0)
		_bar(neck,ear,12,20,body)
		_bar(ear,Vector3(73*s,31,0),12,20,body)
	_box(Vector3(0,135,0),Vector3(30,7,30),trim,Basis(Vector3.UP,PI/4.0))
