extends Node
## What stands on a map's court is solid (the owner: "the things in the middle of the map are to be solid, and a man is to be able to bump into them"). Seen from their own triangles, every
## thing on the Temple Court and the Hippodrome that stands a third of a metre and more had a body of the world's under it but the tall braziers, the fire pits and the heaps of rubble, which a
## man walked through: now a brazier's stand is a pillar, a heap of rubble a low block, and a fire pit has a low rim a man steps over to the fire inside it, which is open as it was (it burns him).

var t

func _models(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_models(c, out)

## How much of what a placed model draws at a man's height a man can not walk into: each cell (0.1 m) where its triangles stand 0.25 m to 1.9 m over the court (what hangs over a man's head, a
## brazier's bowl, is not in his way), held by the world's layer at the height it is drawn to (a hand's breadth, 0.15 m, either way: a man's limbs are no thinner).
func _held(space: PhysicsDirectSpaceState3D, n: Node3D) -> Array:
	var meshes := []
	_models(n, meshes)
	var heights := {}
	var cell := 0.1
	for mi: MeshInstance3D in meshes:
		var faces: PackedVector3Array = mi.mesh.get_faces()
		var xf: Transform3D = mi.global_transform
		for i in range(0, faces.size(), 3):
			var p0 := xf * faces[i]
			var p1 := xf * faces[i + 1]
			var p2 := xf * faces[i + 2]
			var steps := clampi(int(sqrt(absf((p1 - p0).cross(p2 - p0).length()) * 0.5) / 0.05) + 1, 1, 30)
			for u in steps + 1:
				for v in steps + 1 - u:
					var p := p0 + (p1 - p0) * (float(u) / steps) + (p2 - p0) * (float(v) / steps)
					if p.y > 1.9:
						continue
					var k := Vector2i(int(floor(p.x / cell)), int(floor(p.z / cell)))
					if not heights.has(k) or p.y > float(heights[k]):
						heights[k] = p.y
	var cells := 0
	var held := 0
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = VoxelPart.LAYER_WORLD
	for k: Vector2i in heights:
		var h: float = heights[k]
		if h < 0.25:
			continue
		cells += 1
		var at := Vector3((float(k.x) + 0.5) * cell, clampf(h * 0.6, 0.2, 1.2), (float(k.y) + 0.5) * cell)
		for o in [Vector3.ZERO, Vector3(0.15, 0, 0), Vector3(-0.15, 0, 0), Vector3(0, 0, 0.15), Vector3(0, 0, -0.15)]:
			q.position = at + o
			if not space.intersect_point(q, 1).is_empty():
				held += 1
				break
	return [held, cells]

func test_everything_standing_on_the_court_is_solid() -> void:
	for map in ["temple", "hippodrome"]:
		var a := Arena.new()
		add_child(a)
		a.build(map, true, "noon")
		for i in 4:
			await get_tree().physics_frame
		var space := a.get_world_3d().direct_space_state
		var half := ArenaMap.half_of(map)
		var holder: Node3D = a.get_node("Map_" + map)
		var seen := 0
		for n in holder.get_children():
			if not (n is Node3D) or n is StaticBody3D or n is Light3D or n is Breakable or n is Weapon:
				continue
			var p: Vector3 = (n as Node3D).global_position
			if absf(p.x) > half.x - 0.5 or absf(p.z) > half.y - 0.5:
				continue
			var hc := _held(space, n)
			if int(hc[1]) < 20:
				continue
			var named := String(n.name)
			seen += 1
			var share := float(hc[0]) / float(hc[1])
			t.check(share >= 0.75, "%s: %s at (%.1f, %.1f) is solid where it is drawn (%.0f%% of %d cells)" % [map, named, p.x, p.z, share * 100.0, int(hc[1])])
		t.check(seen >= (8 if map == "temple" else 3), "%s: %d things standing on the court looked at" % [map, seen])
		a.queue_free()
		await get_tree().physics_frame

func _match(map: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "arena": map, "loadout": {"main": "gladius", "off": ""}})
	return m

func _solid_at(m: Match, p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = VoxelPart.LAYER_WORLD
	return not m.me.f.torso.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()

## The fire pit: its ring of stones is solid all through and its bed of coals too, the fire over them open (a man stands in it and burns, tests/test_arena_maps.gd); the stands and the heaps, solid, are told to the bots.
func test_the_pits_rim_the_stands_and_the_heaps() -> void:
	var m := _match("temple")
	for i in 4:
		await get_tree().physics_frame
	for p: Vector3 in ArenaMap.pits_of("temple"):
		var rim := 0
		for k in 20:
			var a := TAU * float(k) / 20.0
			for r in [0.56, 0.69, 0.84]:
				if _solid_at(m, p + Vector3(cos(a) * r, 0.15, sin(a) * r)) and _solid_at(m, p + Vector3(cos(a) * r, 0.32, sin(a) * r)):
					rim += 1
		t.check(rim >= 57, "the pit at (%.1f, %.1f) has its ring of stones solid all through, as it is drawn (%d of 60)" % [p.x, p.z, rim])
		t.check(_solid_at(m, p + Vector3(0, 0.12, 0)) and _solid_at(m, p + Vector3(0.4, 0.12, 0)), "the bed of coals inside it is solid")
		t.check(not _solid_at(m, p + Vector3(0, 0.45, 0)) and not _solid_at(m, p + Vector3(0.3, 0.45, 0)), "and the fire over the coals is open")
	var obs := ArenaMap.obstacles_of(m.arena)
	var told := func(p: Vector3) -> bool:
		return obs.any(func(o): return p.x >= o.min.x and p.x <= o.max.x and p.z >= o.min.y and p.z <= o.max.y)
	for b: Vector2 in ArenaMap.TEMPLE_BRAZIERS:
		t.check(_solid_at(m, Vector3(b.x, 0.5, b.y)) and _solid_at(m, Vector3(b.x, 1.6, b.y)) and told.call(Vector3(b.x, 0, b.y)), "the brazier at (%.1f, %.1f) stands solid, and the bots know it" % [b.x, b.y])
	for r in ArenaMap.TEMPLE_RUBBLE:
		t.check(_solid_at(m, Vector3(r[0], 0.25, r[1])) and told.call(Vector3(r[0], 0, r[1])), "the heap of rubble at (%.1f, %.1f) is solid, and the bots know it" % [r[0], r[1]])
	m.queue_free()
	await get_tree().physics_frame
	var h := _match("hippodrome")
	for i in 4:
		await get_tree().physics_frame
	for b: Vector2 in ArenaMap.HIPPODROME_BRAZIERS:
		t.check(_solid_at(h, Vector3(b.x, 0.5, b.y)), "the Hippodrome's brazier at (%.1f, %.1f) stands solid" % [b.x, b.y])
	h.queue_free()
	await get_tree().physics_frame

## A man who walks at a brazier is stopped by it: he does not walk through it.
func test_a_man_walks_into_a_brazier_and_not_through_it() -> void:
	var m := _match("temple")
	for i in 20:
		await get_tree().physics_frame
	var b: Vector2 = ArenaMap.TEMPLE_BRAZIERS[4]   # (by the temple's steps, in the open court)
	var f: Fighter = m.me.f
	f.teleport(Vector3(b.x, 0.05, b.y - 2.2))
	f.yaw = 0.0
	for i in 30:
		await get_tree().physics_frame
	m.me.drive = func(_e): return {"mz": 1.0, "faceAt": Vector3(b.x, 1.0, b.y + 3.0)}
	var furthest := -1e9
	for i in 120 * 3:
		await get_tree().physics_frame
		furthest = maxf(furthest, f.torso.global_position.z)
	t.check(furthest < b.y - 0.15, "walking at it for three seconds he stops at it (his trunk got to %.2f m short of its middle)" % (b.y - furthest))
	m.queue_free()
	await get_tree().physics_frame
