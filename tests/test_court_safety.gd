extends Node

const Geometry = preload("res://scripts/game/evolution_arenas.gd")
const VENT: Vector2 = Geometry.LAVA_VENTS[0]
var t

func _match(mode := "campaign", role := "local", evolution := true, arena := "lava_cave") -> Match:
	var match_ := Match.new()
	add_child(match_)
	match_.setup({"mode": mode, "role": role, "evolution": evolution, "arena": arena, "headless": true,
		"stage": 1, "bout": 1, "training": {"enemy": "none", "immortal": false}, "decrees": [], "hazards": []})
	match_.set_physics_process(false)
	return match_

func _place(fighter: Fighter, at: Vector2) -> void:
	fighter.teleport(Vector3(at.x, 0.0, at.y))
	fighter.on_ground = true

func _lava(match_: Match, at: Vector2 = Vector2.ZERO) -> void:
	match_._evolution_terrain._set_event(match_, {"kind": "lava", "phase": "active", "at": at}, 2.0)

func _close(a: float, b: float, question: String) -> void:
	t.check(is_equal_approx(a, b), "%s (%f vs %f)" % [question, a, b])

func _warn(match_: Match) -> void:
	var terrain = match_._evolution_terrain
	match_.time = 12.0
	terrain.advance(match_, 0.0)
	t.eq(terrain.event.get("phase"), "warn", "the first vent starts its warning")
	t.eq(terrain.event.get("at"), VENT, "the warning matches the scheduled vent")
	_close(terrain.left, 2.0, "the warning lasts two seconds")

func _land(match_: Match) -> void:
	match_.time = 14.0
	var terrain = match_._evolution_terrain
	terrain.advance(match_, terrain.left)
	t.eq(terrain.event.get("phase"), "active", "the warning resolves into a landing")
	_close(terrain.left, 2.0, "the ground stays hot for two seconds")

func test_lava_rock_lands_once_in_campaign_and_training() -> void:
	for mode in ["campaign", "training"]:
		var m := _match(mode, "local", mode == "campaign")
		var f: Fighter = m.me.f
		var terrain = m._evolution_terrain
		_place(f, VENT)
		var parts := f.parts.map(func(p): return [p.hp, p.bleed, p.severed, p.hanging])
		_warn(m)
		m.time = 13.75
		terrain.advance(m, 1.75)
		_close(f.blood, 100.0, mode + " warning does not hurt")
		t.eq(f.state, "stand", mode + " warning does not knock down")
		_land(m)
		_close(f.blood, 88.0, mode + " centre impact removes 12 blood")
		_close(f.court_vitality_loss, 0.0, "no secondary plate debit")
		_close(f.vitality(), 0.88, "the plate reflects one real hit")
		t.eq(f.state, "down", mode + " direct hit knocks the fighter down")
		_close(f.down_timer, 0.85, "the knockdown is brief")
		t.eq(f.parts.map(func(p): return [p.hp, p.bleed, p.severed, p.hanging]), parts, "no ongoing wound")
		f.state = "stand"
		_place(f, VENT)
		terrain.advance(m, 1.0)
		_close(f.blood, 88.0, "standing up on hot ground cannot add another hit")

func test_lava_blood_falloff_keeps_the_physical_impact() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	_place(f, VENT + Vector2.RIGHT * (Geometry.VENT_RADIUS * 0.5))
	_warn(m)
	_land(m)
	_close(f.blood, 92.0, "halfway to the rim the burst costs eight blood")
	_close(f.stagger, 0.48, "less blood loss preserves the existing stagger")
	_close(f.down_timer, 0.85, "the inner half still knocks down")

func test_lava_rim_outside_and_late_entry_are_distinct() -> void:
	var m := _match()
	var terrain = m._evolution_terrain
	var rim: Fighter = m.me.f
	var late: Fighter = m.enemies()[0].f
	_place(rim, VENT + Vector2.RIGHT * Geometry.VENT_RADIUS)
	_place(late, VENT)
	_warn(m)
	_place(late, VENT + Vector2.RIGHT * (Geometry.VENT_RADIUS + 0.01))
	_land(m)
	_close(rim.blood, 96.0, "rim hit removes 4 blood")
	t.eq(rim.state, "stand", "the rim does not knock a fighter down")
	_close(late.blood, 100.0, "leaving the ring before the rock lands is safe")
	_place(late, VENT)
	terrain.advance(m, 0.1)
	_close(late.blood, 98.0, "entering after landing costs only two blood")
	t.eq(late.state, "stand", "heat cannot trigger the falling rock")
	_place(late, Vector2.ZERO)
	terrain.advance(m, 0.1)
	_place(late, VENT)
	terrain.advance(m, 0.1)
	_close(late.blood, 98.0, "re-entering the same vent cannot charge heat twice")
	_close(rim.blood, 96.0, "a rim hit cannot stack with ground heat")
	terrain.advance(m, 2.0)
	t.check(terrain.event.is_empty(), "the hot ground expires")

func test_lava_reserves_standing_blood_without_healing() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	var low: Fighter = m.enemies()[0].f
	var beast: Beast = m.spawn_beast({"beast": "boar", "team": Match.ENEMY_TEAM, "pos": Vector3(2, 0.1, 0)}).f
	_place(f, VENT)
	_place(low, VENT + Vector2.RIGHT)
	_place(beast, VENT + Vector2.LEFT)
	f.blood = 25.0
	low.blood = 14.5
	beast.blood = 26.0
	_warn(m)
	_land(m)
	_close(f.blood, 15.0, "the rock leaves enough blood to stand again")
	_close(low.blood, 14.5, "a fighter already below the reserve is never healed")
	_close(beast.blood, 22.0, "a beast retains its standing reserve")
	t.check(f.can_stand() and beast.can_stand(), "the impact does not cause permanent collapse")

func test_falling_column_caps_vitality_loss_near_the_floor_and_beasts_are_supported() -> void:
	var match_ := _match("campaign", "local", true, "ruined_temple")
	var terrain = match_._evolution_terrain
	var f: Fighter = match_.me.f
	var critical: Fighter = match_.enemies()[0].f
	var boar: Beast = match_.spawn_beast({"kind": "beast", "beast": "boar", "team": Match.ENEMY_TEAM, "pos": Vector3(2, 0.1, 0)}).f
	_place(f, Vector2.ZERO)
	_place(critical, Vector2(1, 0))
	f.torso.hp = 46.0
	critical.torso.hp = 3.0
	var beast_life := boar.vitality()
	match_.time = 8.0
	terrain._set_event(match_, {"kind": "fall", "phase": "active", "at": Vector2(-2, 0), "to": Vector2(4, 0), "width": 0.8, "pid": 0}, 0.48)
	terrain.advance(match_, 0.02)
	_close(f.vitality(), 0.4, "a wounded fighter still loses exactly six percentage points")
	_close(critical.vitality(), 0.01, "environmental loss stops at one percentage point")
	_close(critical.torso.hp, 3.0, "critical underlying body health is unchanged")
	_close(boar.vitality(), beast_life - 0.06, "the beast's own vitality formula receives the same debit")
	critical.torso.hp = 0.5
	_close(critical.vitality(), 0.005, "a later actual wound beneath the cap stays visible")

func test_early_entries_and_protected_fighters_cannot_take_court_damage() -> void:
	var match_ := _match()
	var f: Fighter = match_.me.f
	var terrain = match_._evolution_terrain
	_place(f, Vector2.ZERO)
	_lava(match_)
	match_.time = 4.99
	terrain.advance(match_, 0.01)
	match_.time = 5.0
	match_.coming = 1
	match_.start_coming = 1
	terrain.advance(match_, 0.01)
	match_.start_coming = 0
	match_.opening_foes = [{}]
	terrain.advance(match_, 0.01)
	match_.opening_foes.clear()
	match_.coming = 0
	var gate := Vector2(ArenaMap.half_of("lava_cave").x - 1, 0)
	_place(f, gate)
	_lava(match_, gate)
	terrain.advance(match_, 0.01)
	_close(f.blood, 100.0, "the opening grace, staged launch and gate radius are protected")
	_place(f, Vector2.ZERO)
	for state in ["down", "rising", "held"]:
		_lava(match_)
		if state == "held":
			f.grabbed_by = match_.enemies()[0].f
		else:
			f.state = state
		terrain.advance(match_, 0.01)
		f.state = "stand"
		f.grabbed_by = null
		terrain.advance(match_, 0.01)
		_close(f.blood, 100.0, "the same hazard cannot harm a formerly %s actor" % state)
	_place(f, Vector2(5.0, 0.0))
	_lava(match_)
	terrain.advance(match_, 0.1)
	_place(f, Vector2.ZERO)
	terrain.advance(match_, 0.1)
	_close(f.blood, 98.0, "a safe actor entering during the active interval is charged once")

func test_protected_ally_does_not_cancel_another_players_landing() -> void:
	var host := _match("campaign", "host")
	var f: Fighter = host.me.f
	var ally: Fighter = host.spawn_fighter({"kind": "remote", "peer": 2, "name": "Ally", "team": host.me.team,
		"loadout": {}, "pos": Vector3.ZERO}).f
	_place(f, VENT)
	_place(ally, VENT + Vector2.RIGHT)
	_warn(host)
	ally.fall(1.2)
	host.coming = 1  # a new wave is staging during the fight
	_land(host)
	_close(f.blood, 88.0, "a downed teammate does not cancel the rock for a standing fighter")
	_close(ally.blood, 100.0, "a downed teammate is protected")
	_close(ally.down_timer, 1.2, "the landing does not reset an existing knockdown")
	ally.state = "stand"
	_place(ally, VENT)
	host._evolution_terrain.advance(host, 1.0)
	_close(ally.blood, 100.0, "standing up in the same eruption is safe")

func test_lava_guest_uses_fighter_status_and_never_debits_the_plate_twice() -> void:
	var host := _match("campaign", "host")
	var guest := _match("campaign", "guest")
	var f: Fighter = host.me.f
	_place(f, VENT)
	_warn(host)
	_land(host)
	var terrain: Dictionary = bytes_to_var(var_to_bytes(host._evolution_terrain.packet()))
	t.check(not terrain.has("court_losses"), "the terrain packet carries no second vitality debit")
	guest.guest_message("mapb_all", {"map": "lava_cave", "sections": [], "terrain": terrain})
	guest.guest_spawn(host._spawn_msg(host.me))
	var puppet: Fighter = guest.entity_by_id(host.me.id).f
	_place(puppet, VENT)
	guest.time = host.time
	guest._evolution_terrain.advance(guest, 0.1)
	_close(puppet.blood, 100.0, "the guest cannot deal damage from a terrain packet")
	var rows: Array = bytes_to_var(var_to_bytes(host.snapshot()))
	for i in 2:
		guest.apply_snapshot(rows)
		guest.guest_message("mapb", terrain)
		guest._evolution_terrain.advance(guest, 0.1)
		_close(puppet.blood, 88.0, "a repeated status packet preserves the host's blood")
		t.eq(puppet.state, "down", "the guest sees the host knockdown")
		_close(puppet.court_vitality_loss, 0.0, "the guest never applies a column debit")
		_close(puppet.vitality(), f.vitality(), "host and guest show the same remaining vitality")
