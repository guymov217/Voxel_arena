extends RefCounted
## Optional journey pilot only. campaign_journey gates this on VA_JOURNEY_BUILD.
## Choices are made in the yard. Movement uses player cues and the normal bot's
## map data. No opponent AI, intended targets or future attack times are read.

const Skills := preload("res://scripts/game/evolution_skills.gd")
const PRIORITY := ["precision", "shield_breath", "resolve", "cover", "reset_stance",
	"momentum", "pressure", "spacing", "brace", "light_step", "approach", "read_signs"]

static func _score(id: String, rank: int, shield: bool) -> int:
	if not shield and id in ["shield_breath", "brace"]:
		return 0
	var place := PRIORITY.find(id)
	return PRIORITY.size() - place + (rank - 1) * 2 if place >= 0 else -1

## Claim only the current offer. Revisit already earned, unequipped skills
## when a shield is bought or lost, including visits without a new reward.
static func choose(menu, run_id: int) -> void:
	var off = menu.arms().off
	var shield: bool = off is Dictionary and off.get("kind") == "shield"
	var previous := Skills.state(Save.get_value("evo_skills"), run_id)
	var profile := previous
	if not profile.pending.is_empty():
		var award: Dictionary = profile.pending.front()
		var best := ""
		for id in award.offer:
			if best.is_empty() or _score(id, profile.ranks.get(id, 0) + 1, shield) > _score(best, profile.ranks.get(best, 0) + 1, shield):
				best = id
		var claimed := Skills.choose(profile, run_id, award.id, best)
		if not claimed.is_empty():
			profile = claimed
	var ranked: Array = profile.ranks.keys()
	ranked.sort_custom(func(a, b):
		return _score(a, profile.ranks[a], shield) > _score(b, profile.ranks[b], shield))
	var wanted := ranked.slice(0, Skills.slots(profile.receipts.size()))
	for id in profile.equipped:
		if id not in wanted:
			profile = Skills.equip(profile, run_id, id)
	for id in wanted:
		if id not in profile.equipped:
			profile = Skills.equip(profile, run_id, id)
	if not profile.is_empty() and profile != previous:
		Save.set_value("evo_skills", profile)

## Journey already holds revive in range. Approach a visible teammate only
## when closest, out of melee and free to move. Retain the facing the pilot
## used for its weapon inputs by converting the walk to local coordinates.
static func _rescue(e: Dictionary, m: Match, origin: Vector3) -> Vector3:
	var party := m.humans()
	var goal := Vector3.ZERO
	var best := 6.0 * 6.0
	for ally in party:
		var f = ally.f
		if ally.team != e.team or not is_instance_valid(f) or not f.alive or f.dying <= 0.0:
			continue
		var point: Vector3 = f.torso.global_position
		var distance := point.distance_squared_to(origin)
		if distance >= best or distance <= pow(1.8 * e.f.S, 2):
			continue
		var obstacles: Array = m._world_of(e).obstacles
		if not ArenaMap.line_clear(obstacles, origin, point):
			continue
		var closest := true
		for helper in party:
			var peer = helper.f
			if helper.id == e.id or helper.team != e.team or not is_instance_valid(peer) or not peer.alive or peer.dying > 0.0 or peer.state != "stand":
				continue
			var at: Vector3 = peer.torso.global_position
			var other := at.distance_squared_to(point)
			if (other < distance or (other == distance and helper.id < e.id)) and ArenaMap.line_clear(obstacles, at, point):
				closest = false
				break
		if closest:
			goal = point - origin
			best = distance
	goal.y = 0.0
	return goal.normalized()

static func drive(e: Dictionary, m: Match, target, original: Dictionary) -> Dictionary:
	var f: Fighter = e.f
	if m.mode != "campaign" or e.kind not in ["local", "remote"] or not f.alive or f.dying > 0.0 or f.state != "stand" or f.petrified or f.net_timer > 0.0:
		return original
	# Preserve the pilot's own swings (including windup), evasions, item use,
	# jumps and the cover/hazard escape orders that set faceAt.
	if e.bot.committed_attack() or e.bot.dodge_t > 0.0 or not Fighter.orders_quiet(original) or original.get("jump", false) or original.get("crouch", false):
		return original
	var origin := f.torso.global_position
	var range_sq := INF
	var step := Vector3.ZERO
	if target != null:
		var foe: Fighter = target.f
		range_sq = origin.distance_squared_to(foe.torso.global_position)
		# The same warning strip as Hud._update_boss_strip. Allow reaction
		# time, then step diagonally back at close range or across at range.
		if foe.boss_phase > 0 and foe.boss_warn_t > 0.0 and range_sq < 9.0 * 9.0:
			if foe.boss_warn_len - foe.boss_warn_t < 0.20:
				return original
			var side := -1.0 if e.id % 2 else 1.0
			step = Vector3(side, 0, -0.8 if range_sq < 2.5 * 2.5 else 0.0).normalized().rotated(Vector3.UP, f.yaw)
			if not ArenaMap.line_clear(m._world_of(e).obstacles, origin, origin + step * 1.5):
				return original
	if step == Vector3.ZERO and range_sq > 2.5 * 2.5 and m.coop and m.party_lifts_allowed():
		step = _rescue(e, m, origin)
	if step == Vector3.ZERO:
		return original
	if m.hazards.danger_flee(origin) != Vector3.ZERO or m.hazards.danger_flee(origin + step * 1.5) != Vector3.ZERO:
		return original
	var local := step.rotated(Vector3.UP, -f.yaw)
	var result := original.duplicate()
	result.mx = local.x
	result.mz = local.z
	result.sprint = f.stamina > 35.0
	return result
