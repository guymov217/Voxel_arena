extends RefCounted
## The host's short-lived orders for ordinary campaign enemies. Bot and Beast
## still choose and execute the legal moves available to the individual body.

const INTERVAL := 0.2
const ROLE_TIMEOUT := 1.5
const START_WINDOW := 0.8
const VETERAN_GAP := 0.45
const Trials := preload("res://scripts/game/campaign_trials.gd")
const COUNTER_TIME := 0.65
const VOLLEY_GAP := 0.25

## Optional host-side diagnostics. No changes to eligibility or targeting.
var observe_denial: Callable
var arena: Node
var orders := {}
var starts := {}
var protected_front := {}
var ground_handoff := false
var exposed_since := INF
var exposed_target := -1
var closing_archer := -1
const BOW_STANDOFF := 6.0
const BOW_ADVANCE := 4.0
var morale := {}
var lost := {}
var champions := {}
var next_step := 0.0
var now := 0.0
var place := 1

# Snapshot the trials once on the authoritative side, outside the per-bot loop.
var gradual := false
var opening := false
var counter := false
var regroup := false
var first_returns := {}
var volleys := false
var announced := {}
var first_swings := {}
var last_arrow := {}
var party_pressure := false
var next_pursuit := 0.0

# Under the Arrows, regular solo card. Keep concurrent releases separate, even
# when both fighters are aiming at the same person. No retained physics bodies.
const RIPOSTE_STEP := 0.20
const RIPOSTE_RANGE := 3.0
var solo_riposte := false
var solo_swings := {}
var riposte := {"target": 0, "until": -INF}

func _init(match_: Node) -> void:
	arena = match_
	if arena.mode != "campaign" or arena.role == "guest" or arena.attract or not arena.evo_feature("ai"):
		return
	ground_handoff = arena.evo_feature("injuries")
	party_pressure = arena.role == "host" and arena.coop and not GateChoice.boss_bout(arena.evolution_bout)
	gradual = Trials.enabled("tactics")
	volleys = Trials.enabled("volleys")
	if arena.evolution_bout == 43:
		opening = Trials.enabled("opening")
		counter = Trials.enabled("counter")
		regroup = Trials.enabled("regroup")
		solo_riposte = arena.players_count == 1 and not arena.stage_info.get("crowd", false) \
			and not (opening or counter or regroup) and is_instance_valid(arena.combat)
		if counter or solo_riposte:
			arena.combat.hit.connect(_watch_contact)
		if solo_riposte:
			arena.combat.clang.connect(_watch_parry)

func start_gap() -> float:
	if not gradual:
		return START_WINDOW if place < 17 else VETERAN_GAP
	return lerpf(START_WINDOW, VETERAN_GAP, clampf((place - 9) / 23.0, 0.0, 1.0))

# Under the Arrows follows the gate's chosen bout, not the stage number.
# Each human gets one readable first wind-up even in a split co-op fight.
func announce_opening(e: Dictionary, target: Fighter) -> bool:
	var id := target.get_instance_id()
	if not opening or announced.has(id) or not target.player or arena.pace.entered > 0 or e.spec.get("tactical_kind") != "murmillo":
		return false
	announced[id] = true
	return true

# The counter experiment can be run independently of the longer draw. Only
# an actual first release qualifies, never a cancelled preparation or a kick.
func watch_swing(e: Dictionary, target: Fighter, weapon: Weapon) -> void:
	var id := target.get_instance_id()
	if solo_riposte:
		if arena.players_count == 1 and target.player and e.spec.get("tactical_kind") == "murmillo":
			var actor: int = e.f.get_instance_id()
			solo_swings[actor] = {"actor": actor, "weapon": weapon.get_instance_id(), "target": id,
				"from": target.torso.global_position, "parried": false, "landed": false, "end": INF, "until": -INF}
		return
	if not counter or first_swings.has(id) or not target.player or arena.pace.entered > 0 or e.spec.get("tactical_kind") != "murmillo":
		return
	first_swings[id] = {"actor": e.f.get_instance_id(), "weapon": weapon.get_instance_id(),
		"landed": false, "end": INF, "until": -INF}

# A shield or blade can intercept the weapon without producing a body hit.
# Match Combat's solid-parry threshold and the exact two implements involved.
func _watch_parry(h: Dictionary) -> void:
	if float(h.get("J", 0.0)) < 4.0:
		return
	var ids := String(h.get("pair", "")).split(":")
	if ids.size() != 2:
		return
	for swing in solo_swings.values():
		if swing.end != INF or swing.landed or swing.parried:
			continue
		var side := ids.find(str(swing.weapon))
		if side >= 0:
			var guard = instance_from_id(int(ids[1 - side]))
			if is_instance_valid(guard) and guard is Weapon and is_instance_valid(guard.holder) and guard.holder.get_instance_id() == swing.target:
				swing.parried = true

func _watch_contact(h: Dictionary) -> void:
	var victim = h.get("char")
	var source = h.get("attacker")
	var w = h.get("weapon")
	if not is_instance_valid(victim) or not is_instance_valid(source) or not is_instance_valid(w):
		return
	var swing: Dictionary = solo_swings.get(source.get_instance_id(), {}) if solo_riposte else first_swings.get(victim.get_instance_id(), {})
	if solo_riposte and victim.get_instance_id() != swing.get("target", 0):
		return
	# Contact reports from the last physics step may arrive one tick later.
	if swing.is_empty() or now > float(swing.end) + Match.TICK + 0.00001 \
			or source.get_instance_id() != swing.actor or w.get_instance_id() != swing.weapon or h.get("thrown", false):
		return
	var res: Dictionary = h.get("res", {})
	if solo_riposte and res.get("blocked", false):
		swing.parried = true
	if (solo_riposte or not res.get("blocked", false)) and float(res.get("dmg", 0.0)) > 0.0:
		swing.landed = true
		swing.until = -INF

func finish_swing(actor: Fighter, target_id: int) -> void:
	var swing: Dictionary = solo_swings.get(actor.get_instance_id(), {}) if solo_riposte else first_swings.get(target_id, {})
	if swing.is_empty() or swing.actor != actor.get_instance_id() or swing.end != INF:
		return
	swing.end = now
	if swing.landed:
		return
	if solo_riposte:
		if arena.players_count != 1 or swing.target != target_id or now < riposte.until:
			return
		var f := instance_from_id(target_id) as Fighter
		var w := instance_from_id(swing.weapon) as Weapon
		if not is_instance_valid(f) or not f.alive or f.state != "stand" or f.petrified or f.dying > 0.0 \
				or is_instance_valid(f.grabbed_by) or not is_instance_valid(w) or w.holder != actor or not actor.alive:
			return
		var pos := f.torso.global_position
		if flat(pos - actor.torso.global_position).length() > RIPOSTE_RANGE:
			return
		if not swing.parried and flat(pos - swing.from).length() < RIPOSTE_STEP:
			return
		# Share the record so the final physics step can revoke a false miss.
		riposte = swing
	swing.until = now + COUNTER_TIME

# A separate bout-43 trial. Once per pair, the first completed weapon stroke
# (including thrusts) has to return to guard before that same actor may chain.
# Alternate targets, partners and attacks already under way keep their timing.
func return_to_guard(e: Dictionary, f: Fighter) -> void:
	if not regroup or not f.player or arena.pace.entered > 0 or e.spec.get("tactical_kind") != "murmillo":
		return
	var id := f.get_instance_id()
	if not first_returns.has(id):
		first_returns[id] = {}
	var pairs: Dictionary = first_returns[id]
	if not pairs.has(e.id):
		pairs[e.id] = now + 0.50

func arrow_ready(target: Fighter) -> bool:
	return not volleys or now - float(last_arrow.get(target.get_instance_id(), -INF)) + 0.00001 >= VOLLEY_GAP

func arrow_fired(target: Fighter) -> void:
	if volleys:
		last_arrow[target.get_instance_id()] = now

static func standing(e: Dictionary) -> bool:
	var f = e.get("f")
	return is_instance_valid(f) and f.alive and not f.petrified and not e.get("harmless", false) and not e.get("beaten", false) and f.state == "stand"

static func eligible(e: Dictionary) -> bool:
	var f = e.get("f")
	return e.get("kind") in ["bot", "beast"] and e.get("team") == 1 and not e.get("boss", false) \
		and not e.get("spec", {}).get("practice_boss", false) and not e.get("harmless", false) and not e.has("drive") \
		and e.get("training", "fights") == "fights" and is_instance_valid(f) and not f.enraged and not f.petrified and f.boss_phase == 0

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func tick(at: float, stage: int, entities: Array) -> void:
	now = at
	place = stage
	if now < next_step:
		return
	next_step = now + INTERVAL
	var foes := entities.filter(func(e): return eligible(e) and standing(e))
	foes.sort_custom(func(a, b): return int(a.id) < int(b.id))
	var past := orders
	orders = {}
	var occupied := {}
	var captains := {}
	for e in foes:
		var key: String = e.spec.get("tactical_kind", "")
		if key in ["champion", "praetorian"] and not captains.has(e.team):
			captains[e.team] = e.id
			e.tactical_captain = true
	for e in entities:
		if e.get("team") == 1 and not e.get("boss", false) and not lost.has(e.id) and is_instance_valid(e.f) and _out(e):
			lost[e.id] = {"at": now, "pos": e.f.torso.global_position, "captain": e.get("tactical_captain", false)}
	for e in foes:
		var prev: Dictionary = past.get(e.id, {})
		orders[e.id] = {"previous": prev.get("target"), "since": prev.get("since", now), "role": "",
			"progress": prev.get("progress", now), "anchor": prev.get("anchor", e.f.torso.global_position),
			"quiet_until": prev.get("quiet_until", 0.0)}
		var target = arena.nearest_enemy(e, true, self, occupied)
		var order: Dictionary = orders[e.id]
		order.target = target
		order.captain = captains.get(e.team, -1) == e.id
		if target != order.previous:
			order.since = now
		if target != null and _close_fighter(e):
			occupied[target.id] = int(occupied.get(target.id, 0)) + 1
		_update_morale(e, foes, entities)
	var patients := {}
	for e in foes:
		if e.kind != "bot" or not e.bot.p.get("support", false) or not e.bot.medic_available():
			continue
		var current = e.bot.tactical_heal
		for ally in foes:
			if ally.f == current and not patients.has(ally.id):
				_claim_patient(e, ally, patients)
				break
	for e in foes:
		if e.kind != "bot" or not e.bot.p.get("support", false) or not e.bot.medic_available() or orders[e.id].has("patient") or now < float(orders[e.id].quiet_until):
			continue
		var most_hurt = null
		for ally in foes:
			if ally.kind != "bot" or ally.id == e.id or ally.team != e.team or patients.has(ally.id):
				continue
			if e.bot.medic_hp_ready(ally.f) and visible(e.f.torso.global_position, ally.f.torso.global_position):
				if most_hurt == null or ally.f.blood < most_hurt.f.blood:
					most_hurt = ally
		if most_hurt != null:
			# A doctor pinned behind cover must not reserve the only patient
			# indefinitely. Let his partner take over while he defends himself.
			var offer: Dictionary = orders[e.id]
			offer.role = "medic"
			offer.goal = most_hurt.f.torso.global_position
			_apply_progress(e, offer, past.get(e.id, {}), e.f.torso.global_position)
			if offer.role == "medic":
				_claim_patient(e, most_hurt, patients)
			offer.erase("goal")
	var assassin_assigned := {}
	for e in foes:
		var o: Dictionary = orders[e.id]
		if o.target == null or o.role == "medic":
			continue
		var target: Node3D = o.target.f
		var buddy = _anchor(e, foes, o.target.id)
		var kind: String = e.spec.get("tactical_kind", "")
		var p: Vector3 = e.f.torso.global_position
		var tp: Vector3 = target.torso.global_position
		var stable := _can_circle(e)
		if e.kind == "bot":
			if kind == "champion":
				_observe_champion(e, o)
			if _shield(e):
				_place_shield(e, foes, o, tp, past.get(e.id, {}))
			elif e.bot.p.get("bow", false) and e.f.bow_hands_ok() and (Fighter.is_bow(e.f.weapons.R) or Fighter.is_bow(e.f.weapons.L)):
				o.role = "archer"
			elif e.bot.p.get("support", false) and not patients.is_empty():
				o.role = "medic_guard"
			elif stable and buddy != null and flanker_kind(e):
				var solo_assassin := not assassin_assigned.has(e.team)
				if solo_assassin:
					assassin_assigned[e.team] = e.id
				o.role = "assassin" if solo_assassin else "duelist"
				o.buddy = buddy.f
				var facing := Vector3(sin(target.yaw), 0.0, cos(target.yaw))
				var has_look: bool = target.gaze is Vector3 and (target.gaze as Vector3).distance_squared_to(buddy.f.head.global_position) < 1.5
				var attending: bool = has_look or facing.dot(flat(buddy.f.torso.global_position - tp).normalized()) > 0.55
				if attending and flat(p - tp).length() < 6.0:
					var flank := _side_point(p, tp, buddy.f.torso.global_position, 0.85)
					if ArenaMap.line_clear(arena._map_obs, p, flank):
						# Once alongside the front, close to striking distance.
						# Refreshing a three-metre orbit every tick kept a short
						# sword outside its reach even on clear sand.
						if flat(p - flank).length_squared() < 0.36:
							flank = tp + flat(flank - tp).normalized() * 1.25
						o.goal = flank
					else:
						o.role = "guard"
						o.goal = flank   # track the blocked destination for ROLE_TIMEOUT
		elif stable and e.f.species == "wolf" and buddy != null and buddy.kind == "beast" and buddy.f.species == "wolf":
			if int(buddy.id) < int(e.id) or not _can_circle(buddy):
				var flank = route(p, _side_point(p, tp, buddy.f.torso.global_position, 0.85))
				if flank is Vector3:
					o.role = "wolf_flank"
					o.goal = flank
		_apply_progress(e, o, past.get(e.id, {}), p)
	if party_pressure and place >= 17 and arena.players_count in [2, 3, 4]:
		_pressure_archer(foes, entities, past, occupied)
		for e in foes:
			if e.kind == "bot" and e.bot.p.get("shield", false) and _shield(e):
				_watch_bow(e, orders[e.id], past.get(e.id, {}))
	if ground_handoff:
		_archer_standoff(foes, entities)
	for id in starts.keys():
		if now - float(starts[id].at) > START_WINDOW:
			starts.erase(id)
	for e in entities:
		var f = e.get("f")
		if is_instance_valid(f) and f.state == "stand" and f.net_timer <= 0.0 and not is_instance_valid(f.grabbed_by):
			protected_front.erase(f.get_instance_id())

# Only archers left against a disabled but still fighting player. Let one
# test him at close quarters between volleys, then fall back. A regular
# knockdown or a teammate still able to get up never starts this clock.
func _archer_standoff(foes: Array, entities: Array) -> void:
	var target := _exposed_player(foes, entities)
	if target == null or target.get_instance_id() != exposed_target:
		exposed_target = -1 if target == null else target.get_instance_id()
		exposed_since = now
		closing_archer = -1
		return
	if now - exposed_since < BOW_STANDOFF:
		return
	if now - exposed_since >= BOW_STANDOFF + BOW_ADVANCE:
		end_advance()
		return
	var nearest := INF
	var chosen := -1
	for e in foes:
		var o: Dictionary = orders[e.id]
		if o.get("retreat") is Vector3 or o.target == null or o.target.f != target or not e.bot.can_close_with_bow():
			continue
		if closing_archer >= 0 and e.id != closing_archer:
			continue
		var d := flat(e.f.torso.global_position - target.torso.global_position).length_squared()
		if d < nearest:
			nearest = d
			chosen = e.id
	if chosen >= 0:
		closing_archer = chosen
		orders[chosen].close_on = target

func _exposed_player(foes: Array, entities: Array) -> Fighter:
	if foes.is_empty():
		return null
	for e in foes:
		if orders[e.id].role != "archer":
			return null
	for e in entities:
		var f = e.get("f")
		if not is_instance_valid(f) or _out(e) or e.get("harmless", false):
			continue
		if e.team == 1:
			if not orders.has(e.id):
				return null
			continue
		if not f.player or not f.fights_down() or f.dying > 0.0 or f.net_timer > 0.0 or is_instance_valid(f.grabbed_by):
			return null
	# Keep the player the unit is actually aiming at. The first player
	# in the party may be on the other side of the arena.
	var first: Fighter = null
	for e in foes:
		var marked = orders[e.id].target
		if marked == null or not is_instance_valid(marked.f) or not marked.f.fights_down():
			continue
		if marked.f.get_instance_id() == exposed_target:
			return marked.f
		if first == null:
			first = marked.f
	return first

func end_advance() -> void:
	if orders.has(closing_archer):
		orders[closing_archer].erase("close_on")
	exposed_since = now
	closing_archer = -1

func _claim_patient(medic: Dictionary, patient: Dictionary, patients: Dictionary) -> void:
	patients[patient.id] = medic.id
	orders[medic.id].patient = patient.f
	orders[medic.id].role = "medic"

static func _active_partner(e: Dictionary) -> bool:
	if e.kind not in ["local", "remote"] or e.has("resume_seat") or e.has("lift_target") or not standing(e):
		return false
	var f: Fighter = e.f
	return f.player and not f.limp and f.played_dead <= 0.0 and f.dying <= 0.0 and f.net_timer <= 0.0 \
		and not is_instance_valid(f.grabbed_by) and f.holding == null

static func _drawing(f: Fighter, include_reload := true) -> bool:
	if f.held_item != null or not f.bow_hands_ok():
		return false
	for w in [f.weapons.R, f.weapons.L]:
		if is_instance_valid(w) and Fighter.is_bow(w) and (float(w.get_meta("draw", 0.0)) > 0.2 or (include_reload and float(w.get_meta("nock", 0.0)) > 0.0)):
			return true
	return false

# Observe only the mark already in front of this shield user, once per squad
# update. A visible draw gives him time to cover up. Nocking alone does not.
func _watch_bow(e: Dictionary, o: Dictionary, prev: Dictionary) -> void:
	var f: Fighter = e.f
	if o.target == null or not _active_partner(o.target) or _front_committed(e) or f.stamina < 20.0 \
			or o.has("retreat") or o.get("shaken", false) or now < o.quiet_until:
		return
	var archer: Fighter = o.target.f
	var drawing := _drawing(archer, false)
	var same: bool = o.target == prev.get("target")
	var until := float(prev.get("cover_until", -INF)) if same else -INF
	if not drawing and now >= until:
		return
	var pos := f.torso.global_position
	var aim := archer.torso.global_position
	var delta := flat(aim - pos)
	if delta.length_squared() < 9.0 or delta.length_squared() > 256.0:
		return
	var dir := delta.normalized()
	if dir.dot(Vector3(sin(f.yaw), 0, cos(f.yaw))) < 0.8 or dir.dot(Vector3(sin(archer.yaw), 0, cos(archer.yaw))) > -0.7 \
			or not visible(pos, aim):
		return
	if drawing:
		var seen := float(prev.get("bow_seen", now)) if same else now
		o.bow_seen = seen
		if now - seen >= 0.15 + Bot.see_time(e.bot.skill, f.ringing()):
			# Hold briefly past release for the flight. Waiting out the guard
			# or baiting it with an early feint leaves the face exposed again.
			until = minf(now + 0.55, seen + 1.9)
	if now < until:
		o.cover_until = until

func _free_runner(e: Dictionary, o: Dictionary, party: Array) -> bool:
	if e.kind != "bot" or e.f.S > 1.3 or e.bot.p.has("keepAway") or o.role != "" \
			or o.has("retreat") or o.get("shaken", false) or o.has("adapt") or now < o.quiet_until \
			or e.get("taunt_t", 0.0) > 0.0 or e.get("manual_target") != null or _front_committed(e):
		return false
	var f: Fighter = e.f
	if not _can_circle(e) or f.stamina <= 35.0 or f.net_timer > 0.0 or is_instance_valid(f.grabbed_by) \
			or f.holding != null or e.bot.recover_t > 0.0 or e.bot.dodge_t > 0.0 or e.bot.tactical_roar_t > 0.0:
		return false
	# Body-blocking still works. A nearby defender can intercept the runner.
	for member in party:
		if flat(member.f.torso.global_position - f.torso.global_position).length_squared() < 2.4 * 2.4:
			return false
	return true

# One brief pursuit per squad, after assigning guards, doctors and flankers.
# An uncovered bow can draw a spare attacker off a crowded front. Against
# several bows a fighter can instead close faster on his existing target.
func _pressure_archer(foes: Array, entities: Array, past: Dictionary, occupied: Dictionary) -> void:
	var party := entities.filter(_active_partner)
	if party.size() < 2:
		return
	var bows := party.filter(func(member): return _drawing(member.f) and not starts.has(member.f.get_instance_id()))
	if bows.is_empty():
		return
	var progress := clampf((place - 17) / 47.0, 0.0, 1.0)
	var distance := lerpf(9.0, 15.0, progress)
	var extra := lerpf(3.0, 7.0, progress)
	var cost := INF
	var picked := {}
	var archer := {}
	var end := -INF
	for e in foes:
		var o: Dictionary = orders[e.id]
		var prior: Dictionary = past.get(e.id, {})
		var continuing := now < float(prior.get("pursue_until", -INF))
		if (not continuing and now < next_pursuit) or not party.has(o.target) or not _free_runner(e, o, party):
			continue
		if orders.values().any(func(other): return other.get("buddy") == e.f):
			continue
		var at: Vector3 = e.f.torso.global_position
		var front := flat(o.target.f.torso.global_position - at).length()
		var facing := Vector3(sin(e.f.yaw), 0.0, cos(e.f.yaw))
		for member in bows:
			if continuing and member != o.previous:
				continue
			if int(occupied.get(member.id, 0)) > int(o.target == member):
				continue
			if o.target != member:
				if int(occupied.get(o.target.id, 0)) < 2:
					continue
				if o.previous != null and member != o.previous and now - float(prior.since) < 1.0:
					continue
			var to: Vector3 = member.f.torso.global_position
			var delta := flat(to - at)
			var gap := delta.length()
			if gap < 3.0 or gap > minf(distance, front + extra) or delta.dot(facing) < 0.25 * gap or not visible(at, to):
				continue
			var score := gap + (extra if occupied.has(member.id) else 0.0)
			if score < cost:
				cost = score
				picked = o
				archer = member
				end = float(prior.get("pursue_until", -INF))
	if picked.is_empty():
		return
	picked.target = archer
	picked.role = "pursuit"
	if picked.previous != archer:
		picked.since = now
	if now >= next_pursuit:
		end = now + lerpf(1.4, 2.6, progress)
		next_pursuit = end + lerpf(6.0, 3.0, progress)
	picked.pursue_until = end

func pick_target(e: Dictionary, candidates: Array, occupied: Dictionary):
	var o: Dictionary = orders.get(e.id, {})
	var last = o.get("previous")
	var locked: bool = now - float(o.get("since", now)) < 1.0
	if e.kind == "bot":
		locked = locked or e.bot.committed_attack()
	elif e.kind == "beast":
		locked = locked or e.f.campaign_committed()
	if locked and last != null and candidates.has(last):
		return last
	var best = null
	var cost := INF
	var p: Vector3 = e.f.torso.global_position
	for c in candidates:
		var f: Fighter = c.f
		var to: Vector3 = f.torso.global_position
		var d := flat(p - to).length()
		if not ArenaMap.line_clear(arena._map_obs, p, to):
			var dir := ArenaMap.way(arena._map_id, arena._map_obs, p, to)
			d += (2.5 if dir == Vector3.ZERO else 1.25 + d * (1.0 - maxf(0.0, dir.normalized().dot(flat(to - p).normalized()))))
		d += 2.5 * int(occupied.get(c.id, 0)) + (6.0 if f.petrified else 0.0)
		if c == last:
			d -= 1.5
		if d < cost or (is_equal_approx(d, cost) and best != null and int(c.id) < int(best.id)):
			best = c
			cost = d
	return best

func order_for(e: Dictionary) -> Dictionary:
	return orders.get(e.id, {})

func target_for(e: Dictionary, candidates: Array):
	var last = order_for(e).get("target")
	return last if last != null and candidates.has(last) else pick_target(e, candidates, {})

func observe_target(e: Dictionary, target) -> void:
	var o := order_for(e)
	if o.is_empty() or o.get("target") == target:
		return
	o.target = target
	o.since = now
	o.erase("goal")
	o.erase("buddy")
	o.erase("pursue_until")
	o.erase("bow_seen")
	o.erase("cover_until")
	if String(o.role) in ["assassin", "duelist", "guard", "wolf_flank", "screen", "shield_flank", "pursuit"]:
		o.role = ""

## A start counts when an input or a visible wind-up is actually issued.
## Read-only eligibility lets a bot keep guarding while a partner attacks.
func can_begin(e: Dictionary, f: Fighter) -> bool:
	if not eligible(e) or not is_instance_valid(f) or not f.alive or f.team == e.team:
		return false
	if not standing(e) and not (e.kind == "bot" and e.f.alive and e.f.fights_down()):
		return false
	# A committed swing still runs to completion, but let an upright-capable
	# player finish the get-up animation before a new close attack starts.
	if f.player and f.state == "rising" and not f.kneeling and f.can_stand():
		if observe_denial.is_valid():
			observe_denial.call("rise", e, f, {})
		return false
	var start: Dictionary = starts.get(f.get_instance_id(), {})
	if regroup and now + 0.00001 < float(first_returns.get(f.get_instance_id(), {}).get(e.id, -INF)):
		if observe_denial.is_valid():
			observe_denial.call("regroup", e, f, {})
		return false
	# Respect the original attacker as well as his partner. This only controls
	# new commitments; an incoming blade or an archer keeps its normal timing.
	if solo_riposte and arena.players_count == 1 and now + 0.00001 < riposte.until \
			and f.get_instance_id() == riposte.target and e.spec.get("tactical_kind") == "murmillo":
		if observe_denial.is_valid():
			observe_denial.call("riposte", e, f, {})
		return false
	if counter:
		var swing: Dictionary = first_swings.get(f.get_instance_id(), {})
		if now + 0.00001 < float(swing.get("until", -INF)) and e.f.get_instance_id() != swing.actor:
			if observe_denial.is_valid():
				observe_denial.call("counter", e, f, {})
			return false
	if now - float(start.get("at", -100.0)) + 0.00001 < start_gap():
		if observe_denial.is_valid():
			observe_denial.call("spacing", e, f, {})
		return false
	if f.state != "stand" or f.net_timer > 0.0 or is_instance_valid(f.grabbed_by):
		var id := f.get_instance_id()
		var prior := int(protected_front.get(id, start.get("actor", -1)))
		var first: Dictionary = _first_attacker(f, e.team, prior)
		if not first.is_empty():
			protected_front[id] = first.id
		if not first.is_empty() and first.id != e.id:
			if observe_denial.is_valid():
				observe_denial.call("front", e, f, first)
			return false
	return true

func begin(e: Dictionary, f: Fighter) -> bool:
	if not can_begin(e, f):
		return false
	starts[f.get_instance_id()] = {"at": now, "actor": e.id}
	return true

## Beast passes its target to the callback. Callable.bind appends the
## bound attacker after that argument. Keep the same window as armed bots.
func begin_beast(target: Fighter, actor: Dictionary) -> bool:
	return begin(actor, target)

# The front is a reservation for close attacks, not for bow releases.
# Never transfer it part way through a stroke, lunge or short move.
static func _front_committed(e: Dictionary) -> bool:
	if e.kind == "beast":
		return e.f.campaign_committed() or not e.f.strikes.is_empty()
	var f: Fighter = e.f
	return e.bot.committed_attack() or f.kick_timer > 0.0 or f.shove_t > 0.0 or f.jab_t.R > 0.0 or f.jab_t.L > 0.0

# Use the attacker's present body and weapon, including its step into the
# stroke. A wounded arm cannot reserve the reach of a dropped weapon.
func _ground_reach(e: Dictionary, target: Fighter, distance: float) -> bool:
	var f: Fighter = e.f
	if e.get("yielded", false) or f.dying > 0.0 or is_instance_valid(f.grabbed_by):
		return false
	if not ArenaMap.line_clear(arena._map_obs, f.torso.global_position, target.torso.global_position):
		return false
	if f is Beast:
		return f.down_t <= 0.0 and not f.flying and f._in_bite_reach(target, distance)
	if not f.can_stand() or f.holding != null or e.bot.tactical_heal != null:
		return false
	# Keep-away bots switch to hand-to-hand combat only when cornered.
	if not _close_fighter(e) and distance >= 1.6:
		return false
	var reach := 0.0
	for side in ["R", "L"]:
		if not f.hand_works(side):
			continue
		var w: Weapon = f.weapons[side]
		if not is_instance_valid(w):
			reach = maxf(reach, 0.55 * f.S + 0.25)
		elif not w.is_shield and not w.is_stub() and not Fighter.is_bow(w) and (not f.two_handed or f.bow_hands_ok()):
			# Same step-in limits as Bot._fight_inputs on a prone target.
			if Bot.style_of(w) == "spear":
				reach = maxf(reach, 1.4 * minf(Bot.FOE_DOWN_SPEAR * f.S, 0.7 * f.S + w.reach * 0.95))
			else:
				reach = maxf(reach, 1.7 * (0.55 * f.S + w.reach * 0.85))
	return distance <= reach or (distance * distance < 1.25 and not e.bot.tactical_leg_hurt() and not f.leg_broken("R") and not f.leg_broken("L"))

func _first_attacker(target: Fighter, team, prior: int) -> Dictionary:
	var on_ground := ground_handoff and target.fights_down() and target.net_timer <= 0.0 and not is_instance_valid(target.grabbed_by)
	var incumbent := {}
	var best := {}
	var nearest := INF
	var ready := false
	for o in arena.entities:
		if o.team != team or not eligible(o) or not standing(o):
			continue
		var aimed = order_for(o).get("target")
		if aimed == null or aimed.f != target:
			continue
		var d := flat(o.f.torso.global_position - target.torso.global_position).length_squared()
		if int(o.id) == prior:
			if not on_ground or _front_committed(o) or _ground_reach(o, target, sqrt(d)):
				return o
			incumbent = o
			continue
		var close := on_ground and _ground_reach(o, target, sqrt(d))
		if ready and not close:
			continue
		if (close and not ready) or d < nearest or (is_equal_approx(d, nearest) and int(o.id) < int(best.id)):
			best = o
			nearest = d
			ready = close
	# If nobody can take over yet, leave the existing approach undisturbed.
	return incumbent if not incumbent.is_empty() and not ready else best

func _close_fighter(e: Dictionary) -> bool:
	return e.kind == "beast" or not (e.bot.p.has("keepAway") and (not e.bot.p.get("bow", false) or e.f.bow_hands_ok()))

func _can_circle(e: Dictionary) -> bool:
	var f: Fighter = e.f
	if e.kind == "beast":
		return not f.campaign_legs_hurt()
	return ("injuries" in arena.evo_off or (not e.bot.tactical_leg_hurt() and f.ringing() < 0.2)) and (f.hand_works("R") or f.hand_works("L"))

static func flanker_kind(e: Dictionary) -> bool:
	return e.spec.get("tactical_kind", "") == "dimachaerus" or e.spec.get("tactical_assassin", false)

static func _shield(e: Dictionary) -> bool:
	return e.kind == "bot" and ((e.f.weapons.L != null and e.f.weapons.L.is_shield and e.f.hand_works("L")) \
		or (e.f.weapons.R != null and e.f.weapons.R.is_shield and e.f.hand_works("R")))

func _anchor(e: Dictionary, foes: Array, target_id: int):
	var key: String = e.spec.get("tactical_kind", "")
	for o in foes:
		if o.id == e.id or o.team != e.team or orders[o.id].target == null or orders[o.id].target.id != target_id or not _close_fighter(o):
			continue
		if flat(o.f.torso.global_position - orders[o.id].target.f.torso.global_position).length() > 4.5:
			continue
		if e.kind == "beast" and (o.kind != "beast" or o.f.species != e.f.species):
			continue
		if e.kind == "bot" and o.kind == "bot" and int(o.id) > int(e.id) and o.spec.get("tactical_kind") == key and _can_circle(o):
			continue
		return o
	return null

func _place_shield(e: Dictionary, foes: Array, o: Dictionary, tp: Vector3, prev: Dictionary) -> void:
	var me: Vector3 = e.f.torso.global_position
	var friend = null
	var bd := 4.0
	for ally in foes:
		if ally.id == e.id or ally.team != e.team or ally.kind != "bot" or _shield(ally):
			continue
		var vulnerable: bool = ally.bot.p.has("keepAway") or ally.f.blood < 65.0 or ally.bot.tactical_leg_hurt() or not ally.f.hand_works("R") or not ally.f.hand_works("L")
		var d := flat(ally.f.torso.global_position - me).length()
		if vulnerable and d <= 4.0 and (friend == null or d < bd):
			friend = ally
			bd = d
	if friend == null:
		return
	var fp: Vector3 = friend.f.torso.global_position
	var screen := fp + flat(tp - fp).normalized() * minf(1.5, flat(tp - fp).length() * 0.65)
	if friend.bot.p.get("bow", false) and friend.bot.draw_t > 0.0 and prev.get("screen_id") == friend.id and prev.get("goal") is Vector3:
		screen = prev.goal
	if route(me, screen) == null:
		return
	for ally in foes:
		if int(ally.id) >= int(e.id):
			break
		if _shield(ally) and ally.team == e.team and orders[ally.id].get("screen_id") == friend.id:
			if _can_circle(e):
				o.role = "shield_flank"
				o.goal = _side_point(me, tp, ally.f.torso.global_position, 0.8)
			return
	o.role = "screen"
	o.screen_id = friend.id
	o.goal = screen

func _side_point(me: Vector3, target: Vector3, buddy: Vector3, angle: float) -> Vector3:
	var line := flat(buddy - target).normalized()
	if line.length_squared() < 0.1:
		line = flat(me - target).normalized()
	var right := Vector3(line.z, 0.0, -line.x)
	var sign_ := 1.0 if flat(me - target).dot(right) >= 0.0 else -1.0
	var at := target + line.rotated(Vector3.UP, angle * sign_) * clampf(flat(me - target).length(), 1.6, 3.0)
	return ArenaMap.limit(arena._map_id, at, 1.0)

func _apply_progress(e: Dictionary, o: Dictionary, prev: Dictionary, pos: Vector3) -> void:
	if now < float(o.quiet_until):
		o.erase("goal")
		o.role = ""
		return
	if not o.get("goal") is Vector3:
		o.anchor = pos
		o.progress = now
		return
	if o.role != prev.get("role") or (o.role != "guard" and (flat(pos - (o.anchor as Vector3)).length_squared() > 0.16 or flat(pos - (o.goal as Vector3)).length_squared() < 0.25)):
		o.anchor = pos
		o.progress = now
	elif now - float(o.progress) >= ROLE_TIMEOUT:
		o.erase("goal")
		o.role = ""
		o.quiet_until = now + 1.0
	if o.role == "shield_flank" and prev.get("role") != "shield_flank":
		arena.say(e.f, "taunt", 0.75, "call")

func visible(a: Vector3, b: Vector3) -> bool:
	return ArenaMap.line_clear(arena._map_obs, a, b) and (arena.throwables == null or not arena.throwables.has_smoke() or not arena.throwables.smoke_blocks(a, b))

func route(a: Vector3, b: Vector3):
	b = ArenaMap.limit(arena._map_id, b, 0.9)
	if ArenaMap.line_clear(arena._map_obs, a, b):
		return b
	var detour := ArenaMap.way(arena._map_id, arena._map_obs, a, b)
	return a + detour * 1.5 if detour != Vector3.ZERO else null

func arrow_lane(e: Dictionary, f: Fighter, from: Vector3) -> bool:
	if not is_instance_valid(f) or not f.alive:
		return false
	var end: Vector3 = f.torso.global_position + Vector3.UP * 0.3
	if not visible(from, end):
		return false
	var ray := end - from
	var n := maxf(0.01, ray.length_squared())
	for o in arena.entities:
		var a: Fighter = o.f
		if o.id == e.id or o.team != e.team or not is_instance_valid(a) or not a.alive:
			continue
		var centre: Vector3 = a.torso.global_position + Vector3.UP * 0.2 * a.S
		var frac := (centre - from).dot(ray) / n
		if frac > 0.0 and frac < 1.0 and centre.distance_squared_to(from + ray * frac) < pow(0.55 * a.S, 2.0):
			return false
	return true

func arrow_position(e: Dictionary, f: Fighter):
	var p: Vector3 = e.f.torso.global_position
	var side := flat(f.torso.global_position - p).normalized().cross(Vector3.UP)
	for offset in [1.5, -1.5, 3.0, -3.0]:
		var at := ArenaMap.limit(arena._map_id, p + side * offset, 0.9)
		if route(p, at) is Vector3 and arrow_lane(e, f, at + Vector3.UP * 0.35):
			return at
	return null

func _update_morale(e: Dictionary, friends: Array, entities: Array) -> void:
	if e.kind != "bot" or e.f.S > 1.3 or bool(e.f.mods.get("unstoppable", false)) or e.spec.get("tactical_kind") in ["troll", "medusa", "talos"]:
		return
	var base := 85.0 if e.spec.get("tactical_kind") == "champion" else (45.0 if e.bot.p.get("ability") == "rock" else 70.0)
	var book: Dictionary = morale.get_or_add(e.id, {"value": base, "last": -100.0, "events": 0, "seen": {}, "injured": false,
		"shaken": false, "retreat_end": 0.0, "retreat_last": -100.0})
	var at: Vector3 = e.f.torso.global_position
	var support = null
	var support_d := 4.0
	for ally in friends:
		if ally.id != e.id and ally.team == e.team and ally.kind == "bot" and (ally.f.hand_works("L") or ally.f.hand_works("R")):
			var dp := flat(at - ally.f.torso.global_position).length()
			if dp < support_d:
				support = ally
				support_d = dp
	for ally in entities:
		if ally.id == e.id or ally.team != e.team or ally.get("boss", false) or book.seen.has(ally.id) or not is_instance_valid(ally.f):
			continue
		if not lost.has(ally.id):
			continue
		var loss: Dictionary = lost[ally.id]
		if now - float(loss.at) > INTERVAL * 1.1:
			continue
		var rally := bool(loss.captain)
		if flat(at - (loss.pos as Vector3)).length() < (10.0 if rally else 7.0) and visible(at, loss.pos):
			book.seen[ally.id] = true
			_shock(book, 30.0 if rally else 20.0)
	if not book.injured and (not e.f.hand_works("L") or not e.f.hand_works("R") or e.bot.tactical_weak.L or e.bot.tactical_weak.R or e.bot.tactical_leg_hurt()):
		book.injured = true
		_shock(book, 15.0)
	if now - float(book.last) >= 3.0 and support != null:
		book.value = minf(base, float(book.value) + 5.0 * INTERVAL)
	elif support == null and now - float(book.last) >= 5.0:
		book.shaken = false
		book.value = base
	if float(book.value) > 55.0:
		book.shaken = false
	elif float(book.value) < 40.0:
		book.shaken = true
	if float(book.value) < 20.0 and int(book.events) >= 2 and now - float(book.retreat_last) >= 10.0:
		book.retreat_last = now
		book.retreat_end = now + 2.0
	var o: Dictionary = orders[e.id]
	o.shaken = book.shaken
	if now < float(book.retreat_end):
		var focus = o.get("target")
		var safe := Vector3.ZERO
		if support != null:
			safe = support.f.torso.global_position
		elif focus != null:
			safe = at + flat(at - focus.f.torso.global_position).normalized() * 2.5
		var step = route(at, safe)
		if step is Vector3:
			o.retreat = step

func _out(e: Dictionary) -> bool:
	return not e.f.alive or e.f.petrified or e.get("beaten", false) or (e.get("yielded", false) and arena.yielded_out(e))

func _shock(book: Dictionary, amount: float) -> void:
	book.value = clampf(float(book.value) - amount, 0.0, 100.0)
	book.last = now
	book.events = int(book.events) + 1

func _champion_info(id: int) -> Dictionary:
	return champions.get_or_add(id, {"history": [], "moves": {}, "adapt": "", "until": 0.0, "next": 0.0})

func _witness(e: Dictionary, player: Fighter) -> bool:
	var p: Vector3 = e.f.torso.global_position
	var at := player.torso.global_position
	var facing := Vector3(sin(e.f.yaw), 0.0, cos(e.f.yaw))
	return p.distance_squared_to(at) <= 64.0 and facing.dot(flat(at - p).normalized()) > 0.1 and visible(p, at)

func record_shove(player: Fighter) -> void:
	for e in arena.entities:
		if eligible(e) and standing(e) and e.spec.get("tactical_kind") == "champion" and _witness(e, player):
			_record_champion(e.id, "shove")

func _observe_champion(e: Dictionary, order: Dictionary) -> void:
	var book := _champion_info(e.id)
	for o in arena.entities:
		if o.kind not in ["local", "remote"] or not is_instance_valid(o.f) or not o.f.alive:
			continue
		var player: Fighter = o.f
		var move := ""
		if player.state == "stand" and _witness(e, player):
			var toward := flat(e.f.torso.global_position - player.torso.global_position).normalized()
			var speed := flat(player.torso.linear_velocity)
			var closing := speed.dot(toward)
			if o.get("input", {}).get("sprint", false) and closing > 1.6:
				move = "rush"
			elif absf(toward.cross(speed).y) > 1.25 and absf(closing) < 1.0:
				move = "flank"
		if move != String(book.moves.get(o.id, "")):
			book.moves[o.id] = move
			if move != "":
				_record_champion(e.id, move)
	var h: Array = book.history
	while not h.is_empty() and now - float(h[0].at) > 8.0:
		h.pop_front()
	if h.size() >= 4 and now >= float(book.next) and ("injuries" in arena.evo_off or e.f.ringing() < 0.2) and not e.bot.committed_attack():
		var counts := {}
		for sample in h:
			counts[sample.action] = int(counts.get(sample.action, 0)) + 1
		for move in counts:
			if int(counts[move]) >= 3:
				book.adapt = move
				book.until = now + 3.0
				book.next = now + 11.0
				arena.say(e.f, "taunt", 0.7, "call")
				break
	if now < float(book.until):
		order.adapt = book.adapt

func _record_champion(id: int, action: String) -> void:
	var h: Array = _champion_info(id).history
	if not h.is_empty() and h.back().action == action and now - float(h.back().at) < 0.45:
		return
	h.append({"action": action, "at": now})
	if h.size() > 4:
		h.pop_front()
