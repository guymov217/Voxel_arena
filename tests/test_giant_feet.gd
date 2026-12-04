extends Node
## A giant's legs do not go into the sand in a fight (user, #443: "the giants' legs sometimes go through the floor while they fight"). A leg has no collision with the sand (the gait plants the sole and pushes
## its mark out of the sand), and a giant who strode fast or stooped to strike took the heel or the toe of a shin down into it: 14 to 25 cm at a man's size, 0.4 to 0.9 m on the great ones, in one sample in thirty
## of a bout past 8 cm and in one in twenty to one in forty past 12 (a man's, 11 at the most, one sample in a hundred past 8). The lowest corners of a giant's shin are lifted out of the sand now
## (Fighter._unground_feet, from FOOT_SINK_OK of a man's size in). Measured here: three giants against a man who fights back (the training autopilot), twenty-five seconds each, the lowest voxel of each shin and
## thigh every sixth step against the sand under it, in cm at a man's size (divided by the giant's scale).

var t

func _bout(nm: String, secs: float, sd: int) -> Dictionary:
	seed(sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:" + nm, "immortal": true, "respawn": false, "difficulty": 0.7}, "autopilot": true, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "axe", "off": "roundShield"}})
	var c: Fighter = m.enemies()[0].f
	var space: PhysicsDirectSpaceState3D = c.torso.get_world_3d().direct_space_state
	var legs := []
	for pn in ["thighL", "thighR", "shinL", "shinR"]:
		legs.append(c.by_name[pn])
	var n := 0
	var over12 := 0
	var over20 := 0
	var deepest := 0.0
	var what := ""
	for i in int(secs * 120):
		await get_tree().physics_frame
		if i % 6 != 0 or not c.alive:
			continue
		for vp: VoxelPart in legs:
			if vp.severed:
				continue
			var lps := vp.local_positions()
			var lo := INF
			var at := Vector3.ZERO
			for k in lps.size():
				if vp.alive[k] == 0:
					continue
				var w: Vector3 = vp.global_transform * lps[k]
				if w.y < lo:
					lo = w.y
					at = w
			if lo == INF:
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y + 3.0, at.z), Vector3(at.x, at.y - 6.0, at.z), VoxelPart.LAYER_WORLD))
			var gy: float = (hit.position as Vector3).y if not hit.is_empty() else 0.0
			var depth := (gy - lo) / c.S
			n += 1
			if depth > deepest:
				what = "%s, state %s, hanging %s, fractured %s, thigh/shin function %.2f/%.2f" % [String(vp.part_name), c.state, str(vp.hanging), str(vp.fractured), c.leg_func("L"), c.leg_func("R")]
			deepest = maxf(deepest, depth)
			if depth > 0.12:
				over12 += 1
			if depth > 0.20:
				over20 += 1
	var out := {"n": n, "over12": over12, "over20": over20, "deepest": deepest, "S": c.S, "what": what}
	m.queue_free()
	await get_tree().process_frame
	return out

func test_a_giants_legs_stay_out_of_the_sand_in_a_fight() -> void:
	var n := 0
	var over12 := 0
	var over20 := 0
	var deepest := 0.0
	var k := 0
	for nm in ["titan", "talos", "giant", "cyclops", "minotaur", "troll"]:
		var r: Dictionary = await _bout(nm, 25.0, 40 + k)
		k += 1
		print("   %-9s S %.1f: %d leg samples, %d deeper than 12 cm at a man's size, %d than 20, the deepest %.0f cm (%s)" % [nm, r.S, r.n, r.over12, r.over20, r.deepest * 100.0, r.what])
		n += int(r.n)
		over12 += int(r.over12)
		over20 += int(r.over20)
		deepest = maxf(deepest, float(r.deepest))
	t.check(n > 3000, "enough of the bout was measured (%d leg samples)" % n)
	t.check(100.0 * float(over12) / maxf(1.0, float(n)) <= 1.5, "no more than 1.5%% of the leg samples are deeper than 12 cm at a man's size (%d of %d: %.1f%%)" % [over12, n, 100.0 * float(over12) / maxf(1.0, float(n))])
	t.check(100.0 * float(over20) / maxf(1.0, float(n)) <= 0.3, "and no more than 0.3%% are deeper than 20 cm (%d of %d; the deepest %.0f cm)" % [over20, n, deepest * 100.0])
