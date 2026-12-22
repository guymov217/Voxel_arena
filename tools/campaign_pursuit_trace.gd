extends RefCounted
## Headless observations of a single squad's runner. Watch the original pair
## until two seconds after the sprint budget expires, even if the order ends
## earlier. A nearby torso and a damaging contact are separate measurements.
const FOLLOW := 2.0
var arena: Match
var events := []
var last_order := 0.0
var runner: Fighter
var archer: Fighter

func _init(m: Match) -> void:
	arena = m
	m.combat.hit.connect(_hit)

func _watching() -> bool:
	return not events.is_empty() and arena.time <= events.back().until + FOLLOW \
		and is_instance_valid(runner) and is_instance_valid(archer)

func _hit(h: Dictionary) -> void:
	if not _watching() or not (h.get("res") is Dictionary) or float(h.res.get("dmg", 0)) <= 0.0:
		return
	if h.get("attacker") == runner and h.get("char") == archer:
		events.back().damage += h.res.dmg

func sample() -> void:
	var tactics := arena.enemy_tactics
	if tactics == null or tactics.next_pursuit <= 0.0:
		return
	if tactics.next_pursuit > last_order:
		for e in arena.entities:
			var order: Dictionary = tactics.order_for(e)
			if order.get("role") != "pursuit" or order.get("target") == null:
				continue
			runner = e.f
			archer = order.target.f
			last_order = tactics.next_pursuit
			events.append({"runner":e.id, "target":order.target.id, "start":arena.time,
				"until":order.pursue_until, "closest":null, "damage":0.0, "ordered_ticks":0})
			break
	if not _watching() or not runner.alive or not archer.alive \
			or not is_instance_valid(runner.torso) or not is_instance_valid(archer.torso):
		return
	var item: Dictionary = events.back()
	var delta := runner.torso.global_position - archer.torso.global_position
	var gap := Vector2(delta.x, delta.z).length()
	if item.closest == null or gap < item.closest:
		item.closest = gap
	var active: Dictionary = tactics.orders.get(item.runner, {})
	if active.get("role") == "pursuit" and active.get("target") != null and active.target.f == archer:
		item.ordered_ticks += 1
