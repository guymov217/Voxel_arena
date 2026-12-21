extends Node
## Freeze the fighters, advance only tactical time and use real loadouts.
const Tactics := preload("res://scripts/units/enemy_tactics.gd")
var t

func _room() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none", "respawn":false},
		"headless":true, "decrees":[], "hazards":[], "seed":51})
	m.set_physics_process(false)
	m.mode = "campaign"
	m.evolution = true
	m.enemy_tactics = Tactics.new(m)
	m.me.f.teleport(Vector3(0, 0.1, 0))
	m.me.f.state = "down"
	m.me.f.cord_legs = 0.0
	return m

func _unit(m: Match, key: String, distance: float) -> Dictionary:
	var spec := m.enemy_spec({"e":key}, 0, 1)
	spec.tactical_kind = key
	spec.pos = Vector3(0, 0.1, distance)
	spec.yaw = PI
	return m.spawn_fighter(spec)

func test_archer_cannot_reserve_a_remote_front_and_spacing_is_preserved() -> void:
	var m := _room()
	var archer := _unit(m, "sagittarius", 7.0)
	var blade := _unit(m, "murmillo", 1.2)
	var f: Fighter = m.me.f
	var a := m.enemy_tactics
	a.tick(1.0, 43, m.entities)
	a.protected_front[f.get_instance_id()] = archer.id
	t.check(not a.can_begin(archer, f), "a clear shot is not a close attack")
	t.check(a.begin(blade, f), "the close fighter can act")
	t.eq(a.protected_front[f.get_instance_id()], blade.id, "handoff persists")
	a.tick(1.44, 43, m.entities)
	t.check(not a.begin(blade, f), "handoff did not bypass the veteran gap")
	a.tick(1.45, 43, m.entities)
	t.check(a.begin(blade, f), "the existing gap ends on time")
	t.check(a.arrow_ready(f), "front reservations do not gate shooting")
	m.free()

func test_keep_committed_and_in_range_then_transfer_only_once() -> void:
	var m := _room()
	var first := _unit(m, "shieldbearer", 1.3)
	var next := _unit(m, "murmillo", 0.9)
	var f: Fighter = m.me.f
	var a := m.enemy_tactics
	a.tick(1.0, 11, m.entities)
	a.protected_front[f.get_instance_id()] = first.id
	t.check(not a.begin(next, f) and a.begin(first, f), "getting a little closer cannot steal the lead")
	first.f.teleport(Vector3(0, 0.1, 6))
	first.bot.state = "attack"
	a.tick(1.81, 11, m.entities)
	t.check(not a.begin(next, f), "a committed swing is not cut off")
	first.bot.state = "guard"
	t.check(a.begin(next, f), "the distant leader yields after the stroke")
	first.f.teleport(Vector3(0, 0.1, 0.6))
	a.tick(2.7, 11, m.entities)
	t.check(not a.begin(first, f) and a.begin(next, f), "a returning teammate cannot steal it back")
	f.cord_legs = 1.0
	f.state = "rising"
	a.tick(3.6, 11, m.entities)
	t.check(not a.begin(next, f) and not a.begin(first, f), "rise protection still wins")
	f.state = "stand"
	a.tick(4.0, 11, m.entities)
	t.check(not a.protected_front.has(f.get_instance_id()), "standing clears the reservation")
	t.check(a.begin(first, f), "normal attacks resume")
	m.free()

func test_ineligible_or_blocked_ally_cannot_take_front() -> void:
	var m := _room()
	var first := _unit(m, "murmillo", 5.0)
	var ally := _unit(m, "shieldbearer", 1.0)
	var f: Fighter = m.me.f
	var a := m.enemy_tactics
	a.tick(1.0, 43, m.entities)
	a.protected_front[f.get_instance_id()] = first.id
	ally.f.blood = 3.0
	t.check(not a.can_begin(ally, f), "a collapsing ally cannot reserve the position")
	ally.f.blood = 100.0
	ally.f.petrified = true
	t.check(not a.can_begin(ally, f), "a statue cannot take it")
	ally.f.petrified = false
	ally.f.teleport(Vector3(0, 0.1, 4))
	t.check(not a.can_begin(ally, f), "neither is in range yet")
	ally.f.teleport(Vector3(0, 0.1, 1))
	m._map_obs.append({"min":Vector2(-1.0, 0.45), "max":Vector2(1.0, 0.55)})
	t.check(not a.can_begin(ally, f), "a wall blocks the handoff")
	m._map_obs.clear()
	t.check(a.begin(ally, f), "one capable fighter arrived")
	m.free()

func test_net_alone_and_non_campaign_keep_the_original_reservation() -> void:
	var m := _room()
	var first := _unit(m, "shieldbearer", 5.0)
	var next := _unit(m, "murmillo", 1.0)
	var f: Fighter = m.me.f
	var a := m.enemy_tactics
	f.state = "stand"
	f.net_timer = 2.0
	a.tick(1.0, 11, m.entities)
	a.protected_front[f.get_instance_id()] = first.id
	t.check(not a.can_begin(next, f), "a net alone never triggers the ground rule")
	f.state = "down"
	f.net_timer = 0.0
	f.cord_legs = 1.0
	t.check(not a.can_begin(next, f), "ordinary knockdown does not transfer the front")
	f.cord_legs = 0.0
	for scenario in ["training", "guest", "classic"]:
		m.mode = "training" if scenario == "training" else "campaign"
		m.role = "guest" if scenario == "guest" else "local"
		m.evolution = scenario != "classic"
		a = Tactics.new(m)
		a.tick(2.0, 11, m.entities)
		a.protected_front[f.get_instance_id()] = first.id
		t.check(not a.can_begin(next, f), "no handoff in %s" % scenario)
	m.free()
