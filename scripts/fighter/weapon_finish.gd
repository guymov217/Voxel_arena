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
