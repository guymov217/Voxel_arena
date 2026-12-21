extends RefCounted
## Read-only telemetry for headless combat probes. Counters below measure
## positive damage events, never assume that a movement command moved a body.
const PERIOD := 600 # five seconds at the probes' 120 Hz
var arena: Match
var ticks := 0
var counters := {}
var pending := false

func _init(m: Match) -> void:
	arena = m
	arena.combat.hit.connect(_hit)

func _stats(id: int) -> Dictionary:
	if not counters.has(id):
		counters[id] = {"id":id, "down":0, "crawl":0, "usable":0, "hits":0,
			"ground_hits":0, "received":0, "moving_input":0, "power":0}
	return counters[id]

func _hit(h: Dictionary) -> void:
	if not (h.get("res") is Dictionary) or float(h.res.get("dmg",0)) <= 0:
		return
	var victim = h.get("char")
	var source = h.get("attacker")
	for e in arena.humans():
		if not is_instance_valid(e.f):
			continue
		if e.f == victim:
			_stats(e.id).received += 1
		if e.f == source and is_instance_valid(victim) and victim.team != e.team:
			var s := _stats(e.id)
			s.hits += 1
			if e.f.state == "down":
				s.ground_hits += 1
	pending = true

func sample() -> void:
	ticks += 1
	for e in arena.humans():
		var f: Fighter = e.f
		if not is_instance_valid(f) or not f.alive:
			continue
		var s := _stats(e.id)
		if f.state == "down":
			s.down += 1
			s.crawl += int(f.crawling)
			s.usable += int(f.fights_down())
			var inp: Dictionary = e.get("input",{})
			s.moving_input += int(Vector2(inp.get("mx",0),inp.get("mz",0)).length_squared() > 0.05)
			s.power += int(inp.get("power",false))
	pending = true
	if ticks % PERIOD == 0:
		_flush()

func _flush() -> void:
	var positions := []
	for e in arena.entities:
		var f = e.get("f")
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
			continue
		var pos: Vector3 = f.torso.global_position
		var role: String = e.get("spec",{}).get("tactical_kind",e.kind)
		var q := {"id":e.id,"role":role,"state":f.state,"x":snappedf(pos.x,0.01),"z":snappedf(pos.z,0.01)}
		if f is Fighter:
			q.weapon = []
			for side in ["R","L"]:
				var w: Weapon = f.weapons[side]
				if is_instance_valid(w):
					q.weapon.append([side, w.design.get("name",""), f.hand_works(side)])
			q.yielded = e.get("yielded", false)
			q.beaten = e.get("beaten", false)
			q.dying = f.dying > 0
			if f.state == "rising":
				q.kneeling = f.kneeling
		if f is Fighter and f.state == "down":
			q.can_stand = f.can_stand()
			q.net = snappedf(f.net_timer,0.01)
		positions.append(q)
	print("GROUND_TRACE ", JSON.stringify({"bout":arena.evolution_bout,"tick":ticks,
		"time":snappedf(arena.time,0.01),"actors":positions,"seats":counters.values()}))
	pending = false
	counters.clear()

func finish() -> void:
	arena.combat.hit.disconnect(_hit)
	if pending:
		_flush()
