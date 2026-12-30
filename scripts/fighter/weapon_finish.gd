extends RefCounted
## A surface stamp for one cell, shared by a held weapon, its picture and the
## forge. The forge supplies its existing map: Vector3i -> [material, job, ...].
## In the arena the stamp stays with the metal it was made on. Breaking off a
## plate shouldn't polish its stump, sharpen it or move a rivet up the handle.

const DIRS := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]
const METAL := ["steel", "iron", "bronze", "gold", "lead"]
const SHARP := ["edge", "point"]
enum Cut { PLAIN, EDGE, GRIP, FERRULE, SOCKET, PIN, BEVEL, FULLER }

## The integer slot normally used for corner AO carries 5 bits of repeating
## grain coordinates, 3 of finish and 3 of direction. Always smaller than
## 2048, so it fits in a Compatibility renderer half-float. Weapon.custom_of
## keeps this slot clear when a spike needs its fractional bits.
static func stamp(k: Vector3i, cells: Dictionary) -> int:
	var cell: Array = cells[k]
	var mat: String = cell[0]
	var job: String = cell[1]
	var phase := ((k.x + k.z) & 3) | ((k.y & 7) << 2)
	if job == "grip" and (mat == "wood" or mat == "leather"):
		# Support a handle built along any of the forge's axes.
		var axis := 1
		for d in [2, 0, 4]:
			var a = cells.get(k + DIRS[d])
			var b = cells.get(k - DIRS[d])
			if (a != null and a[1] == job) or (b != null and b[1] == job):
				axis = d / 2
				break
		phase = ((k.x + k.y + k.z - k[axis]) & 3) | ((k[axis] & 7) << 2)
		return phase | (Cut.GRIP << 5) | (axis << 8)
	if mat == "wood":
		# A dark collar on a shaft where it meets the head, not on every
		# board of a wooden shield with a metal rim.
		if job == "blunt" and cells.has(k + Vector3i.UP) and cells.has(k + Vector3i.DOWN):
			for d in [0, 1, 4, 5]:
				var next = cells.get(k + DIRS[d])
				if next != null and next[0] in METAL and next[1] == "blunt":
					return phase | (Cut.FERRULE << 5)
		return phase
	if mat not in METAL:
		return 0
	if job in SHARP:
		return phase | (Cut.EDGE << 5)
	if job != "blunt":
		return phase
	var socket := -1
	for d in 6:
		var adj = cells.get(k + DIRS[d])
		if adj == null:
			continue
		if adj[1] in SHARP and adj[0] in METAL:
			var opposite = cells.get(k - DIRS[d])
			var spine: bool = opposite != null and opposite[1] in SHARP and opposite[0] in METAL
			return phase | ((Cut.FULLER if spine else Cut.BEVEL) << 5) | (d << 8)
		if adj[0] == "wood" or adj[1] == "grip":
			socket = d
	if socket >= 0:
		# Pins run along the eye of the head, perpendicular to the haft.
		var pin := (k.y & 3) == 3 if socket / 2 != 1 else (k.x & 3) == 0
		return phase | ((Cut.PIN if pin else Cut.SOCKET) << 5) | (socket << 8)
	return phase

## Only the surface of a named arena prop. This is evaluated for the shared
## preview, initial drawing, subsequent stains and individual broken chips.
## Keep the original colour of a forged design, even if named "Amphora".
static func prop_color(prop: String, v: Array, base: Color) -> Color:
	var x := int(v[0])
	var y := int(v[1])
	var z := int(v[2])
	match prop:
		"amphora":
			if y == 0 or y == 5 or y == 11 or y >= 14:
				return Color("723525")
			if y == 6 or y == 10:
				return Color("dca764")
			if y == 8 and (x + z) % 2 == 0:
				return Color("7b3826")
			return Color("b26036").darkened(absi(x * 3 + z + y) % 3 * .025)
		"censer":
			if y in [6, 8, 12, 15]:
				return Color("c4944c")
			if y == 14 and abs(x) + abs(z) <= 1:
				return Color("493126")
			return base.lerp(Color("4e5743"), .27)
		"bust","chunk":
			if prop == "bust":
				if y == 1 or y == 8:
					return Color("978774")
				if y == 11 and absi(x) == 1 and z == 2:
					return Color("665b51")
				if y > 11:
					return Color("b2a18a").darkened(.055 * ((x + z + 8) % 3))
			var vein := absi(x + 3*y + 2*z) % 13
			return base.lerp(Color("977c67"), .32 if vein == 1 else .07)
		"wheel":
			if str(v[3]) == "iron":
				return Color("645850").darkened(.06 * ((y + 1) % 3))
			if z != 0:
				return Color("60391f") if x != 0 or y != 8 else Color("bd8b48")
			return base.lerp(Color("64391e"), .47 if x*x + (y-8)*(y-8) > 34 else .10)
		"stool","plank","pitchfork":
			if str(v[3]) == "wood":
				if prop == "stool" and y >= 11:
					return Color("af7744").darkened(.055 * ((z + 8) % 3) + (.15 if y == 11 else 0.0))
				if prop == "pitchfork" and y in [28,30,31,32]:
					return Color("6c3824") if y == 28 else Color("9f6d39")
				var foot := .20 if y < 2 else .0
				return base.darkened(foot + .03 * (absi((x + z) * 3 + y / 5) % 4))
	return base
