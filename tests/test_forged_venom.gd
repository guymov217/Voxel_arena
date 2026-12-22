extends Node
## Exercise inventory debit, release, splat dispatch and the actual point hit.
## Freeze flight and place the contact on a known bare limb for repeatability.

var t

func _range() -> Match:
	var m := Match.new()
	add_child(m)
	var bow := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	m.setup({"mode":"campaign", "stage":2, "headless":true, "seed":5, "inventory":{},
		"loadout":{"main":bow, "off":""}, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	m.evolution = true
	m.coop = true
	m.role = "host"
	m.players_count = 2
	return m

func _loose(m: Match, e: Dictionary) -> Dictionary:
	var w: Weapon = e.f.weapons.R
	for step in 480:
		m.throwables._draw_bow(e, w, {"power":true}, Match.TICK)
		if float(w.get_meta("draw", 0.0)) >= 1.0:
			break
	var n := m.items.list.size()
	m.throwables._draw_bow(e, w, {"power":false, "look":{"yaw":0.0, "pitch":0.0}}, Match.TICK)
	t.eq(m.items.list.size(), n + 1, "one projectile released")
	var it: Dictionary = m.items.list.back()
	t.eq(it.type, "pot_arrow_poison", "same projectile type for forged and paid venom")
	return it

func _strike(m: Match, it: Dictionary, v: Fighter, p: VoxelPart) -> void:
	m.throwables.on_item({"kind":"splat", "item":it, "type":it.type, "char":v, "part":p,
		"p":p.global_position + p.global_basis * Vector3.BACK * p.half_ext.z, "dir":p.global_basis * Vector3.FORWARD})

func _target(m: Match, pos: Vector3) -> Fighter:
	return m.spawn_fighter({"kind":"bot", "name":"Target", "team":Match.ENEMY_TEAM,
		"pos":pos, "yaw":PI, "loadout":{}}).f

func test_a_short_pull_shortens_only_the_bows_own_coating() -> void:
	var m := _range()
	var e: Dictionary = m.me
	var w: Weapon = e.f.weapons.R
	var kinds := ["poison", "ice", "fire"]
	for kind in kinds:
		var pick: String = {"poison":"poisonArrow", "ice":"frostArrow", "fire":"fireArrow"}[kind]
		w.design.gem = kind
		for paid in [false, true]:
			var v := _target(m, Vector3(float(m.entities.size()) * 2.0,0,0))
			var p: VoxelPart = v.by_name.thighL
			if paid:
				e.inventory[pick] = 1
				e.f.arrow_pick = pick
			w.set_meta("draw", 0.5)
			w.set_meta("nock", 0.0)
			m.throwables._draw_bow(e, w, {"aimAt":Vector3(0,1,7)}, Match.TICK)
			var it: Dictionary = m.items.list.back()
			t.eq(it.type, "pot_arrow_" + kind, "payload")
			t.eq(it.get("bow_draw"), 0.5, "draw recorded on release")
			_strike(m, it, v, p)
			var k := 1.0 if paid else 0.5
			if kind == "fire":
				t.check(not p.spots.is_empty() and is_equal_approx(p.spots[0].t, 4.0 * k), "burn duration")
			elif kind == "ice":
				t.eq(v.slow_timer, 4.0 * k, "frost duration")
			else:
				t.eq(v.slow_timer, 3.0 * k, "venom slow")
				t.check(not p.spots.is_empty() and is_equal_approx(p.spots[0].t, 5.0 * k), "venom duration")
	m.free()

func test_only_forged_party_campaign_arrows_share_the_dose() -> void:
	var m := _range()
	var e: Dictionary = m.me
	e.inventory = {"poisonArrow":1}
	e.f.arrow_pick = "poisonArrow"
	var paid := _loose(m, e)
	t.eq([e.inventory.poisonArrow, e.f.arrow_pick], [0, ""], "last purchased arrow debited")
	e.f.arrow_pick = "poisonArrow"
	t.check(_loose(m, e).get("party_venom", false), "stale empty selection falls back to forged venom")
	t.check(not paid.has("party_venom"), "paid arrow still paid while in flight")
	m.players_count = 1
	t.check(not _loose(m, e).has("party_venom"), "one remaining seat")
	m.players_count = 4
	t.check(_loose(m, e).get("party_venom", false), "full party")
	m.evolution = false
	t.check(not _loose(m, e).has("party_venom"), "classic campaign")
	m.evolution = true
	m.mode = "training"
	t.check(not _loose(m, e).has("party_venom"), "practice")
	m.free()

func test_venom_is_per_foe_not_per_limb_or_per_archer() -> void:
	var m := _range()
	var a: Dictionary = m.me
	var b: Dictionary = m.spawn_fighter({"kind":"bot", "name":"Partner", "team":a.team,
		"pos":Vector3(-4,0,-5), "yaw":0.0, "loadout":{"main":ForgeLib.build_from_ware("bow", ["poisonArrows"])}})
	b.kind = "remote"
	var v := _target(m, Vector3.ZERO)
	var other := _target(m, Vector3(4,0,0))
	m.add_spot(v, v.torso, "acid", 8.0, a.f)
	m.time = 1.0
	var first: VoxelPart = v.by_name.thighR
	first.bleed = 1.0
	_strike(m, _loose(m, a), v, first)
	t.check(not first.spots.is_empty() and first.bleed > 1.0 and first.bleed <= 1.0 + Fighter.BLEED_BLOW, "acid from another source does not eat the first dose or erase old bleeding")
	t.eq(v.slow_timer, 3.0, "first dose slows")
	v._tick_slow(2.5)
	m.time = 3.5
	var second: VoxelPart = v.by_name.thighL
	var hp := v.total_hp()
	_strike(m, _loose(m, b), v, second)
	t.check(v.total_hp() < hp and second.stuck.size() == 1 and second.bleed > 0.0, "the second shaft still wounds and lodges")
	t.check(second.spots.is_empty() and second.bleed <= Fighter.BLEED_BLOW, "no stacked acid on another limb")
	t.eq(v.slow_timer, 0.5, "second archer cannot renew slow")
	_strike(m, _loose(m, b), other, other.by_name.thighL)
	t.check(not other.by_name.thighL.spots.is_empty(), "another foe has its own dose")
	a.inventory = {"poisonArrow":1}
	a.f.arrow_pick = "poisonArrow"
	_strike(m, _loose(m, a), v, v.by_name.shinR)
	t.check(not v.by_name.shinR.spots.is_empty() and v.by_name.shinR.bleed > Fighter.BLEED_BLOW, "bought poison retains full wound and acid")
	t.eq(v.slow_timer, 3.0, "paid dose still slows")
	t.eq(v.get_meta("party_venom_until", -1.0), 6.0, "neither a repeat nor a paid arrow resets the clock")
	m.time = 6.0
	_strike(m, _loose(m, b), v, v.by_name.shinL)
	t.check(not v.by_name.shinL.spots.is_empty(), "the next dose lands exactly five game seconds later")
	m.free()
