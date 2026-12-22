extends Node
## Exercise the host's real attack selection, warning and contact code in
## isolation. No simulated victories, extra damage or changes to the solver.

const Trials := preload("res://scripts/game/campaign_trials.gd")
const DT := 1.0 / 120.0
var t

func _ring() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "headless": true, "seed": 5,
		"training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": []})
	m.mode = "campaign"
	m.evolution = true
	return m

func _beast(m: Match, species: String) -> Beast:
	Trials.set_for_test("bosses")
	var b: Beast = m.spawn_beast(m.enemy_spec({"beast": species, "boss": true}, 0, 1)).f
	Trials.set_for_test("")
	b.target = m.me.f
	return b

func _hunt(b: Beast, direction := Vector3.FORWARD) -> Vector3:
	return b._hunt(DT, b.target, direction, 2.0 * b.S, 1.0, false, b.legs.size(), true, 1.0, 1.0, 100.0)

func test_trial_only_changes_an_authoritative_campaign_boss() -> void:
	var m := _ring()
	m.mode = "training"
	t.check(not _beast(m, "lion").campaign_boss_trial, "training retains its normal opponents")
	m.mode = "campaign"
	t.check(_beast(m, "lion").campaign_boss_trial, "an opted-in campaign boss uses the trial")
	t.check(not m.spawn_beast(m.enemy_spec({"beast": "lion", "boss": true}, 0, 1)).f.campaign_boss_trial, "default flag is off")
	m.free()

func test_elephant_crushes_by_load_then_overlap_then_slot() -> void:
	var m := _ring()
	var b := _beast(m, "elephant")
	var a: Fighter = m.me.f
	var other: Fighter = m.spawn_fighter(m.enemy_spec({"e": "giant"}, 0, 1)).f
	var hits := []
	m.combat.hit.connect(func(h):
		if h.get("trample", false):
			hits.append(h.char))
	var row := {
		a.get_instance_id(): [m.combat.time, b.torso, a.torso, 1.0, 1.0],
		other.get_instance_id(): [m.combat.time, b.torso, other.torso, 3.0, 3.0],
	}
	m.combat.touches[b.get_instance_id()] = row
	a.torso.global_position = b.torso.global_transform * Vector3(0, -0.3, 0)
	other.torso.global_position = b.torso.global_transform * Vector3(0.2, -0.3, 0)
	b._trample(DT, Vector3.FORWARD * 3)
	t.eq(hits, [other], "the heavier contact gets the crush, even if it comes last")
	t.check(a.state == "down" and other.state == "down", "both contacts still topple")
	m.combat.fighters.reverse()
	b._trample(0.39, Vector3.FORWARD * 3)
	t.eq(hits.size(), 1, "no second crush before the 0.4 s cooldown")
	b._trample(0.02, Vector3.FORWARD * 3)
	t.eq(hits, [other, other], "same target with reversed order")
	row[a.get_instance_id()][3] = 3.0
	b._trample(0.41, Vector3.FORWARD * 3)
	t.eq(hits.back(), a, "deeper overlap breaks a force tie")
	other.torso.global_position = a.torso.global_position
	b._trample(0.41, Vector3.FORWARD * 3)
	t.eq(hits.back(), a, "equal overlap selects the earlier stable player slot")
	m.free()

func test_polyphemus_only_begins_a_legal_blow() -> void:
	var m := _ring()
	Trials.set_for_test("bosses")
	var e: Dictionary = m.spawn_fighter(m.enemy_spec({"e": "giant", "boss": true}, 0, 1))
	Trials.set_for_test("")
	var bot: Bot = e.bot
	var f: Fighter = e.f
	var man: Fighter = m.me.f
	bot._boss_missed()
	t.eq(f.boss_open_t, 1.6, "a missed swing leaves another 150 ms to counter")
	f.boss_step(1.61, false)
	man.state = "rising"
	bot.think = 0.0
	bot._colossus(DT, man, man.torso.global_position, 0.3 * f.S, {})
	t.eq(bot.cmove, "", "no new stomp during recovery")
	man.state = "stand"
	bot.boulder_t = 0.0
	var inp := {}
	bot._colossus(1.5, man, man.torso.global_position, 8.0, inp)
	t.eq(inp.get("ability", {}).get("type"), "boulder", "the boulder still releases")
	f.boss_step(1.1, false)
	t.check(is_equal_approx(f.boss_open_t, 0.15), "a missed rock also grants an extra 150 ms")
	f.boss_step(0.16, false)
	bot.boulder_t = 0.0
	bot._colossus(1.5, man, man.torso.global_position, 8.0, inp)
	f.boss_contact += 1
	f.boss_step(1.1, false)
	t.eq(f.boss_open_t, 0.0, "hitting the player retains the original throw recovery")
	m.free()

func test_griffin_missed_gust_leaves_an_opening_then_commits_to_one_line() -> void:
	var m := _ring()
	var b := _beast(m, "griffin")
	var e: Dictionary = m.entity_of(b)
	var eye := Gaze.eye_of(b)
	m.me.f.torso.global_position = eye[0] + eye[1] * 3.0
	m.gaze.update(0.0)
	m.gaze.states[e.id].t = 0.0
	m.gaze.update(DT)
	m.me.f.teleport(Vector3(12.0, 0.0, 0.0))
	m.gaze.update(1.26)
	t.check(b.boss_open_t > 0.0 and b.ai.has("gust_dive"), "escaping the cone keeps the original opening")
	b.boss_step(b.boss_open_t + DT, false)
	_hunt(b)
	b._boss_mode_warning(Vector3.FORWARD)
	t.eq(b.boss_warn_kind, "dive", "a second warning precedes the new dive")
	t.eq(b.boss_warn_t, 0.8, "full extra warning")
	t.eq(_hunt(b, Vector3.RIGHT), Vector3.ZERO, "no dive during the tell")
	b.ai.swoop_wind = 0.0
	t.check(_hunt(b, Vector3.RIGHT).normalized().is_equal_approx(Vector3.FORWARD), "sidestepping cannot redirect the dive")
	m.free()

func test_dragon_sweep_has_a_fixed_exit_and_a_real_opening() -> void:
	var m := _ring()
	var b := _beast(m, "dragon")
	b.ai.mode = "backstep"
	b.ai.breath_cool = 0.0
	var mark: Vector3 = b.target.torso.global_position
	_hunt(b)
	b._boss_mode_warning(Vector3.FORWARD)
	t.eq(b.boss_warn_t, 0.9, "full warning before the lateral breath")
	var start: Vector3 = b._breath_mark_now()
	t.check(start.distance_to(mark) > 0.1, "the head starts to one side")
	b.target.teleport(Vector3(12, 0, 0))
	b.ai.t = 0.0
	_hunt(b, Vector3.RIGHT)
	t.eq(m.streams.size(), 1, "one ordinary stream of physical fire")
	if not m.streams.is_empty():
		var st: Dictionary = m.streams[0]
		t.check(st.prey == null and st.mark.is_equal_approx(start), "fire cannot follow the dodging player")
		t.check(st.has("sweep_end") and (st.sweep_end as Vector3).is_equal_approx(2.0 * mark - start), "the far endpoint was set before the dodge")
		st.wait = 1.3
		m._update_streams(0.45)
		t.check((b.breath_mark as Vector3).is_equal_approx(mark), "the jaws sweep across the original mark")
	b.boss_contact += 1
	b._boss_attack_tick(4.0)
	t.check(b.boss_open_t >= 1.0 and not b.ai.has("sweep_mark"), "the neck remains exposed even after a hit")
	m.free()

func test_severing_a_dragon_wing_interrupts_only_the_sweep() -> void:
	var m := _ring()
	var b := _beast(m, "dragon")
	b.ai.breath_cool = 0.0
	t.check(b._prepare_sweep(m.me.f, Vector3.FORWARD), "healthy dragon has a sweep")
	b._boss_mode_warning(Vector3.FORWARD)
	b.wings[0].severed = true
	b._campaign_injury_step(DT)
	t.check(not b.boss_attack_live() and not b.ai.has("sweep_mark"), "the announced wing-assisted turn is cancelled")
	t.check(b.can_breathe() and not b._prepare_sweep(m.me.f, Vector3.FORWARD), "ordinary fire is still available")
	m.free()

func test_party_blood_scales_only_late_real_host_bosses() -> void:
	var m := _ring()
	m.coop = true
	m.role = "host"
	m.players_count = 4
	m.stage = 16
	t.eq(m._party_boss_flow(), 1.0, "leave the two introductory chapters alone")
	m.stage = 28
	var mid := m._party_boss_flow()
	m.stage = 40
	var four := m._party_boss_flow()
	t.check(1.0 > mid and mid > four and is_equal_approx(four, 1.0 / sqrt(2.05)), "gradual party bonus")
	m.stage = 64
	t.eq(m._party_boss_flow(), four, "no runaway scaling")
	m.players_count = 2
	t.check(is_equal_approx(m._party_boss_flow(), 1.0 / sqrt(1.35)), "smaller party")
	m.players_count = 1
	t.eq(m._party_boss_flow(), 1.0, "lone host")
	m.players_count = 3
	m.role = "guest"
	t.eq(m._party_boss_flow(), 1.0, "guest uses host snapshots")
	m.role = "host"
	m.mode = "training"
	t.eq(m._party_boss_flow(), 1.0, "practice")
	m.mode = "campaign"
	m.evolution = false
	t.eq(m._party_boss_flow(), 1.0, "classic")
	m.evolution = true
	m.role = "local"
	m.free()

func test_party_flow_only_scales_drain_and_preserves_talos_weakness() -> void:
	var m := _ring()
	m.stage = 40
	m.coop = true
	m.players_count = 3
	m.role = "host"
	var giant: Fighter = m.spawn_fighter(m.enemy_spec({"e":"titan", "boss":true}, 0, 1)).f
	var beast: Fighter = m.spawn_beast(m.enemy_spec({"beast":"lion", "boss":true}, 0, 1)).f
	var ordinary: Fighter = m.spawn_fighter(m.enemy_spec({"e":"murmillo"}, 0, 1)).f
	m.role = "local"
	t.eq(ordinary.party_boss_flow, 1.0, "ordinary enemy")
	t.eq(m.me.f.party_boss_flow, 1.0, "player")
	for foe in [giant, beast]:
		var mods: Dictionary = foe.mods.duplicate(true)
		var scaled: float = foe.blood_lost(12.0, DT)
		t.check(is_equal_approx(foe.party_boss_flow, 1.0 / sqrt(1.7)), "registration uses three seats")
		foe.party_boss_flow = 1.0
		t.check(is_equal_approx(scaled * sqrt(1.7), foe.blood_lost(12.0, DT)), "proportional drain")
		t.eq(foe.mods, mods, "no changes to armour, toughness or clotting")
	giant.party_boss_flow = 0.7
	giant.plug_out = true
	var open := giant.blood_lost(12.0, DT)
	giant.party_boss_flow = 1.0
	t.eq(giant.blood_lost(12.0, DT), open, "a pulled plug still drains at full speed")
	m.free()

func test_party_flow_uses_roster_when_boss_was_ordered() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "headless":true, "evolution":true, "stage":40, "bout":40,
		"decrees":[], "hazards":[], "coop":true, "role":"host", "peers":[{"id":2, "name":"Guest"}]})
	m.set_physics_process(false)
	var factor := 1.0 / sqrt(1.35)
	t.check(is_equal_approx(m.enemies()[0].f.party_boss_flow, factor), "boss registered for two")
	# A departure during construction updates the live roster before _register.
	m.players_count = 1
	t.check(is_equal_approx(m._party_boss_flow(), factor), "use same roster as toughness")
	m.role = "guest"
	t.eq(m._party_boss_flow(), 1.0, "the guest never rescales a snapshot")
	m.free()

func _finale(m: Match, seats := 1) -> Dictionary:
	m.stage = 64
	m.coop = seats > 1
	m.role = "host" if m.coop else "local"
	m._campaign_seats = seats
	CampaignRun.begin("legionary", m.coop)
	return m.spawn_beast(m.enemy_spec({"beast":"dragon", "boss":true}, 0, 1))

func test_finale_belongs_only_to_an_authoritative_first_legionary_lap() -> void:
	var m := _ring()
	t.check(not m.first_legionary_lap(), "Ironman")
	var b: Beast = _finale(m, 4).f
	t.eq(b.finale_seats, 4, "original roster")
	m.lap = 2
	t.check(not m.first_legionary_lap(), "other laps")
	m.lap = 1
	m.role = "guest"
	t.check(not m.first_legionary_lap(), "guest")
	m.role = "host"
	m.attract = true
	t.check(not m.first_legionary_lap(), "menu")
	m.attract = false
	m.story_practice = true
	t.check(not m.first_legionary_lap(), "practice")
	m.story_practice = false
	m.evo_off = PackedStringArray(["ai"])
	t.check(not m.first_legionary_lap(), "AI switch")
	m.evo_off = PackedStringArray()
	m.evolution = false
	t.check(not m.first_legionary_lap(), "classic rules")
	m.evolution = true
	m.mode = "training"
	t.check(not m.first_legionary_lap(), "training")
	m.free()

func test_first_phase_keeps_the_original_breath() -> void:
	var m := _ring()
	var b: Beast = _finale(m).f
	b.target = m.me.f
	b.ai.mode = "fly"
	b.flying = true
	b.ai.fly_t = 4.0
	b.ai.last_fire = true
	b.ai.t = 0.0
	b.ai.breath_cool = 0.0
	_hunt(b)
	t.eq(b.ai.swoop_kind, "fire", "no forced dive at full vitality")
	t.check(not b.ai.has("dive_dir"), "no extra thrust")
	m.free()

func test_final_dragon_dive_commits_at_the_warning() -> void:
	var m := _ring()
	var b: Beast = _finale(m).f
	b.boss_phase = 2
	b.target = m.me.f
	b.ai.mode = "fly"
	b.flying = true
	b.ai.fly_t = 4.0
	b.ai.last_fire = true
	b.ai.t = 0.0
	b.ai.breath_cool = 0.0
	_hunt(b)
	b._boss_mode_warning(Vector3.FORWARD)
	t.check(b.boss_warn_kind == "dive" and b.boss_warn_t >= 0.8, "a clearly announced dive follows fire")
	t.eq(_hunt(b, Vector3.RIGHT), Vector3.ZERO, "no strike movement during warning")
	b.ai.swoop_wind = 0.0
	t.check(_hunt(b, Vector3.RIGHT).normalized().is_equal_approx(Vector3.FORWARD), "does not home on a sidestep")
	b._boss_attack_tick(4.0)
	t.check(b.boss_open_t > 1.0 and not b.ai.has("dive_dir"), "missed dive exposes the dragon")
	m.free()

func test_airborne_dive_really_moves_along_the_announced_line() -> void:
	var m := _ring()
	var b: Beast = _finale(m).f
	b.boss_phase = 2
	b.teleport(Vector3(0, 0, -6))
	m.me.f.teleport(Vector3(0, 0, 7))
	var lift := Vector3.UP * (2.4 * b.S - b.torso.global_position.y)
	for part in b.parts:
		part.global_position += lift
	b.flying = true
	b.ai.mode = "fly"
	b.ai.alt = 2.4 * b.S
	b.ai.t = 0.0
	b.ai.fly_t = 5.0
	b.ai.last_fire = true
	b.ai.breath_cool = 0.0
	for frame in 12:
		await get_tree().physics_frame
		if b.boss_warn_kind == "dive":
			break
	t.eq(b.boss_warn_kind, "dive", "match announces dive")
	m.me.f.teleport(Vector3(10.0, 0.0, -5.0))
	var start := b.torso.global_position
	for frame in 80:
		await get_tree().physics_frame
	var warned := b.torso.global_position
	t.check(absf(warned.z - start.z) < 0.7, "no drive during the tell")
	for frame in 100:
		await get_tree().physics_frame
	var travel := b.torso.global_position - warned
	t.check(travel.z > 1.0 and travel.z > absf(travel.x), "physical movement after the tell %s" % travel)
	m.free()

func test_rear_threat_respects_cover_and_an_injured_dragon_can_still_breathe() -> void:
	var m := _ring()
	var dragon: Dictionary = _finale(m, 3)
	var b: Beast = dragon.f
	b.teleport(Vector3.ZERO)
	m.me.f.teleport(Vector3(0, 0, 2))
	var spec: Dictionary = m.me.spec.duplicate(true)
	spec.erase("id")
	spec.pos = Vector3(0, 0, 10)
	var rear: Dictionary = m.spawn_fighter(spec)
	rear.f.teleport(spec.pos)
	b.ai.mode = "stalk"
	b.ai.breath_cool = 0.0
	t.eq(m.nearest_enemy(dragon, true).id, m.me.id, "starts with closest")
	b._boss_begin("bite", 0.6, 0.6)
	b._boss_attack_tick(1.3)
	t.eq(m.nearest_enemy(dragon, true).id, m.me.id, "no new mark during opening")
	b.boss_open_t = 0.0
	b.boss_warn_t = 0.0
	t.eq(m.nearest_enemy(dragon, true).id, rear.id, "exposed second rank")
	m._map_obs = [{"min":Vector2(-2, 6), "max":Vector2(2, 7)}]
	t.eq(m.nearest_enemy(dragon, true).id, m.me.id, "cover hides the second rank")
	m._map_obs.clear()
	b.target = rear.f
	b.ai.check_line = false
	b.campaign_injury = true
	b._campaign_weak_legs = true
	b.ai.fly_cool = 0.0
	_hunt(b)
	b._boss_mode_warning(Vector3.FORWARD)
	t.check(not b.flying and b.boss_warn_kind == "breath" and b.boss_warn_t >= 0.9, "bad leg prevents takeoff, intact jaws can still breathe")
	t.eq(_hunt(b, Vector3.RIGHT), Vector3.ZERO, "planted during the warning")
	b.by_name.neck.severed = true
	b._campaign_injury_step(DT)
	t.check(not b.boss_attack_live() and not b.ai.has("sweep_mark"), "a severed neck still cancels the breath")
	m.free()

func test_beast_taunt_expires_and_respects_smoke_and_disconnect() -> void:
	var m := _ring()
	var e := _finale(m, 3)
	e.f.teleport(Vector3.ZERO)
	m.me.f.teleport(Vector3(0,0,10))
	t.check(m.social.taunt(m.me), "real taunt")
	t.eq(e.taunt_t, 5.0, "normal duration")
	m.throwables.zones.append({"type":"smoke", "p":m.me.f.torso.global_position, "r":2.0, "t":2.0})
	t.check(m.nearest_enemy(e, true) == null, "smoke hides even a taunting player")
	m.throwables.zones.clear()
	t.eq(m.nearest_enemy(e, true).id, m.me.id, "visible again")
	e.taunt_t = 1.5 * DT
	for frame in 4:
		await get_tree().physics_frame
	t.check(not e.has("taunted_by") and not e.has("taunt_t"), "the match expires the lock")
	var freed := Fighter.new()
	e.taunted_by = {"f":freed}
	e.taunt_t = 3.0
	freed.free()
	t.check(m.social.target_for(e, []) == null, "disconnect is safe")
	Social.tick_taunt(e, DT)
	t.check(not e.has("taunted_by"), "released stale reference")
	m.free()

func test_committed_dive_cannot_redirect_its_bite() -> void:
	var m := _ring()
	var b: Beast = _finale(m, 3).f
	b.teleport(Vector3.ZERO)
	b.ai.dive_dir = Vector3.FORWARD
	m.me.f.teleport(Vector3.FORWARD * 5.0)
	t.check(b._dive_can_land(m.me.f), "on the announced line")
	m.me.f.teleport(Vector3.RIGHT * 5.0)
	t.check(not b._dive_can_land(m.me.f), "sidestep clears the bite")
	m.me.f.teleport(Vector3.BACK * 2.0)
	t.check(not b._dive_can_land(m.me.f), "passed the target")
	m.free()
