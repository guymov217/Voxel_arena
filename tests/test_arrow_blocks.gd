extends Node
## Body collider behind a physical shield. A block still has a weapon impact,
## but must never grow a second, synthetic wound or send a headshot message.
var t

func test_intercepted_shots_do_not_wound_the_covered_part() -> void:
	for type in ["pot_arrow", "pot_bolt", "pot_arrow_poison", "pot_arrow_fire", "pot_arrow_ice", "pot_arrow_barb", "pot_arrow_pierce"]:
		var m := Match.new()
		add_child(m)
		m.setup({"mode":"training", "headless":true, "seed":3, "training":{"enemy":"none"},
			"loadout":{"main":"gladius", "off":"roundShield"}})
		var f: Fighter = m.me.f
		var shield: Weapon = f.weapons.L
		var p := f.head.global_position + Vector3.BACK * f.head.half_ext.z
		shield.global_position += p + Vector3.BACK * 0.25 - shield.global_transform * shield.local_box().get_center()
		var messages := []
		var impacts := []
		m.feed.connect(func(line): messages.append(line))
		m.combat.hit.connect(func(h): impacts.append(h.res))
		var start := f.head.hp
		m.throwables._dart(type, p, null, Vector3.FORWARD, f, f.head, 1.0)
		t.check(impacts.size() == 1 and impacts[0].get("blocked", false) and f.stagger > 0, type + " struck the shield")
		t.check(f.head.hp == start and f.head.bleed == 0 and f.head.stuck.is_empty(), type + " no wound or embedded shaft")
		t.check(f.concussion == 0 and f.slow_timer == 0 and f.head.spots.is_empty(), type + " no concussion, slow or coating")
		t.check(not messages.any(func(s): return "HEADSHOT" in s), type + " no false headshot")
		if type == "pot_arrow_fire":
			t.check(m.throwables.zones.size() == 1, "fire still lands on the ground")
		m.queue_free()
		await get_tree().process_frame

func test_untouchable_and_unprotected_bodies_receive_different_arrow_effects() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "headless":true, "seed":3, "training":{"enemy":"none"},
		"loadout":{"main":"gladius", "off":""}})
	var f: Fighter = m.me.f
	var p := f.torso.global_position + f.torso.global_basis * Vector3.BACK * f.torso.half_ext.z
	var dir := f.torso.global_basis * Vector3.FORWARD
	f.untouchable = true
	m.throwables._dart("pot_arrow_poison", p, null, dir, f, f.torso)
	t.check(f.torso.bleed == 0.0 and f.torso.spots.is_empty() and f.torso.stuck.is_empty() and f.slow_timer == 0.0, "protected player stays clean")
	f.untouchable = false
	m.throwables._dart("pot_arrow_poison", p, null, dir, f, f.torso)
	t.check(f.torso.bleed > 0.0 and not f.torso.spots.is_empty() and f.slow_timer > 0.0, "an unblocked arrow poisons and bleeds")
	m.queue_free()

func test_an_arrow_needs_a_body_contact_even_beside_a_fallen_target() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "headless":true, "seed":3, "training":{"enemy":"none"}})
	var f: Fighter = m.me.f
	var miss := f.torso.global_position + Vector3.RIGHT * 0.85
	var before := f.total_hp()
	var hits := []
	m.combat.hit.connect(func(h): hits.append(h.res))
	for type in ["pot_arrow", "pot_arrow_poison", "pot_arrow_ice", "pot_arrow_pierce", "pot_arrow_barb", "pot_arrow_fire"]:
		m.throwables.explode(type, miss, null, Vector3.DOWN, null, null)
	t.check(hits.is_empty() and f.total_hp() == before, "no substitute victim within one metre of a miss")
	t.check(f.slow_timer == 0.0 and f.parts.all(func(p): return p.stuck.is_empty() and p.spots.is_empty()), "missed arrows cannot coat the body")
	t.check(m.throwables.zones.size() == 1, "the missed fire arrow still ignites the ground")
	m.queue_free()
