extends Node
## Where the fighters come in on a map (the owner: "the enemies and the players are to come in at places that make sense on the map", "places for up to eight real players and bots, for
## the multiplayer and the campaign"): ArenaMap's `spawn` (eight a side at the two gates, two more a side for the great ones, eight spread over the court, the hill), Match.map_place and
## fit_place, and who comes in where in training, the campaign (a party of eight and its foes) and the fights of the Arena. The colosseum is as it was.

var t

## (The places are kept as 32-bit floats: a gap of exactly 1.2 m reads as 1.1999998, and is the gap that was meant.)
const SLACK := 0.01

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

## How far outside every footprint of `obs` the point stands (negative inside one).
func _off_cover(obs: Array, p: Vector3) -> float:
	var worst := 99.0
	for o in obs:
		worst = minf(worst, Vector2(maxf(maxf(o.min.x - p.x, 0.0), p.x - o.max.x), maxf(maxf(o.min.y - p.z, 0.0), p.z - o.max.y)).length())
	return worst

## How near the chariot's path comes to the point.
func _off_track(p: Vector3) -> float:
	var sp: Dictionary = ArenaMap.hazards_of("hippodrome")[0]
	var best := 99.0
	var u := 0.0
	while u <= Hazards.race_length(sp):
		var q: Vector3 = Hazards.race_pose(sp, u).origin
		best = minf(best, Vector2(q.x - p.x, q.z - p.z).length())
		u += 0.25
	return best

## The data: eight places a side at the two gates, two more a side for the great ones, eight spread over the court for a fight of everyone for himself. Every one on open ground, off what
## the map's own trap burns or runs down, a stride and more from the next of its list; the two sides at the two ends of the court.
func test_every_map_has_places_for_eight_a_side_on_open_ground() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		var obs := ArenaMap.obstacles_of(m.arena)
		var half := ArenaMap.half_of(map)
		t.check(ArenaMap.has_spawns(map) and m.on_map(), "%s has places of its own" % map)
		for ln in ["a", "b", "big_a", "big_b", "ring"]:
			var big: bool = ln.begins_with("big")
			var ps := ArenaMap.spawn_list(map, ln)
			t.eq(ps.size(), 2 if big else 8, "%s, %s: its places" % [map, ln])
			var room := 1.95 if big else 0.85
			var apart := 3.3 if big else (6.0 if ln == "ring" else 1.45)
			for i in ps.size():
				var p: Vector3 = ps[i]
				t.check(_off_cover(obs, p) >= room, "%s, %s %d (%.1f, %.1f): %.2f m off the cover (%.2f asked)" % [map, ln, i, p.x, p.z, _off_cover(obs, p), room])
				t.check(half.x - absf(p.x) >= (2.5 if big else 0.85) and half.y - absf(p.z) >= (1.95 if big else 0.85), "%s, %s %d: inside the walls" % [map, ln, i])
				# (A great one may stand on the god's gold as it comes in: the first fire is thirteen seconds off. Nobody stands where the chariot runs.)
				if map == "temple" and not big:
					t.check(not Wrath.in_zone({"cross": true, "ring": true}, p.x, p.z, 0.85), "%s, %s %d (%.1f, %.1f): off the god's gold" % [map, ln, i, p.x, p.z])
				if map == "hippodrome":
					t.check(_off_track(p) >= 2.95, "%s, %s %d (%.1f, %.1f): %.2f m off the chariot's way" % [map, ln, i, p.x, p.z, _off_track(p)])
				for j in range(i + 1, ps.size()):
					t.check(Vector2(p.x - ps[j].x, p.z - ps[j].z).length() >= apart, "%s, %s: %d and %d are %.2f m apart" % [map, ln, i, j, Vector2(p.x - ps[j].x, p.z - ps[j].z).length()])
					# (Of a side at its gate: nobody in front of another within a weapon's reach. They face along the court's length.)
					if ln == "a" or ln == "b":
						t.check(absf(p.z - ps[j].z) >= 1.2 - SLACK or absf(p.x - ps[j].x) >= 2.8 - SLACK, "%s, %s: %d does not stand in front of %d (%.1f m to the side, %.1f m ahead)" % [map, ln, i, j, absf(p.z - ps[j].z), absf(p.x - ps[j].x)])
		for p in ArenaMap.spawn_list(map, "a") + ArenaMap.spawn_list(map, "big_a"):
			t.check(p.x < -half.x * 0.5 and sin(ArenaMap.face_middle(p)) > 0.5, "%s: the first side comes in at the west end, facing east" % map)
		for p in ArenaMap.spawn_list(map, "b") + ArenaMap.spawn_list(map, "big_b"):
			t.check(p.x > half.x * 0.5 and sin(ArenaMap.face_middle(p)) < -0.5, "%s: the second side at the east end, facing west" % map)
		var hill := ArenaMap.hill_of(map)
		t.check(_off_cover(obs, hill) >= 2.4 and half.x - absf(hill.x) > 2.4 and half.y - absf(hill.z) > 2.4 and absf(hill.x) < 0.01, "%s: the hill is whole and open, as far from one gate as from the other (%.1f m off the cover)" % [map, _off_cover(obs, hill)])
		m.queue_free()
		await _steps(3)
	t.check(not ArenaMap.has_spawns("colosseum") and ArenaMap.spawn_list("colosseum", "a").is_empty() and ArenaMap.hill_of("colosseum") == Vector3.ZERO, "the colosseum has none: its men come in where they always did")

## Those who come in together are never put on one another: the next of the list is given to him whose own is taken, a great one stands clear of the men.
func test_no_two_come_in_at_one_place() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		var got := []
		for i in 8:
			got.append(m.map_place("b", 0))   # (every one asks for the first place)
		for i in got.size():
			for j in range(i + 1, got.size()):
				t.check(got[i].distance_to(got[j]) >= 1.4, "%s: eight who ask for the one place stand apart (%d, %d: %.2f m)" % [map, i, j, got[i].distance_to(got[j])])
		m.time += Match.MAP_PLACE_HOLD + 0.1   # (later: the places are free again)
		var boss := m.map_place("b", 0, true)
		var men := []
		for i in 5:
			men.append(m.map_place("b", i))
		for q in men:
			t.check(Vector2(boss.x - q.x, boss.z - q.z).length() >= ArenaMap.SPAWN_BIG + ArenaMap.SPAWN_MAN - 0.01, "%s: a man of the boss's escort stands %.2f m from him" % [map, Vector2(boss.x - q.x, boss.z - q.z).length()])
		t.check(ArenaMap.spawn_list(map, "big_b").has(boss), "%s: the great one at a clear place of his side" % map)
		m.queue_free()
		await _steps(3)

## A party of eight in the campaign, and the foes of its bout: the players by the west gate, the foes by the east, every one on open ground and facing the middle.
func test_a_party_of_eight_and_its_foes_come_in_at_their_gates() -> void:
	for map in ["temple", "hippodrome"]:
		var peers := []
		for k in 7:
			peers.append({"id": k + 2, "name": "Friend%d" % k, "loadout": {"main": "gladius", "off": ""}})
		var m := _match(map, {"mode": "campaign", "stage": 6, "peers": peers, "coop": true})
		await _steps(4)
		var obs := ArenaMap.obstacles_of(m.arena)
		var half := ArenaMap.half_of(map)
		var hs := m.humans()
		var es := m.enemies()
		t.eq(hs.size(), 8, "%s: the eight of the party stand" % map)
		t.check(es.size() >= 1, "%s: their foes too (%d)" % [map, es.size()])
		for e in hs + es:
			var p: Vector3 = e.f.torso.global_position
			var foe: bool = e.team == Match.ENEMY_TEAM
			t.check(_off_cover(obs, p) > 0.4 and half.x - absf(p.x) > 0.6 and half.y - absf(p.z) > 0.6, "%s: %s at (%.1f, %.1f) is on open ground" % [map, e.f.display_name, p.x, p.z])
			t.check((p.x > half.x * 0.45) if foe else (p.x < -half.x * 0.45), "%s: %s by the %s gate (x %.1f)" % [map, e.f.display_name, "east" if foe else "west", p.x])
			t.check(sin(e.f.yaw) * (-1.0 if foe else 1.0) > 0.4, "%s: %s faces the court" % [map, e.f.display_name])
		var all := hs + es
		for i in all.size():
			for j in range(i + 1, all.size()):
				var d: float = Vector2(all[i].f.torso.global_position.x - all[j].f.torso.global_position.x, all[i].f.torso.global_position.z - all[j].f.torso.global_position.z).length()
				t.check(d > 1.0, "%s: %s and %s are %.2f m apart" % [map, all[i].f.display_name, all[j].f.display_name, d])
		m.queue_free()
		await _steps(4)

## The fights of the Arena on a map: two sides at the two gates (Red against Blue, the players against the waves, the hunt's beasts), everyone for himself spread over the court, and the
## hill where the map puts it.
func test_the_arenas_fights_come_in_by_the_map() -> void:
	for map in ["temple", "hippodrome"]:
		var obs_of := func(mm: Match) -> Array: return ArenaMap.obstacles_of(mm.arena)
		var half := ArenaMap.half_of(map)
		# Red against Blue: each side at its gate.
		var m := _match(map, {"mode": "teams"})
		await _steps(4)
		t.check(m.entities.size() >= 4, "%s, teams: both sides stand (%d)" % [map, m.entities.size()])
		for e in m.entities:
			var p: Vector3 = e.f.torso.global_position
			t.check((p.x < -half.x * 0.45) if e.team % 2 == 0 else (p.x > half.x * 0.45), "%s, teams: %s of side %d at its gate (x %.1f)" % [map, e.f.display_name, e.team, p.x])
			t.check(_off_cover(obs_of.call(m), p) > 0.4, "%s, teams: %s on open ground" % [map, e.f.display_name])
		m.queue_free()
		await _steps(3)
		# Everyone for himself: spread over the court, nobody within a few strides of another.
		m = _match(map, {"mode": "ffa"})
		await _steps(4)
		var es := m.entities
		t.check(es.size() >= 4, "%s, free for all: they stand (%d)" % [map, es.size()])
		for i in es.size():
			t.check(_off_cover(obs_of.call(m), es[i].f.torso.global_position) > 0.4, "%s, free for all: %s on open ground" % [map, es[i].f.display_name])
			for j in range(i + 1, es.size()):
				var d: float = es[i].f.torso.global_position.distance_to(es[j].f.torso.global_position)
				t.check(d > 5.0, "%s, free for all: %s and %s start %.1f m apart" % [map, es[i].f.display_name, es[j].f.display_name, d])
		m.queue_free()
		await _steps(3)
		# The hunt: the player by the west gate, the beasts let in at the east.
		m = _match(map, {"mode": "hunt"})
		await _steps(4)
		t.check(m.me.f.torso.global_position.x < -half.x * 0.45, "%s, the hunt: the hunter by the west gate" % map)
		var beasts := m.entities.filter(func(e): return e.kind == "beast")
		t.check(not beasts.is_empty(), "%s, the hunt: its beasts are in (%d)" % [map, beasts.size()])
		for e in beasts:
			t.check(e.f.torso.global_position.x > half.x * 0.3 and _off_cover(obs_of.call(m), e.f.torso.global_position) > 0.2, "%s, the hunt: %s let in at the east end (x %.1f)" % [map, e.f.display_name, e.f.torso.global_position.x])
		m.queue_free()
		await _steps(3)
		# The hill: where the map puts it.
		m = _match(map, {"mode": "hill"})
		await _steps(2)
		t.check(m.modes.hill.p.is_equal_approx(ArenaMap.hill_of(map)) and m.modes.hill.p != Vector3.ZERO, "%s, the hill: at the map's own place" % map)
		m.queue_free()
		await _steps(3)
	# The colosseum: as it always was.
	var c := _match("colosseum", {"mode": "hill"})
	await _steps(2)
	t.check(c.modes.hill.p == Vector3.ZERO, "the colosseum's hill is the middle of the sand")
	t.check(not c.on_map() and c.fit_place(Vector3(0, 0.1, 12)) == Vector3(0, 0.1, 12), "and what comes in there comes in where it did")
	c.queue_free()
	await _steps(3)

## What is let in at a place worked out for the colosseum's round is put on the court's own ground: the round's far side is beyond a court's wall, and its middle is an altar.
func test_a_place_meant_for_the_round_is_fitted_to_the_court() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map)
		var obs := ArenaMap.obstacles_of(m.arena)
		var half := ArenaMap.half_of(map)
		for p in [Vector3(0, 0.1, 12), Vector3.ZERO, Vector3(13.0, 7.0, 13.0), Vector3(-20.0, 0.0, 0.0), Vector3(4.6, 0.0, 0.0)]:
			var q := m.fit_place(p, 1.0)
			t.check(_off_cover(obs, q) >= 0.99 and half.x - absf(q.x) >= 0.99 and half.y - absf(q.z) >= 0.99 and is_equal_approx(q.y, p.y), "%s: (%.1f, %.1f) is put at (%.1f, %.1f), on the court's ground" % [map, p.x, p.z, q.x, q.z])
			t.check(Vector2(q.x - clampf(p.x, -half.x, half.x), q.z - clampf(p.z, -half.y, half.y)).length() < 6.0, "%s: and not far from where it was meant" % map)
		var free: Vector3 = ArenaMap.spawn_list(map, "a")[0]
		t.check(m.fit_place(free, 0.8).is_equal_approx(free), "%s: a place that is free already stays" % map)
		m.queue_free()
		await _steps(3)

## Those who come in together do not strike one another as they come: three armed partners by their gate (the first places of a side: a sword held out by a man behind was in the back
## of the man ahead), and a party of eight by theirs.
func test_nobody_is_struck_as_they_come_in() -> void:
	for map in ["temple", "hippodrome"]:
		var m := _match(map, {"training": {"enemy": "gladiator", "count": 3, "respawn": false, "behaviour": "still", "weapon": "gladius", "immortal": true}})
		var hits := [0]
		m.combat.hit.connect(func(_h): hits[0] += 1)
		await _steps(240)
		t.eq(hits[0], 0, "%s: three partners with swords stand two seconds by their gate and no blow lands" % map)
		for e in m.enemies():
			t.check(e.f.blood >= 99.9, "%s: %s is whole" % [map, e.f.display_name])
		m.queue_free()
		await _steps(4)
		var peers := []
		for k in 7:
			peers.append({"id": k + 2, "name": "Friend%d" % k, "loadout": {"main": ["gladius", "spear", "zweihander", "axe"][k % 4], "off": ""}})
		var c := _match(map, {"mode": "campaign", "stage": 6, "peers": peers, "coop": true, "loadout": {"main": "spear", "off": ""}})
		var hits2 := [0]
		c.combat.hit.connect(func(_h): hits2[0] += 1)
		await _steps(120)
		t.eq(hits2[0], 0, "%s: a party of eight with swords, spears and greatswords comes in and no blow lands in the first second" % map)
		c.queue_free()
		await _steps(4)
