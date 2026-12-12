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
			t.eq(menu.evo_skill_session.profile().receipts.size(), stage / 4, "one earned choice per actual boss")
		t.eq(GateChoice.won_list(false), [], "fresh lap")
		t.eq(menu.evo_skill_session.profile().pending.size(), 16, "unselected rewards carry over")
		t.eq(CampaignRun.unbroken(), mode == "ironman", "Ironman distinction")
	menu.queue_free()
	await get_tree().process_frame
