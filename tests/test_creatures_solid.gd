extends Node
## No creature is hollow (user, #434: "the gorilla is completely hollow: make sure no creature in the game is hollow: each one has organs, muscles and a skeleton"). Every beast and every foe of the
## game's men and giants, built as the game builds them, is taken apart in numbers: its trunk is solid flesh (a voxel with all six neighbours in the part), with a skeleton in it (a spine and ribs; a
## bone down each of its long limbs), and its organs in it (the heart, the lungs, the liver, the guts; the brain in the head), and each organ lies inside the body the creature is DRAWN with, not in
## its skin or outside it (what made the boar hollow when it was cut, user #240); the body it is drawn with has a voxel under every cell of it. A gorilla beaten on the sand, or hurled, is no longer
## dug out in the middle (Social.landing_point).

var t

const ARTHROPODS := ["scorpion", "spider"]   # (a shell and no bones of their own)

func _match() -> Match:
	Save.reset()
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 9, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -30))
	return m

## What a part is made of, in voxels: all alive, those with all six neighbours alive (the solid), bone (the bone flag or a bone organ), and each organ by name.
func _made_of(p: VoxelPart) -> Dictionary:
	var cells := {}
	for i in p.fx.size():
		if p.alive[i]:
			cells[Vector3i(p.fx[i], p.fy[i], p.fz[i])] = true
	var solid := 0
	var bone := 0
	var organs := {}
	for i in p.fx.size():
		if not p.alive[i]:
			continue
		var c := Vector3i(p.fx[i], p.fy[i], p.fz[i])
		var all := true
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if not cells.has(c + d):
				all = false
				break
		if all:
			solid += 1
		var o: int = p.organ[i]
		if p.bone[i] or (o != Anatomy.NONE and Anatomy.is_bone(o)):
			bone += 1
		if o != Anatomy.NONE and not Anatomy.is_bone(o):
			var key := Anatomy.organ_name(o)
			organs[key] = int(organs.get(key, 0)) + 1
	return {"n": cells.size(), "solid": solid, "bone": bone, "organs": organs}

func _share(d: Dictionary) -> float:
	return float(d.solid) / maxf(1.0, float(d.n))

## How deep a cell of the drawn body lies in it (0: not of it; 1 on its surface; up to `most`).
func _depth(sub: PackedInt32Array, g: Vector3i, c: Vector3i, most: int) -> int:
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= g.x or c.y >= g.y or c.z >= g.z or sub[(c.x * g.y + c.y) * g.z + c.z] == 0:
		return 0
	var out := most
	for dv in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		for n in range(1, out):
			var q: Vector3i = c + dv * n
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= g.x or q.y >= g.y or q.z >= g.z or sub[(q.x * g.y + q.y) * g.z + q.z] == 0:
				out = n
				break
	return out

func test_every_beast_is_solid_with_a_skeleton_and_its_organs() -> void:
	var m := _match()
	var bad := []
	var n := 0
	var keys: Array = Data.beasts.keys()
	keys.sort()
	for kind in keys:
		var e = m.spawn_beast({"beast": kind, "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "harmless": true})
		var b: Beast = e.f
		await get_tree().physics_frame
		n += 1
		var trunk := _made_of(b.torso)
		var why := []
		if _share(trunk) < 0.45:
			why.append("trunk only %d%% solid" % int(100.0 * _share(trunk)))
		for organ in ["heart", "lung", "liver", "guts"]:
			if int(trunk.organs.get(organ, 0)) <= 0:
				why.append("no %s" % organ)
		if not ARTHROPODS.has(kind) and int(trunk.bone) < 20:
			why.append("no skeleton in the trunk (%d bone)" % int(trunk.bone))
		var head := _made_of(b.head)
		if int(head.organs.get("brain", 0)) <= 0 and not ARTHROPODS.has(kind) and b.head != b.torso:
			why.append("no brain in the head")
		for p in b.parts:
			if p.severed:
				continue
			var what := _made_of(p)
			var nm := String(p.part_name).to_lower()
			# (A wing is a membrane two voxels thick over its bones: solid is not asked of it, its bones are.)
			if int(what.n) >= 300 and not nm.begins_with("wing") and _share(what) < 0.2:
				why.append("%s only %d%% solid" % [p.part_name, int(100.0 * _share(what))])
			if not ARTHROPODS.has(kind) and int(what.n) >= 300 and (nm.begins_with("leg") or nm.begins_with("arm") or nm.begins_with("wing")) and int(what.bone) <= 0:
				why.append("%s has no bone" % p.part_name)
			# The body it is drawn with has a voxel under each of its cells, and the organs lie in it.
			var fd := FineBody.beast_data(kind, str(p.part_name))
			if not fd.is_empty() and fd.has("sub"):
				var g: Vector3i = p.grid
				var sub: PackedInt32Array = fd.sub
				if sub.size() == g.x * g.y * g.z:
					var have := {}
					for i in p.fx.size():
						have[Vector3i(p.fx[i], p.fy[i], p.fz[i])] = true
					var empty := 0
					for x in g.x:
						for y in g.y:
							for z in g.z:
								if sub[(x * g.y + y) * g.z + z] != 0 and not have.has(Vector3i(x, y, z)):
									empty += 1
					if empty > 0:
						why.append("%s: %d cells of its drawn body have no voxel" % [p.part_name, empty])
					var out := 0
					for i in p.fx.size():
						var o: int = p.organ[i]
						if o != Anatomy.NONE and not Anatomy.is_bone(o) and _depth(sub, g, Vector3i(p.fx[i], p.fy[i], p.fz[i]), 2) < 1:
							out += 1
					if out > 0:
						why.append("%s: %d organ voxels lie outside its drawn body" % [p.part_name, out])
		if not why.is_empty():
			bad.append("%s: %s" % [kind, "; ".join(why)])
		m._remove_entity(e)
		await get_tree().physics_frame
	t.check(n >= 25, "the beasts there are (%d)" % n)
	t.check(bad.is_empty(), "none of them is hollow %s" % str(bad))
	m.queue_free()

## The men and the giants and the men of myth that are foes (the Cyclops, the Minotaur, the Titan, Medusa, Talos...): the same of their bodies.
func test_every_foe_that_is_a_man_or_a_giant_is_solid_too() -> void:
	var m := _match()
	var bad := []
	var n := 0
	var ids: Array = Data.campaign.get("enemies", {}).keys()
	ids.sort()
	for id in ids:
		var spec: Dictionary = m.enemy_spec({"e": id}, 0, 1)
		var e = m.spawn_fighter(spec)
		await get_tree().physics_frame
		var f: Fighter = e.f
		n += 1
		var trunk := _made_of(f.torso)
		var why := []
		if _share(trunk) < 0.4:
			why.append("trunk only %d%% solid" % int(100.0 * _share(trunk)))
		for organ in ["heart", "lung", "liver", "guts"]:
			if int(trunk.organs.get(organ, 0)) <= 0:
				why.append("no %s" % organ)
		if int(trunk.bone) < 20:
			why.append("no skeleton in the trunk (%d bone)" % int(trunk.bone))
		if int(_made_of(f.head).organs.get("brain", 0)) <= 0:
			why.append("no brain")
		if not why.is_empty():
			bad.append("%s: %s" % [id, "; ".join(why)])
		m._remove_entity(e)
		await get_tree().physics_frame
	t.check(n >= 25, "the foes there are (%d)" % n)
	t.check(bad.is_empty(), "none of them is hollow %s" % str(bad))
	m.queue_free()

## A gorilla hurled by the Hand of Jupiter, or one thrown, comes down with its insides in it (the landing was dug out of the middle of the trunk, where they are).
func test_a_gorilla_landing_hard_keeps_its_insides() -> void:
	var m := _match()
	var e = m.spawn_beast({"beast": "gorilla", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "harmless": true})
	var b: Beast = e.f
	await get_tree().physics_frame
	var before := _made_of(b.torso)
	m.social._throw_land(b, 19.0, Vector3(0, -1, 0))
	await get_tree().physics_frame
	var after := _made_of(b.torso)
	var lost := 0
	for o in before.organs:
		lost += int(before.organs[o]) - int(after.organs.get(o, 0))
	t.check(_share(after) > 0.9 * _share(before), "its trunk is still solid (%d%% of what it was)" % int(100.0 * _share(after) / maxf(0.01, _share(before))))
	# (Dealt in the middle of the trunk, as it was, a landing at 19 m/s took 126 organ voxels out of 1888 and 160 of the trunk's 6034 out of the gorilla; at the face of it, 10 and 100: the belly's skin and the lowest of its guts.)
	t.check(lost <= 25, "and its organs are not dug out (%d of 1888 voxels gone)" % lost)
	t.check(int(before.n) - int(after.n) < 130, "and little of its trunk is gone (%d of %d voxels)" % [int(before.n) - int(after.n), int(before.n)])
	m.queue_free()
