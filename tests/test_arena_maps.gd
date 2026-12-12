extends Node
## The maps (ArenaMap: the Temple Court and the Hippodrome; Training offers them, a bout names one with opts.arena). Each is walled in a rectangle of its own and no ring, its cover is
## solid and told to the bots, what its floor and its fire do is done to the men on it, and the bots go round its cover; the colosseum is as it was. Each has a trap of its own (the Wrath of Mars, the Race),
## is whole (a floor with no hole, ground that is all one piece), and shut: nothing a man can do or be thrown at takes him out of it.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match(map: String, extra := {}) -> Match:
	seed(5)
	var m := Match.new()
	add_child(m)
	var o := {"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "arena": map, "loadout": {"main": "gladius", "off": ""}}
	o.merge(extra, true)
	m.setup(o)
	return m

## The distance from `from` to the first thing of the world's layer along `dir` (horizontal), or -1.
func _wall_at(m: Match, from: Vector3, dir: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = m.me.f.torso.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 40.0, VoxelPart.LAYER_WORLD))
	return from.distance_to(hit.position) if not hit.is_empty() else -1.0

func test_each_map_is_walled_in_a_rectangle_of_its_own() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		await _steps(4)
		var half := ArenaMap.half_of(map)
		t.check(not ArenaMap.round_of(map) and Arena.map_id == map, "%s is a map, no round" % map)
		for k in [[Vector3(1, 0, 0), half.x], [Vector3(-1, 0, 0), half.x], [Vector3(0, 0, -1), half.y]]:
			var d := _wall_at(m, Vector3(0, 6.0, 0), k[0])
			t.check(absf(d - float(k[1])) < 0.05, "%s: the wall stands %.1f m %s of the middle (%.2f found)" % [map, float(k[1]), str(k[0]), d])
		# The north: the temple's portico stands on its edge, the hippodrome's wall.
		var dn := _wall_at(m, Vector3(0, 6.0, 0), Vector3(0, 0, 1))
		t.check(absf(dn - half.y) < 0.05, "%s: and the north wall %.1f m (%.2f found)" % [map, half.y, dn])
		# Past the corners, where the round wall would have shut it, a man can stand: no ring.
		var corner := Vector3(half.x - 1.0, 0.1, -half.y + 1.0)
		t.check(Vector2(corner.x, corner.z).length() > Arena.RADIUS, "(%s's corner lies beyond the colosseum's round)" % map)
		m.me.f.teleport(corner)
		await _steps(60)
		t.check(Vector2(m.me.f.torso.global_position.x, m.me.f.torso.global_position.z).distance_to(Vector2(corner.x, corner.z)) < 1.0, "%s: a man put in the corner stays in it (%s)" % [map, str(m.me.f.torso.global_position)])
		m.queue_free()
		await _steps(4)

func test_the_colosseum_is_as_it_was() -> void:
	var m := _match("colosseum")
	await _steps(4)
	t.check(Arena.map_id == "" and ArenaMap.round_of("colosseum") and not m.arena.has_meta("map"), "no map: the round")
	t.check(ArenaMap.obstacles_of(m.arena).is_empty() and m._map_id == "", "no cover for the bots to go round, none told them")
	var d := _wall_at(m, Vector3(0, 6.0, 0), Vector3(1, 0, 0))
	t.check(d > 14.0 and d < 15.5, "its ring wall is where it was (%.2f m)" % d)
	t.check(Arena.limit(Vector3(20, 1, 0)).x < Arena.RADIUS and is_equal_approx(Arena.limit(Vector3(20, 1, 0)).x, Arena.RADIUS - 0.25), "the camera's limit is the round's: %.2f" % Arena.limit(Vector3(20, 1, 0)).x)
	m.queue_free()
	await _steps(4)

func test_the_cover_is_solid_and_told_to_the_bots() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		await _steps(4)
		var obs: Array = ArenaMap.obstacles_of(m.arena)
		t.check(obs.size() >= 6 and m._map_obs.size() == obs.size() and m._map_id == map, "%s: %d footprints are told to the bots with the world" % [map, obs.size()])
		var space: PhysicsDirectSpaceState3D = m.me.f.torso.get_world_3d().direct_space_state
		var solid := 0
		var hard := 0
		var bare := []
		for o in obs:
			if o.get("soft", false):
				continue
			hard += 1
			var mid := Vector3((o.min.x + o.max.x) * 0.5, 0.0, (o.min.y + o.max.y) * 0.5)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3(0, 45.0, 0), mid + Vector3(0, 0.05, 0), VoxelPart.LAYER_WORLD))
			if not hit.is_empty():
				solid += 1
			else:
				bare.append(mid)
		t.check(solid == hard and hard >= 5, "%s: every footprint of the cover has the world's layer standing on it (%d of %d; none at %s)" % [map, solid, hard, str(bare)])
		m.queue_free()
		await _steps(4)

func test_the_marble_is_slippery_the_track_is_hard_and_the_braziers_burn() -> void:
	var m := _match("temple")
	await _steps(6)
	t.check(is_equal_approx(float(m.me.f.mods.get("footing", 1.0)), 0.85), "the temple's marble: footing 0.85 (%.2f)" % float(m.me.f.mods.get("footing", 1.0)))
	var man = m.me.f
	man.teleport(Vector3(0, 0.1, -6.0))
	await _steps(60)
	t.check(not Fire.is_burning(man), "away from the braziers he does not burn")
	var pit: Vector3 = ArenaMap.pits_of("temple")[1]
	man.teleport(Vector3(pit.x, ArenaMap.PIT_BED_H + 0.02, pit.z))
	await _steps(30)
	t.check(Fire.is_burning(man), "in the brazier's fire he burns")
	var lit := func(part: VoxelPart) -> bool:
		return part.spots.any(func(s): return s.kind == "fire" and float(s.t) > 0.0)
	t.check(lit.call(man.by_name["shinL"]) and lit.call(man.by_name["shinR"]), "both his legs in the fire burn, not the left alone (user)")
	t.check(not lit.call(man.head), "and his head, well over the flames, does not")
	m.queue_free()
	await _steps(4)
	var h := _match("hippodrome")
	await _steps(6)
	t.check(is_equal_approx(float(h.me.f.mods.get("footing", 1.0)), 1.1), "the hippodrome's track: footing 1.1 (%.2f)" % float(h.me.f.mods.get("footing", 1.0)))
	h.queue_free()
	await _steps(4)
	var c := _match("colosseum")
	await _steps(6)
	t.check(is_equal_approx(float(c.me.f.mods.get("footing", 1.0)), 1.0), "the colosseum's sand: as it was (%.2f)" % float(c.me.f.mods.get("footing", 1.0)))
	c.queue_free()
	await _steps(4)

func test_the_race_is_a_trap_of_its_own_with_a_clock() -> void:
	var m := _match("hippodrome")
	await _steps(4)
	var races: Array = m.hazards.list.filter(func(h): return h.type == "race")
	t.check(races.size() == 1 and m.hazards.list.size() == 1 and m.hazard_specs.size() == 1, "one race is the hippodrome's trap from the start, and is told to the guests with the start (%d traps)" % m.hazards.list.size())
	var sp: Dictionary = races[0].sp
	# The path: from the gate on the west, along the south straight, round the spina once, out at the east.
	var start := Hazards.race_pose(sp, 0.0).origin
	var end := Hazards.race_pose(sp, Hazards.race_length(sp)).origin
	t.check(is_equal_approx(start.x, float(sp.gate_x)) and is_equal_approx(start.z, -float(sp.track.r)), "it enters at the gate (%s)" % str(start))
	t.check(is_equal_approx(end.x, float(sp.exit_x)) and is_equal_approx(end.z, -float(sp.track.r)), "and leaves at the other (%s)" % str(end))
	var jump := 0.0
	var last := start
	var u := 0.25
	while u <= Hazards.race_length(sp):
		var p := Hazards.race_pose(sp, u).origin
		jump = maxf(jump, p.distance_to(last) - 0.25)
		last = p
		u += 0.25
	t.check(jump < 0.02, "the car's path is one line, with no jump in it (%.3f m over the step)" % jump)
	# The clock: idle, the horn and the gate, the run; cycles that do not run into each other and come faster.
	t.check(Hazards.race_state(sp, 0.0).state == "idle" and Hazards.race_state(sp, float(sp.first) + 1.0).state == "tele" and Hazards.race_state(sp, float(sp.first) + float(sp.tele) + 2.0).state == "run", "idle, then the horn, then the run")
	var clash := 0
	for k in 40:
		if Hazards.race_interval(sp, k) < float(sp.tele) + Hazards.race_length(sp) / Hazards.race_speed(sp, k):
			clash += 1
	t.check(clash == 0, "no team is still on the track when the next is let out (%d cycles of 40 overlap)" % clash)
	t.check(Hazards.race_interval(sp, 30) < Hazards.race_interval(sp, 0) and Hazards.race_interval(sp, 60) >= float(sp.min), "the cycles come faster, to a limit (%.1f s, then %.1f s)" % [Hazards.race_interval(sp, 0), Hazards.race_interval(sp, 60)])
	t.check(Hazards.race_speed(sp, 0) < Hazards.race_speed(sp, 5) and Hazards.race_speed(sp, 80) <= float(sp.speed) * 1.351, "and the team runs faster, to a limit (%.1f, %.1f, %.1f m/s)" % [Hazards.race_speed(sp, 0), Hazards.race_speed(sp, 5), Hazards.race_speed(sp, 80)])
	# The car is out of the world until its gate opens, and on the straight after.
	var h: Dictionary = races[0]
	t.check((h.w as Weapon).global_position.y < -10.0, "before the gate it is out of the world")
	var secs := float(sp.first) + float(sp.tele) + 4.0
	while float(h.t) < secs:
		m.hazards.update(0.05)
	var wp: Vector3 = (h.w as Weapon).global_position
	t.check(h.state == "run" and absf(wp.z + float(sp.track.r)) < 0.01 and wp.x > -float(sp.track.a) and wp.x < float(sp.track.a), "four seconds into the run it is on the south straight (%s)" % str(wp))
	m.queue_free()
	await _steps(4)

## The team's two scythes are both there to hurt (a block mirrored to the left side was written backwards and was none), the driver stands in the car, and the horses and the driver
## can be struck: spears thrown at the oncoming team bring it down where it is, the next cycle's team comes out of the gate, and a guest is told where the team stands.
func test_the_race_team_can_be_struck_and_stopped() -> void:
	var vox := Hazards.race_voxels()
	var left := 0
	var right := 0
	var driver := 0
	for v in vox:
		if String(v[3]) == "steel" and String(v[4]) == "edge":
			if int(v[0]) < 0:
				left += 1
			elif int(v[0]) > 0:
				right += 1
		if String(v[3]) == "leather":
			driver += 1
	t.check(left > 0 and left == right, "both scythes' edges are voxels, the same on each side (%d, %d)" % [left, right])
	t.check(driver > 0, "the driver is in the car (%d voxels)" % driver)
	var vs := 0.04 * Hazards.RACE_SCALE
	t.check(Hazards.race_mark(Vector3(0, 12 * vs, -4.5 * vs)) == Hazards.RACE_DRIVER_K and Hazards.race_mark(Vector3(0, 7 * vs, 28 * vs)) == 1.0 and Hazards.race_mark(Vector3(15 * vs, 4.5 * vs, -7 * vs)) == 0.0, "a blow counts on the driver and on a horse, and none on a scythe")
	var m := _match("hippodrome")
	await _steps(10)
	m.me.drive = func(_e): return {}
	m.me.f.teleport(Vector3(0, 0.1, 8))
	var race: Dictionary = m.hazards.list.filter(func(h): return h.type == "race")[0]
	var r := float(race.sp.track.r)
	race.t = float(race.sp.first) + float(race.sp.tele) + 0.5
	var thrown := 0
	var next_t := 0.0
	var tt := 0.0
	for i in 120 * 5:
		await _steps(1)
		tt += 1.0 / 120.0
		var cx: float = (race.w as Weapon).global_position.x
		if race.state == "run" and cx > -22.0 and tt >= next_t and thrown < 10:
			next_t = tt + 0.4
			thrown += 1
			var sp: Weapon = m.spawn_loose_weapon(Data.preset("spear"), Vector3(cx + 6.5, 0.95, -r + 0.35 * float(thrown % 3 - 1)))
			sp.rotation = Vector3(0, -PI / 2, 0)
			sp.linear_velocity = Vector3(-6, 0, 0)
			sp.thrown_t = 1.0
		if race.state == "down":
			break
	t.check(race.state == "down" and thrown <= 8, "spears at the horses bring the team down (%d thrown)" % thrown)
	var at := (race.w as Weapon).global_position
	await _steps(120)
	t.check((race.w as Weapon).global_position.distance_to(at) < 0.05 and (race.w as Weapon).hazard_vel.length() < 0.1, "and it stands where it fell, harmless but for its still blades")
	t.check(m.hazards.chariot_flee(Vector3(at.x, 0, at.z + 1.0)) == Vector3.ZERO, "the bots do not flee a team that is down")
	var snap: Array = m.hazards.snapshot()
	var row: Array = snap[m.hazards.list.find(race)]
	t.check(row.size() >= 10 and int(row[8]) == int(race.k), "the host tells the guests the team is down (%s)" % str(row.slice(7)))
	# The cycle after it is over: a team of its own out of the gate.
	race.t = float(race.sp.first) + Hazards.race_interval(race.sp, 0) + float(race.sp.tele) + 1.0
	await _steps(3)
	t.check(race.state != "down" and int(race.stop_k) == -1, "the next cycle brings a new team (%s)" % race.state)
	m.queue_free()
	await _steps(4)

## The car's sweep (its scythes reach 2.9 m from its middle line) clear of every footprint of the cover inside the court, so that nothing stands in its way and nothing needs to be broken by it.
func test_the_races_lane_is_clear_of_cover() -> void:
	var m := _match("hippodrome")
	await _steps(4)
	var sp: Dictionary = m.hazards.list[0].sp
	var half := ArenaMap.half_of("hippodrome")
	var obs: Array = ArenaMap.obstacles_of(m.arena)
	var nearest := 99.0
	var worst := ""
	var u := 0.0
	while u <= Hazards.race_length(sp):
		var p := Hazards.race_pose(sp, u).origin
		if absf(p.x) < half.x - 0.5:
			for o in obs:
				var dx := maxf(maxf(o.min.x - p.x, 0.0), p.x - o.max.x)
				var dz := maxf(maxf(o.min.y - p.z, 0.0), p.z - o.max.y)
				var d := sqrt(dx * dx + dz * dz)
				if d < nearest:
					nearest = d
					worst = "%s at u=%.1f" % [str(o), u]
		u += 0.5
	t.check(nearest > 3.0, "no cover nearer than 3 m (the scythes' reach, 2.9) to the car's line: %.2f m (%s)" % [nearest, worst])
	m.queue_free()
	await _steps(4)

func test_the_wrath_of_mars_is_told_by_its_clock() -> void:
	var sp := Wrath.default_spec()
	t.check(Wrath.state_at(sp, 1.0).phase == "idle" and Wrath.state_at(sp, float(sp.first) + 0.5).phase == "tele" and Wrath.state_at(sp, float(sp.first) + Wrath.TELE + 1.0).phase == "burn" and Wrath.state_at(sp, float(sp.first) + Wrath.TELE + Wrath.BURN + 0.3).phase == "fade", "idle, the gold glowing, the fire up, the fire dying")
	# The cross first, then the ring, then both.
	var burn := Wrath.TELE + 1.0
	var s0 := Wrath.state_at(sp, Wrath.start_of(sp, 0) + burn)
	var s1 := Wrath.state_at(sp, Wrath.start_of(sp, 1) + burn)
	var s2 := Wrath.state_at(sp, Wrath.start_of(sp, 2) + burn)
	t.check(s0.cross and not s0.ring and s1.ring and not s1.cross and s2.cross and s2.ring, "the cross, then the ring, then both")
	t.check(Wrath.hot(s0, 4.0, 0.2) and Wrath.hot(s0, 0.2, -9.0) and not Wrath.hot(s0, 4.0, 4.0) and not Wrath.hot(s0, 5.7, 0.0 + 2.0), "the cross burns along its arms and nowhere else")
	t.check(Wrath.hot(s1, 0.0, 5.7) and Wrath.hot(s1, -4.0, 4.1) and not Wrath.hot(s1, 0.0, 9.0) and not Wrath.hot(s1, 0.0, 3.0), "the ring burns round the altar and nowhere else")
	t.check(not Wrath.hot(Wrath.state_at(sp, Wrath.start_of(sp, 2) + 0.5), 4.0, 0.0), "where it only glows it does not burn")
	# Cycles come faster, to a limit; and most of the court is never on fire at once.
	t.check(Wrath.interval(sp, 40) < Wrath.interval(sp, 0) and Wrath.interval(sp, 60) >= 9.4, "the cycles come faster, to a limit (%.1f, %.1f s)" % [Wrath.interval(sp, 0), Wrath.interval(sp, 60)])
	var half := ArenaMap.half_of("temple")
	var burning := 0
	var total := 0
	for ix in range(-int(half.x) + 1, int(half.x) - 1):
		for iz in range(-int(half.y) + 1, int(half.y) - 1):
			total += 1
			if Wrath.in_zone(s2, float(ix), float(iz)):
				burning += 1
	t.check(float(burning) / float(total) < 0.35, "even with both up, most of the court is clear (%d of %d squares burn)" % [burning, total])

func test_a_man_on_the_gold_burns_and_the_bots_run_from_it() -> void:
	var m := _match("temple")
	await _steps(4)
	var node = m.hazards.list.filter(func(h): return h.type == "wrath")[0].node
	var sp: Dictionary = node.spec
	var man = m.me.f
	# While the cross glows (the first cycle's) a bot on it has a way off it, across it; one clear of it has none.
	node.set_clock(Wrath.start_of(sp, 0) + 0.2)
	var away: Vector3 = m.hazards.wrath_flee(Vector3(4.0, 0, 0.1))
	t.check(away != Vector3.ZERO and absf(away.z) > 0.9, "while the gold glows a bot on the cross has a way off it, across (%s)" % str(away))
	t.check(m.hazards.wrath_flee(Vector3(4.0, 0, 4.0)) == Vector3.ZERO, "and one clear of it has none")
	var out: Vector3 = Vector3(4.0, 0, 0.1) + away * 1.7
	t.check(m.hazards.wrath_flee(out) == Vector3.ZERO, "and the way leads him clear of it (%s)" % str(out))
	# The fire is up: a man clear of the cross is not touched; one on it is set alight.
	man.teleport(Vector3(4.0, 0.1, -8.0))
	node.set_clock(Wrath.start_of(sp, 0) + Wrath.TELE + 0.1)
	await _steps(150)
	t.check(not Fire.is_burning(man), "clear of the cross he does not burn")
	man.teleport(Vector3(4.0, 0.1, 0.0))
	node.set_clock(Wrath.start_of(sp, 0) + Wrath.TELE + 0.1)
	await _steps(150)
	t.check(Fire.is_burning(man), "on it he burns")
	m.queue_free()
	await _steps(4)

func test_the_way_round_the_cover() -> void:
	var m := _match("temple")
	await _steps(4)
	var obs: Array = ArenaMap.obstacles_of(m.arena)
	# Across the altar: straight on while there is room, then round it (the fire pit and the altar lie across the line).
	var far := ArenaMap.way("temple", obs, Vector3(-8, 0, 0), Vector3(8, 0, 0))
	t.check(far != Vector3.ZERO and far.x > 0.5, "from one side of the altar to the other he starts the way east (%s)" % str(far))
	var dir := ArenaMap.way("temple", obs, Vector3(-6.5, 0, 0), Vector3(8, 0, 0))
	t.check(dir != Vector3.ZERO and absf(dir.z) > 0.3, "and at the fire pit's edge the way leads off the line, round it (%s)" % str(dir))
	# In the open: nothing to say.
	var open_a := Vector3.ZERO
	var open_b := Vector3.ZERO
	# (A clear line along the court somewhere: the lanes by the long walls, where the braziers' stands and the heaps of rubble leave one.)
	for k in 50:
		var z := -9.8 + 0.4 * float(k)
		for x0 in [-9.0, 5.0]:
			if open_a == Vector3.ZERO and ArenaMap.line_clear(obs, Vector3(x0, 0, z), Vector3(x0 + 4.0, 0, z)):
				open_a = Vector3(x0, 0, z)
				open_b = Vector3(x0 + 4.0, 0, z)
	var open := ArenaMap.way("temple", obs, open_a, open_b)
	t.check(open_a != Vector3.ZERO and open == Vector3.ZERO, "and in the open he goes straight (%s)" % str(open))
	# Following the way, a man gets to the other side.
	var p := Vector3(-8, 0, 0)
	var to := Vector3(8, 0, 0)
	var steps := 0
	while steps < 400 and Vector2(p.x - to.x, p.z - to.z).length() > 1.5:
		var d := ArenaMap.way("temple", obs, p, to)
		if d == Vector3.ZERO:
			d = (to - p).normalized()
		p += d * 0.25
		steps += 1
		if steps % 40 == 0:
			await get_tree().process_frame
	t.check(steps < 400, "taking the way a step at a time he is across in %d steps of a quarter metre" % steps)
	var hit_cover := false
	for o in obs:
		if p.x > o.min.x and p.x < o.max.x and p.z > o.min.y and p.z < o.max.y:
			hit_cover = true
	t.check(not hit_cover, "and not inside the cover")
	m.queue_free()
	await _steps(4)

## A bot sent across the temple court at a man who stands on the far side of the altar gets to him; with no cover told him he stands against the altar.
func _crossing(told: bool, secs: float) -> float:
	var m := _match("temple", {"loadout": {"main": "gladius", "off": ""}})
	await _steps(4)
	if not told:
		m._map_obs = []
		m._map_id = ""
	var me = m.me
	me.f.teleport(Vector3(7.0, 0.1, 0.0))
	me.drive = func(_e): return {}
	var foe = m.spawn_fighter({"kind": "bot", "name": "B", "loadout": {"main": "gladius", "off": ""}, "team": 1, "pos": Vector3(-9.0, 0.1, 0.0), "yaw": PI / 2.0, "skill": 0.4})
	await _steps(30)
	var best := 99.0
	for i in int(secs * 120.0):
		await get_tree().physics_frame
		me.f.stamina = 100.0
		var d: float = Vector2(foe.f.torso.global_position.x - me.f.torso.global_position.x, foe.f.torso.global_position.z - me.f.torso.global_position.z).length()
		best = minf(best, d)
		if best < 2.0:
			break
	m.queue_free()
	await _steps(4)
	return best

func test_a_bot_goes_round_the_altar_to_the_man_behind_it() -> void:
	var told := await _crossing(true, 25.0)
	t.check(told < 2.0, "told the cover, he is at the man within 25 s (nearest %.1f m)" % told)
	var blind := await _crossing(false, 25.0)
	t.check(blind > 3.0, "(told nothing, he walks at the altar and stands against it: nearest %.1f m)" % blind)

# ------------------------------------------------------------------------------------------------ whole and shut

## Rays from many places inside, in every direction and at heights from the sand to 30 m, each meet the world's layer, and inside the walls: nothing leaves through a seam, a corner or a gate.
func test_each_map_is_shut_to_every_ray_from_inside() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		await _steps(4)
		var half := ArenaMap.half_of(map)
		var space: PhysicsDirectSpaceState3D = m.me.f.torso.get_world_3d().direct_space_state
		var rays := 0
		var leaks := 0
		var outside := 0
		var worst := ""
		for ix in range(-2, 3):
			for iz in range(-2, 3):
				for y in [0.4, 2.0, 8.0, 30.0]:
					var from := Vector3(ix * (half.x - 2.0) / 2.0, y, iz * (half.y - 2.0) / 2.0)
					for k in 48:
						var a := TAU * float(k) / 48.0
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(sin(a), 0, cos(a)) * 90.0, VoxelPart.LAYER_WORLD))
						rays += 1
						if hit.is_empty():
							leaks += 1
							worst = "from %s at %.0f deg" % [str(from), rad_to_deg(a)]
						elif absf(hit.position.x) > half.x + 0.05 or absf(hit.position.z) > half.y + 0.05:
							outside += 1
							worst = "from %s at %.0f deg hit %s" % [str(from), rad_to_deg(a), str(hit.position)]
		t.check(leaks == 0 and outside == 0, "%s: %d rays from inside, %d got out, %d met something outside the walls %s" % [map, rays, leaks, outside, worst])
		m.queue_free()
		await _steps(4)

## What is thrown at the walls from the middle of the court, flat, high and steep, at 25 to 30 m/s, in every direction, is inside the map when it comes to rest.
func test_nothing_flung_leaves_the_map() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		await _steps(4)
		var half := ArenaMap.half_of(map)
		var balls := []
		for k in 24:
			for style in [[25.0, 0.0], [25.0, 0.5], [30.0, 1.2]]:
				var b := RigidBody3D.new()
				b.collision_layer = VoxelPart.LAYER_BODY
				b.collision_mask = VoxelPart.LAYER_WORLD
				b.continuous_cd = true
				b.mass = 70.0
				var cs := CollisionShape3D.new()
				var sh := SphereShape3D.new()
				sh.radius = 0.3
				cs.shape = sh
				b.add_child(cs)
				m.add_child(b)
				b.global_position = Vector3(0.0, 2.6, -7.0)
				var a := TAU * float(k) / 24.0
				var el: float = style[1]
				b.linear_velocity = Vector3(sin(a) * cos(el), sin(el), cos(a) * cos(el)) * float(style[0])
				balls.append(b)
		await _steps(120 * 9)
		var out := 0
		var worst := ""
		for b in balls:
			var p: Vector3 = b.global_position
			if absf(p.x) > half.x + 0.3 or absf(p.z) > half.y + 0.3 or p.y < -1.0:
				out += 1
				worst = str(p)
		t.check(out == 0, "%s: %d of %d things flung out of the middle ended outside it %s" % [map, out, balls.size(), worst])
		m.queue_free()
		await _steps(4)

## The ground has no hole in it: a ray down from above, every metre across the court, meets the world's layer at the floor's height (or on a prop's top, where one stands).
func test_the_floor_is_whole() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		await _steps(4)
		var half := ArenaMap.half_of(map)
		var space: PhysicsDirectSpaceState3D = m.me.f.torso.get_world_3d().direct_space_state
		var n := 0
		var holes := 0
		var worst := ""
		var x := -half.x + 0.3
		while x < half.x - 0.3:
			var z := -half.y + 0.3
			while z < half.y - 0.3:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 60.0, z), Vector3(x, -3.0, z), VoxelPart.LAYER_WORLD))
				n += 1
				if hit.is_empty() or hit.position.y < -0.15:
					holes += 1
					worst = "(%.1f, %.1f)" % [x, z]
				z += 1.0
			x += 1.0
		t.check(holes == 0, "%s: %d places of %d have no floor %s" % [map, holes, n, worst])
		m.queue_free()
		await _steps(4)

## What the bots walk on is one piece: from where the man stands, every cell of the court that a man's width fits in can be reached without passing through cover.
func test_the_free_ground_is_all_one_piece() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		await _steps(4)
		var obs: Array = ArenaMap.obstacles_of(m.arena)
		var g: Dictionary = ArenaMap._grid_of(map, obs)
		var w := int(g.w)
		var h := int(g.h)
		var blocked: PackedByteArray = g.blocked
		var start := ArenaMap._cell(map, g, m.me.f.torso.global_position)
		t.check(blocked[start] == 0, "%s: the man starts on free ground" % map)
		var seen := PackedByteArray()
		seen.resize(w * h)
		var queue := [start]
		seen[start] = 1
		var reached := 0
		while not queue.is_empty():
			var c: int = queue.pop_back()
			reached += 1
			var cx: int = c % w
			var cy: int = c / w
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + d.x
				var ny: int = cy + d.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var ci: int = ny * w + nx
				if seen[ci] == 0 and blocked[ci] == 0:
					seen[ci] = 1
					queue.append(ci)
		var free := 0
		var lost_lo := Vector2(99, 99)
		var lost_hi := Vector2(-99, -99)
		var lost := []
		var half := ArenaMap.half_of(map)
		for i in w * h:
			if blocked[i] == 0:
				free += 1
				if seen[i] == 0:
					var p := Vector2(-half.x + float(i % w) * ArenaMap.CELL, -half.y + float(i / w) * ArenaMap.CELL)
					lost_lo = lost_lo.min(p)
					lost_hi = lost_hi.max(p)
					if lost.size() < 40:
						lost.append(p)
		t.check(free > 400 and free - reached <= 6, "%s: %d of %d free cells (%.1f m each side) are reached from the start (the rest lie between %s and %s: %s)" % [map, reached, free, ArenaMap.CELL, str(lost_lo), str(lost_hi), str(lost)])
		m.queue_free()
		await _steps(4)


## Training offers the arenas: the list (the colosseum's round, then the maps), a saved choice that is no arena read as the colosseum, and what a bout is begun with.
func test_training_offers_the_maps_and_names_the_one_picked() -> void:
	t.eq(",".join(ArenaMap.choices()), "colosseum,temple,hippodrome", "the colosseum, then the maps")
	var expected := ["colosseum", "temple", "hippodrome", "twilight_forest", "marsh", "lava_cave", "frozen_lake", "dragon_lair"]
	t.eq(ArenaMap.training_choices(), expected, "all active arenas, with the original temple only")
	t.eq(ArenaMap.clean_choice("moon"), "colosseum", "a name that is no arena is the colosseum")
	t.eq(ArenaMap.clean_choice(null), "colosseum", "and so is nothing")
	t.eq(ArenaMap.clean_choice(7), "colosseum", "and a number")
	t.eq(ArenaMap.clean_choice("temple"), "temple", "a map is a map")
	t.eq(ArenaMap.name_of("colosseum"), "The Colosseum", "the round's name in the list")
	t.eq(ArenaMap.name_of("hippodrome"), "The Hippodrome", "a map's own")
	t.check(ArenaMap.rules_of("temple").contains("fire pits") and ArenaMap.rules_of("hippodrome").contains("horn") and ArenaMap.rules_of("colosseum") != "", "each says what is special in it")
	t.eq(ArenaMap.sky_of("temple"), "evening", "the temple's evening")
	t.eq(ArenaMap.sky_of("hippodrome"), "noon", "the hippodrome's noon")
	t.eq(ArenaMap.sky_of("colosseum", "golden"), "golden", "the colosseum's is the one asked for")
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.training.arena = "moon"   # (a save from nowhere)
	menu.show_screen("training")
	await get_tree().process_frame
	await get_tree().process_frame
	t.eq(menu.training.arena, "colosseum", "a stale choice is the colosseum on the screen")
	var picks := []
	_all_nodes(menu, func(n): return n is OptionButton and (n as OptionButton).item_count == expected.size() and (n as OptionButton).get_item_text(0) == Loc.t("The Colosseum"), picks)
	t.eq(picks.size(), 1, "one list of arenas on the screen")
	if picks.size() != 1:
		menu.queue_free()
		return
	var pick: OptionButton = picks[0]
	t.eq(",".join([pick.get_item_text(0), pick.get_item_text(1), pick.get_item_text(2)]), "The Colosseum,The Temple Court,The Hippodrome", "the three by name")
	var o0: Dictionary = menu.training_opts()
	t.check(not o0.has("arena") and not o0.has("sky") and o0.mode == "training", "the colosseum: nothing named, as it ever was")
	pick.select(1)
	pick.item_selected.emit(1)
	await get_tree().process_frame
	# (No description under the list, whichever is picked: the owner did not want one.)
	var said: Array = []
	_all_nodes(menu, func(n): return n is Label and ((n as Label).text.begins_with("Polished marble") or (n as Label).text.begins_with("A horn,") or (n as Label).text.begins_with("The round arena")), said)
	t.eq(said.size(), 0, "nothing is said under the list of arenas")
	var o1: Dictionary = menu.training_opts()
	t.check(menu.training.arena == "temple" and o1.get("arena") == "temple" and o1.get("sky") == "evening", "the temple: its court and its evening (%s, %s)" % [str(o1.get("arena")), str(o1.get("sky"))])
	pick.select(2)
	pick.item_selected.emit(2)
	await get_tree().process_frame
	said.clear()
	_all_nodes(menu, func(n): return n is Label and ((n as Label).text.begins_with("Polished marble") or (n as Label).text.begins_with("A horn,") or (n as Label).text.begins_with("The round arena")), said)
	t.eq(said.size(), 0, "nor for the hippodrome")
	var o2: Dictionary = menu.training_opts()
	t.check(o2.get("arena") == "hippodrome" and o2.get("sky") == "noon" and (o2.training as Dictionary).get("arena") == "hippodrome", "the hippodrome: its court and its noon")
	for i in range(3, expected.size()):
		var id: String = expected[i]
		t.eq(pick.get_item_text(i), Loc.t(ArenaMap.name_of(id)), "name of " + id)
		pick.select(i)
		pick.item_selected.emit(i)
		var opts: Dictionary = menu.training_opts()
		t.eq(opts.get("arena"), id, "training starts on " + id)
		t.eq(opts.get("sky"), ArenaMap.sky_of(id), "sky for " + id)
	pick.select(0)
	pick.item_selected.emit(0)
	var o3: Dictionary = menu.training_opts()
	t.check(not o3.has("arena") and not o3.has("sky"), "and the colosseum again: nothing named")
	menu.queue_free()
	await get_tree().process_frame

func _all_nodes(n: Node, pred: Callable, out: Array) -> void:
	if pred.call(n):
		out.append(n)
	for c in n.get_children():
		_all_nodes(c, pred, out)

## A training bout on a map begins with every man standing in the open, inside the walls and clear of the cover (and of the fire pits): the player, the sparring partners, a boss and a beast.
func test_a_training_bout_on_a_map_begins_with_every_man_in_the_open() -> void:
	for map in ["temple", "hippodrome"]:
		for kase in [["gladiator", 3], ["foe:giant", 1], ["lion", 3]]:
			var who: String = kase[0]
			var m := _match(map, {"training": {"enemy": who, "count": kase[1], "respawn": false, "difficulty": 0.5, "behaviour": "still"}, "sky": ArenaMap.sky_of(map)})
			await _steps(6)   # (as they were put: the beasts are on the move soon after)
			var obs := ArenaMap.obstacles_of(m.arena)
			var half := ArenaMap.half_of(map)
			var men := 0
			for e in m.entities:
				if not is_instance_valid(e.f) or not e.f.alive:
					continue
				men += 1
				var p: Vector3 = e.f.torso.global_position
				var worst := 99.0
				for o in obs:
					# (how far outside the footprint he stands: negative inside it)
					var dx := maxf(o.min.x - p.x, p.x - o.max.x)
					var dz := maxf(o.min.y - p.z, p.z - o.max.y)
					worst = minf(worst, maxf(dx, dz))
				# (Inside the walls by what the map's places keep from them: tests/test_map_spawns.gd holds the places themselves to 0.85 m.)
				t.check(worst > 0.3 and absf(p.x) < half.x - 0.8 and absf(p.z) < half.y - 0.8 and p.y > -0.5 and p.y < 10.0, "%s, %s: a man at (%.1f, %.1f) is in the open, %.1f m off the cover" % [map, who, p.x, p.z, worst])
			t.eq(men, 1 + int(kase[1]), "%s, %s: every man stands" % [map, who])
			m.queue_free()
			await _steps(4)
