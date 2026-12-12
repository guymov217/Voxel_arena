extends RefCounted
## One fighter's equipped experimental skills and short-lived events for the current bout.

const Skills = preload("res://scripts/game/evolution_skills.gd")
const REFUND_CAP := 10.0
const REFUND_WINDOW := 5.0
const RECOVERY_CAP := 0.15
const SPRINT_CAP := 0.12

var ranks: Dictionary = {}
var previous_vitality := 1.0
var resolved := false
var shield_hand := ""
var stance_time := 0.0
var space_time := 0.0
var cover := false
var near_foe := true
var approach_at := Vector3.ZERO
var has_approach := false
var momentum_until := 0.0
var _cool := {}
var _refunds: Array[Vector2] = []
var _last_hit := {}
var _defeated := {}
var _openings := {}

func _init(equipped: Dictionary, vitality := 1.0) -> void:
	for key in equipped:
		if Skills.SKILLS.has(key) and equipped[key] in [1, 2]:
			ranks[key] = int(equipped[key])
	previous_vitality = vitality

func _amount(id: String) -> float:
	return Skills.value(id, int(ranks.get(id, 0)))

func can_see_approach(at: Vector3) -> bool:
	return has_approach and at.distance_squared_to(approach_at) > 25.0

func sprint_discount(mx: float, mz: float, at: Vector3, direction: Vector3) -> float:
	var discount := 0.0
	if mz > 0.0 and absf(mx) >= mz:
		discount += _amount("light_step") * 0.01
	if can_see_approach(at):
		var toward := approach_at - at
		toward.y = 0.0
		if direction.dot(toward.normalized()) > 0.5:
			discount += _amount("approach") * 0.01
	return minf(SPRINT_CAP, discount)

func recovery_bonus(now: float) -> float:
	return minf(RECOVERY_CAP, (( _amount("cover") if cover else 0.0)
		+ (_amount("spacing") if space_time >= 1.0 else 0.0)
		+ (_amount("momentum") if now < momentum_until else 0.0)) * 0.01)

func brace_factor() -> float:
	return 1.0 - (_amount("brace") * 0.01 if stance_time >= 1.0 else 0.0)

func pressure_bonus(f) -> float:
	return _amount("pressure") * 0.01 if f.alive and f.state == "stand" and f.vitality() < 0.35 else 0.0

func working_shield(f, side: String) -> bool:
	var shield = f.weapons.get(side)
	return is_instance_valid(shield) and shield.is_shield and shield.holder == f and f.hand_works(side) and shield.alive_count() > 0

func active_shield(f, side: String) -> bool:
	return f.state == "stand" and shield_hand in [side, "both"] and working_shield(f, side)

func advance(f, dt: float, input: Dictionary, sprinting: bool, horizontal_speed: float) -> void:
	shield_hand = str(input.get("grabHands", "")) if bool(input.get("power", false)) else ""
	space_time = space_time + dt if not near_foe and not sprinting else 0.0
	if ranks.has("brace") and f.state == "stand" and horizontal_speed < 0.5 and (working_shield(f, "R") or working_shield(f, "L")):
		stance_time += dt
	else:
		stance_time = 0.0
	if ranks.has("resolve") and not resolved and f.alive:
		var vitality: float = f.vitality()
		if previous_vitality >= 0.4 and vitality < 0.4:
			resolved = true
			_refund(f, _amount("resolve"))
		previous_vitality = vitality
	for key in _openings.keys():
		var boss = _openings[key].get_ref()
		if not is_instance_valid(boss) or not boss.alive:
			_openings.erase(key)
		elif boss.boss_open_t <= 0.0:
			_refund_on(f, "reset_stance", 8.0)
			_openings.erase(key)

func block(f, side: String, foe) -> void:
	if ranks.has("shield_breath") and is_instance_valid(foe) and foe.alive and foe.team != f.team and active_shield(f, side):
		_refund_on(f, "shield_breath", 5.0)

func direct_hit(f, enemy, contact: int) -> void:
	if not f.alive or not is_instance_valid(enemy) or enemy.team == f.team:
		return
	if ranks.has("reset_stance") and enemy.alive and enemy.boss_phase > 0 and enemy.boss_open_t > 0.0:
		_openings[enemy.get_instance_id()] = weakref(enemy)
	if not ranks.has("precision"):
		return
	var enemy_id: int = enemy.get_instance_id()
	var old: Dictionary = _last_hit.get(enemy_id, {})
	# A sustained contact or multiple body parts reached by the same strike count once.
	var gap: float = f.time - float(old.get("at", -10.0))
	if gap < 0.35 or int(old.get("contact", -1)) == contact:
		return
	if gap <= 3.0 and _refundable(f.time, "precision"):
		_refund_on(f, "precision", 7.0)
		_last_hit.erase(enemy_id)
	else:
		_last_hit[enemy_id] = {"at": f.time, "contact": contact}

func defeat(f, enemy) -> void:
	if not ranks.has("momentum") or not f.alive or not is_instance_valid(enemy) or enemy.team == f.team:
		return
	var key: int = enemy.get_instance_id()
	if _defeated.has(key):
		return
	_defeated[key] = true
	if _refundable(f.time, "momentum"):
		momentum_until = f.time + 4.0
		_cool.momentum = f.time + 10.0

func _refundable(now: float, id: String) -> bool:
	return now >= float(_cool.get(id, 0.0))

func _refund_on(f, id: String, cooldown: float) -> void:
	if _refundable(f.time, id):
		_refund(f, _amount(id))
		_cool[id] = f.time + cooldown

func _refund(f, amount: float) -> float:
	if not f.alive or amount <= 0.0:
		return 0.0
	var now: float = f.time
	while not _refunds.is_empty() and now - _refunds[0].x >= REFUND_WINDOW:
		_refunds.pop_front()
	var used := 0.0
	for refund in _refunds:
		used += refund.y
	var grant := minf(amount, maxf(0.0, minf(REFUND_CAP - used, f.breath_cap() - f.stamina)))
	if grant > 0.0:
		f.stamina += grant
		_refunds.append(Vector2(now, grant))
	return grant
