extends RefCounted
## Two marked trees. The complete tree is still drawn in a single batch
## until a hit. Sharing geometry lets each new fight have fresh moving parts.

const STEP := 0.328
const STUMP := -1
const CROWN := 54
const TOP := STEP * 7.0
const HEIGHT := 5.6

static var _templates := {}
static var _parts := {}

## The physical grid is independent of the bark, lean and branches and is
## available on a headless host without constructing any art.
static func size(id: int) -> Vector3:
	if id == STUMP:
		return Vector3(0.88, STEP, 0.88)
	if id == CROWN:
		return Vector3(0.56, HEIGHT - TOP, 0.56)
	var span := lerpf(0.84, 0.68, float(id / 9) / 5.0) / 3.0
	return Vector3(span, STEP, span)

static func center(id: int) -> Vector3:
	if id == STUMP:
		return Vector3.UP * STEP * 0.5
	if id == CROWN:
		return Vector3.UP * (TOP + HEIGHT) * 0.5
	var span := size(id).x
	return Vector3((id % 3 - 1) * span, (id / 9 + 1.5) * STEP, ((id % 9) / 3 - 1) * span)

static func remember(variant: int, boxes: Array, foliage_start: int) -> void:
	if variant in [10, 11] and not _parts.has(variant):
		_templates[variant] = [boxes, foliage_start]

static func split(visual: Node3D, variant: int) -> void:
	if not is_instance_valid(visual):
		return
	var whole := visual.get_node_or_null("TrunkAndCanopy") as MultiMeshInstance3D
	if whole == null:
		return
	if not _parts.has(variant):
		if not _templates.has(variant):
			return
		_parts[variant] = _partition(_templates[variant][0], variant, _templates[variant][1])
		_templates.erase(variant)
	var parts: Dictionary = _parts[variant]
	whole.hide()
	visual.remove_child(whole)
	whole.queue_free()
	for id in range(STUMP, CROWN + 1):
		var part := Node3D.new()
		part.name = "Stump" if id == STUMP else ("Crown" if id == CROWN else "Cell_%d" % id)
		part.position = center(id)
		var art := MultiMeshInstance3D.new()
		art.name = "Timber"
		art.multimesh = parts[id]
		part.add_child(art)
		if id == CROWN:
			var leaves := MultiMeshInstance3D.new()
			leaves.name = "Leaves"
			leaves.multimesh = parts["leaves"]
			part.add_child(leaves)
		visual.add_child(part)

static func _partition(boxes: Array, variant: int, foliage_start: int) -> Dictionary:
	var parts := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 397 + 11
	for id in range(STUMP, CROWN + 1):
		parts[id] = []
	var top_center := center(CROWN)
	parts["leaves"] = []
	for index in boxes.size():
		var xf: Transform3D = boxes[index][0]
		var color: Color = boxes[index][1]
		if index >= foliage_start:
			xf.origin -= top_center
			parts["leaves"].append([xf, color])
			continue
		# The crown, including every twig and leaf, keeps its original transforms.
		if xf.origin.y - xf.basis.y.y * 0.5 >= TOP:
			xf.origin -= top_center
			parts[CROWN].append([xf, color])
			continue
		_cut(parts, xf, color, rng)
	# Use the same box mesh, shader and material as the original drawing.
	var art := load("res://scripts/game/evolution_arenas.gd") as Script
	for id in parts:
		parts[id] = art._make_batch(parts[id])
	return parts

## All trunk surfaces and the pale band follow cardinal axes. Clip them to
## the cells instead of attaching a complete stripe to a single moving piece.
static func _cut(parts: Dictionary, xf: Transform3D, color: Color, rng: RandomNumberGenerator) -> void:
	var half := (xf.basis.x.abs() + xf.basis.y.abs() + xf.basis.z.abs()) * 0.5
	var lo := xf.origin - half
	var hi := xf.origin + half
	var root := absf(xf.basis.x.x) > 0.0001 and absf(xf.basis.x.z) > 0.0001
	var log_wood := not root and minf(half.x, half.z) > 0.19
	if log_wood:
		# The solid courses overlap a centimetre to avoid cracks. Give that
		# overlap to just one course so no unsupported wafers remain.
		lo.y = floorf(xf.origin.y / STEP) * STEP
		hi.y = lo.y + STEP
	if lo.y < STEP:
		_slice_y(parts[STUMP], xf, color, center(STUMP), maxf(lo.y, 0.0), minf(hi.y, STEP))
	if hi.y > TOP:
		_slice_y(parts[CROWN], xf, color, center(CROWN), maxf(lo.y, TOP), hi.y)
	for band in 6:
		var bottom := maxf(lo.y, (band + 1) * STEP)
		var top := minf(hi.y, (band + 2) * STEP)
		if top - bottom < 0.0001:
			continue
		var cut := size(band * 9).x * 0.5
		if root:
			# Preserve the yaw of each buttress. Its small projecting tip
			# above the stump travels with the wood supporting it.
			var id := band * 9 + _slot(xf.origin.z, cut) * 3 + _slot(xf.origin.x, cut)
			_slice_y(parts[id], xf, color, center(id), bottom, top)
			continue
		# Clamp both cut planes into the box. The outside edges keep the
		# original bark profile, including its lean and raised ridges.
		var xs := [lo.x, clampf(-cut, lo.x, hi.x), clampf(cut, lo.x, hi.x), hi.x]
		var zs := [lo.z, clampf(-cut, lo.z, hi.z), clampf(cut, lo.z, hi.z), hi.z]
		for z in 3:
			for x in 3:
				var id := band * 9 + z * 3 + x
				var a := Vector3(xs[x], bottom, zs[z])
				var b := Vector3(xs[x + 1], top, zs[z + 1])
				if minf(b.x - a.x, b.z - a.z) < 0.0001:
					continue
				var c := center(id)
				_block(parts[id], a - c, b - c, color)
				if log_wood:
					_heart(parts[id], a - c, b - c, lo - c, hi - c, color, rng)
				else:
					# The pale ring bridges the original trunk's uneven bark.
					# Seat each strip on its own wood when its neighbour leaves.
					var axis := Vector3.AXIS_X if absf(xf.origin.x) > absf(xf.origin.z) else Vector3.AXIS_Z
					var p := a.lerp(b, 0.15) - c
					var q := b.lerp(a, 0.15) - c
					p[axis] = minf(p[axis], 0.0)
					q[axis] = maxf(q[axis], 0.0)
					_block(parts[id], p, q, Color("#57432f"))

static func _slot(v: float, cut: float) -> int:
	return 0 if v < -cut else (2 if v > cut else 1)

static func _slice_y(out: Array, xf: Transform3D, color: Color, origin: Vector3, bottom: float, top: float) -> void:
	if top - bottom < 0.0001:
		return
	xf.basis.y.y = top - bottom
	xf.origin.y = (bottom + top) * 0.5
	xf.origin -= origin
	out.append([xf, color])

static func _block(out: Array, a: Vector3, b: Vector3, color: Color) -> void:
	out.append([Transform3D(Basis.from_scale(b - a), (a + b) * 0.5), color])

## Inset the lighter heart from the bark, exposing it only at a cut.
## A few irregular fibres project into the adjacent cell, visible when
## that cell breaks away. Two depths keep the crossed log faces distinct.
static func _heart(out: Array, a: Vector3, b: Vector3, lo: Vector3, hi: Vector3, bark: Color, rng: RandomNumberGenerator) -> void:
	var pad := Vector3.ONE * (0.003 if hi.x - lo.x > hi.z - lo.z else 0.0015)
	var skin := Vector3(0.035, -0.01, 0.035)
	var p := (a - pad).max(lo + skin)
	var q := (b + pad).min(hi - skin)
	if minf(q.x - p.x, q.z - p.z) < 0.025:
		return
	var grain := bark.lerp(Color("#c99660"), rng.randf_range(0.62, 0.85))
	_block(out, p, q, grain)
	for i in 3:
		var width := rng.randf_range(0.012, 0.024)
		var x := rng.randf_range(p.x, q.x - width)
		var z := rng.randf_range(p.z, q.z - width)
		var corner := Vector3(x, p.y - rng.randf_range(0.002, 0.021), z)
		var end := Vector3(x + width, q.y + rng.randf_range(0.006, 0.042), z + width)
		_block(out, corner, end, grain.lightened(rng.randf_range(-0.13, 0.23)))
