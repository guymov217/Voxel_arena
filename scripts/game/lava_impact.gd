extends RefCounted
## The host resolves both contacts in the landing step. Blood and knockdown
## belong to the terrain event, never to the individual pieces that break off.
const LavaFX := preload("res://scripts/game/lava_fx.gd")
const NO_GRAZE := {}
const ROCK_RADIUS := 0.49
const KEEP := 0.55
const ROCK_CELLS := 48
const BLAST_CELLS := 108
const RIM_VELOCITY := Vector2(2.35, 0.95)
const MID_VELOCITY := Vector2(3.025, 1.3)
const CENTRE_VELOCITY := Vector2(4.9, 2.25)

static func _connected(p: VoxelPart, torso: VoxelPart) -> bool:
	while is_instance_valid(p) and not p.severed and not p.missing and not p.hanging:
		if p == torso:
			return true
		p = p.parent_part
	return false

# Outside the warning, catch only the portion of a grounded body still
# inside it. The extra reach comes from the live skin of attached legs,
# never a fixed margin, equipment, or a detached limb lying on the vent.
static func graze(f: Fighter, vent: Vector2, radius: float) -> Dictionary:
	var nearest := radius
	var part: VoxelPart
	var face := Vector3.ZERO
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.freeze or p.stone or p.alive_count == 0:
			continue
		if not (Fighter._is_leg(p) or p.def.get("leg", false) or (f is Beast and p == f.torso)):
			continue
		if not _connected(p, f.torso):
			continue
		var xf := p.global_transform
		var mid := Vector2(xf.origin.x, xf.origin.z)
		var cell := p.vf * p.part_scale
		var bound := nearest + cell * 0.5
		# half_ext is the 95% collision box. Reject distant parts before
		# visiting any cells, once on landing only.
		var extent := (xf.basis.x.abs() * p.half_ext.x + xf.basis.y.abs() * p.half_ext.y + xf.basis.z.abs() * p.half_ext.z) / 0.95
		var gap := ((mid - vent).abs() - Vector2(extent.x, extent.z)).max(Vector2.ZERO)
		if gap.length_squared() > bound * bound or xf.origin.y - extent.y > LavaFX.IMPACT.y + ROCK_RADIUS:
			continue
		var cells := p.local_positions()
		for i in cells.size():
			if not p.alive[i]:
				continue
			var q := xf * cells[i]
			if q.y > LavaFX.IMPACT.y + ROCK_RADIUS:
				continue
			var d2 := Vector2(q.x, q.z).distance_squared_to(vent)
			if d2 >= bound * bound or p.veiled(i) or not p.drawn_at(cells[i]):
				continue
			bound = sqrt(d2)
			nearest = bound - cell * 0.5
			part = p
			face = cells[i]
	if part == null:
		return NO_GRAZE
	# Only the exposed fraction between the pivot and the nearest skin
	# contributes, tapering from full rim damage to zero at clearance.
	var pivot := f.torso.global_position
	var dist := Vector2(pivot.x, pivot.z).distance_to(vent)
	var coverage := (radius - nearest) / (maxf(dist, radius) - nearest)
	return {"rock": null, "blast": part, "face": face, "coverage": coverage}

static func land(f: Fighter, vent: Vector2, weight: float, draw: bool, graze := NO_GRAZE) -> void:
	var origin := Vector3(vent.x, 0.0, vent.y) + LavaFX.IMPACT
	var out := f.torso.global_position - origin
	out.y = 0.0
	if out.length_squared() < 0.0025:
		# At the exact centre, follow the horizontal travel of the rock.
		out = Vector3(-LavaFX.RELEASE.x, 0.0, -LavaFX.RELEASE.z)
	out = out.normalized()
	var contacts := _contacts(f, origin) if graze.is_empty() else graze
	var coverage := float(graze.get("coverage", 1.0))
	if contacts.rock != null:
		_chip(f, contacts.rock, contacts.top, Vector3.DOWN, 3.65, 1.65, ROCK_CELLS, draw)
	# On a large creature both contacts can be on the same trunk.
	var blast: VoxelPart = contacts.blast
	if blast != null and (blast != contacts.rock or contacts.face.distance_to(contacts.top) > 7.0 * blast.vf * blast.part_scale):
		var away := blast.to_global(contacts.face) - origin
		# Carve one wider patch into the exposed side of the part. Both
		# radius and depth are in cells. A sliver inside the warning gets
		# a small nick, even if it lies on a large, flat surface.
		var exposed := sqrt(coverage)
		var width := lerpf(1.25, 3.6 + 1.15 * weight, exposed)
		var depth := lerpf(1.0, 2.6 + 0.4 * weight, exposed)
		_chip(f, blast, contacts.face, away.normalized(), width, depth, ceili(BLAST_CELLS * coverage), draw)
	# Apply a single shock across the connected body, so it moves together
	# rather than stretching the torso joint. Larger bodies move less.
	var push := RIM_VELOCITY.lerp(MID_VELOCITY, weight * 2.0)
	if weight >= 0.5:
		push = MID_VELOCITY.lerp(CENTRE_VELOCITY, weight * 2.0 - 1.0)
	push *= sqrt(coverage)
	var velocity := (out * push.x + Vector3.UP * push.y) / maxf(1.0, f.S)
	f.note_jolt()
	for p: VoxelPart in f.parts:
		if _connected(p, f.torso) and not p.freeze:
			p.apply_central_impulse(velocity * p.mass)

# Search the nearest parts first. The closest point on each part's box is a
# lower bound on the distance to any of its cells. Expand from there only as
# far as a live cell could improve the best contact already found.
static func _contacts(f: Fighter, origin: Vector3) -> Dictionary:
	var hits := {"rock": null, "blast": null}
	var height := origin.y
	var nearest := INF
	var order := []
	for p: VoxelPart in f.parts:
		if not _connected(p, f.torso) or p.stone or p.alive_count == 0:
			continue
		var xf := p.global_transform
		var extent := xf.basis.x.abs() * p.half_ext.x + xf.basis.y.abs() * p.half_ext.y + xf.basis.z.abs() * p.half_ext.z
		var high := xf.origin.y + extent.y
		var local := xf.affine_inverse() * origin
		var edge := local.clamp(-p.half_ext, p.half_ext)
		order.append([p, high, local, edge, local.distance_squared_to(edge), Vector2(extent.x, extent.z)])
	order.sort_custom(func(a, b): return a[1] > b[1])
	for row in order:
		var p: VoxelPart = row[0]
		var high: float = row[1]
		var cell := p.vf * p.part_scale
		var r := ROCK_RADIUS + cell * 0.5
		if high + r <= height:
			continue
		var path := origin + LavaFX.offset_at_height(high) - LavaFX.IMPACT
		var xf := p.global_transform
		var mid := Vector2(xf.origin.x, xf.origin.z)
		var axis := Vector2(path.x, path.z)
		var gap := ((mid - axis).abs() - (row[5] as Vector2)).max(Vector2.ZERO)
		if gap.length_squared() >= r * r:
			continue
		var top := xf.affine_inverse() * path
		var edge := top.clamp(-p.half_ext, p.half_ext)
		var bound := edge.distance_squared_to(top)
		var cells := p.local_positions()
		var reach := cell * 2.5
		var far := p.half_ext.length() * 2.0 + cell
		var checked := 0.0
		while true:
			# A sphere centred above the box cuts a circular cap. Below
			# the top, include the entire length swept to the current hit.
			var limit := r * r - (height - high) ** 2 if height >= high else (r + high - height) ** 2
			if limit <= bound:
				break
			var last := reach >= far or reach * reach >= limit - bound
			for i in p.voxels_within(edge, minf(reach, sqrt(limit - bound)) + 0.00001):
				var lp := cells[i]
				if checked > 0.0 and lp.distance_squared_to(edge) <= checked:
					continue
				var q := xf * lp
				if q.y + r <= height:
					continue
				var chord := r * r - axis.distance_squared_to(Vector2(q.x, q.z))
				if chord <= 0.0 or q.y + sqrt(chord) <= height:
					continue
				if not p.veiled(i) and p.drawn_at(lp):
					height = q.y + sqrt(chord)
					hits.rock = p
					hits.top = lp
			checked = reach * reach
			if last or (height >= high and bound + checked >= r * r - (height - high) ** 2):
				break
			reach *= 2.0
	order.sort_custom(func(a, b): return a[4] < b[4])
	for row in order:
		var p: VoxelPart = row[0]
		var local: Vector3 = row[2]
		var edge: Vector3 = row[3]
		var bound: float = row[4]
		if bound >= nearest:
			break
		var cells := p.local_positions()
		var reach := p.vf * p.part_scale * 2.5
		var far := p.half_ext.length() * 2.0 + reach
		while true:
			for i in p.voxels_within(edge, minf(reach, sqrt(nearest - bound)) + 0.00001):
				var d := local.distance_squared_to(cells[i])
				if d < nearest and not p.veiled(i) and p.drawn_at(cells[i]):
					nearest = d
					hits.blast = p
					hits.face = cells[i]
			if reach >= far or bound + reach * reach >= nearest:
				break
			reach *= 2.0
	return hits

static func _chip(f: Fighter, p: VoxelPart, lp: Vector3, dir: Vector3, width: float, depth: float, limit: int, draw: bool) -> void:
	var budget := mini(limit, p.alive_count - ceili(p.fx.size() * KEEP))
	if budget <= 0 or f.is_hard(p):
		return
	var cell := p.vf * p.part_scale
	var into := (p.global_basis.inverse() * dir).normalized()
	var eyes := []
	if p == f.head and not f is Beast:
		for side in ["L", "R", "C"]:
			eyes.append_array(Body.eye_voxels(p, side))
	var cells := p.local_positions()
	var gone := []
	# Keep bones, organs, and the far side intact. The same uneven edges
	# used by ordinary combat remain visible on the fine character meshes.
	for i in Fighter._ragged(p, lp, width * cell):
		if p.bone[i] or p.organ[i] != Anatomy.NONE or p.veiled(i) or i in eyes:
			continue
		if (cells[i] - lp).dot(into) > depth * cell or not p.drawn_at(cells[i]):
			continue
		gone.append(i)
	gone.sort_custom(func(a, b): return cells[a].distance_squared_to(lp) < cells[b].distance_squared_to(lp))
	if gone.size() > budget:
		gone.resize(budget)
	if gone.is_empty():
		return
	p.set_meta("lava_strike", true)
	var pieces := p.remove_voxels(gone, false)
	p.remove_meta("lava_strike")
	p.set_meta("struck_t", f.time)
	finish(p, pieces)
	if draw and not p.freeze and not pieces.is_empty():
		Chunk.spawn(p, pieces, (dir + Vector3.UP * 1.5).normalized())

# Apply the same cooled rim on the host and the puppet from the actual cells
# removed. A duplicate network message has no new pieces to process.
static func finish(p: VoxelPart, pieces: Array) -> void:
	if pieces.is_empty():
		return
	var cells := p.local_positions()
	var centre := Vector3.ZERO
	for v in pieces:
		centre += cells[v.i]
	centre /= pieces.size()
	var radius := 0.0
	for v in pieces:
		radius = maxf(radius, centre.distance_to(cells[v.i]))
	var cell := p.vf * p.part_scale
	var rim := p.voxels_within(centre, radius + cell)
	if not rim.is_empty():
		for i in rim:
			var fade := 1.0 - smoothstep(radius * 0.45, radius + cell, centre.distance_to(cells[i]))
			p.colors[i] = p.colors[i].lerp(Fire.CHAR.lerp(Color("#80351f"), 0.5), 0.82 * fade)
		p.refresh_colors(Array(rim))
	if p.has_meta("armor"):
		# Only chip the plates immediately over this patch. Derive the same
		# point from local cell IDs on the guest even if the pose has moved.
		p.fighter._blast_plates(p, centre, 8.0, radius + 2.0 * cell, radius + cell, {})
		p.fighter.shed_unsupported(p, Vector3.DOWN)

# Rejoining takes the current blood and pose from the usual fighter status.
# Replay only cells still missing, e.g. a hydra may have regrown some.
static func replay(f: Fighter, id: int) -> Array:
	var packets := []
	for pi in f.parts.size():
		var p: VoxelPart = f.parts[pi]
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		for patch: Array in p.get_meta("lava_patches", []):
			var lost := patch.filter(func(i): return not p.alive[i])
			if not lost.is_empty():
				packets.append({"id": id, "part": pi, "idx": lost, "lava": true})
	return packets
