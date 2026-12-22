extends RefCounted
## Alternative entry for the last party addition. The gate's roster,
## enemy kit, and the authored second wave stay intact.
const Trials := preload("res://scripts/game/campaign_trials.gd")
const FLANK_ANGLE := 25.0
const RESERVE_AT := 3.0
const LEAD := 1.0

static func choice(m: Node, round_index: int, first: Array) -> String:
	if round_index != 0 or m.mode != "campaign" or m.role != "host" or not m.coop or m.attract or not m.evo_feature("ai"):
		return ""
	var seats: int = m._campaign_seats if m._campaign_seats > 0 else m.players_count
	if seats not in [3, 4]:
		return ""
	var flag := "flank" if seats == 3 else "reserve"
	if not Trials.enabled(flag):
		# Break the straight approach in two late melee encounters.
		# Leave authored map routes and the Butchers alone.
		if m.stage <= 40 or m.stage == 58 or m.evolution_bout not in [46, 55] \
				or m.on_map() or not m.first_legionary_lap() or m.stage_info.get("crowd", false) or m.stage_info.has("survival_ids"):
			return ""
		flag = "flank"
	elif flag == "reserve" and not m.evo_feature("waves"):
		return ""
	# Data.duel appends the crowd's copy before the party's copies. A
	# survival card keeps the ordinary line-up. Never defer a base enemy.
	var authored: Array = Ladder.bout(m.evolution_bout).get("foes", [])
	var crowd_copy: bool = m.stage_info.get("crowd", false) and not m.stage_info.has("survival_ids")
	if authored.is_empty() or first.size() <= authored.size() + int(crowd_copy) or first.any(func(e): return e.get("boss", false)):
		return ""
	return flag

static func _radius(spec: Dictionary) -> float:
	return ArenaMap.SPAWN_BIG if spec.kind == "beast" or float(spec.get("mods", {}).get("bodyScale", 1.0)) > 1.3 else ArenaMap.SPAWN_MAN

static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func _free(m: Node, p: Vector3, r: float, pending: Array) -> bool:
	if m.on_map():
		# A rejection needs no search for an alternative position. Use
		# the same footprint and margin as ArenaMap.free_near.
		var q := Vector2(p.x, p.z)
		var half := ArenaMap.half_of(m._map_id)
		if absf(q.x) > half.x - r or absf(q.y) > half.y - r:
			return false
		for obstacle in m._map_obs:
			if q.distance_squared_to(q.clamp(obstacle.min, obstacle.max)) < r * r:
				return false
		for pit in ArenaMap.pits_of(m._map_id):
			if _gap(p, pit) < ArenaMap.PIT_R + r:
				return false
		if m._evolution_terrain != null and m._evolution_terrain.surface(Vector2(p.x, p.z)) != Vector2.ONE:
			return false
	elif Vector2(p.x, p.z).length() > Arena.RADIUS - r:
		return false
	for h in m.hazard_specs:
		if h.type in ["spikes", "blade"] and _gap(p, Vector3(h.x, 0, h.z)) < r + (0.9 if h.type == "spikes" else 3.0):
			return false
	if m.hazards != null and m.hazards.danger_flee(p) != Vector3.ZERO:
		return false
	for s in pending:
		if _gap(p, s.pos) < r + _radius(s):
			return false
	for e in m.entities:
		if is_instance_valid(e.f) and is_instance_valid(e.f.torso) and _gap(p, e.f.torso.global_position) < r + _radius(e.spec):
			return false
	return true

static func flank(m: Node, spec: Dictionary, pending: Array) -> void:
	# Alternate the first choice without a random draw. An unsafe flank
	# never moves the original spawn, even on a narrow rectangular map.
	var original: Vector3 = spec.pos
	var sign_first := 1 if m.evolution_bout % 2 == 0 else -1
	for side in [sign_first, -sign_first]:
		var p := original.rotated(Vector3.UP, deg_to_rad(FLANK_ANGLE * side))
		if not _free(m, p, _radius(spec), pending):
			continue
		if m.on_map():
			if not ArenaMap.line_clear(m._map_obs, p, original):
				continue
			# map_place reserved the unrotated slot for this copy. Keep its
			# replacement clear for the next wave's independently rolled slots.
			if not m._taken.is_empty():
				m._taken[-1].p = p
		spec.pos = p
		spec.yaw = ArenaMap.face_middle(p)
		return

static func reserve_place(m: Node, spec: Dictionary) -> Vector3:
	# A player can occupy the announced gate. Prefer the nearest free
	# authored point on the same side and never warp a fighter in play.
	var original: Vector3 = spec.pos
	var r := _radius(spec)
	if _free(m, original, r, []):
		return original
	var points := []
	if m.on_map():
		if r == ArenaMap.SPAWN_BIG:
			points.append_array(ArenaMap.spawn_list(m._map_id, "big_b"))
		points.append_array(ArenaMap.spawn_list(m._map_id, "b"))
	else:
		for degrees in [10, -10, 20, -20, 30, -30, 40, -40]:
			points.append(original.rotated(Vector3.UP, deg_to_rad(degrees)))
	points.sort_custom(func(a, b): return _gap(a, original) < _gap(b, original))
	for p in points:
		p.y = original.y
		if _free(m, p, r, []):
			return p
	# Some maps only mark two large slots. If all slots are occupied,
	# try nearby ground on the same side. Fallen bodies stay in place.
	var half := ArenaMap.half_of(m._map_id)
	for ring in range(1, 9):
		for step in 16:
			var p := original + Vector3.RIGHT.rotated(Vector3.UP, step * TAU / 16.0) * float(ring)
			if signf(original.x) * p.x >= half.x * 0.5 and _free(m, p, r, []):
				return p
	return Vector3.INF
