extends Node

const Skills = preload("res://scripts/game/evolution_skills.gd")
const Story = preload("res://scripts/game/campaign_story.gd")
var t

func _menu():
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	return menu

func _saved_report(menu, stage: int, won: bool) -> Dictionary:
	var match_ := Match.new()
	match_.stage = stage
	match_.evolution = true
	var report := BoutReport.build(["Gladiator"], {}, {}, {}, {}, 8.0, won)
	var saved: Dictionary = menu._report_data({"stage": stage, "won": won, "report": report}, match_)
	match_.free()
	return saved

func _press_continue(menu) -> void:
	for button in menu.panel.find_children("*", "Button", true, false):
		if button.text == Loc.t("Continue") + "  (Space)":
			button.pressed.emit()
			return
	t.check(false, "the recovered report offers Continue")

func test_interrupted_ironman_report_resumes_into_original_scroll() -> void:
	var menu = _menu()
	Save.new_rules(true)
	CampaignRun.begin("ironman")
	menu.scroll_due = true
	menu.run_shown = {"bouts": 3}
	var saved := _saved_report(menu, 4, false)
	Save.set_value("evo_unread", saved)
	Save.reset()
	Save.load_save()
	menu.run_shown = {}
	menu.scroll_due = false
	menu._resume_campaign_report()
	t.eq(menu.screen, "report", "Continue reopens the saved report without a live match")
	t.eq(menu.report_info.after, "scroll", "Ironman continuation is saved with the report")
	_press_continue(menu)
	await get_tree().process_frame
	t.eq(menu.screen, "scroll", "Continue shows the fallen run instead of silently entering the yard")
	t.eq(int(menu.run_shown.get("bouts", 0)), 3, "scroll survives closing the game")
	t.check(Save.get_value("evo_unread") == null, "read report is acknowledged")

func test_demo_report_recovers_end_screen_and_lists_both_earned_boss_rights() -> void:
	var menu = _menu()
	Edition.forced = true
	Save.new_rules(true)
	CampaignRun.begin("legionary")
	var run := Save.evolution_run()
	var player := "30303030303030303030303030303030"
	var skills := Skills.award({}, run, 1, 4, "cyclops", player)
	var first: Dictionary = skills.pending[0]
	skills = Skills.choose(skills, run, first.id, first.offer[0])
	Save.set_value("evo_skills", Skills.award(skills, run, 1, 8, "lion", player))
	var saved := _saved_report(menu, 8, true)
	t.eq(saved.after, "demo_end", "the demo stops after the second boss")
	Save.set_value("evo_unread", saved)
	menu._resume_campaign_report()
	_press_continue(menu)
	await get_tree().process_frame
	t.eq(menu.screen, "demo_end", "resume reaches the ordinary demo ending")
	var labels: Array = menu.panel.find_children("*", "Label", true, false)
	for boss in [4, 8]:
		var title := Loc.t("Boss reward · %s") % Story.boss_title(boss)
		t.check(labels.any(func(label): return label.text == title), "demo shows the earned right for bout %d" % boss)
	t.eq(Skills.state(Save.get_value("evo_skills"), run).pending.size(), 1, "display leaves the pending choice intact")
	Edition.forced = null

func test_finale_report_resumes_the_reward_instead_of_starting_the_next_lap() -> void:
	var menu = _menu()
	Save.new_rules(true)
	CampaignRun.begin("legionary")
	Save.set_value("lap", 2)
	Save.set_value("evo_unread", _saved_report(menu, Ladder.BOUTS.size(), true))
	menu._resume_campaign_report()
	_press_continue(menu)
	await get_tree().process_frame
	t.eq(menu.screen, "campaign_end", "the Rudis screen still opens after recovery")
	t.eq(Save.get_value("freed"), true, "the existing permanent ending reward is granted")
	t.eq(Save.get_value("lap"), 2, "the recovered report does not settle the result again")

func test_solo_evolution_permanent_gift_is_durable_before_the_ceremony() -> void:
	for evolution in [false, true]:
		Save.reset()
		Save.new_rules(evolution)
		CampaignRun.begin("legionary")
		var menu = _menu()
		var bout := Match.new()
		add_child(bout)
		bout.stage = Ladder.BOUTS.size()
		bout.evolution = evolution
		bout.result_id = "finale"
		menu.match_ = bout
		var result := {"stage": bout.stage, "bout": bout.stage, "won": true, "pay": 50}
		if evolution:
			menu._settle_evolution(result)
			t.eq(Save._read(Save.path).get("freed"), true, "the settled finale has already recorded the permanent gift on disk")
		else:
			menu._apply_inventory_and_progress(result, bout, "campaign")
			t.check(not Save.get_value("freed", false), "the original rules still grant the permanent gift at the ceremony")
		var coins_before: int = menu.coins()
		menu.show_screen("campaign_end")
		menu.show_screen("campaign_end")
		var copies := (menu.arms().rack as Array).filter(func(item): return item.get("name") == "Rudis")
		t.eq(copies.size(), 1, "the player receives exactly one Rudis")
		t.eq(menu.coins(), coins_before, "showing the award never pays for the bout again")
		menu.match_ = null
		menu.queue_free()
		bout.queue_free()
		await get_tree().process_frame
