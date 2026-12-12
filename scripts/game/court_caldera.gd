extends RefCounted
## Scenic relief only. Local Z on each wall points out of the arena, keeping the fighting and flight lanes clear.

const BASALT := Color("#302831")
const ASH := Color("#63515a")
const OXIDE := Color("#864538")
const COAL := Color("#201a23")
const MAGMA := Color("#f54313")
const CORE := Color("#ffb34b")
const MORTAR := Color("#36343e")
const GRANITE := Color("#635d67")
const LIMESTONE := Color("#9e8c76")
const BRASS := Color("#bc904b")
const BURGUNDY := Color("#811f37")
const IVORY := Color("#ad9b78")
const GATE_WIDTH := 5.8

static var _art: Script
static var _lava_mesh: BoxMesh

static func build(holder: Node3D, spec: Dictionary, id: String) -> void:
	if id not in ["lava_cave", "dragon_lair"]:
		return
	# This script is loaded by the layouts. Resolve their batching methods after both scripts have loaded.
	if _art == null:
		_art = load("res://scripts/game/evolution_arenas.gd") as Script
	var h: Vector2 = spec.half
	var rng := RandomNumberGenerator.new()
	rng.seed = 83207 if id == "lava_cave" else 71531
	var stone := []
	var distant := []
	var details := []
	var luminous := []
	for side in 4:
		var gate := side % 2 == 1
		var span: float = h.y if gate else h.x
		var yaw := side * PI * 0.5
		var basis := Basis(Vector3.UP, yaw)
		var wall := Transform3D(basis, basis.z * (h.x if gate else h.y))
		if id == "lava_cave":
			_caldera_face(stone, distant, details, luminous, wall, span, gate, side, rng)
		else:
			_keep_face(stone, distant, details, wall, span, gate, side, rng)
	_art.batch(holder, "CalderaRelief" if id == "lava_cave" else "CitadelMasonry", stone, false)
	_art.batch(holder, "CalderaRim" if id == "lava_cave" else "BrokenCitadelRidge", distant, false)
	_art.batch(holder, "SmelterRelics" if id == "lava_cave" else "CitadelStandardsAndHoard", details, false)
	if not luminous.is_empty():
		_glow_batch(holder, luminous)

static func _block(boxes: Array, wall: Transform3D, center: Vector3, size: Vector3, color: Color, yaw := 0.0) -> void:
	_art.stone(boxes, wall * center, size, color, wall.basis.get_euler().y + yaw)

static func _tilt(boxes: Array, wall: Transform3D, center: Vector3, size: Vector3, color: Color, roll: float) -> void:
	var basis := (wall.basis * Basis(Vector3.BACK, roll)).scaled_local(size)
	boxes.append([Transform3D(basis, wall * center), color])

static func _caldera_face(stone: Array, distant: Array, details: Array, luminous: Array, wall: Transform3D, span: float,
		gate: bool, side: int, rng: RandomNumberGenerator) -> void:
	if gate:
		_strata(stone, wall, -span - 1.0, -GATE_WIDTH * 0.5, side, rng)
		_strata(stone, wall, GATE_WIDTH * 0.5, span + 1.0, side, rng)
		_mine_portal(stone, details, wall, rng)
	else:
		_strata(stone, wall, -span - 1.0, span + 1.0, side, rng)
	var crest_side := -1.0 if side in [1, 2] else 1.0
	for i in range(-6, 7):
		var x := float(i) * span * 0.19
		var distance := 7.8 + rng.randf_range(0.0, 5.2)
		var height := 8.5 + 8.0 * maxf(0.0, cos(x * 0.19 + float(side))) + rng.randf_range(0.0, 4.4)
		for tier in 4:
			var width := 5.6 - tier * rng.randf_range(0.58, 0.87)
			var width_shift := tier * 0.49 * crest_side
			var height_step := height * 0.23
			var color := COAL.lerp(ASH, rng.randf_range(0.04, 0.31) + tier * 0.045)
			_block(distant, wall, Vector3(x + width_shift, height_step * (tier + 0.5), distance + tier * 0.62),
				Vector3(width, height_step + 0.04, 3.6 + tier * 0.28), color, rng.randf_range(-0.16, 0.16))
	# Branching lava and its pool are set forward of the cliff face. Both stay outside the wall.
	var main := crest_side * span * (0.57 if gate else 0.44)
	var lip := 8.0 + 1.1 * float((side + 1) % 3)
	_molten_fall(details, luminous, wall, main, lip, rng)
	_molten_vein(luminous, wall, -main * 1.08, 5.1 + float(side), 0.38, -crest_side, rng)
	for i in 34:
		var x := rng.randf_range(-span, span)
		if gate and absf(x) < GATE_WIDTH * 0.54:
			continue
		var y := rng.randf_range(0.12, 1.25)
		var color := BASALT.lerp(OXIDE, rng.randf_range(0.12, 0.4))
		_block(details, wall, Vector3(x, y * 0.43, 0.49), Vector3(rng.randf_range(0.20, 0.77), y * 0.85, 0.44), color, rng.randf_range(-0.20, 0.20))

static func _strata(boxes: Array, wall: Transform3D, first: float, last: float, side: int, rng: RandomNumberGenerator) -> void:
	var count := maxi(1, ceili((last - first) / 2.7))
	var step := (last - first) / float(count)
	for i in count:
		var x := first + (i + 0.5) * step
		var height := 6.8 + (0.5 + sin(x * 0.41 + side) * 0.5) * 4.5 + rng.randf_range(-0.75, 1.4)
		var tilt := rng.randf_range(-0.15, 0.15)
		var z := rng.randf_range(1.1, 1.48)
		var low := BASALT.lerp(OXIDE, rng.randf_range(0.10, 0.36))
		_block(boxes, wall, Vector3(x, height * 0.5, z + 0.82), Vector3(step + 0.12, height, 2.26), low.darkened(0.10))
		var runs := rng.randi_range(3, 5)
		for row in runs:
			var course := height / float(runs)
			var inset := 0.16 * row + rng.randf_range(-0.10, 0.17)
			var band := low.lerp(ASH, rng.randf_range(0.12, 0.45))
			_block(boxes, wall, Vector3(x + tilt * row, (row + 0.47) * course, z + inset),
				Vector3(step * rng.randf_range(0.84, 1.13), course * rng.randf_range(0.90, 1.0), 1.43), band, tilt)
			if (row + i) % 2 == 0:
				_tilt(boxes, wall, Vector3(x, (row + 0.73) * course, z + inset - 0.69),
					Vector3(step * 0.83, rng.randf_range(0.09, 0.19), 0.37), band.lightened(0.12), tilt * 0.45)
		for rib in 3:
			var col_height := height * rng.randf_range(0.24, 0.85)
			var col_x := x + (float(rib) - 1.0) * step * 0.34
			var color := low.lerp(ASH, rng.randf_range(0.2, 0.65))
			_block(boxes, wall, Vector3(col_x, col_height * 0.48, rng.randf_range(0.67, 0.85)),
				Vector3(step * rng.randf_range(0.12, 0.27), col_height * 0.96, 0.61), color, tilt * 0.55)
			_block(boxes, wall, Vector3(col_x + tilt, col_height, 0.92), Vector3(step * 0.15, 0.54, 0.48), color.lightened(0.1))
		if i % 3 == 1:
			_block(boxes, wall, Vector3(x, height + 0.62, z + 0.74), Vector3(step * 0.72, 1.34, 1.50), low.lightened(0.16), tilt)

static func _mine_portal(boxes: Array, details: Array, wall: Transform3D, rng: RandomNumberGenerator) -> void:
	for step in 5:
		var y := 3.28 + 0.57 * step
		var span := 7.94 - step * 0.69
		_block(boxes, wall, Vector3(0.0, y + 0.20, 1.73 + step * 0.16), Vector3(span, 0.79, 2.24), BASALT.lerp(ASH, 0.16 + step * 0.08))
		for block in 5:
			var x := (float(block) - 2.0) * span * 0.17
			_block(details, wall, Vector3(x, y + 0.25, 0.67 + step * 0.11), Vector3(span * 0.15, 0.22, 0.33), ASH.lerp(OXIDE, rng.randf_range(0.1, 0.38)))
	for s in [-1.0, 1.0]:
		for i in 5:
			var x: float = s * (3.65 - 0.075 * i)
			_block(boxes, wall, Vector3(x, 0.43 + i * 0.72, 0.85), Vector3(0.9, 0.63, 1.22), ASH.darkened(rng.randf_range(0.02, 0.23)))
		for i in 9:
			var x: float = s * (3.28 + float(i % 2) * 0.12)
			var y := 0.5 + i * 0.27
			_block(details, wall, Vector3(x, y, 0.42), Vector3(0.22, 0.14, 0.38), COAL, s * 0.28)

static func _molten_fall(details: Array, glow: Array, wall: Transform3D, x: float, lip: float, rng: RandomNumberGenerator) -> void:
	var tiers := ceili(lip / 0.48)
	var rise := lip / float(tiers)
	var bend := rng.randf_range(0.30, 0.72)
	var sway := rng.randf_range(-0.64, 0.54)
	for i in tiers:
		var y := (i + 0.5) * rise
		var u := x + sway * sin(float(i) * 0.41) + bend * (1.0 - y / lip)
		var broad := (0.70 + (1.0 - y / lip) * 0.58) * rng.randf_range(0.86, 1.12)
		_block(details, wall, Vector3(u, y, 0.38), Vector3(broad * 1.85, rise * 1.02, 0.45), COAL.lerp(OXIDE, rng.randf_range(0.14, 0.48)))
		_block(glow, wall, Vector3(u, y, 0.116), Vector3(broad, rise * 1.16, 0.12), MAGMA.lerp(CORE, 0.17 + rng.randf_range(0.0, 0.37)))
		_block(glow, wall, Vector3(u - 0.17 * broad, y - 0.015, 0.044), Vector3(broad * 0.27, rise * 1.09, 0.044), CORE.lerp(Color("#ffe19d"), rng.randf_range(0.03, 0.35)))
		if i % 3 == 1:
			_molten_vein(glow, wall, u, y, 0.14, -1.0 if i % 2 == 0 else 1.0, rng)
	for i in 8:
		var sx := x + bend + (float(i) - 3.5) * 0.36
		var height := rng.randf_range(0.11, 0.27) + 0.25 * (1.0 - absf(i - 3.5) * 0.24)
		_block(glow, wall, Vector3(sx, height * 0.49, 0.16), Vector3(0.48, height, 0.28), MAGMA.lerp(CORE, rng.randf_range(0.15, 0.65)))
	for i in 20:
		var sx := x + rng.randf_range(-1.7, 2.4)
		var sy := rng.randf_range(0.42, 5.3)
		var size := rng.randf_range(0.024, 0.10)
		_block(glow, wall, Vector3(sx, sy, rng.randf_range(0.14, 0.55)), Vector3(size, size * 1.4, size), CORE.lerp(MAGMA, rng.randf_range(0.08, 0.62)))

static func _molten_vein(glow: Array, wall: Transform3D, x: float, y: float, width: float, side: float, rng: RandomNumberGenerator) -> void:
	var steps := rng.randi_range(3, 6)
	for i in steps:
		var dx := side * (i + 0.5) * (0.33 + width * 0.6)
		var sy := y - i * width * 0.62 + rng.randf_range(-0.12, 0.09)
		_block(glow, wall, Vector3(x + dx, sy, 0.071), Vector3(0.42 + width * 0.6, width * (1.0 - float(i) / steps * 0.65), 0.11), MAGMA.lerp(CORE, float(i) * 0.08))

static func _keep_face(stone: Array, distant: Array, details: Array, wall: Transform3D, span: float,
		gate: bool, side: int, rng: RandomNumberGenerator) -> void:
	if gate:
		_masonry(stone, wall, -span - 1.0, -GATE_WIDTH * 0.5, 6.2, side, rng)
		_masonry(stone, wall, GATE_WIDTH * 0.5, span + 1.0, 6.2, side, rng)
		_keep_gate(stone, details, wall, rng)
	else:
		_masonry(stone, wall, -span - 1.0, span + 1.0, 5.0, side, rng)
		_throne(stone, details, wall, 1.3 if side == 0 else -2.8, side)
	for sign_ in [-1.0, 1.0]:
		var tower: float = sign_ * (span * 0.72 + (0.8 if side == 3 else 0.0))
		var tower_height: float = 9.9 + (1.5 if sign_ > 0.0 else 0.0) + float(side % 2) * 1.3
		_bastion(stone, details, wall, tower, tower_height, rng)
		var panel: float = sign_ * (6.25 if gate else 9.85)
		_arch_panel(stone, wall, panel, 1.1, 1.28, 2.53, LIMESTONE.darkened(0.12))
		_banner(details, wall, sign_ * (4.6 if gate else span * 0.58), 7.8 if gate else 5.7, 1.10, sign_)
		if gate:
			_hoard(details, wall, sign_ * (8.4 if side == 1 else 9.4), rng)
		elif sign_ < 0.0:
			_relics(details, wall, sign_ * (span * 0.58 - 0.4), rng)
	_rocky_ridges(distant, wall, span, side)

static func _rocky_ridges(boxes: Array, wall: Transform3D, span: float, side: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40771 + side * 137
	for layer in 2:
		var count := 7 if layer == 0 else 6
		for i in count:
			var x := lerpf(-span - 6.0, span + 6.0, (i + float(layer) * 0.38) / float(count - 1))
			x += rng.randf_range(-1.35, 1.35)
			var depth := 10.6 + layer * 9.5 + rng.randf_range(-1.2, 3.6)
			var height := 10.8 + layer * 4.4 + rng.randf_range(-1.1, 4.2)
			var width := rng.randf_range(5.8, 8.2) + layer * 0.6
			var lean := rng.randf_range(0.24, 0.49) * (-1.0 if (i + layer) % 2 == 0 else 1.0)
			var color := MORTAR.lerp(GRANITE, 0.16 + layer * 0.44 + rng.randf_range(0.0, 0.15))
			# Leaning faces overlap to leave irregular summits and deep gullies.
			_tilt(boxes, wall, Vector3(x, height * 0.43, depth), Vector3(width, height * 0.92, 5.4), color, lean)
			_tilt(boxes, wall, Vector3(x + width * 0.35, height * 0.40, depth - 0.84), Vector3(width * 0.70, height * 0.83, 4.35), color.darkened(0.14), -lean * 0.84)
			var summit_x := x - sin(lean) * height * 0.41
			_tilt(boxes, wall, Vector3(summit_x, height * 0.80, depth + 0.59), Vector3(width * 0.42, height * 0.54, 3.02), color.lightened(0.03), lean * 0.86)
			_tilt(boxes, wall, Vector3(summit_x - lean * 3.0, height * 0.99, depth + 0.4), Vector3(width * 0.20, height * 0.22, 2.23), color.darkened(0.08), lean * 1.13)
			for j in 6:
				var y := height * rng.randf_range(0.45, 0.91)
				var surface_x := x - sin(lean) * (y - height * 0.43) + rng.randf_range(-0.22, 0.21) * width
				var shelf := color.lerp(GRANITE, rng.randf_range(0.04, 0.25)).darkened(rng.randf_range(0.0, 0.16))
				_tilt(boxes, wall, Vector3(surface_x, y, depth - rng.randf_range(2.42, 2.89)),
					Vector3(width * rng.randf_range(0.18, 0.54), rng.randf_range(0.18, 0.76), rng.randf_range(0.78, 1.23)), shelf, -lean * 0.61)

static func _masonry(boxes: Array, wall: Transform3D, first: float, last: float, height: float, side: int, rng: RandomNumberGenerator) -> void:
	var courses := floori(height / 0.53)
	var length := last - first
	_block(boxes, wall, Vector3((first + last) * 0.5, 0.47 * height, 1.65), Vector3(length, height * 0.94, 2.35), MORTAR)
	for row in courses:
		var x := first
		var y := (row + 0.5) * 0.53
		while x < last - 0.11:
			var wide := minf(last - x, rng.randf_range(0.77, 1.57) + (0.40 if row % 3 == 0 else 0.0))
			if last - x - wide <= 0.17:
				wide = last - x
			var pos := x + wide * 0.5
			var broken := row >= courses - 2 and (sin(pos * 0.76 + side) * 0.5 + rng.randf_range(-0.42, 0.48)) < -0.35
			if not broken:
				var depth := 0.92 + rng.randf_range(0.0, 0.28)
				var c := GRANITE.lerp(LIMESTONE, rng.randf_range(0.02, 0.34)).darkened(rng.randf_range(0.05, 0.26))
				var surface := 0.16 if row in [0, 1, courses - 3] else 0.26
				_block(boxes, wall, Vector3(pos, y, surface + depth * 0.5), Vector3(wide - 0.045, 0.483, depth), c)
				if row % 4 == 1 and rng.randf() < 0.23:
					_block(boxes, wall, Vector3(pos + wide * 0.18, y - 0.14, surface - 0.006), Vector3(wide * 0.25, 0.09, 0.065), c.darkened(0.24))
			x += wide
	for row in [0, 1, courses - 3]:
		var y: float = (row + 0.65) * 0.53
		_block(boxes, wall, Vector3((first + last) * 0.5, y, 0.40), Vector3(length, 0.14, 0.68), GRANITE.lerp(LIMESTONE, 0.36 if row > 1 else 0.12))
	for i in roundi(length / 0.74):
		if i % 8 in [5, 6] and side % 2 == 0:
			continue
		var x := first + (float(i) + 0.45) * 0.74
		if x >= last:
			break
		_block(boxes, wall, Vector3(x, height - 0.91, 0.35), Vector3(0.51, 0.34, 0.60), LIMESTONE.darkened(0.26 + 0.06 * float(i % 3)))

static func _bastion(boxes: Array, details: Array, wall: Transform3D, x: float, height: float, rng: RandomNumberGenerator) -> void:
	var body := 3.9
	_block(boxes, wall, Vector3(x, height * 0.48, 2.55), Vector3(body, height * 0.96, 4.20), MORTAR.lerp(GRANITE, 0.44))
	for row in floori(height / 0.57):
		var y := 0.3 + row * 0.57
		for tile in 3:
			var ox := (tile - 1.0) * 1.31
			var face := 0.35 + (0.07 if tile == 1 else 0.0)
			var shade := GRANITE.lerp(LIMESTONE, rng.randf_range(0.03, 0.36))
			if row < 14 or (row + tile) % 5 != 0:
				_block(boxes, wall, Vector3(x + ox, y, face + 0.35), Vector3(1.25, 0.51, 0.71), shade)
	for y in [0.26, 0.91, height - 1.78, height - 1.45, height - 0.89]:
		var size := Vector3(body + 0.39, 0.24, 1.10)
		_block(boxes, wall, Vector3(x, y, 0.68), size, LIMESTONE.darkened(0.18))
	for i in range(-2, 3):
		if (i + roundi(x)) % 4 == 1:
			continue
		var top := rng.randf_range(0.60, 1.03)
		_block(boxes, wall, Vector3(x + i * 0.86, height - 0.67 + top * 0.5, 0.91), Vector3(0.57, top, 1.19), GRANITE.lightened(0.08))
		_block(details, wall, Vector3(x + i * 0.86, height - 0.57 + top, 0.91), Vector3(0.66, 0.16, 1.31), LIMESTONE.darkened(0.08))
	_arch_panel(details, wall, x, 0.34 * height, 0.62, 1.75, LIMESTONE.darkened(0.08))

static func _arch_panel(boxes: Array, wall: Transform3D, x: float, base: float, radius: float, pier: float, color: Color) -> void:
	# A black recess gives the ring and pilasters depth. The stepped crown leaves a true arch silhouette.
	_block(boxes, wall, Vector3(x, base + pier * 0.52, 0.28), Vector3(radius * 1.75, pier + 0.18, 0.22), MORTAR.darkened(0.45))
	for row in 3:
		var rise := (row + 0.55) * radius / 3.0
		var width := 1.78 * sqrt(maxf(0.05, radius * radius - rise * rise))
		_block(boxes, wall, Vector3(x, base + pier + rise, 0.26), Vector3(width, radius * 0.36, 0.21), MORTAR.darkened(0.45))
	for s in [-1.0, 1.0]:
		for row in maxi(2, roundi(pier / 0.45)):
			var courses := maxi(2, roundi(pier / 0.45))
			var y := base + (row + 0.5) * pier / float(courses)
			_block(boxes, wall, Vector3(x + s * radius, y, 0.28), Vector3(0.36, pier / float(courses) - 0.05, 0.39), color.lerp(GRANITE, float(row % 3) * 0.16))
	for wedge in 9:
		var angle := float(wedge) * PI / 8.0
		var c := color.lightened(0.14) if wedge == 4 else color
		_tilt(boxes, wall, Vector3(x + cos(angle) * radius, base + pier + sin(angle) * radius, 0.32),
			Vector3(0.31 + radius * 0.075, 0.34 + radius * 0.16, 0.44), c, angle - PI * 0.5)

static func _keep_gate(boxes: Array, details: Array, wall: Transform3D, rng: RandomNumberGenerator) -> void:
	for row in 6:
		var y := 3.6 + float(row) * 0.51
		for i in 9:
			var x := (i - 4.0) * 0.91 + (0.17 if row % 2 == 1 else 0.0)
			if row >= 4 and absf(x) > 2.9:
				continue
			_block(boxes, wall, Vector3(x, y, 1.04), Vector3(0.86, 0.48, 1.69), GRANITE.lerp(LIMESTONE, rng.randf_range(0.12, 0.49)))
	for y in [3.38, 5.28, 6.52, 6.81]:
		_block(boxes, wall, Vector3(0, y, 0.63), Vector3(8.75 if y < 6.0 else 7.3, 0.23, 1.16), LIMESTONE.darkened(0.16))
	for i in range(-5, 6):
		if i in [-3, 2]:
			continue
		_block(boxes, wall, Vector3(i * 0.64, 7.08, 0.88), Vector3(0.44, 0.55, 0.95), GRANITE.lightened(0.12))
	for s in [-1.0, 1.0]:
		for j in 7:
			var y := 0.27 + j * 0.57
			_block(boxes, wall, Vector3(s * (3.35 + 0.05 * (j % 2)), y, 0.58), Vector3(0.81, 0.50, 0.99), LIMESTONE.lerp(GRANITE, float(j % 3) * 0.12))
		_block(details, wall, Vector3(s * 3.35, 0.2, 0.49), Vector3(1.03, 0.40, 0.96), GRANITE.lightened(0.11))
	_crest(details, wall, 0.0, 5.79, 0.24)

static func _throne(boxes: Array, details: Array, wall: Transform3D, x: float, side: int) -> void:
	for step in 5:
		var width := 7.3 - step * 0.83
		_block(boxes, wall, Vector3(x, 0.25 + step * 0.46, 1.13 + step * 0.035), Vector3(width, 0.45, 2.18), LIMESTONE.darkened(0.12 + step * 0.05))
	for s in [-1.0, 1.0]:
		for step in 6:
			var y := 2.25 + step * 0.58
			var u: float = x + s * (2.33 - step * 0.08)
			if step <= 3 or not (s < 0.0 and side == 2):
				_block(boxes, wall, Vector3(u, y, 0.62 + step * 0.012), Vector3(1.02 - step * 0.10, 0.55, 1.1), LIMESTONE.lerp(GRANITE, 0.28 + step * 0.04))
		_block(details, wall, Vector3(x + s * 1.78, 3.06, 0.5), Vector3(0.67, 0.55, 0.81), GRANITE.lightened(0.09))
	for row in 5:
		var y := 2.74 + row * 0.58
		_block(boxes, wall, Vector3(x, y, 0.69), Vector3(3.2 - row * 0.27, 0.56, 1.22), MORTAR.lerp(GRANITE, 0.56 + row * 0.06))
	_block(details, wall, Vector3(x, 2.42, 0.58), Vector3(2.35, 0.22, 1.02), LIMESTONE)
	_crest(details, wall, x, 4.34, 0.29)

static func _crest(boxes: Array, wall: Transform3D, x: float, y: float, size: float) -> void:
	const RUNE := ["..XX.....XX..", ".XXXX...XXXX.", "XXXXXX.XXXXXX", "..XXXXXXXXX..", "....XXXXX....", ".....XOX.....", ".....XXX....."]
	_block(boxes, wall, Vector3(x, y, 0.16), Vector3(size * 14.6, size * 8.5, 0.27), MORTAR)
	for row in RUNE.size():
		for col in RUNE[row].length():
			if RUNE[row][col] == ".":
				continue
			var px := x + (float(col) - 6.0) * size
			var py := y + (3.0 - row) * size
			var c := BRASS if RUNE[row][col] == "O" else LIMESTONE
			_block(boxes, wall, Vector3(px, py, 0.047), Vector3(size * 0.97, size * 0.97, 0.064), c.darkened(float((row + int(col)) % 3) * 0.06))

static func _banner(boxes: Array, wall: Transform3D, x: float, top: float, width: float, lean: float) -> void:
	_block(boxes, wall, Vector3(x, top + 0.10, 0.32), Vector3(width + 0.49, 0.13, 0.46), BRASS.darkened(0.20))
	for col in 9:
		var u := float(col) / 8.0
		var tail := 9 + (col + 1) % 3 - (1 if col in [0, 8] else 0)
		for row in tail:
			var px := x + (u - 0.5) * width + row * lean * 0.013
			var py := top - row * 0.255
			var depth := 0.16 + 0.031 * (cos(u * TAU * 1.5) + sin(row * 0.56))
			var trim: bool = col in [0, 8] or row == 0
			var mark: bool = row in [3, 6] and col in [3, 4, 5] or row in [4, 5] and col in [2, 4, 6]
			var c := BRASS.lerp(IVORY, 0.24) if trim or mark else BURGUNDY.lightened(0.03 * float(col % 4))
			_block(boxes, wall, Vector3(px, py, depth), Vector3(width / 8.7, 0.252, 0.10), c)

static func _hoard(boxes: Array, wall: Transform3D, x: float, rng: RandomNumberGenerator) -> void:
	_block(boxes, wall, Vector3(x, 0.18, 0.66), Vector3(2.83, 0.35, 1.27), MORTAR)
	for i in 34:
		var sx := rng.randf_range(-1.31, 1.31)
		var y := rng.randf_range(0.33, 0.55) + 0.39 * maxf(0.0, 1.0 - absf(sx) * 0.7)
		var z := rng.randf_range(0.12, 0.27)
		var width := rng.randf_range(0.12, 0.26)
		_block(boxes, wall, Vector3(x + sx, y, z), Vector3(width, 0.095, 0.22), BRASS.lerp(IVORY, rng.randf_range(0.0, 0.42)), rng.randf_range(-0.38, 0.38))
	_block(boxes, wall, Vector3(x + 0.77, 0.46, 0.23), Vector3(0.53, 0.31, 0.34), BURGUNDY.darkened(0.36), -0.16)
	_block(boxes, wall, Vector3(x + 0.77, 0.63, 0.23), Vector3(0.58, 0.09, 0.35), BRASS.darkened(0.18), -0.16)

static func _relics(boxes: Array, wall: Transform3D, x: float, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var cx := x - 1.01 + float(i) * 0.23
		var base := 0.16 + i * 0.023
		for s in [-1.0, 1.0]:
			_tilt(boxes, wall, Vector3(cx + s * 0.10, base + 0.15, 0.13), Vector3(0.09, 0.34, 0.15), IVORY.darkened(float(i % 3) * 0.09), s * 0.68)
		_block(boxes, wall, Vector3(cx, base + 0.26, 0.15), Vector3(0.14, 0.16, 0.16), IVORY)
	_block(boxes, wall, Vector3(x + 1.29, 0.49, 0.24), Vector3(0.59, 0.43, 0.33), IVORY, -0.12)
	_block(boxes, wall, Vector3(x + 1.37, 0.32, 0.17), Vector3(0.45, 0.14, 0.24), IVORY.darkened(0.17), -0.12)
	for s in [-1.0, 1.0]:
		_block(boxes, wall, Vector3(x + 1.29 + s * 0.14, 0.49, 0.058), Vector3(0.12, 0.15, 0.052), COAL)
	for i in 9:
		var dx := rng.randf_range(-1.5, 1.9)
		_block(boxes, wall, Vector3(x + dx, 0.077, 0.18), Vector3(0.21 + rng.randf_range(0.0, 0.33), 0.10, 0.12), IVORY.darkened(0.15), rng.randf_range(-0.34, 0.34))

static func _glow_batch(holder: Node3D, boxes: Array) -> void:
	if _lava_mesh == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded;
varying vec3 flow_world;
void vertex() {
	flow_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float flow = sin(flow_world.y * 5.8 + flow_world.x * 0.95 - TIME * 1.9) * 0.09;
	float crust = sin(floor(flow_world.y * 8.0) + floor((flow_world.x + flow_world.z) * 9.0) * 0.44) * 0.07;
	ALBEDO = COLOR.rgb * (1.37 + flow + crust);
	EMISSION = COLOR.rgb * (0.37 + flow);
}
"""
		var material := ShaderMaterial.new()
		material.shader = shader
		_lava_mesh = BoxMesh.new()
		_lava_mesh.size = Vector3.ONE
		_lava_mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _lava_mesh
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
	var glow := MultiMeshInstance3D.new()
	glow.name = "CalderaFissuresAndEmbers"
	glow.multimesh = mm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(glow)
