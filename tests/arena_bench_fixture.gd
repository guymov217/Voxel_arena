extends RefCounted
## Shared arena selection and the deterministic marked-prop strike used by the two benchmark probes.

static func scenario(fallback: String) -> Dictionary:
	var selected := OS.get_environment("BENCH_ARENA")
	var id := fallback if selected.is_empty() else selected
	var collapse_mode := OS.get_environment("BENCH_COLLAPSE")
	if collapse_mode not in ["", "0", "1"]:
		return {"error": "BENCH_COLLAPSE must be 0 or 1"}
	var collapse := collapse_mode == "1"
	if id not in ["yard", ArenaMap.COLOSSEUM] and not ArenaMap.has(id):
		return {"error": "Unknown BENCH_ARENA: %s" % id}
	if collapse and id not in ["ruined_temple", "twilight_forest"]:
		return {"error": "BENCH_COLLAPSE=1 requires ruined_temple or twilight_forest"}
	return {"arena": id, "collapse": collapse}

static func strike(m: Match) -> int:
	var prop := ArenaMap.breakable(m.arena, 0)
	if prop == null or not prop.has_meta("map_fall"):
		return -1
	# Pass the opening grace period without rendering unmeasured frames. The ordinary fall eligibility still applies.
	m.time = maxf(m.time, 5.1)
	var pid := prop.pid
	prop.struck(prop.global_position + Vector3.UP, 250.0, Vector3.RIGHT)
	var terrain = m.arena.get_meta("evolution_terrain")
	if terrain.event.get("phase") == "warn" and terrain.event.get("pid") == pid:
		return pid
	return -1

static func falling(m: Match, pid: int) -> bool:
	var event: Dictionary = m._evolution_terrain.event
	return event.get("kind") == "fall" and event.get("phase") == "active" and event.get("pid") == pid
