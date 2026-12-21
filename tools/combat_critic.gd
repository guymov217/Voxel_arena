extends RefCounted
## A passive observer. No RNG, actor references, input injection or AI calls
## that can change a decision. Invoked by campaign_agent.py --critic.

const HZ := 120
const PAUSE := 3 * HZ
const LONG_RECOVERY := 6 * HZ
const PRESSURE_SPAN := 36   # 0.30 seconds between damaging contacts
var actors := {}
var flags := []
var rises := []
var _hero_id := 0
var _tick := 0
var _off_feet := 0
var _able_interruptions := 0
var _rise_ticks := 0
var _rise := {}
var _first_contact := -1
var _next_item := 0
var _actor_ids := {}

var _previous_state := ""
var _falls := []
var _clinch := -1
var _standing_ticks := 0
var _tracking_rise := false
var _chain := false
var _held := 0
var _limp := 0
var _fighting_down := 0
var _denials := {}
var _starts := []
var _blocked := {}
var _longest_block := 0

func _on_clinch(g: Fighter, target: Fighter) -> void:
	if target.get_instance_id() == _hero_id:
		_clinch = int(_actor_ids.get(g.get_instance_id(), -1))

func _denied(reason: String, e: Dictionary, target: Fighter, lead: Dictionary) -> void:
	if target.get_instance_id() != _hero_id:
		return
	_denials[reason] = int(_denials.get(reason, 0)) + 1
	if lead.is_empty():
		return
	var front: float = target.torso.global_position.distance_to(lead.f.torso.global_position)
	var close: float = target.torso.global_position.distance_to(e.f.torso.global_position)
	if front <= 3.0 * lead.f.S or close > 1.5 * e.f.S:
		return
	var prev: Dictionary = _blocked.get(e.id, {})
	if prev.get("lead", -1) != lead.id or _tick - prev.get("last", -100) > 1:
		prev = {"start":_tick, "lead":lead.id}
		_blocked[e.id] = prev
	prev.last = _tick
	var ticks: int = _tick - prev.start + 1
	_longest_block = maxi(_longest_block, ticks)
	if ticks == 2 * HZ and not prev.has("reported"):
		prev.reported = true
		flags.append({"check":"remote front", "id":e.id, "lead":lead.id, "at_s":_secs(_tick)})

func _note_fall(state: String, hero: Fighter) -> void:
	var held := is_instance_valid(hero.grabbed_by) or hero.net_timer > 0.0 \
			or (hero.has_meta("beast_hold") and is_instance_valid(hero.get_meta("beast_hold"))) \
			or (hero.has_meta("rolled_by") and is_instance_valid(hero.get_meta("rolled_by")))
	_held += int(held)
	_limp += int(hero.limp)
	_fighting_down += int(hero.fights_down())
	if state == "down" and _previous_state not in ["down", "excluded"]:
		var id := _clinch
		var cause := "clinch" if id >= 0 else "other"
		if id < 0 and is_instance_valid(hero.last_attacker) and hero.time - hero.jolt_t <= 2.0 / HZ:
			id = int(_actor_ids.get(hero.last_attacker.get_instance_id(), -1))
			if id >= 0:
				cause = "recent_contact"
		var impaired := ""
		if not hero.can_stand():
			impaired = "blood" if hero.blood <= 14.0 else ("concussion" if hero.concussion >= 0.85 and not hero.enraged else "legs")
		_falls.append({"tick":_tick, "at_s":_secs(_tick), "actor":id, "cause":cause,
			"held":held, "can_stand":impaired.is_empty(), "impairment":impaired})
		var seen := {}
		var count := 0
		for i in range(_falls.size() - 1, -1, -1):
			var fall: Dictionary = _falls[i]
			if _tick - fall.tick > 15 * HZ:
				break
			count += 1
			if fall.cause == "clinch":
				seen[fall.actor] = int(seen.get(fall.actor, 0)) + 1
		if count >= 3 and seen.values().any(func(n): return n >= 2):
			_chain = true
	_clinch = -1
	if state == "stand" and _previous_state == "rising":
		_tracking_rise = true
		_standing_ticks = 0
	_previous_state = state
	if _tracking_rise:
		if state != "stand" or held:
			_tracking_rise = false
			return
		_standing_ticks += 1
		var recent: Dictionary = rises[-1]
		recent.up_s = _secs(_standing_ticks)
		if _standing_ticks == 2 * HZ:
			recent.two_seconds_up = true
			_tracking_rise = false

func _recovery(hero: Fighter) -> void:
	var state := hero.state
	if not hero.alive or hero.petrified or hero.kneeling or hero.limp:
		state = "excluded"
	if state in ["down", "rising"]:
		_off_feet += 1
		if _off_feet == LONG_RECOVERY:
			flags.append({"at_s": _secs(_tick), "check": "prolonged off feet", "seconds": _secs(_off_feet),
				"state": state, "can_stand": hero.can_stand()})
	else:
		_off_feet = 0
		_able_interruptions = 0
	if state == "rising":
		_rise_ticks += 1
		if _rise.is_empty():
			_rise = {"at_s": _secs(_tick), "outcome": "censored", "damage_contacts": 0, "pressure": false}
			rises.append(_rise)
			_first_contact = -1
	elif not _rise.is_empty():
		_rise.end_s = _secs(_tick)
		_rise.outcome = state
		if state == "down":
			_rise.can_stand = hero.can_stand()
			if _rise.can_stand:
				_able_interruptions += 1
				if _able_interruptions == 2:
					flags.append({"at_s": _secs(_tick), "check": "repeated rise interruptions",
						"seconds_off_feet": _secs(_off_feet)})
		_rise = {}
	_note_fall(state, hero)

## Combat dispatches contacts after applying damage, potentially after another
## fall. Classify by the state sampled at the start of this physics step.
func _damage(h: Dictionary) -> void:
	if not h.get("res") is Dictionary or float(h.res.get("dmg", 0)) <= 0.0:
		return
	var victim = h.get("char")
	var foe = h.get("attacker")
	if not is_instance_valid(victim) or victim.get_instance_id() != _hero_id \
			or not is_instance_valid(foe) or not foe is Fighter or foe.team == victim.team:
		return
	var id = _actor_ids.get(foe.get_instance_id())
	if id != null:
		actors[id].hero_contacts += 1
	if _rise.is_empty():
		return
	_rise.damage_contacts += 1
	if _first_contact < 0:
		_first_contact = _tick
	elif not _rise.pressure and _tick - _first_contact >= PRESSURE_SPAN:
		_rise.pressure = true
		flags.append({"at_s": _secs(_tick), "check": "pressure during rise", "rise_at_s": _rise.at_s})

## The host updates old items before spawning arrows. Inspect new IDs once,
## including arrows about to hit on the very next step.
func _shots(m: Match) -> Dictionary:
	var shots := {}
	if not is_instance_valid(m.items) or _next_item == m.items.next_id:
		return shots
	for item in m.items.list:
		if item.id < _next_item or not String(item.type).begins_with("pot_arrow") or not item.has("power"):
			continue
		if is_instance_valid(item.get("owner")):
			var id: int = item.owner.get_instance_id()
			shots[id] = int(shots.get(id, 0)) + 1
	_next_item = m.items.next_id
	return shots

func sample(m: Match, hero: Fighter, tick: int) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(hero.torso):
		return
	_tick = tick
	if _hero_id == 0:
		_hero_id = hero.get_instance_id()
		m.combat.hit.connect(_damage)
		m.social.clinch_floor.connect(_on_clinch)
		if is_instance_valid(m.items):
			_next_item = m.items.next_id
	if m.enemy_tactics != null:
		if not m.enemy_tactics.observe_denial.is_valid():
			m.enemy_tactics.observe_denial = _denied
		var start: Dictionary = m.enemy_tactics.starts.get(_hero_id, {})
		if not start.is_empty() and (_starts.is_empty() or _starts[-1].at != start.at):
			_starts.append({"at":start.at, "actor":start.actor})
	_recovery(hero)
	var shots := _shots(m)
	for e in m.entities:
		if e.kind not in ["bot", "beast"] or e.team == hero.team or not is_instance_valid(e.get("f")):
			continue
		var f: Fighter = e.f
		var bot = e.get("bot")
		if not f.alive or f.state != "stand" or f.petrified or not is_instance_valid(f.torso) \
				or e.get("beaten", false) or e.get("harmless", false) or e.get("yielded", false) \
				or (not f is Beast and not is_instance_valid(bot)):
			continue
		if not actors.has(e.id):
			actors[e.id] = {"id": e.id, "name": f.display_name, "boss_key": f.boss_key, "near": 0, "inactive": 0, "longest": 0,
				"current": 0, "unarmed": 0, "unarmed_pause": 0, "unarmed_max": 0, "actions": {},
				"prior": "", "warn": "", "warnings": 0, "roles": {}, "first_at": -1, "low_stamina": 0,
				"last_tick": -1, "arrows_fired": 0, "hero_contacts": 0, "still": 0, "longest_still": 0,
				"moving": 0, "near_rise": 0}
		_actor_ids[f.get_instance_id()] = e.id
		var a: Dictionary = actors[e.id]
		if a.last_tick != tick - 1:
			a.current = 0
			a.still = 0
			a.unarmed_pause = 0
			a.prior = ""
			a.warn = ""
		a.last_tick = tick
		a.arrows_fired += int(shots.get(f.get_instance_id(), 0))
		var gap := hero.torso.global_position - f.torso.global_position
		gap.y = 0
		var near := gap.length() <= 1.5 * f.S
		var action := _action(f, bot)
		if not action.is_empty() and action != a.prior:
			a.actions[action] = int(a.actions.get(action, 0)) + 1
			if a.first_at < 0:
				a.first_at = tick
		a.prior = action
		var warn := f.boss_warn_kind if f.boss_warn_t > 0 else ""
		if not warn.is_empty() and a.warn != warn:
			a.warnings += 1
		a.warn = warn
		if m.enemy_tactics != null:
			var role := String(m.enemy_tactics.order_for(e).get("role", ""))
			if role != "":
				a.roles[role] = int(a.roles.get(role, 0)) + 1
		var exposed := near and action.is_empty() and warn == "" and f.boss_open_t <= 0.0
		a.current = a.current + 1 if exposed else 0
		a.longest = maxi(a.longest, a.current)
		var v := f.torso.linear_velocity
		var moving := v.x * v.x + v.z * v.z >= 0.25
		a.still = a.still + 1 if exposed and not moving else 0
		a.longest_still = maxi(a.longest_still, a.still)
		var no_weapon := not f is Beast and not _armed(f)
		a.unarmed_pause = a.unarmed_pause + 1 if exposed and no_weapon else 0
		a.unarmed_max = maxi(a.unarmed_max, a.unarmed_pause)
		if near:
			a.near += 1
			a.moving += int(moving)
			a.near_rise += int(not _rise.is_empty())
			a.inactive += int(exposed)
			a.unarmed += int(no_weapon)
			a.low_stamina += int(f.stamina < 5.0)
		if a.current == PAUSE:
			flags.append({"at_s": _secs(tick), "id": e.id, "check": "close pause", "unarmed": no_weapon,
				"stamina": snappedf(f.stamina, 0.1), "distance_m": snappedf(gap.length(), 0.01)})

static func _armed(f: Fighter) -> bool:
	for side in ["R", "L"]:
		var held = f.weapons[side]
		if is_instance_valid(held) and not held.is_shield and f.hand_works(side):
			return true
	return false

static func _action(f: Fighter, bot) -> String:
	if f is Beast:
		# A reactive charge can start outside the normal crouch. A lunge
		# enters recovery while its strike is still physically active.
		var mode := String(f.ai.get("mode", "beast"))
		if mode in ["charge", "crouch"] or f.campaign_committed():
			return mode
		if not f.strikes.is_empty():
			return "strike"
		if float(f.ai.get("ram_t", 0.0)) > 0.0:
			return "ram"
		return ""
	for side in ["R", "L"]:
		var w = f.weapons.get(side)
		if is_instance_valid(w) and Fighter.is_bow(w) and float(w.get_meta("draw", 0.0)) > 0.0:
			return "draw"
	if f.kick_timer > 0.0:
		return "stamp" if f.stomp_at != null else "kick"
	if f.shove_t > 0.0:
		return "shove"
	if f.holding != null or bot.grab_reach > 0.0:
		return "grab"
	if f.throw_anim != null:
		return "throw"
	if bot.cmove != "":
		return bot.cmove
	if bot.state == "attack":
		return bot.giant_kind if bot.giant_kind != "" else "attack"
	if is_instance_valid(bot.tactical_heal):
		return "treatment"
	return ""

static func _secs(ticks: int) -> float:
	return snappedf(float(ticks) / HZ, 0.01)

func report(row: Dictionary) -> void:
	row.rises = rises
	row.falls = _falls
	row.shove_chain = _chain
	row.actionable_windows = rises.filter(func(r): return r.get("two_seconds_up", false)).size()
	row.held_s = _secs(_held)
	row.voluntary_s = _secs(_limp)
	row.fighting_down_s = _secs(_fighting_down)
	row.protected_denials = _denials
	row.attack_starts = _starts
	row.longest_remote_front_s = _secs(_longest_block)
	row.rising_s = _secs(_rise_ticks)
	row.actors = []
	for a in actors.values():
		var summary := {"id": a.id, "name": a.name, "boss_key": a.boss_key, "actions": a.actions, "warnings": a.warnings,
			"first_action_s": _secs(a.first_at) if a.first_at >= 0 else -1.0, "role_s": {},
			"arrows_fired": a.arrows_fired, "hero_contacts": a.hero_contacts}
		for key in ["near", "moving", "near_rise", "inactive", "longest", "longest_still", "unarmed", "unarmed_max", "low_stamina"]:
			summary[key + "_s"] = _secs(a[key])
		for role in a.roles:
			summary.role_s[role] = _secs(a.roles[role])
		row.actors.append(summary)
	if row.longest_able >= 12.0:
		flags.append({"check": "prolonged knockdown", "seconds": row.longest_able})
	row.review = flags
