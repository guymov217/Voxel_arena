extends Node
## Deterministic observations. These tests do not simulate extra attacks.
const Critic = preload("res://tools/combat_critic.gd")
const Tactics = preload("res://scripts/units/enemy_tactics.gd")
var t

class HealthyFighter extends Fighter:
	func can_stand() -> bool:
		return true
	func fights_down() -> bool:
		return false

func _sequence(actors: Array, last_tick: int) -> Dictionary:
	var observer := Critic.new()
	var hero := HealthyFighter.new()
	for i in actors.size():
		observer._tick = [1, 801, last_tick][i]
		hero.state = "stand"
		observer._recovery(hero)
		hero.state = "down"
		observer._clinch = actors[i]
		observer._recovery(hero)
		observer._recovery(hero)
	var result := {"longest_able":0.0}
	observer.report(result)
	hero.free()
	return result

func test_fall_chain_requires_two_confirmed_clinches_by_the_same_actor() -> void:
	var same := _sequence([2, -1, 2], 1801)
	t.eq(same.falls.size(), 3, "the same continuous fall is counted once")
	t.check(same.shove_chain, "three falls within an inclusive 15-second interval")
	t.check(not _sequence([2, -1, 3], 1801).shove_chain, "two separate giants")
	t.check(not _sequence([2, -1, 2], 1802).shove_chain, "one tick past the interval")

func test_two_seconds_up_requires_an_uninterrupted_standing_window() -> void:
	var hero := HealthyFighter.new()
	var observer := Critic.new()
	for held in [true, false]:
		hero.state = "rising"
		observer._recovery(hero)
		hero.state = "stand"
		for i in 240:
			hero.net_timer = 1.0 if held and i == 239 else 0.0
			observer._recovery(hero)
	var result := {"longest_able":0.0}
	observer.report(result)
	t.eq(result.actionable_windows, 1, "only one rise led to two seconds free")
	t.check(result.rises[1].two_seconds_up, "the uninterrupted rise is the second one")
	hero.free()

func test_bout_43_logs_spacing_and_rise_without_spending_an_attack() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "stage":43, "bout":43, "headless":true, "evolution":true,
		"seed":1, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	var a := Tactics.new(m)
	m.enemy_tactics = a
	var hero: Fighter = m.me.f
	var pair := m.enemies()
	var observer := Critic.new()
	observer.sample(m, hero, 1)
	a.tick(1.0, 43, m.entities)
	t.check(a.begin(pair[0], hero), "the opening attack can start")
	t.check(not a.begin(pair[1], hero), "same-tick second attack denied")
	observer.sample(m, hero, 2)
	hero.state = "down"
	a.tick(1.5, 43, m.entities)
	t.check(not a.begin(pair[1], hero), "only one attacker leads against a fallen player")
	hero.state = "rising"
	a.tick(2.0, 43, m.entities)
	t.check(not a.begin(pair[0], hero), "leader respects the rise")
	t.check(a.starts.is_empty(), "the expired start was not replaced by a denial")
	var result := {"longest_able":0.0}
	observer.report(result)
	t.eq(result.attack_starts.size(), 1, "one accepted attack")
	t.eq(result.protected_denials, {"spacing":1, "front":1, "rise":1}, "distinct reasons recorded")
	m.queue_free()
