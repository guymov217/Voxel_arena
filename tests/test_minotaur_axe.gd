extends Node
## Exercise real AI swings from the Training spawns, all the way from
## contact detection to the draw transforms and the solver's release.
var t

func _arena() -> Match:
	seed(1)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:minotaur", "immortal": true, "respawn": false, "difficulty": 0.75},
		"headless": true, "seed": 1, "decrees": [], "hazards": [],
		"loadout": {"main": "gladius", "off": "", "armor": []}})
	return m

func _edge_gap(w: Weapon, xf: Transform3D, point: Vector3) -> float:
	var p := xf.affine_inverse() * point
	var gap := INF
	for i in w.vox.size():
		var v: Array = w.vox[i]
		if v[4] == "edge" and w.alive[i] != 0:
			var d := (Vector3(v[0], v[1], v[2]) * w.vs - p).abs() - Vector3.ONE * w.vs * 0.5
			gap = minf(gap, d.max(Vector3.ZERO).length())
	return gap

func test_minotaur_wedges_the_drawn_edge_then_frees_the_victim() -> void:
	var was := Combat.canonical
	Combat.canonical = true
	var m := _arena()
	var hero: Fighter = m.me.f
	var g: Fighter = m.enemies()[0].f
	var w: Weapon = g.weapons.R
	var caught := []
	var passes := []
	m.combat.hit.connect(func(h):
		if h.get("weapon") != w or h.get("char") != hero:
			return
		if w._passing.has(hero.get_instance_id()):
			passes.append(h.type)
		if h.res.get("lodged", false):
			caught.append(h)
			t.check(h.type == "edge" and h.J >= Combat.GIANT_AXE_BITE and not h.res.removed.is_empty(), "a real, cutting axe blow")
			t.check(w.stuck != null and w.stuck.part == h.part and w.lodge_pending == null, "joint on contact, before the next physics step"))
	var held := 0
	var max_gap := 0.0
	var max_visible := 0.0
	var start := Vector3.ZERO
	var follow := 0.0
	var released := false
	var escaped := false
	for tick in 120 * 10:
		await get_tree().physics_frame
		if w.stuck != null and not released:
			if held == 0:
				start = hero.torso.global_position
			held += 1
			follow = maxf(follow, hero.torso.global_position.distance_to(start))
			max_gap = maxf(max_gap, _edge_gap(w, w.global_transform, w.stuck_point()))
			hero._seat_drawing(false)
			g._seat_drawing(false)
			var part: VoxelPart = w.stuck.part
			if held == 20:
				part.draw_now()
				w.snap_drawing()
			w._process(0.0)
			var pose := part.global_transform if Engine.get_physics_frames() < part._snap_until else part.get_global_transform_interpolated()
			var xf := part.draw_turn * pose
			var drawn := xf * (part.draw_scale * (w.stuck.lp as Vector3)) + part.draw_shift
			max_visible = maxf(max_visible, _edge_gap(w, w.vis.global_transform, drawn))
		elif held > 0 and not released:
			released = true
			t.check(hero.stuck_load < 0.001 and g.weapons.R == w, "automatic release removes the load and keeps the giant's grip")
		elif released and w.stuck != null:
			t.check(m.social.tear_out(hero), "the player can still use G to break free early")
			for i in 3:
				await get_tree().physics_frame
			escaped = w.stuck == null and hero.stuck_load < 0.001
			break
	Combat.canonical = was
	print("   axe holds %d frames, physics gap %.3f m, visible gap %.3f m, torso moved %.2f m" % [held, max_gap, max_visible, follow])
	t.check(caught.size() >= 2 and released and escaped, "two actual blows with automatic and manual releases")
	t.check(held >= 36 and held <= ceili(Weapon.GIANT_LODGE_HOLD * 120.0) + 2, "long enough to see but time bounded")
	t.check(max_gap < 0.025 and max_visible < 0.035, "the living cutting edge stays in the wound")
	t.check(follow > 0.08 and follow < 2.5, "the victim moves with the blade without being launched")
	t.check(passes.is_empty(), "no pass-through window on blade, glancing or haft impacts")
	m.queue_free()
	await get_tree().process_frame

func test_shaft_points_and_empty_contacts_cannot_wedge() -> void:
	var m := _arena()
	var g: Fighter = m.enemies()[0].f
	var w: Weapon = g.weapons.R
	var hero: Fighter = m.me.f
	t.eq(Combat.lodge_chance(w, "edge", 80.0, 0.0, {}), 1.0, "a giant's hard cut is not a lottery")
	t.eq(Combat.lodge_chance(w, "edge", 14.0, 0.0, {}), 0.0, "a light scrape cannot catch")
	t.eq(Combat.lodge_chance(w, "blunt", 80.0, 0.0, {}), 0.0, "shaft and poll cannot catch")
	t.check(not w.wedge_axe(hero, hero.torso, hero.torso.global_position, Vector3.DOWN, []), "no anchor without a fresh cut")
	var simple := m.spawn_loose_weapon(Data.preset("axe"), Vector3(2, 0.4, 3))
	simple.holder = g
	t.eq(Combat.lodge_chance(simple, "edge", 80.0, 0.0, {}), 1.0, "an axe with a rear pick still wedges on its edge")
	t.eq(Combat.lodge_chance(simple, "point", 80.0, 1.0, {}), 0.0, "the rear pick never wedges")
	simple.holder = null
	for key in ["spear", "trident", "warhammer", "gladius", "falx", "zweihander"]:
		var other := m.spawn_loose_weapon(Data.preset(key), Vector3(3, 0.4, 3))
		other.holder = g
		for kind in ["point", "edge"]:
			t.eq(Combat.lodge_chance(other, kind, 80.0, 1.0, {}), 0.0, "%s %s cannot hook like the axe" % [key, kind])
		other.holder = null
	m.queue_free()
	await get_tree().process_frame
