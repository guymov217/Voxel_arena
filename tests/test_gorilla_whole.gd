extends Node
## The gorilla is whole, and nothing on it is a piece of something else (user, #439: "the gorilla's model is not whole and has parts it should not"). Its look is sculpted over its parts
## (tools/beast_sculpts.py, data/fine_beasts/gorilla.json), each cell of the skin riding on the part whose voxels are nearest it, and the gorilla's body is modelled lean (its voxels
## stop short of its rump) with hind legs folded as no leg of any other beast is (the shin at 59 degrees at rest, standing nearly upright). So the underside of its rump rode on the
## shins as two leaves standing on edge behind it as it stood (120 cells each), the body open under it, and its feet, laid on the ground of the world at rest, stood off the legs.
## Now the rump is the body's, the foot is made on the foot of the shin's own box, and no part's skin has a piece of its own.

var t

const CELL := 9
const SPECIES := "gorilla"

func _def(part: String) -> Dictionary:
	for d in Data.beasts[SPECIES].parts:
		if String(d.name) == part:
			return d
	return {}

func _cells(part: String) -> PackedInt32Array:
	return FineBody.beast_data(SPECIES, part).get("cells", PackedInt32Array())

## A cell's place in its part's own frame: metres from the middle of its box.
func _local(part: String, cells: PackedInt32Array, s: int) -> Vector3:
	var d := _def(part)
	var v := 0.0275 * float(d.scale)
	var g: Array = d.grid
	return Vector3(-float(g[0]) * v * 0.5 + (float(cells[s * CELL]) + 0.5) * v * 0.5,
			-float(g[1]) * v * 0.5 + (float(cells[s * CELL + 1]) + 0.5) * v * 0.5,
			-float(g[2]) * v * 0.5 + (float(cells[s * CELL + 2]) + 0.5) * v * 0.5)

## A cell's place in the beast at rest (the data's own pose).
func _rest(part: String, cells: PackedInt32Array, s: int) -> Vector3:
	var d := _def(part)
	var r: Array = d.rot
	return Vector3(d.pos[0], d.pos[1], d.pos[2]) + Basis(Quaternion(r[0], r[1], r[2], r[3])) * _local(part, cells, s)

## The pieces of a part's skin (cells that touch, at a face, an edge or a corner, are one piece), the biggest first: arrays of cell numbers.
func _pieces(cells: PackedInt32Array) -> Array:
	var n := cells.size() / CELL
	var at := {}
	for s in n:
		at[Vector3i(cells[s * CELL], cells[s * CELL + 1], cells[s * CELL + 2])] = s
	var seen := {}
	var out := []
	for s0 in n:
		if seen.has(s0):
			continue
		var piece := [s0]
		seen[s0] = true
		var stack := [s0]
		while not stack.is_empty():
			var s: int = stack.pop_back()
			var c := Vector3i(cells[s * CELL], cells[s * CELL + 1], cells[s * CELL + 2])
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						var q: int = at.get(c + Vector3i(dx, dy, dz), -1)
						if q >= 0 and not seen.has(q):
							seen[q] = true
							piece.append(q)
							stack.append(q)
		out.append(piece)
	out.sort_custom(func(a, b): return a.size() > b.size())
	return out

func test_no_part_of_the_gorilla_has_a_piece_of_skin_of_its_own() -> void:
	for d in Data.beasts[SPECIES].parts:
		var part := String(d.name)
		var pieces := _pieces(_cells(part))
		var loose := 0
		for i in range(1, pieces.size()):
			loose = maxi(loose, pieces[i].size())
		print("   %-9s %5d cells in %d piece(s), the biggest loose one %d" % [part, _cells(part).size() / CELL, pieces.size(), loose])
		t.check(not pieces.is_empty(), "%s has a skin" % part)
		t.check(loose < 20, "%s: its skin is one piece (a loose one of %d cells is a leaf standing off it)" % [part, loose])

func test_the_underside_of_the_rump_is_the_bodys() -> void:
	# (Beyond the body's voxels, under and behind them at rest: y under 0.7, z behind -0.45. It was the hind legs' shins', 120 cells each, and went where they went.)
	var cells := _cells("beastBody")
	var under := 0
	for s in cells.size() / CELL:
		var p := _rest("beastBody", cells, s)
		if p.y < 0.7 and p.z < -0.45:
			under += 1
	t.check(under >= 100, "the body's own skin holds the underside of the rump (%d cells; it held none of it)" % under)
	for shin in ["legBLLo", "legBRLo"]:
		var sc := _cells(shin)
		var half: float = float(_def(shin).grid[0]) * 0.0275 * float(_def(shin).scale) * 0.5
		var far := 0
		for s in sc.size() / CELL:
			var l := _local(shin, sc, s)
			if absf(l.x) > half + 0.25 or absf(l.z) > half + 0.25 or l.y < -half - 0.25 or l.y > half + 0.25:
				far += 1
		t.eq(far, 0, "%s: nothing of its skin lies more than 25 cm off its own box (the rump's did, up to 0.4 m behind it; its big toe reaches 19 cm)" % shin)

func test_each_hind_foot_stands_under_its_leg() -> void:
	# (The sole is the lowest of the shin's cells: they lie under the box's middle, and the box's foot is where they reach.)
	for shin in ["legBLLo", "legBRLo"]:
		var cells := _cells(shin)
		var half: float = float(_def(shin).grid[1]) * 0.0275 * float(_def(shin).scale) * 0.5
		var low := []
		var lowest := 99.0
		for s in cells.size() / CELL:
			lowest = minf(lowest, _local(shin, cells, s).y)
		var sum := Vector3.ZERO
		for s in cells.size() / CELL:
			var l := _local(shin, cells, s)
			if l.y < lowest + 0.06:
				low.append(s)
				sum += l
		var c: Vector3 = sum / maxf(1.0, float(low.size()))
		print("   %s: its sole (%d cells) at %s in its box (half %.2f), the lowest of its skin %.2f" % [shin, low.size(), str(c.snappedf(0.01)), half, lowest])
		t.check(low.size() >= 40, "%s has a foot: %d cells of sole" % [shin, low.size()])
		t.check(absf(c.x) < 0.25 * half and absf(c.z) < 0.35 * half, "%s: the sole is under the leg, not off it (%.2f, %.2f from its axis)" % [shin, c.x, c.z])
		t.check(lowest <= -half * 1.02 and lowest >= -half - 0.2, "%s: and on the foot of its box (%.2f of %.2f)" % [shin, lowest, -half])

func test_the_limbs_are_drawn_as_thick_as_they_are_hit() -> void:
	# (What a blow lands on is the voxels. One with none of its eight half cells inside the drawn skin is a hit on air: the forearms had 39% of them, the shins 26%, up to 38 cm off the arm
	# you can see; the owner chose to draw them as thick as they are hit, #439.)
	for part in ["legFLLo", "legFRLo", "legBLLo", "legBRLo"]:
		var d := _def(part)
		var sub: PackedInt32Array = FineBody.beast_data(SPECIES, part).get("sub", PackedInt32Array())
		var g: Array = d.grid
		var out := 0
		for v in d.voxels:
			if sub[(int(v[0]) * int(g[1]) + int(v[1])) * int(g[2]) + int(v[2])] == 0:
				out += 1
		var share := float(out) / float(d.voxels.size())
		print("   %-9s %d of %d voxels lie outside the skin it is drawn with (%.1f%%)" % [part, out, d.voxels.size(), share * 100.0])
		t.check(share <= 0.2, "%s: no more than a fifth of the voxels it is hit by lie outside its drawn skin (%.0f%%; it was 26 to 39%%)" % [part, share * 100.0])
