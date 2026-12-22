extends RefCounted
## One FIGHT_TRACE record for each journey bout under VA_JOURNEY_BOSS_TRACE=1.
## Only reads the state each physics step leaves behind: no random draws, no
## inputs, no calls that change a fighter. The same file runs on both builds of
## a comparison.
##
## Blood is split by what took it. Fire and acid spots cost a known amount for
## each part they sit on, a burning pool takes 0.4 at a time, and the rest of a
## step's loss is bleeding. A warning is an announced move, not a hit.
## `hits` counts damaging contacts, `direct` sums the damage they dealt.

const HZ := 120.0
const POOL := 0.4
const LONG_HELPLESS := 8.0

var m: Match
var ticks := 0
var people := []
var foes := {}
var by_body := {}
var boss_row := {}
var boss: Fighter
var _pool_clock := 0.0
var _pool_step := false
var _warned := ""
var _open := false
var _last_threat := 0.0

func _init(arena: Match) -> void:
	m = arena
	_pool_clock = m.throwables._wet_hurt if is_instance_valid(m.throwables) else 0.0
	for e in m.entities:
		_enlist(e)
	m.combat.hit.connect(_hit)

func _enlist(e: Dictionary) -> void:
	if not is_instance_valid(e.f) or by_body.has(e.f.get_instance_id()):
		return
	var f: Fighter = e.f
	var row := {"id":e.id, "blood0":f.blood, "min_blood":f.blood, "last":f.blood,
		"fire":0.0, "acid":0.0, "pool":0.0, "other":0.0, "bleed":0.0, "burning_s":0.0,
		"hits":0, "direct":0.0, "by":{}, "parts":{}, "f":f, "e":e, "spots":{"fire":0, "acid":0}}
	by_body[f.get_instance_id()] = row
	if e.kind in ["local", "remote"]:
		row.merge({"falls":0, "off_s":0.0, "able_down_s":0.0, "helpless_s":0.0, "_helpless":0,
			"lifted":0, "lifts":0, "hug_s":0.0, "sought_s":0.0, "state":f.state, "dying":false, "cause":""})
		people.append(row)
		f.died.connect(func(_who, cause): row.cause = cause, CONNECT_ONE_SHOT)
	else:
		row.name = String(e.spec.get("beast", e.spec.get("tactical_kind", e.spec.get("name", "")))) if e.get("spec") is Dictionary else ""
		row.arrived = m.time
		foes[e.id] = row
		f.died.connect(func(_who, cause):
			row.cause = cause
			row.dead_s = m.time, CONNECT_ONE_SHOT)
	if boss == null and e.get("boss", false):
		boss = f
		boss_row = {"key":f.boss_key, "scale":f.S, "phases":[[1, 0.0]], "warnings":{}, "openings":0, "open_s":0.0,
			"first_warning_s":null, "first_hit_s":null, "air_s":0.0, "quiet_max_s":0.0,
			"hits":0, "dealt":0.0, "crowded_s":0.0, "in_reach_s":0.0, "min_flow":f.party_boss_flow}

static func _source(h: Dictionary) -> String:
	if h.get("thrown", false):
		return "thrown"
	for key in ["blast", "bite", "ram", "trample", "rag", "fall", "landing"]:
		if h.get(key, false):
			return key
	var w = h.get("weapon")
	if is_instance_valid(w) and w is Weapon:
		return "melee"
	# An arrow's own report names neither a weapon nor a striking limb.
	var by = h.get("attacker")
	if h.get("type") == "point" and not h.has("att_part") and is_instance_valid(by) and by is Fighter and not by is Beast:
		for side in ["R", "L"]:
			if is_instance_valid(by.weapons[side]) and Fighter.is_bow(by.weapons[side]):
				return "arrow"
	return "body"

func _hit(h: Dictionary) -> void:
	if not (h.get("res") is Dictionary) or not is_instance_valid(h.get("char")):
		return
	var damage := float(h.res.get("dmg", 0.0))
	if damage <= 0.0:
		return
	var victim: Dictionary = by_body.get(h.char.get_instance_id(), {})
	if victim.is_empty():
		return
	var kind := _source(h)
	victim.hits += 1
	victim.direct += damage
	victim.by[kind] = float(victim.by.get(kind, 0.0)) + damage
	var part = h.get("part")
	if is_instance_valid(part):
		var place := "head" if part == h.char.head else ("torso" if part == h.char.torso else "limbs")
		victim.parts[place] = float(victim.parts.get(place, 0.0)) + damage
	if boss != null and is_instance_valid(h.get("attacker")) and h.attacker == boss and h.char.team != boss.team:
		boss_row.hits += 1
		boss_row.dealt += damage
		_last_threat = m.time
		if boss_row.first_hit_s == null:
			boss_row.first_hit_s = m.time

# What burned or ate at him over the step that has just run was already on him
# before it. The spots seen now are kept for the next step's sum.
func _blood(row: Dictionary) -> void:
	var f: Fighter = row.f
	var lost: float = row.last - f.blood
	row.last = f.blood
	row.min_blood = minf(row.min_blood, f.blood)
	if row.spots.fire > 0:
		row.burning_s += 1.0 / HZ
	var fire: float = float(row.spots.fire) * 0.6 / HZ
	var acid: float = float(row.spots.acid) * 0.9 / HZ
	row.spots = {"fire":0, "acid":0}
	if f.alive:
		for p in f.parts:
			if p.severed or p.spots.is_empty():
				continue
			var kinds := {}
			for s in p.spots:
				if s.t > 0.0:
					kinds[s.kind] = true
			if kinds.has("acid"):
				row.spots.acid += 1
			elif kinds.has("fire"):
				row.spots.fire += 1
	if lost <= 0.0:
		return
	fire = minf(fire, lost)
	acid = minf(acid, lost - fire)
	row.fire += fire
	row.acid += acid
	lost -= fire + acid
	if _pool_step and lost >= POOL - 0.001:
		row.pool += POOL
		lost -= POOL
	elif lost > 0.35:
		row.other += lost
		return
	row.bleed += lost

func _person(row: Dictionary) -> void:
	var f: Fighter = row.f
	if not f.alive:
		row.state = "dead"
		return
	if f.state == "down" and row.state != "down":
		row.falls += 1
	row.state = f.state
	var off := f.state in ["down", "rising"]
	if off:
		row.off_s += 1.0 / HZ
	if f.state == "down" and f.dying <= 0.0 and f.can_stand():
		row.able_down_s += 1.0 / HZ
	# Nothing he could press would answer the foe: off his feet and unable to
	# strike from the ground, held, netted or turned to stone.
	var stuck: bool = f.petrified or f.net_timer > 0.0 or is_instance_valid(f.grabbed_by) or (off and not f.fights_down())
	row._helpless = row._helpless + 1 if stuck and f.dying <= 0.0 else 0
	row.helpless_s = maxf(row.helpless_s, row._helpless / HZ)
	row.dying = f.dying > 0.0
	row.helping = row.e.get("lift_target")
	if boss != null and is_instance_valid(boss) and boss.alive:
		var gap := f.torso.global_position - boss.torso.global_position
		gap.y = 0.0
		if gap.length() < 1.2 * boss.S + 0.6:
			row.hug_s += 1.0 / HZ
		var mark = boss.target if boss is Beast else null
		if mark == f:
			row.sought_s += 1.0 / HZ

# Before any seat is read again: a helper lets go of his patient in the very
# step that puts him back on his feet.
func _lifts() -> void:
	for row in people:
		if not row.dying or not is_instance_valid(row.f) or not row.f.alive or row.f.dying > 0.0:
			continue
		row.lifted += 1
		for other in people:
			if other != row and other.get("helping") == row.id:
				other.lifts += 1

func _boss() -> void:
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		return
	if boss.boss_phase != boss_row.phases.back()[0]:
		boss_row.phases.append([boss.boss_phase, snappedf(m.time, 0.01)])
	var warn := boss.boss_warn_kind if boss.boss_warn_t > 0.0 else ""
	if warn != "" and warn != _warned:
		boss_row.warnings[warn] = int(boss_row.warnings.get(warn, 0)) + 1
		_last_threat = m.time
		if boss_row.first_warning_s == null:
			boss_row.first_warning_s = m.time
	_warned = warn
	var open := boss.boss_open_t > 0.0
	if open:
		boss_row.open_s += 1.0 / HZ
		boss_row.openings += int(not _open)
	_open = open
	boss_row.quiet_max_s = maxf(boss_row.quiet_max_s, m.time - _last_threat)
	if boss is Beast and boss.flying:
		boss_row.air_s += 1.0 / HZ
	var near := 0
	for row in people:
		if is_instance_valid(row.f) and row.f.alive and row.f.dying <= 0.0:
			var gap: Vector3 = row.f.torso.global_position - boss.torso.global_position
			gap.y = 0.0
			near += int(gap.length() < 1.2 * boss.S + 0.6)
	if near > 0:
		boss_row.in_reach_s += 1.0 / HZ
	if near >= 2:
		boss_row.crowded_s += 1.0 / HZ

func sample() -> void:
	ticks += 1
	if by_body.size() < m.entities.size():
		for e in m.entities:
			_enlist(e)
	var clock: float = m.throwables._wet_hurt if is_instance_valid(m.throwables) else 0.0
	_pool_step = clock > _pool_clock
	_pool_clock = clock
	for row in by_body.values():
		if is_instance_valid(row.f):
			_blood(row)
	_lifts()
	for row in people:
		if is_instance_valid(row.f):
			_person(row)
	_boss()

static func _short(v: float) -> float:
	return snappedf(v, 0.01)

static func _tidy(sums: Dictionary) -> Dictionary:
	var out := {}
	for k in sums:
		out[k] = _short(sums[k])
	return out

static func _held(f: Fighter, side: String) -> String:
	var w = f.weapons.get(side)
	return String(w.design.get("name", "")) if is_instance_valid(w) else ""

func _ledger(row: Dictionary) -> Dictionary:
	var out := {"id":row.id, "blood0":_short(row.blood0), "min_blood":_short(row.min_blood), "hits":row.hits,
		"direct":_short(row.direct), "by":_tidy(row.by), "parts":_tidy(row.parts), "fire":_short(row.fire),
		"acid":_short(row.acid), "pool":_short(row.pool), "bleed":_short(row.bleed), "other":_short(row.other),
		"burning_s":_short(row.burning_s), "cause":row.get("cause", "")}
	if is_instance_valid(row.f):
		var f: Fighter = row.f
		out.merge({"alive":f.alive, "state":f.state, "blood":_short(f.blood), "vitality":_short(f.vitality()),
			"head":_short(f.head.hp) if is_instance_valid(f.head) else 0.0, "torso":_short(f.torso.hp) if is_instance_valid(f.torso) else 0.0,
			"severed":f.parts.filter(func(p): return p.severed).map(func(p): return p.part_name)})
	return out

func finish(result: String) -> Dictionary:
	m.combat.hit.disconnect(_hit)
	var row := {"result":result, "seconds":_short(m.time), "ticks":ticks, "map":m._map_id if m._map_id != "" else "colosseum",
		"crowd":bool(m.stage_info.get("crowd", false)), "party":people.size(), "seats":[], "foes":[], "boss":null}
	for p in people:
		var seat := _ledger(p)
		seat.merge({"falls":p.falls, "off_s":_short(p.off_s), "able_down_s":_short(p.able_down_s), "helpless_s":_short(p.helpless_s),
			"no_answer":p.helpless_s >= LONG_HELPLESS, "lifted":p.lifted, "lifts":p.lifts, "hug_s":_short(p.hug_s), "sought_s":_short(p.sought_s)})
		if is_instance_valid(p.f):
			seat.right = _held(p.f, "R")
			seat.left = _held(p.f, "L")
		row.seats.append(seat)
	for f in foes.values():
		var foe := _ledger(f)
		foe.name = f.name
		foe.arrived = _short(f.arrived)
		foe.dead_s = _short(f.dead_s) if f.has("dead_s") else null
		row.foes.append(foe)
	if boss != null:
		boss_row.id = by_body[boss.get_instance_id()].id if is_instance_valid(boss) else -1
		for k in ["open_s", "air_s", "quiet_max_s", "dealt", "crowded_s", "in_reach_s"]:
			boss_row[k] = _short(boss_row[k])
		for k in ["first_warning_s", "first_hit_s"]:
			if boss_row[k] != null:
				boss_row[k] = _short(boss_row[k])
		row.boss = boss_row
	return row
