extends RefCounted
## Cosmetic ids travel as part of the existing look. The save only stores
## picker indices. Never put these stamps in a design, damage or hit data.
const LABELS := {
	"weave_key": "Greek key", "weave_points": "Spear points", "weave_twin": "Twin border",
	"ink_vine": "Olive branch", "ink_wave": "Black tide", "ink_sun": "Sun wheel",
	"scar_claw": "Claw marks", "scar_slash": "Blade scar",
	"etch_sun": "Solar rays", "etch_wing": "Eagle wings", "etch_reed": "Crossed reeds",
	"helm_bronze": "Burnished brass", "helm_iron": "Black iron", "helm_laurel": "Olive leaves"
}
# Seven rows of seven stitches on a leather badge at the front of the belt.
# Order follows the victory records by actual bout, independent of route.
const TROPHIES := ["", "seal_eye", "seal_fang", "seal_tusk", "seal_stone",
	"seal_wing", "seal_hound", "seal_nail", "seal_horns", "seal_mane", "seal_peak",
	"seal_flame", "seal_snake", "seal_gaze", "seal_sting", "seal_coils", "seal_scale"]
const SEALS := [
	[], [0, 28, 34, 73, 34, 28, 0], [126, 119, 99, 34, 34, 20, 0],
	[0, 65, 65, 65, 99, 54, 28], [28, 34, 65, 93, 85, 65, 127],
	[127, 66, 60, 18, 28, 8, 0], [73, 73, 73, 73, 42, 28, 8],
	[62, 28, 8, 8, 8, 8, 0], [65, 65, 99, 62, 28, 8, 8],
	[28, 62, 107, 65, 107, 62, 28], [8, 20, 42, 73, 8, 28, 62],
	[4, 8, 26, 54, 119, 54, 28], [30, 32, 32, 28, 2, 2, 60],
	[28, 34, 73, 73, 73, 34, 28], [28, 66, 73, 89, 73, 34, 28],
	[73, 42, 93, 42, 73, 42, 28], [8, 20, 42, 85, 42, 20, 8]
]
const SLOTS := {
	"weave": ["", "weave_key", "weave_points", "weave_twin"],
	"ink": ["", "ink_vine", "ink_wave", "ink_sun"],
	"scar": ["", "scar_claw", "scar_slash"],
	"etch": ["", "etch_sun", "etch_wing", "etch_reed"],
	"helm": ["", "helm_bronze", "helm_iron", "helm_laurel"],
	"seal": TROPHIES
}
const FLAX := Color("d1b980")
const BRASS := Color("be904b")
const IRON := Color("312f2a")
const INK := Color("302e29")
const BLEACHED := Color("dcbb9d")
const PARTY := [Color("d9b45f"), Color("83acbb"), Color("a7ba7a"), Color("d38a66"),
	Color("b797b3"), Color("71b2a4"), Color("d6ceaa"), Color("ad7468")]

static func read(ids: Array, party: int) -> Dictionary:
	var out := {}
	if party > 0 and party <= PARTY.size():
		out.party = party
	for id in ids:
		if not (id is String):
			continue
		var slot := String(id).get_slice("_", 0)
		if SLOTS.has(slot) and SLOTS[slot].has(id):
			out[slot] = SLOTS[slot].find(id)
	return out

static func thread(style: int, x: int, y: int) -> bool:
	# Keep the motifs legible in the ten-cell wide cape.
	match style:
		1: return (int([7, 1, 13, 4][posmod(y, 4)]) & (1 << posmod(x, 4))) != 0
		2: return posmod(y, 3) == absi(posmod(x, 4) - 2)
		3: return posmod(y, 4) in [0, 2]
	return false

static func _badge(seal: int, x: float, h: float) -> Color:
	var ix := roundi(x / 0.014) + 3
	var iy := roundi((1.015 - h) / 0.014) + 3
	if ix >= 0 and ix <= 6 and iy >= 0 and iy <= 6:
		return FLAX if int(SEALS[seal][iy]) & (1 << ix) else IRON
	return Color.TRANSPARENT

# A pigment and its opacity at a point of the resting body in metres.
static func _mark(slot: String, style: int, q: Vector3, at: Vector3) -> Color:
	var angle := atan2(q.x, q.z)
	match slot:
		"ink":
			if q.y < -0.087 or q.y > 0.114:
				return Color.TRANSPARENT
			var x := angle * 0.085
			var line := false
			match style:
				1:
					# A climbing stem with opposite pairs of leaves.
					var u := x + 0.03 + 0.24 * q.y
					var t := fposmod(q.y - absf(u) * 0.69, 0.044) - 0.022
					line = absf(u) < 0.009 or (absf(u) < 0.071 and absf(t) < 0.013 * sin(absf(u) * 44.0))
				2:
					var fold := q.y - 0.023 * sin(angle * 4.0)
					line = absf(fold) < 0.018 or absf(fold - 0.056) < 0.009
				3:
					var uv := Vector2(x + 0.045, q.y - 0.02)
					var radius := uv.length()
					line = absf(radius - 0.045) < 0.01 or radius < 0.021 or (radius > 0.056 and radius < 0.089 and cos(uv.angle() * 10.0) > 0.18)
			if line:
				return Color(INK, 0.74)
		"party":
			if q.y > -0.009 and q.y < 0.08:
				var u := posmod(roundi(angle * 8.0), 8)
				var stripe := u < 2 or (style > 4 and u == 4)
				return Color(IRON if stripe else PARTY[style - 1], 0.93)
		"weave":
			if at.y > 0.655 and at.y < 0.745 and thread(style, roundi(12.0 * angle), roundi((at.y - 0.655) * 70.0)):
				return Color(FLAX, 0.72)
		"scar":
			if q.z > 0.025 and at.x > -0.185 and at.x < -0.018:
				var d := at.y - 1.289 - (0.58 if style == 1 else -0.53) * (at.x + 0.1) + 0.006 * cos(at.x * 64.0)
				var gap := minf(absf(d), absf(absf(d) - 0.05)) if style == 1 else absf(d)
				if gap < 0.013:
					return Color(BLEACHED if d > 0.0 else Color("9c6354"), 0.49)
		"seal":
			if q.z > 0.03:
				return _badge(style, at.x, at.y)
	return Color.TRANSPARENT

const AREAS := {"torso": ["scar", "seal"], "upperArmR": ["ink"], "upperArmL": ["party"], "thighR": ["weave"], "thighL": ["weave"]}
# Cache only sparse masks. Their contents are independent of the bearer's
# skin and of his injuries. Never mutate the shared prewarmed layout.
static var _masks := {}
static func _mask(part: String, build: String, p: VoxelPart, d: Dictionary, slot: String, style: int) -> Dictionary:
	var key := "%s/%s/%s/%s" % [build, part, slot, style]
	if _masks.has(key):
		return _masks[key]
	var colors := {}
	var cells: PackedInt32Array = d.cells
	var origin: Array = p.def.pos
	var center := Vector3(origin[0], origin[1], origin[2])
	var corner := Vector3(p.grid) - Vector3.ONE * 0.5
	for s in cells.size() / 9:
		var i := s * 9
		var q := (Vector3(cells[i], cells[i + 1], cells[i + 2]) - corner) * (p.vf * 0.5)
		var dye := _mark(slot, style, q, q + center)
		if dye.a > 0.0:
			colors[s] = dye
	_masks[key] = colors
	return colors

static func finish(p: VoxelPart, build: String, d: Dictionary, style: Dictionary, own: PackedColorArray, buf: PackedFloat32Array) -> void:
	if style.is_empty() or not AREAS.has(p.part_name):
		return
	for slot in AREAS[p.part_name]:
		if not style.has(slot):
			continue
		var mask := _mask(p.part_name, build, p, d, slot, style[slot])
		for s: int in mask:
			var dye: Color = mask[s]
			var c := own[s].lerp(dye, dye.a)
			c.a = own[s].a
			own[s] = c
			if not buf.is_empty():
				buf[s * 20 + 12] = c.r
				buf[s * 20 + 13] = c.g
				buf[s * 20 + 14] = c.b

static func alternate(p: VoxelPart, style: Dictionary, i: int) -> Color:
	var org: Array = p.def.pos
	var q := p.local_of(i) / p.part_scale
	for slot in AREAS[p.part_name]:
		if style.has(slot):
			var dye := _mark(slot, style[slot], q, q + Vector3(org[0], org[1], org[2]))
			if dye.a > 0.0:
				return p.colors[i].lerp(Color(dye, 1.0), dye.a)
	return p.colors[i]

static func cape(style: Dictionary, dye: Color, cells: Array, looks: Array) -> void:
	var weave: int = style.get("weave", 0)
	var hem := 10
	for cell in cells:
		hem = mini(hem, int(cell[1]))
	for i in cells.size():
		var c: Array = cells[i]
		if int(c[2]) > 0:
			continue # bronze clasp
		var row := 10 - int(c[1])
		var x := int(c[0]) + 1
		var pigment := dye
		if weave > 0:
			# Keep the colour of the drape visible from a distance.
			# Reserve the bright thread for the hem and bind the edges.
			var h := int(c[1]) - hem
			var depth := 4 if weave == 1 else 3
			if h < depth and thread(weave, mini(x, 9 - x), depth - 1 - h):
				pigment = dye.lerp(BRASS, 0.52)
			elif x in [0, 9] or h == 0:
				pigment = dye.lerp(BRASS, 0.23)
		if style.has("party") and row in [1, 2] and x in [4, 5]:
			pigment = dye.lerp(PARTY[style.party - 1], 0.81)
		var k := 0.74 + (looks[i][0] as Color).v * 0.41
		looks[i][0] = Color(pigment.r * k, pigment.g * k, pigment.b * k)

static func shield(style: int, vox: Array, box: AABB) -> Dictionary:
	# Use the front of the fighter's actual design, including custom shields.
	var out := {}
	var half := box.size * 0.5
	var mid := box.get_center()
	for i in vox.size():
		var v: Array = vox[i]
		if v[4] == "grip" or v[2] < mid.z:
			continue
		var x := absf((v[0] - mid.x) / maxf(1.0, half.x))
		var y: float = (v[1] - mid.y) / maxf(1.0, half.y)
		var r := Vector2(x, y).length()
		var mark := false
		match style:
			1: mark = r < 0.18 or (r < 0.91 and cos(atan2(y, x) * 8.0) > 0.24)
			2: mark = (x < 0.14 and absf(y) < 0.47) or (x >= 0.14 and x < 0.87 and absf(y - 0.68 * x) < 0.45 and cos((y - 0.68 * x) * 18.0) > -0.16)
			3: mark = absf(absf(y) - x * 0.85) < 0.12 or (x > 0.67 and x < 0.92 and absf(y) < 0.83)
		if mark:
			out[i] = BRASS if r < 0.56 else FLAX
	return out

static func cap_tiles(style: int, cells: Array, looks: Array) -> void:
	for i in cells.size():
		var q: Array = cells[i]
		var edge := posmod(int(q[1]), 3) == 1
		var c: Color = looks[i][0]
		if style == 2:
			looks[i][0] = c.lerp(IRON, 0.34 if edge else 0.68)
		elif edge:
			looks[i][0] = c.lerp(FLAX if style == 3 and int(q[0]) % 2 == 0 else BRASS, 0.85)

static func helmet(style: int, buf: PackedFloat32Array, extras: PackedByteArray, scale: float, plume: int) -> void:
	# Apply to the private copy of the plate buffer so broken plates
	# retain their finish. Leave normal encodings in alpha untouched.
	for i in extras.size():
		var at := i * 20
		var q := Vector3(buf[at+3], buf[at+7], buf[at+11]) / scale
		var angle := atan2(q.x, q.z)
		var c := Color(buf[at+12], buf[at+13], buf[at+14])
		var accent := BRASS if style != 2 else Color("5d6265")
		if extras[i] == plume:
			c = c.lerp([Color("722d1b"), Color("332d29"), Color("535539")][style-1], 0.72)
		elif q.y > -0.005 and q.y < 0.066:
			var line := absf(q.y - 0.028)
			var leaf := sin(absf(angle) * 14.0 - q.y * 86.0) > 0.0
			if line > 0.022 or (leaf if style == 3 else (absf(sin(angle * 9.0)) < 0.28)):
				c = c.lerp(FLAX if style == 3 else accent, 0.87)
			else:
				c = c.lerp(IRON, 0.67)
		elif style == 2:
			c = c.lerp(IRON, 0.42)
		buf[at+12] = c.r
		buf[at+13] = c.g
		buf[at+14] = c.b
