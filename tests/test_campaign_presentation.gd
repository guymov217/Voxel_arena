extends Node
## Real menu controls in compact viewports. No campaign world or network needed.
const Menu := preload("res://scripts/ui/menu.gd")
const Lesson := preload("res://scripts/ui/evolution_yard_lesson.gd")
var t

func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	add_child(view)
	return view

func _settle() -> void:
	for i in 10:
		await get_tree().process_frame

func test_gate_allocates_its_layout_only_when_shown() -> void:
	var portrait := GateScreen.new()
	t.check(portrait.sheet == null, "standalone previews allocate no orphan layout")
	portrait.free()
	var view := _view(Vector2i(1067, 600))
	var gate := GateScreen.open(view, GateChoice.offers(4, 7, []), 4, 1, {"previews": false})
	var sheet := gate.sheet
	t.check(sheet.get_parent() == gate, "the displayed gate owns its layout")
	gate.free()
	t.check(not is_instance_valid(sheet), "closing the gate frees the layout immediately")

func test_focus_shows_one_midpoint_on_the_compact_gate() -> void:
	Save.new_rules(true)
	CampaignRun.begin("legionary")
	var view := _view(Vector2i(1067, 600))
	var bounds := Rect2(Vector2.ZERO, view.size)
	var gate := GateScreen.open(view, GateChoice.offers(2, 7, [1]), 2, 1, {"previews": false})
	for i in gate.cards.size():
		gate._focus(i, false)
		await _settle()
		var notices := gate.find_children("NextCheckpoint", "", true, false).filter(func(c): return c.is_visible_in_tree())
		t.eq(notices.size(), 1, "one visible save notice at a time")
		if not notices.is_empty():
			t.eq(notices[0].get_child(-1).text, Loc.t("Next checkpoint · bout %d") % 3, "position matters regardless of the card")
			t.check(bounds.encloses(notices[0].get_global_rect()), "checkpoint stays on screen")
			t.check(not notices[0].get_global_rect().intersects(gate.cards[i].go.get_global_rect()), "checkpoint clears the action")
	gate.free()

func test_compact_gate_has_a_reachable_action_and_honest_checkpoint() -> void:
	var view := _view(Vector2i(1067, 600))
	var bounds := Rect2(Vector2.ZERO, view.size)
	for mode in ["legionary", "ironman"]:
		CampaignRun.begin(mode)
		var gate := GateScreen.open(view, GateChoice.offers(4, 7, []), 4, 1, {"previews": false})
		await _settle()
		var notice := gate.find_child("NextCheckpoint", true, false)
		t.check((notice != null) == (mode == "legionary"), "only a legionary can earn a checkpoint")
		if notice:
			t.eq(notice.get_child(-1).text, Loc.t("Next checkpoint · bout %d") % int(Data.stage(4).checkpoint), "actual checkpoint")
		var scene: Control = gate.cards[0].svc
		var action: Button = gate.cards[0].go
		t.check(action.icon == null and not gate.find_child("GateBack", true, false).text.contains("◀"), "gate actions are text labels")
		t.check(bounds.encloses(action.get_global_rect()) and bounds.encloses(scene.get_global_rect()), "both sides fit")
		t.check(action.get_global_rect().end.x < scene.get_global_rect().position.x, "the campaign standard keeps the action to the left of the boss")
		gate.free()
	var gate := GateScreen.open(view, GateChoice.offers(3, 7, []), 3, 3, {"previews":false, "party":true, "host":false})
	gate.set_votes([["Livia"], ["Cassia", "Calpurnia"], []], 1)
	await _settle()
	var leader: Control = gate.find_child("PartyLeader", true, false)
	t.check(leader != null and gate.cards[1].chips.is_ancestor_of(leader), "majority badge is on the right card")
	gate.set_votes([["Livia", "Cassia"], [], ["Calpurnia"]], 0)
	t.eq(gate.find_children("PartyLeader", "", true, false).size(), 1, "new votes leave no stale leader")
	gate._press(2)
	await _settle()
	t.check(not gate.done and gate.mine == 2, "the guest can vote independently of the majority")
	for card in gate.cards:
		t.check(bounds.encloses(card.go.get_global_rect()), "each party button fits in the compact gate")
	t.check(bounds.encloses(gate.find_child("GateBack", true, false).get_global_rect()), "the exit stays reachable")

func test_settlement_precedes_stats_and_rating_can_change_during_review() -> void:
	var view := _view(Vector2i(1067, 600))
	var menu := Menu.new()
	menu.backdrop_off = true
	view.add_child(menu)
	var rep := BoutReport.build(["Aurelia", "Titus"], {"Titus":{"dmg":149, "kills":3}}, {}, {}, {"each":145}, 30.0, true)
	menu.report_info = {"title":"Victory", "stage":8, "balance":360, "rep_gain":8, "fb_id":777, "report":rep}
	menu.report_wait = true
	menu.show_screen("report")
	await _settle()
	var amount: Control = menu.find_child("PurseAward", true, false)
	var balance: Control = menu.find_child("Settlement", true, false)
	var stats: Control = menu.find_child("Performance", true, false)
	t.check(amount.get_index() < balance.get_index() and balance.get_index() < stats.get_index(), "money first")
	var hard: Button = menu.find_child("Verdict2", true, false)
	var fit: Button = menu.find_child("Verdict1", true, false)
	hard.pressed.emit()
	menu.find_child("FullReport", true, false).pressed.emit()
	await _settle()
	t.check(hard.button_pressed and not fit.button_pressed, "opening details preserves the rating")
	var award := menu.find_child("Award_dmg", true, false)
	t.eq(award.find_child("Contribution", true, false).text, "149", "award includes the leader's score")
	t.check(award.find_children("*", "TextureRect", true, false).is_empty(), "awards use the name and score")
	t.check(award.find_children("*", "Label", true, false).any(func(l): return l.text == "Titus"), "the award names the correct player")
	var table: GridContainer = menu.find_child("TeamComparison", true, false)
	var awards: Control = menu.find_child("TeamAwards", true, false)
	t.check(absf(table.get_global_rect().get_center().x - awards.get_global_rect().get_center().x) <= 1, "the comparison table aligns with the awards")
	fit.pressed.emit()
	menu.find_child("CloseReport", true, false).pressed.emit()
	await _settle()
	t.check(not hard.button_pressed and fit.button_pressed and menu.report_wait, "one revised verdict and no automatic exit")
	var ratings: Array = Save.get_value("bout_feedback", [])
	t.eq(ratings.size(), 1, "changing a rating replaces the previous vote")
	t.eq(BoutFeedback.verdict_of(ratings, 777), 0, "the new vote is saved")
	for control in [hard, fit, menu.find_child("ContinueReport", true, false)]:
		t.check(view.get_visible_rect().encloses(control.get_global_rect()), "summary actions on screen")

func test_lesson_and_ending_show_progress_and_finish_once() -> void:
	var view := _view(Vector2i(960, 540))
	var yard := Match.new()
	yard.mode = "yard"
	var closed := []
	var lesson := Lesson.new(yard, func(): closed.append(true))
	view.add_child(lesson)
	lesson.size = Vector2(525, 410)
	var button: Button = lesson.find_child("NextLesson", true, false)
	for step in Lesson.STEPS.size():
		await _settle()
		t.eq(lesson.find_child("LessonStep", true, false).text, "%d / 3" % (step + 1), "lesson progress")
		t.check(button.icon == null and lesson.find_children("*", "TextureRect", true, false).is_empty(), "each lesson has a diagram and text controls")
		t.check(view.get_visible_rect().encloses(button.get_global_rect()), "next action fits")
		button.pressed.emit()
	await _settle()
	t.eq(closed.size(), 1, "lesson closes once")
	yard.free()
	var ending := EndingScene.new()
	view.add_child(ending)
	ending.set_process(false)
	ending._build_layer()
	var shots := ["THE DRAGON IS SLAIN", "THE EMPEROR RISES", "THE RUDIS", "RUDIS! RUDIS!"]
	for shot in 4:
		ending._caption(shot, shots[shot], "The wooden sword: you are free." if shot < 3 else "")
		await _settle()
		t.eq(ending.title.text, Loc.t(shots[shot]), "each shot has its own translated title")
		t.check(view.get_visible_rect().encloses(ending.title.get_global_rect()), "title visible")
		t.eq(ending.sub.visible, shot < 3, "no empty subtitle at the finale")
	var done := []
	ending.done.connect(func(): done.append(true))
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	ending._unhandled_input(press)
	t.check(done.is_empty(), "ignore a carried-over button on entry")
	ending.t = 1.0
	ending._unhandled_input(press)
	ending._unhandled_input(press)
	t.eq(done.size(), 1, "pad skip fires once")
