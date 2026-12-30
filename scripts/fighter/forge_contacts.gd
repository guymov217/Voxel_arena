extends RefCounted
## Training only. The solver reports the contact first; only an actual loose
## grip inside a pocket of surviving material earns a short, breakable pull.
## No authored tags, replacement colliders, new hit points or damage calls.
const PLANES := [[Vector3i.RIGHT, Vector3i.UP], [Vector3i.BACK, Vector3i.UP], [Vector3i.RIGHT, Vector3i.BACK]]
const DEPTH := 10
const STENCIL := &"forge_stencil"
const SWEEP := &"forge_sweep"
const RELEASE := &"forge_release"
const TIME := {"hook":0.36, "fork":0.55, "eye":0.8}
var held := {}

static func _pos(v: Array) -> Vector3i:
	return Vector3i(v[0], v[1], v[2])

# Built only on the first qualifying physical contact. Rebuilt after a chip.
static func _stencil(w: Weapon) -> Dictionary:
	if w.has_meta(STENCIL):
		var old: Dictionary = w.get_meta(STENCIL)
		if old.version == w.vox_ver:
			return old.cells
	var cells := {}
	for i in w.vox.size():
		if w.alive[i]:
			var v: Array = w.vox[i]
			cells[_pos(v)] = v[4]
	w.set_meta(STENCIL, {"cells":cells, "version":w.vox_ver})
	return cells

static func _wall(cells: Dictionary, q: Vector3i, step: Vector3i) -> bool:
	for i in range(1, DEPTH + 1):
		if cells.has(q + step * i):
			return true
	return false

# A broken loop may still have walls on four axes. Flood the local air so
# a corner gap cannot count as a closed eye, and bound pathological designs.
static func _closed(cells: Dictionary, q: Vector3i, u: Vector3i, v: Vector3i) -> bool:
	var seen := {q:true}
	var stack: Array[Vector3i] = [q]
	while not stack.is_empty():
		var p: Vector3i = stack.pop_back()
		for step in [u, -u, v, -v]:
			var next: Vector3i = p + step
			if cells.has(next) or seen.has(next):
				continue
			if (next - q).length_squared() > DEPTH * DEPTH:
				return false
			stack.append(next)
			seen[next] = true
	return true

static func pocket(cells: Dictionary, q: Vector3i) -> Dictionary:
	if cells.has(q):
		return {}
	for plane in PLANES:
		var u: Vector3i = plane[0]
		var v: Vector3i = plane[1]
		var gaps: Array[Vector3i] = []
		for step in [u, -u, v, -v]:
			if not _wall(cells, q, step):
				gaps.append(step)
				if gaps.size() == 2:
					break
		if gaps.is_empty() and _closed(cells, q, u, v):
			return {"kind":"eye","out":Vector3.ZERO}
		if gaps.size() == 1:
			return {"kind":"fork" if gaps[0] == Vector3i.UP else "hook", "out":Vector3(gaps[0])}
	return {}

static func _broad(cells: Dictionary, q: Vector3i) -> bool:
	if cells.get(q) != "blunt":
		return false
	for axis in [Vector3i.RIGHT, Vector3i.BACK]:
		var span := 1
		for step in [axis, -axis]:
			for i in range(1, 5):
				if cells.get(q + step * i) != "blunt":
					break
				span += 1
		if span < 5:
			continue
		# A crossbar between two tines or a guard can be five cells
		# across too. A striking face has backing across its width.
		for vertical in [Vector3i.UP, Vector3i.DOWN]:
			var backing := 0
			for i in range(-4, 5):
				var cell: Vector3i = q + axis * i
				if cells.get(cell) == "blunt" and cells.get(cell + vertical) == "blunt":
					backing += 1
					if backing >= 5:
						return true
				else:
					backing = 0
	return false

static func _loose(w: Weapon) -> bool:
	return w.holder == null and w.stuck == null and not w.welded and not w.freeze and not w.is_hazard and w.chain_parent == null and w.chain_head == null and not w.is_queued_for_deletion()

# One impulse per object per swing, never one per contact point. The hand
# supplies the momentum. An equal opposing impulse goes back into the hammer.
static func _sweep(tool: Weapon, item: Weapon, p: Vector3, clock: float, incoming: Vector3) -> bool:
	var cooldown: float = item.get_meta(SWEEP, -1.0)
	if clock < cooldown or incoming.length_squared() < 6.25:
		return false
	var axis := incoming.normalized()
	var speed := incoming.length() - item.velocity_at(p).dot(axis)
	if speed <= 0.0:
		return false
	var impulse := axis * minf(3.0, 0.34 * speed / (1.0 / tool.mass + 1.0 / item.mass))
	item.set_meta(SWEEP, clock + 0.23)
	item.apply_central_impulse(impulse)
	tool.apply_central_impulse(-impulse)
	return true

func touch(tool: Weapon, item: Weapon, p: Vector3, tool_shape: int, item_shape: int, clock: float, incoming: Vector3) -> void:
	if tool.is_shield or tool.is_hazard or not _loose(item) or held.has(item) or tool.chain_parent != null or tool.chain_head != null:
		return
	if not is_instance_valid(tool.holder) or not tool.holder.alive or tool.holder is Beast:
		return
	var tool_box := tool.box_for_shape(tool_shape)
	if tool_box.is_empty():
		return
	var cells := _stencil(tool)
	var hit := tool.voxel_near(tool_box, p)
	if hit < 0:
		return
	if _broad(cells, _pos(tool.vox[hit])) and _sweep(tool, item, p, clock, incoming):
		return
	if clock < float(item.get_meta(RELEASE, -1.0)):
		return
	if item.thrown_t > 0.0 and item.linear_velocity.length_squared() > 9.0:
		return
	var box := item.box_for_shape(item_shape)
	if box.is_empty() or (box.type != "grip" and not item.design.has("prop")):
		return
	# Test only the real part of the handle which touched the tool. No
	# attraction at a distance, through its shaft, or to the back of a tine.
	var grip := item.voxel_near(box, p)
	if grip < 0:
		return
	var local := Vector3(_pos(item.vox[grip])) * item.vs
	var at := item.to_global(local)
	var q := Vector3i((tool.to_local(at) / tool.vs).round())
	var slot := pocket(cells, q)
	if slot.is_empty() or (slot.kind != "eye" and box.type != "grip"):
		return
	# A persistent contact cannot renew the hold on the release tick.
	item.set_meta(RELEASE, clock + TIME[slot.kind] + 0.3)
	held[item] = {"tool":tool, "hand":tool.holder, "local":local, "anchor":Vector3(q) * tool.vs,
		"kind":slot.kind, "out":slot.out, "left":TIME[slot.kind], "tv":tool.vox_ver, "iv":item.vox_ver}

func update(dt: float) -> void:
	for item in held.keys():
		var s: Dictionary = held[item]
		var tool = s.tool
		s.left -= dt
		if s.left <= 0.0 or not is_instance_valid(item) or not is_instance_valid(tool) or not is_instance_valid(s.hand) or tool.holder != s.hand or not s.hand.alive or not _loose(item) or s.tv != tool.vox_ver or s.iv != item.vox_ver:
			held.erase(item)
			continue
		var at: Vector3 = item.to_global(s.local)
		var p: Vector3 = tool.to_global(s.anchor)
		var slip: Vector3 = at - p
		var open: Vector3 = tool.global_basis * s.out
		if slip.length() > 0.16 or slip.dot(open) > 0.045:
			held.erase(item)
			continue
		var dv: Vector3 = tool.velocity_at(p) - item.velocity_at(at) - slip * 26.0
		# The pocket never pulls across its open end. Rolling the fork
		# over or moving back out of the hook releases the handle.
		dv -= open * minf(0.0, dv.dot(open))
		var impulse: Vector3 = (dv * (dt * 32.0) / (1.0 / item.mass + 1.0 / tool.mass)).limit_length(75.0 * dt)
		item.apply_impulse(impulse, at - item.global_position)
		tool.apply_impulse(-impulse, p - tool.global_position)
