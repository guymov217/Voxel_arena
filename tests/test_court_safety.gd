extends Node

const Geometry = preload("res://scripts/game/evolution_arenas.gd")
var t

func _match(mode := "campaign", role := "local", evolution := true, arena := "lava_cave") -> Match:
	var match_ := Match.new()
	add_child(match_)
	match_.setup({"mode": mode, "role": role, "evolution": evolution, "arena": arena, "headless": true,
		"stage": 1, "bout": 1, "training": {"enemy": "none"}, "decrees": [], "hazards": []})
	match_.set_physics_process(false)
	return match_

func _place(fighter: Fighter, at: Vector2) -> void:
	fighter.teleport(Vector3(at.x, 0.0, at.y))
	fighter.on_ground = true

func _lava(match_: Match, at: Vector2 = Vector2.ZERO) -> void:
	match_._evolution_terrain._set_event(match_, {"kind": "lava", "phase": "active", "at": at}, 2.0)

func _close(a: float, b: float, question: String) -> void:
	t.check(is_equal_approx(a, b), "%s (%f vs %f)" % [question, a, b])

func test_lava_earns_a_single_six_point_debit_without_making_a_wound() -> void:
	var match_ := _match()
	var f: Fighter = match_.me.f
	var terrain = match_._evolution_terrain
	_place(f, Geometry.LAVA_VENTS[0])
	var initial := f.vitality()
	var condition := f.status()
	var parts := f.parts.map(func(p): return [p.bleed, p.severed, p.hanging])
	match_.time = 12.0
	terrain.advance(match_, 0.0)
	t.eq(terrain.event.phase, "warn", "the first vent gives its full warning")
	_close(f.vitality(), initial, "warning is safe")
	match_.time = 14.0
	terrain.advance(match_, 2.0)
	_close(f.vitality(), initial - 0.06, "first contact with the rock or heat loses exactly six percentage points")
	_close(f.court_vitality_loss, 0.06, "the debit is bout-local")
	_place(f, Vector2.ZERO)
	terrain.advance(match_, 0.1)
	_place(f, Geometry.LAVA_VENTS[0])
	terrain.advance(match_, 0.1)
	_close(f.vitality(), initial - 0.06, "re-entering the same hot area cannot stack another hit")
	t.eq(f.status(), condition, "blood, stamina, body life and knockdown state stay the same")
	t.eq(f.parts.map(func(p): return [p.bleed, p.severed, p.hanging]), parts, "no bleeding, separation or body damage")

func test_falling_cover_caps_vitality_loss_near_the_floor_and_beasts_are_supported() -> void:
	var match_ := _match("campaign", "local", true, "twilight_forest")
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
	terrain.advance(match_, 0.01)
	match_.coming = 0
	var gate := Vector2(ArenaMap.half_of("lava_cave").x - 1, 0)
	_place(f, gate)
	_lava(match_, gate)
	terrain.advance(match_, 0.01)
	_close(f.court_vitality_loss, 0.0, "the opening grace, staged launch and gate radius are protected")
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
		_close(f.court_vitality_loss, 0.0, "the same hazard cannot harm a formerly %s actor" % state)
	_place(f, Vector2(5.0, 0.0))
	_lava(match_)
	terrain.advance(match_, 0.1)
	_place(f, Vector2.ZERO)
	terrain.advance(match_, 0.1)
	_close(f.court_vitality_loss, 0.06, "a safe actor entering during the active interval is charged once")

func test_guest_rejoins_with_exact_absolute_debit_and_other_rules_keep_the_fallback() -> void:
	var host := _match()
	var remote := _match("campaign", "guest")
	var f: Fighter = host.me.f
	_place(f, Vector2.ZERO)
	host.time = 8.0
	_lava(host)
	host._evolution_terrain.advance(host, 0.1)
	var snapshot: Dictionary = bytes_to_var(var_to_bytes(host._evolution_terrain.packet()))
	remote.guest_message("mapb_all", {"map": "lava_cave", "sections": [], "terrain": snapshot})
	var arrival = remote.spawn_fighter({"id": host.me.id, "kind": "local", "name": "Guest", "pos": Vector3.ZERO,
		"team": 0, "loadout": {"main": "gladius"}})
	remote._evolution_terrain.advance(remote, 0.1)
	remote.guest_message("mapb", snapshot)
	remote._evolution_terrain.advance(remote, 0.1)
	_close(arrival.f.vitality(), f.vitality(), "a staged rejoin receives the exact debit and duplicates do not stack")
	_close(arrival.f.court_vitality_loss, 0.06, "guest never samples damage from its own hazards")
	for mode in ["campaign", "training"]:
		var classic := _match(mode, "local", false)
		_place(classic.me.f, Vector2.ZERO)
		classic.time = 8.0
		_lava(classic)
		classic._evolution_terrain.advance(classic, 0.1)
		_close(classic.me.f.court_vitality_loss, 0.0, "the %s fallback leaves vitality alone" % mode)
