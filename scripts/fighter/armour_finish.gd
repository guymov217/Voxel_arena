extends RefCounted
## Pigment only. Work in the resting shell, once when FineArmor builds its cache.
## A border, buckle or scale leaves with the plate that owns its voxel.
const IRON := Color("545c63")
const STEEL := Color("8694a1")
const SHADE := Color("34383b")
const LIP := Color("b7b5a7")
const BRASS := Color("bc8b4c")
const BRONZE := Color("986034")
const GOLD := Color("bc8034")
const LIGHT_GOLD := Color("deaf64")
const HIDE := Color("774327")
const BINDING := Color("47281d")
const THREAD := Color("bc8c57")

static func stock(id: String) -> bool:
	return not id.begins_with("custom_") and Armory.sold(id)

## The alternate build draws the physical tiles directly. Its rows are
## larger, so keep the broad borders and closures and skip fine stitches.
static func tile(id: String, x: float, row: int, z: int, last: int, col: Color) -> Color:
	var edge := row == 0 or row == last
	var pin := z > 0 and absf(x) <= 0.5 and row % 2 == 1
	match id:
		"leatherCap", "vambraces", "leatherJerkin":
			if edge or (id == "vambraces" and row == 2):
				return THREAD if pin else BINDING
			return HIDE if posmod(roundi(absf(x)) + z, 4) != 0 else Color("69371f")
		"scaleMail":
			if edge:
				return BINDING
			return BRONZE.lerp(BRASS, 0.15 if posmod(roundi(absf(x)) + z + row, 2) == 0 else 0.68)
		"goldHelmet", "goldLorica":
			return LIGHT_GOLD if edge or pin else GOLD.lerp(BRONZE, 0.36 if row % 2 else 0.07)
		"helmet", "greaves", "cuisses":
			return BRASS if edge else col.lerp(BRONZE, 0.67)
		"ironJaw", "skullPlate", "murmilloHelm":
			if row == 0:
				return BRASS if id != "murmilloHelm" else SHADE
			return col.lerp(IRON, 0.46)
		_:
			if edge or pin:
				return BRASS if pin or row == 0 else LIP.darkened(0.16)
			return col.lerp(STEEL if id.begins_with("steel") else IRON, 0.46)

static func plate(id: String, part: String, q: Vector3, col: Color, rim: bool, row: int) -> Color:
	if part == "head":
		return _helm(id, q, col, rim)
	if part == "torso":
		return _cuirass(id, q, col, rim, row)
	if part.begins_with("shin") or part.begins_with("thigh"):
		return _leg(id, q, col, rim)
	return _arm(id, q, col, rim, row)

static func _helm(id: String, q: Vector3, col: Color, rim: bool) -> Color:
	var x := absf(q.x)
	var y := q.y
	var angle := atan2(x, q.z)
	var brow := y - 0.054 - 0.016 * cos(angle)
	if id == "leatherCap":
		# Six stitched leather gores, bound together above the ears.
		var seam := absf(sin(3.0 * angle))
		if rim or y < 0.061:
			return BINDING
		if y < 0.079:
			return Color("9d693d") if posmod(roundi(angle * 9.0), 2) == 0 else HIDE
		if seam < 0.19:
			return Color("562f1d")
		return col.lerp(THREAD if seam < 0.48 else HIDE, 0.31)
	if id == "ironJaw":
		# The air slots, hinge pins and neck strap are laid over this.
		var ledge := y + 0.097 + 0.2 * x
		if absf(ledge) < 0.009:
			return LIP.darkened(0.26)
		return col.lerp(SHADE if ledge < 0.0 else STEEL, 0.52)
	var gold := id == "goldHelmet"
	var steel := id == "murmilloHelm"
	var bronze := id == "helmet"
	var polish := LIGHT_GOLD if gold or bronze else LIP
	var metal := GOLD if gold else (BRONZE if bronze else (STEEL if steel else IRON))
	var face := col.lerp(metal, 0.74 if gold else 0.54)
	if steel and y < 0.05:
		# Keep the whole grille iron, including the bars between the openings.
		if q.z > 0.075 and (x < 0.016 or y < -0.055 or absf(y + 0.021) < 0.008):
			return face.lerp(Color("acb5b9"), 0.61)
		return face.lerp(IRON, 0.32)
	if rim or absf(brow) < 0.009:
		return face.lerp(polish, 0.68)
	if brow < -0.009 and brow > -0.025:
		return face.darkened(0.30)
	if y > 0.09:
		# A reinforcing strip across the skull, continuous into the crest.
		if x < 0.017 or (id == "skullPlate" and absf(q.z) < 0.012):
			return face.lerp(polish, 0.38)
		if x < 0.031:
			return face.darkened(0.22)
	if gold and brow > 0.012 and brow < 0.052:
		var leaf := absf(fposmod(angle * 6.0 + 0.5, 1.0) - 0.5)
		return face.lerp(LIGHT_GOLD, 0.86) if brow < 0.049 - 0.068 * leaf else BRONZE
	if bronze and y < 0.046 and q.z > -0.025:
		return face.lerp(BRONZE.darkened(0.27), 0.68)
	return face

static func _cuirass(id: String, q: Vector3, col: Color, rim: bool, row: int) -> Color:
	var x := absf(q.x)
	var y := q.y
	var front := q.z > 0.045
	var shoulder := x > 0.21 and y > 0.18
	if id == "leatherJerkin":
		# Overlapping front with three toggles and a pair of saddle seams.
		var seam := absf(x - (0.126 + 0.19 * minf(y, 0.25)))
		if front and x < 0.065 and absf(y - 0.045) < 0.154:
			var buckle := absf(fposmod(y + 0.011, 0.11) - 0.055)
			if buckle < 0.015:
				return BRASS if x < 0.022 else THREAD.darkened(0.32)
		if rim or (front and x < 0.023) or absf(y + 0.179) < 0.022:
			return BINDING
		if seam < 0.012:
			return THREAD.darkened(0.26) if row % 2 == 0 else BINDING
		var panel := HIDE if x < 0.125 else Color("61331f")
		return col.lerp(panel, 0.68)
	if id == "scaleMail":
		# Staggered scallops follow the torso around to the back. A common
		# shoulder yoke prevents the scales bunching at the arm openings.
		if rim or absf(y + 0.211) < 0.016:
			return BINDING
		if y > 0.205 or shoulder:
			return BRASS if absf(x - 0.19) < 0.019 else col.lerp(BRONZE, 0.63)
		# Five cells per scale. Shade the underlap round the rounded end
		# and pick up light one step above it on the two shoulders.
		var along := x if x < 0.16 else 0.16 + 0.145 - absf(q.z)
		var column := along / 0.103 + (0.5 if row % 6 >= 3 else 0.0)
		var d := absf(fposmod(column + 0.5, 1.0) - 0.5)
		match row % 3:
			0:
				return BRASS if d < 0.24 else Color("754526")
			1:
				if d > 0.36:
					return Color("804d29")
				return BRASS if d > 0.16 else Color("ad733e")
			_:
				return BRONZE if d > 0.22 else Color("8b532e")
	var gold := id == "goldLorica"
	var steel := id == "steelLorica"
	var metal := GOLD if gold else (STEEL if steel else IRON)
	var base := col.lerp(metal, 0.78 if gold else 0.44)
	var lip := LIGHT_GOLD if gold else (LIP if steel else BRASS)
	if rim:
		return base.lerp(lip, 0.66)
	if shoulder:
		var rib := fposmod(x - 0.218, 0.065)
		if rib < 0.016:
			return base.darkened(0.28)
		return base.lerp(lip, 0.47 if rib > 0.049 else 0.08)
	if gold:
		# Chased double border from the breast to the shoulder clasps.
		var border := x - 0.069 - 0.34 * y
		if absf(y + 0.092) < 0.016 or absf(border) < 0.014:
			return LIGHT_GOLD
		if border > 0.014 and border < 0.044:
			return BRONZE.darkened(0.14)
		if front:
			var seal := x + absf(y - 0.117)
			if absf(seal - 0.065) < 0.014 or seal < 0.028:
				return LIGHT_GOLD
			if seal < 0.052:
				return BRONZE
		return base
	# Riveted leather tabs close the iron hoops. On steel the paired
	# hinges sit farther apart and the breastplate has a raised V.
	var tab := absf(x - (0.112 if steel else 0.073))
	if front and tab < 0.017 and y < 0.25:
		if row % 3 == 1:
			return BRASS
		return base.lerp(SHADE, 0.49) if steel else base.lerp(BINDING, 0.68)
	if steel and absf(y - 0.107 - 0.56 * x) < 0.015:
		return LIP
	if front and x < 0.016 and y < 0.21:
		return base.lerp(SHADE, 0.34)
	return base

static func _leg(id: String, q: Vector3, col: Color, rim: bool) -> Color:
	var steel := id == "steelGreaves"
	var thigh := id == "cuisses"
	var x := absf(q.x)
	var y := q.y
	var lip := LIP if steel else Color("cc9956")
	var dark := SHADE if steel else Color("673b24")
	var base := col.lerp(STEEL if steel else BRONZE, 0.59)
	if steel and y < -0.139:
		# Articulated instep with a leather welt, below the shin.
		if y < -0.222:
			return Color("503829")
		if q.z > 0.055:
			return base.lerp(LIP if q.z > 0.127 else IRON, 0.42)
		return base.darkened(0.18)
	if rim or absf(y - 0.175) < 0.013:
		return lip
	if q.z < 0.012:
		return BINDING if absf(y + 0.078) < 0.019 or absf(y - 0.108) < 0.016 else base
	var flare := smoothstep(0.055, 0.175, y)
	var ridge := x - (0.018 + 0.049 * (1.0 - flare if thigh else flare))
	if absf(ridge) < 0.013:
		return base.lerp(lip, 0.84)
	if ridge > 0.013 and ridge < 0.034:
		return base.lerp(dark, 0.76)
	return base

static func _arm(id: String, q: Vector3, col: Color, rim: bool, row: int) -> Color:
	var y := q.y
	var x := absf(q.x)
	if id == "vambraces":
		var strap := absf(y - 0.036) < 0.023 or absf(y + 0.105) < 0.021
		if strap:
			return BRASS if q.z > 0.038 and x < 0.016 else BINDING
		if rim or (q.z > 0.03 and x < 0.014):
			return THREAD.darkened(0.33)
		return col.lerp(HIDE, 0.55)
	var shoulder := id == "pauldrons"
	if row <= 1 or (rim and y < 0.113):
		return BRASS.darkened(0.14)
	if shoulder and y > 0.128:
		return col.lerp(IRON, 0.44)
	# A brass fastener on each steel lame, set in a leather side strap.
	if x > 0.048 and absf(q.z) < 0.016:
		return BRASS if row % 3 == 1 else BINDING
	if row % 3 == 0:
		return col.lerp(SHADE, 0.48)
	return col.lerp(LIP if row % 3 == 1 else IRON, 0.31)
