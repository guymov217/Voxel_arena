extends Node
## Exercise the real settlement/save route with scripted wins. This checks progression,
## not the difficulty of the fights. Natural fights are measured by tools/campaign_agent.py.
const Menu = preload("res://scripts/ui/menu.gd")
const OWNER = "30303030303030303030303030303030"
var t

func test_every_gate_composition_fits_the_party_budget() -> void:
	Save.new_rules(true)
	var seen := {}
	for stage in range(1, 65):
		for card in GateChoice.at(stage, false):
			var bout := int(card.bout)
			var crowd: bool = card.kind == "crowd"
			for players in range(1, Net.CAMPAIGN_PLAYERS + 1):
				var roster := Data.stage(stage, players, bout, crowd)
				var first: Array = roster.rounds[0]
				var later: Array = roster.get("late", [])
				t.check(not first.is_empty() and first.size() + later.size() <= Data.PARTY_FOES_MAX, "six foes across both gates")
				t.eq(later.size(), Ladder.bout(bout).get("late", []).size(), "no extra late spawn")
				t.eq(int(roster.bout), bout, "selected encounter")
				t.eq(bool(roster.boss), GateChoice.boss_bout(bout), "boss status")
				seen[[bout, players]] = true
	t.eq(seen.size(), 64 * Net.CAMPAIGN_PLAYERS, "all encounters, all party sizes")

func test_solo_journeys_settle_once_across_restart_and_second_lap() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	for mode in ["legionary", "ironman"]:
		Save.reset()
		Save.new_rules(true)
		CampaignRun.begin(mode)
		var run := Save.evolution_run()
		var taken := []
		for stage in range(1, 65):
			var offers := GateChoice.now(false)
			var choice: Dictionary = offers[(stage * 5) % offers.size()]
			var bout := int(choice.bout)
			t.check(not taken.has(bout), "only unplayed bouts can win")
			taken.append(bout)
			var battle := Match.new()
			menu.match_ = battle
			battle.mode = "campaign"
			battle.stage = stage
			battle.lap = 1
			battle.evolution = true
			battle.evolution_bout = bout
			battle.evo_skill_run = run
			battle.evo_skill_roster = {1: OWNER}
			battle.evo_skill_participated = {OWNER: true}
			battle.result_id = "%d/1/%d/%d/0/%d" % [run, stage, bout, stage]
			battle._map_id = choice.get("arena", "")
			var roster := Data.stage(stage, 1, bout, choice.kind == "crowd")
			var result := {"won": true, "stage": stage, "bout": bout, "pay": 11,
				"boss": roster.boss, "checkpoint": roster.get("checkpoint")}
			var again := result.duplicate(true)
			menu._settle_evolution(result)
			t.check(not result.has("_save_failed"), "settled")
			var money := menu.coins()
			battle.result_saved = false
			menu._settle_evolution(again)
			t.eq(menu.coins(), money, "persistent receipt guards a second delivery")
			menu.match_ = null
			battle.free()
			Save.reset()
			Save.load_save()
			t.eq(int(Save.get_value("stage")), 1 if stage == 64 else stage + 1, "one step on disk")
			t.eq(int(Save.get_value("lap", 1)), 2 if stage == 64 else 1, "lap boundary")
			var expected: int = 1 if stage == 64 else stage - stage % 2 + 1
			if mode == "ironman" or stage == 1:
				expected = 0
			t.eq(CampaignRun.falls_back_to(), expected, "checkpoint after position %d in %s" % [stage, mode])
			t.eq(menu.evo_skill_session.profile().receipts.size(), stage / 4, "one earned choice per actual boss")
		t.eq(GateChoice.won_list(false), [], "fresh lap")
		t.eq(menu.evo_skill_session.profile().pending.size(), 16, "unselected rewards carry over")
		t.eq(CampaignRun.unbroken(), mode == "ironman", "Ironman distinction")
	menu.queue_free()
	await get_tree().process_frame

func test_midpoint_restores_purchases_and_route_once_without_a_boss_reward() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.new_rules(true)
	CampaignRun.begin("legionary")
	Save.set_value("evo_skill_owner", OWNER)
	Save.set_value("stage", 2)
	Save.set_value("coins", 20)
	GateChoice.mark_won(1, false)
	var battle := Match.new()
	menu.match_ = battle
	battle.mode = "campaign"
	battle.stage = 2
	battle.evolution = true
	battle.evolution_bout = 5
	battle.result_id = "midpoint"
	menu._settle_evolution({"won":true, "stage":2, "bout":5, "pay":10})
	t.eq(CampaignRun.falls_back_to(), 3, "a different card still saves at the next position")
	t.eq(menu.evo_skill_session.profile().pending.size(), 0, "midpoints never offer skills")
	var wallet := menu.coins() - 5
	Save.set_value("coins", wallet)
	Save.set_value("kit", {"pot":1})
	CampaignRun.walk_in(3)
	GateChoice.mark_won(3, false)
	Save.set_value("stage", 4)
	Save.set_value("coins", wallet + 30)
	Save.set_value("kit", {})
	var revision := Save.evolution_revision()
	t.eq(CampaignRun.fall_back(), 3, "lost the boss and returned to the midpoint")
	t.eq(GateChoice.won_list(false), [1, 5], "only retained cards")
	t.eq(menu.coins(), wallet, "no accumulated payout from a replay")
	t.eq(Save.get_value("kit"), {"pot":1}, "shopping at the midpoint is retained")
	t.eq(Save.get_value("evo_skill_owner"), OWNER, "owner unchanged")
	t.eq(Save.evolution_revision(), revision + 1, "new revision on rollback")
	menu.match_ = null
	battle.free()
	menu.queue_free()
	await get_tree().process_frame

const Journey = preload("res://tools/campaign_journey.gd")

func test_one_bout_snapshot_round_trip_and_scope() -> void:
	var gear := Arms.loadout(Arms.empty())
	var players := []
	for i in [2,3,4]:
		players.append({"id": i, "name": "Pilot%d" % i, "loadout": gear.duplicate(true),
			"worn":{"R":[i]}, "body":{"missing":["forearmL"]}, "kit":{"bandage":i}})
	var snapshot := {"version": Journey.SNAPSHOT_VERSION, "hz": Journey.HZ,
		"host": Save.data.duplicate(true), "attempt":11, "visit":1, "styles": Journey.STYLES,
		"trials": OS.get_environment("VA_CAMPAIGN_TRIALS"), "chapters": OS.get_environment("VA_RELIEF_CHAPTERS"),
		"off": OS.get_environment("VA_EVOLUTION_OFF"),
		"spec":{"id":"test", "players":4, "seconds":150, "policy":0, "seed":5},
		"card":{"kind":"ladder", "bout":11},
		"opts":{"mode":"campaign", "headless":true, "stage":11, "bout":11, "role":"host",
			"evolution":true, "coop":true, "peers":players, "loadout":gear,
			"mods":{"strength":1.3130434782608695}, "evo_skill_loadouts":{1:{"resolve":1}},
			"evo_skill_run":100005, "seed":5*1009+11}}
	var path := "user://journey_bout_test_%d.bin" % Time.get_ticks_usec()
	t.check(Journey.write_snapshot(path, snapshot), "write a disposable pre-fight snapshot")
	t.check(not Journey.write_snapshot(path, snapshot), "never overwrite earlier captures")
	var read := Journey.read_snapshot(path)
	t.check(read == snapshot, "integer seat keys, precision, body, wear, kit and styles survive")
	t.check(not Journey.write_snapshot(Save.path, snapshot), "the profile itself cannot be a snapshot destination")
	snapshot.opts.bout = 10
	var wrong := path + ".mismatch"
	t.check(Journey.write_snapshot(wrong, snapshot) and Journey.read_snapshot(wrong).is_empty(), "refuse a different card and bout")

func test_continuous_fresh_loss_rotates_every_profile_and_resumes() -> void:
	var prior_path := Save.path
	var j := Journey.new()
	j.continuous = true
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	for seats in [1,4]:
		var spec := {"id":"continuous-%d" % seats,"seed":5,"players":seats,"opening":150,
			"policy":0,"route":"ladder","host":false,"budget":1,"seconds":10}
		var directory := ProjectSettings.globalize_path("user://test_progress_%d" % Time.get_ticks_usec())
		j._configure(spec)
		t.eq(j._open_progress(spec,directory),"","persist the first gate before any shopping")
		var first := j.run_id
		var purse := 0
		for i in seats:
			j.activate(i)
			j.menu.add_coins(-25)
			j.menu._campaign_lost({"coop":j.party})
			purse = j.menu.coins()
			t.eq(j.menu.fell_back,0,"no checkpoint at the first gate")
		j.activate(0)
		j.serial = 1
		j.visits[1] = 1
		t.eq(j._advance({"result":"loss","back":0},1),"","settle real reset path")
		var next := j.run_id
		t.check(next != first,"a new run has a different identity")
		spec.budget = 3
		spec.seconds = 25
		j._configure(spec)
		t.eq(j._open_progress(spec,directory),"","resume settled loss after changing limits")
		t.eq([j.stage,j.serial,j.visits,j.resets,j.run_id],[1,1,{1:1},1,next],"cumulative attempt and reset counts")
		for i in seats:
			j.activate(i)
			t.eq(j.menu.coins(),purse,"no duplicate spending or retained loot")
			t.eq(Save.evolution_run(j.party),next,"guest and host share the same run")
			t.eq(int(Save.get_value("run_seed")),j.campaign_seed,"one seed for all checkpoint markers")
			if i > 0:
				CampaignRun.keep_own(5,j.campaign_seed,1)
				j.menu.add_coins(-5)
				j.menu._apply_evo_checkpoint([5,j.campaign_seed,1,1])
				t.eq(j.menu.coins(),purse,"guest checkpoint can restore after a full reset")
		j.activate(0)
		var changed := spec.duplicate(true)
		if seats == 1:
			changed.midpoint = true
			j._configure(changed)
			t.check(not j._open_progress(changed,directory).is_empty(),"the extra save trial must use a fresh campaign")
			changed.erase("midpoint")
		changed.policy = 1
		j._configure(changed)
		t.check(not j._open_progress(changed,directory).is_empty(),"never resume one policy as another")
		var file := FileAccess.open(j._state_path(1), FileAccess.WRITE)
		file.store_32(0)
		file.close()
		j._configure(spec)
		t.eq(j._open_progress(spec,directory),"","fall back from a damaged latest file")
		t.eq([j.serial, j.stage, j.run_id, j.menu.coins()],[0,1,first,150],"initial state survived")
	j.menu.queue_free()
	j.free()
	Save.path = prior_path
	Save.reset()
	await get_tree().process_frame

func test_midpoint_requires_an_isolated_continuous_solo_pilot() -> void:
	var j := Journey.new()
	var spec := {"id":"extra-save","seed":5,"players":1,"opening":150,
		"policy":0,"route":"ladder","host":false,"budget":1,"seconds":10,"midpoint":true}
	for mode in ["single", "host", "party"]:
		j.continuous = mode != "single"
		spec.host = mode == "host"
		spec.players = 2 if mode == "party" else 1
		var rejected := await j.play(spec)
		t.eq(rejected.reason, "error", "trial rejected in %s mode" % mode)
		t.eq(rejected.bouts, 0, "no match was created")
	j.menu.free()
	j.free()
