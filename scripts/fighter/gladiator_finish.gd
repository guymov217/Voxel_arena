extends RefCounted
## A gladiator's drawing, in his existing fine cells. The pattern lives on the
## rest lattice, including the small overlaps at the hips and shoulders.
## Only the twelve dye swatches vary with the fighter. Their material codes are
## constant so a wave can prepare its layout without knowing anyone's colours.
const STRIDE := 9
const OWN := 1 << 30
const DYES := 12
const TONES := 10
const ARMOUR := ["manica", "manicaL", "greaves", "helmet", "murmilloHelm", "goldHelmet",
	"skullPlate", "ironJaw", "lorica", "goldLorica"]
static var _patterns := {}

static func body(d: Dictionary, build: String, p: VoxelPart, dye: Color) -> Dictionary:
	var part := String(p.part_name)
	if part.begins_with("shin") or part == "upperArmR":
		return d
	var key := build + "|" + part
	if not _patterns.has(key):
		var cells: PackedInt32Array = d.cells.duplicate()
		var origin: Array = p.def.pos
		var center := Vector3(float(origin[0]), float(origin[1]), float(origin[2]))
		var corner := Vector3(p.grid) - Vector3.ONE * 0.5
		for i in range(0, cells.size(), STRIDE):
			var q := (Vector3(cells[i], cells[i+1], cells[i+2]) - corner) * (p.vf * 0.5)
			cells[i+8] = _pattern(part, q, q + center)
		_patterns[key] = cells
	var out := d.duplicate()
	out.cells = _patterns[key]
	out.gladiator = true
	var palette := []
	for i in DYES:
		# A pale flax warp shows through only on the crests of worn folds.
		var cloth := (dye * (0.60 + i * 0.047)).lerp(Color("bfad8e"), smoothstep(7.0, 11.0, i) * 0.115)
		palette.append([minf(cloth.r, 1.0), minf(cloth.g, 1.0), minf(cloth.b, 1.0), 1, 0])
	for i in TONES:
		var k := 1.0 - 0.038 * i
		palette.append([k, k, k, 0, 1])
	out.palette = palette
	return out

static func _leather(col: Color) -> int:
	return OWN | (2 << 24) | (col.to_rgba32() >> 8)

static func _pattern(part: String, q: Vector3, at: Vector3) -> int:
	var x := at.x
	var h := at.y
	var z := at.z
	var side := absf(x)
	var radial := atan2(q.x, q.z)
	if part.begins_with("forearm"):
		if q.y < 0.056 and q.y > -0.117:
			if absf(q.y - 0.002) < 0.01 or absf(q.y + 0.09) < 0.008:
				return _leather(Color("a87140"))
			var line := fposmod(q.y + 0.009 * cos(radial), 0.04)
			var burnish := smoothstep(0.003, 0.033, line) * (0.72 + 0.24 * cos(radial * 3.0 + q.y * 24.0))
			return _leather(Color("3b2118").lerp(Color("955c37"), burnish))
		return 0
	if part == "upperArmL":
		if q.y > 0.003 and q.y < 0.07:
			if q.y < 0.018 or q.y > 0.053 or absf(sin(radial * 4.0)) < 0.36:
				return _leather(Color("a36c36"))
			return 6  # arm band dyed to match the fighter's cloth
		return 0
	# The gilt clasp, belt and riveted leather tabs follow the waist.
	if h > 0.969 and h < 1.062:
		var buckle := maxf(side / 0.049, absf(h - 1.015) / 0.039)
		if z > 0.015 and buckle < 1.12:
			if buckle < 0.67:
				return _leather(Color("5b3521") if buckle > 0.36 else Color("c5914e"))
			return _leather(Color("c89352") if h > 1.014 else Color("96632e"))
		if h < 0.985 or h > 1.048:
			return _leather(Color("884e29"))
		if absf(h - 1.015) < 0.012 and absf(fposmod(13.0 * radial + 1.57, TAU) - PI) < 0.58:
			return _leather(Color("b37b43"))
		return _leather(Color("49271b").lerp(Color("794326"), 0.5 + 0.4 * sin(15.0 * radial)))
	if h <= 0.969 and h > 0.626:
		var angle := atan2(x, z * 1.24)
		var panel := fposmod(x / 0.068 + 0.5, 1.0)
		var hem := 0.802 + 0.029 * absf(2.0 * panel - 1.0)
		if h > hem:
			if panel < 0.103 or panel > 0.897:
				return _leather(Color("2f1912"))
			if h < hem + 0.018:
				return _leather(Color("965729"))
			if absf(panel - 0.5) < 0.096 and absf(h - 0.926) < 0.008:
				return _leather(Color("b8814a"))
			var rub := smoothstep(0.28, 0.45, absf(panel - 0.5)) * (0.71 + 0.23 * sin(x * 47.0 + h * 19.0))
			var panel_col := Color("381d15").lerp(Color("724127"), 0.16 + 0.53 * sin(PI * panel))
			return _leather(panel_col.lerp(Color("a3673d"), rub))
		if h < 0.652:
			return _leather(Color("b17e44") if h < 0.64 else Color("491d15"))
		if h < 0.687:
			return 3 + roundi(1.6 * cos(17.0 * angle))
		var fold := cos(17.0 * angle + h * 20.0 + 0.6 * sin(5.0 * angle))
		return clampi(7 + roundi(3.5 * fold + 1.5 * sin(13.0 * angle - 17.0 * h)), 1, DYES)
	if part != "torso":
		return 0
	# A baldric, with the clasp on the front only. Replace the older
	# coarsely mapped strap with the fighter's own skin away from the band.
	var along := h - 1.23
	var d := x - (0.018 + 0.795 * along - 0.09 * along * along)
	if absf(d) < 0.061:
		var seal := Vector2(d * 0.79, (h - 1.291) * 1.16 + d * 0.49).length()
		if z > 0.0 and seal < 0.048:
			if seal > 0.034:
				return _leather(Color("ae8046"))
			if seal > 0.025:
				return _leather(Color("613916"))
			return _leather(Color("855029") if seal > 0.012 else Color("be874e"))
		if absf(d) > 0.042:
			var wear := 0.34 + 0.22 * sin(29.0 * h) + 0.12 * cos(32.0 * x)
			return _leather(Color("683921").lerp(Color("c38e57"), wear))
		if absf(h - 1.133) < 0.009 or absf(h - 1.398) < 0.007:
			return _leather(Color("9f6633"))
		return _leather(Color("59301f") * (0.96 + 0.12 * sin(h * 42.0 + d * 48.0)))
	var chest := 1.0 - smoothstep(0.002, 0.039, absf(h - 1.275 - 0.025 * cos(23.0 * x)))
	var folds := 0.5 + 0.5 * cos(55.0 * (h - 1.084) + 0.4 * cos(x * 22.0))
	var waist := (1.0 - smoothstep(0.065, 0.13, side)) * (1.0 - smoothstep(1.18, 1.28, h))
	var center := 1.0 - smoothstep(0, 0.032, side)
	var tone := (6.0 * chest + 4.0 * waist * folds + 4.0 * center) * smoothstep(0.03, 0.12, z)
	return DYES + 1 + clampi(roundi(tone), 0, TONES - 1)

## The existing cached shell carries the whole finish. Rim wear is brightest
## on the rolled lip, leaving the original hinges, rivets and trim on top.
static func plate(id: String, part: String, q: Vector3, col: Color, rim := false) -> Color:
	var phi := atan2(q.x, q.z)
	var greave := id == "greaves"
	var u := q.y + (0.013 * cos(phi) if greave else 0.005 * sin(phi))
	var patina := 0.48 + 0.15 * sin(4.7 * phi - 23.0 * q.y) + 0.24 * sin(8.0 * phi - 13.0 * q.y)
	if part in ["torso", "head"]:
		var gold := id.begins_with("gold")
		var bronze := id in ["helmet", "murmilloHelm"]
		var polish := Color("edcd85") if gold else (Color("d8ac72") if bronze else Color("beb7ab"))
		var scuff := sin(q.x * 29.0 + 11.0 * q.y) * sin(q.y * 52.0 - 31.0 * q.z)
		var cast := clampf(patina + 0.16 * scuff, 0.0, 1.0)
		# Keep the authored variation between adjacent overlapping plates.
		var shade := Color("9c652e") if gold else (Color("594229") if bronze else Color("343b40"))
		var finish := col.lerp(shade, 0.31 - 0.22 * cast)
		if rim:
			return finish.lerp(polish, 0.28 + 0.16 * cast)
		if part == "head":
			# Rolled band over the brow and a dark line just under it.
			var lip := q.y - 0.054 - 0.016 * cos(phi)
			if absf(lip) < 0.011:
				return finish.lerp(polish, 0.59)
			if lip < -0.011 and lip > -0.031:
				return finish.darkened(0.27)
		else:
			var edge := absf(q.x) - 0.056 - 0.29 * q.y
			if gold and q.z > 0.06:
				# Paired chased arcs rise from the buckle to the shoulders.
				if absf(edge) < 0.012:
					return finish.lerp(polish, 0.61)
				if edge > 0.012 and edge < 0.033:
					return finish.darkened(0.22)
		return finish
	if greave:
		var high := smoothstep(0.08, 0.125, u)
		var d := absf(absf(phi) - (0.14 + high * 0.51))
		if d < 0.10 or absf(u - 0.149) < 0.013 or absf(u + 0.112) < 0.01:
			return col.lerp(Color("d4a467"), 0.72)
		if d < 0.21:
			return col.lerp(Color("5a3522"), 0.8)
		return col.lerp(Color("77462b").lerp(Color("b97d42"), patina), 0.79)
	var edge := 0.14 if part.begins_with("upper") else 0.126
	var h := fposmod(u + 0.003, 0.062)
	if u > edge or u < -0.13 or absf(u - 0.05) < 0.01:
		return col.lerp(Color("733d21").lerp(Color("c69e5b"), patina), 0.91)
	if h < 0.016:
		return col.lerp(Color("5e6565"), 0.8)
	if h > 0.048:
		return col.lerp(Color("a3a09a"), 0.8)
	return col.lerp(Color("62676b").lerp(Color("888d8e"), patina), 0.78)
