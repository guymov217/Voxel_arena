extends Node

const Formation := preload("res://scripts/game/campaign_formation.gd")
const Trials := preload("res://scripts/game/campaign_trials.gd")
var t

func _party(count: int, bout: int, flags: String, staged := false, arena := "colosseum") -> Match:
	var m := Match.new()
	add_child(m)
	m.stage_always = staged
	m.stage_in = staged
	var peers := []
	for i in range(1, count):
		peers.append({"id":i+1, "name":"Friend%d" % i})
	Trials.set_for_test(flags)
	m.setup({"mode":"campaign", "role":"host", "stage":bout, "bout":bout, "evolution":true, "coop":true, "headless":true,
		"arena":arena, "seed":7, "peers":peers, "decrees":[], "hazards":[]})
	Trials.set_for_test("")
	m.set_physics_process(false)
	return m

func test_only_real_party_copies_can_change() -> void:
	var m := Match.new()
	m.evolution = true
	m.coop = true
	m.role = "host"
	Trials.set_for_test("flank,reserve")
	for bout in range(1, 65):
		m.evolution_bout = bout
		for crowd in [true, false]:
			var base := Data.stage(bout, 1, bout, crowd)
			for count in range(1, 5):
				m.players_count = count
				m.stage_info = Data.stage(bout, count, bout, crowd)
				var first: Array = m.stage_info.rounds[0]
				var expected := ""
				if first.size() > base.rounds[0].size() and count >= 3:
					expected = "flank" if count == 3 else "reserve"
				t.eq(Formation.choice(m, 0, first), expected, "bout %d party %d crowd %s" % [bout, count, crowd])
	m.evolution_bout = 1
	m.stage_info = Data.stage(1, 4, 1)
	m.role = "guest"
	t.eq(Formation.choice(m, 0, m.stage_info.rounds[0]), "", "guest never controls formation")
	Trials.set_for_test("")
	m.free()

func test_flank_rotates_only_the_extra_and_falls_back_on_obstructions() -> void:
	var m := _party(3, 1, "flank")
	var first: Vector3 = m.enemies()[0].spec.pos
	var last: Vector3 = m.enemies()[1].spec.pos
	var origin := Vector3(-Arena.RADIUS + 1.6, 0.1, 0)
	t.check(first.is_equal_approx(Vector3(Arena.RADIUS - 1.6, 0.1, 0)), "first position intact")
	t.check(is_equal_approx(last.length(), origin.length()), "same radius")
	t.check(last.is_equal_approx(origin.rotated(Vector3.UP, deg_to_rad(-25.0))), "first flank")
	var spare := {"pos":origin, "kind":"bot"}
	Formation.flank(m, spare, [])
	t.check(spare.pos.is_equal_approx(origin.rotated(Vector3.UP, deg_to_rad(25.0))), "occupied side uses opposite flank")
	var blocked := {"pos":origin, "kind":"bot"}
	Formation.flank(m, blocked, [spare])
	t.eq(blocked.pos, origin, "blocked on both sides")
	m.queue_free()

func test_reserve_does_not_touch_the_authored_wave_or_reroll_it() -> void:
	var control := _party(4, 5, "")
	var later: Array = control.late_specs
	var seed_state := control.rng.state
	t.eq(control.enemies().size(), 3, "all arrive when disabled")
	control.queue_free()
	var m := _party(4, 5, "reserve")
	t.eq(m.enemies().size(), 2, "only the final extra waits")
	t.eq(m.late_specs, later, "late wave gear and entry position preserved")
	t.eq(m.rng.state, seed_state, "AI roll preserved")
	var warnings := []
	m.feed.connect(func(label): warnings.append(label))
	m.time = 1.999
	m._check_round(Match.TICK)
	t.check(warnings.is_empty(), "not warned before two seconds")
	for at in [2.0, 2.999]:
		m.time = at
		m._check_round(Match.TICK)
		t.eq(m.enemies().size(), 2, "full warning interval")
	t.eq(warnings.size(), 1, "one warning only")
	m.time = 3.0
	m._check_round(Match.TICK)
	m._check_round(Match.TICK)
	t.eq(m.enemies().size(), 3, "one release")
	t.eq(m.rng.state, seed_state, "no second seed draw at release")
	t.eq(m.late_at, 9.0, "normal wave deadline unchanged")
	m.time = 9.0
	m._check_round(Match.TICK)
	t.eq(m.enemies().size(), 4, "normal late foe also arrives")
	m.queue_free()

func test_early_clear_in_staged_map_keeps_reserve_and_does_not_end_bout() -> void:
	var m := _party(4, 2, "reserve", true, "temple")
	for i in 1200:
		if m.coming <= 0:
			break
		await get_tree().process_frame
	t.eq(m.enemies().size(), 2, "two staged boars in play")
	for e in m.enemies():
		e.beaten = true
	m.time = 0.5
	m._check_round(Match.TICK)
	t.check(not m.over and m._party_reserve.get("warned", false), "early warning, no victory")
	m.time = 1.499
	m._check_round(Match.TICK)
	t.eq(m.enemies().size(), 2, "not early")
	m.time = 1.5
	m._check_round(Match.TICK)
	m._check_round(Match.TICK)
	t.check(not m.over and m._party_reserve.is_empty(), "pending staged assembly prevents victory")
	for i in 1200:
		if m.coming <= 0:
			break
		await get_tree().process_frame
	t.eq(m.enemies().size(), 3, "one staged arrival")
	t.check(m.enemies()[-1].spec.pos.x > 0.0, "entry on the enemy side")
	m.queue_free()

func test_champion_opens_before_his_second_and_the_berserker() -> void:
	var m := _party(1, 38, "")
	t.eq(m.enemies().size(), 1, "solo champion opens")
	t.eq(m.enemies()[0].spec.tactical_kind, "champion", "champion first")
	t.eq(m._party_reserve.spec.tactical_kind, "executioner", "same executioner")
	t.eq(m.late_specs[0].tactical_kind, "berserker", "third man waits")
	m.time = 5.0
	m._check_round(Match.TICK)
	t.check(m._party_reserve.warned and not m.over, "gate warns before entry")
	m.time = 6.0
	m._check_round(Match.TICK)
	t.check(m.enemies().size() == 2 and m._party_reserve.is_empty(), "executioner enters")
	m.time = 20.0
	m._check_round(Match.TICK)
	t.check(not m.pace.alerted and m.late_wave.size() == 1, "no early dogpile")
	m.enemies()[0].beaten = true
	m.time += Match.TICK
	m._check_round(Match.TICK)
	t.check(m.pace.alerted and not m.over, "a free place starts the cue")
	m.time += 1.0
	m._check_round(Match.TICK)
	t.check(m.late_wave.is_empty() and m.enemies().size() == 3, "all scheduled fighters appear")
	m.free()
	var duo := _party(2, 38, "")
	t.check(not duo._party_reserve.is_empty() and duo.enemies().size() == 2, "third opponent waits")
	for e in duo.enemies():
		e.beaten = true
	duo.time = 0.5
	duo._check_round(Match.TICK)
	t.check(duo._party_reserve.get("warned", false) and not duo.over, "early clear warns the duo")
	duo.time = 1.5
	duo._check_round(Match.TICK)
	t.check(duo.enemies().size() == 3 and not duo.over and duo.late_wave.size() == 1, "no skipped enemy")
	duo.free()

func test_champion_clear_never_skips_a_reserved_fighter() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "stage":37, "bout":38, "headless":true, "evolution":true,
		"decrees":[], "hazards":[]})
	m.set_physics_process(false)
	m.enemies()[0].beaten = true
	m.time = 1.0
	m._check_round(Match.TICK)
	t.check(not m.over and m._party_reserve.warned, "reserve before clear")
	m.time = 2.0
	m._check_round(Match.TICK)
	t.eq(m.enemies().size(), 2, "accelerate after a quick clear")
	m.time += Match.TICK
	m._check_round(Match.TICK)
	t.eq(m.late_at, 12.0, "last fighter's cue follows the selected bout")
	m.free()

func test_butchers_opening_stays_together_outside_regular_solo_and_duo() -> void:
	var friend := {"id":2, "name":"Friend"}
	var third := {"id":3, "name":"Ally"}
	for opts in [{"coop":true, "role":"host", "peers":[friend,third]},
			{"coop":true, "role":"host", "peers":[friend,third,{"id":4, "name":"Fourth"}]},
			{"coop":true, "role":"host", "peers":[friend], "crowd":true},
			{"coop":true, "role":"host", "peers":[friend], "evolution":false},
			{"crowd":true}, {"evolution":false}]:
		var m := Match.new()
		add_child(m)
		opts.merge({"mode":"campaign", "stage":58, "bout":58, "headless":true, "evolution":true, "decrees":[], "hazards":[]})
		m.setup(opts)
		m.set_physics_process(false)
		t.check(m._party_reserve.is_empty() and m.enemies().size() >= 2, "no reserved executioner")
		m.free()

func test_late_squads_try_a_side_approach_on_two_regular_cards() -> void:
	CampaignRun.begin("legionary", true)
	var m := Match.new()
	m.evolution = true
	m.role = "host"
	m.coop = true
	for seats in range(1, 5):
		m._campaign_seats = seats
		m.players_count = 1
		for pos in range(1, 65):
			m.stage = pos
			m.evolution_bout = pos
			m.stage_info = Data.stage(pos, seats)
			var expect := "flank" if seats >= 3 and pos in [46,55] else ""
			t.eq(Formation.choice(m, 0, m.stage_info.rounds[0]), expect, "team %d stage %d" % [seats,pos])
	m.evolution_bout = 55
	m.stage_info = Data.stage(55, 4)
	var first: Array = m.stage_info.rounds[0]
	m.stage = 54
	t.eq(Formation.choice(m, 0, first), "flank", "follows the selected encounter")
	t.eq(Formation.choice(m, 1, first), "", "opening only")
	m.stage_info.crowd = true
	t.eq(Formation.choice(m, 0, first), "", "crowd")
	m.stage_info.crowd = false
	m._map_id = "temple"
	t.eq(Formation.choice(m, 0, first), "", "map has its own approach")
	m.free()

func test_side_approach_keeps_the_whole_gate_and_late_wave() -> void:
	CampaignRun.begin("legionary", true)
	for count in [3,4]:
		var m := _party(count, 46, "")
		var first: Array = m.stage_info.rounds[0]
		t.check(m._party_reserve.is_empty() and m.enemies().size() == first.size(), "opening intact")
		t.check(m.late_specs.size() == 2 and m.late_wave.size() == 2, "both berserkers expected")
		for i in first.size():
			var original: Vector3 = m.enemy_spec(first[i], i, first.size()).pos
			var actual: Vector3 = m.enemies()[i].spec.pos
			if i == first.size() - 1:
				t.check(actual.is_equal_approx(original.rotated(Vector3.UP, deg_to_rad(25.0))), "extra takes a flank")
			else:
				t.check(actual.is_equal_approx(original), "original line intact")
		m.free()
