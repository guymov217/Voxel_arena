extends Node
## The campaign loss footer must leave a visible way out even if its practice
## lesson is stale or both replay buttons are offered.
const Lesson := preload("res://scripts/game/story_lesson.gd")
const STALE := "The arena or foe has changed. Use regular training."
const PARTY := "Practise solo from Training after leaving the party."
var t

class PracticeMenu extends "res://scripts/ui/menu.gd":
	var started := []
	func start(opts: Dictionary) -> void:
		started.append(opts)

func _menu():
	# The default headless viewport is square and can hide bottom overflow.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	viewport.disable_3d = true
	add_child(viewport)
	var menu := PracticeMenu.new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	return menu

func _exercise_loss(phase: int, notice := "") -> void:
	var menu = _menu()
	Save.new_rules(true)
	var m := Match.new()
	add_child(m)
	var stage := 4 if phase > 1 else 1
	m.setup({"mode": "campaign", "stage": stage, "bout": stage, "evolution": true, "headless": true})
	m.set_physics_process(false)
	m.result_saved = true
	m.coop = notice == PARTY
	var fact := {"phase": phase, "cause": "bleed", "delayed": true}
	m.story_lesson.save_loss(m, fact)
	var lesson := Lesson.latest().duplicate(true)
	t.check(Lesson.valid(lesson), "a fresh loss is eligible for practice")
	if notice == STALE:
		lesson.signature = "retired"
		Save.set_value(Lesson.KEY, lesson)
	var stats := {"dmg": 274, "big": 141, "hurt": 107}
	var names := ["Gladiator"]
	if m.coop:
		names.append_array(["Cassia", "Corvus", "Felix"])
		stats.merge({"kills": 1, "lifts": 1, "cut": 1, "limbs": 1})
	var report := BoutReport.build(names, {"Gladiator": stats}, {}, {"Gladiator": 68}, {}, 20.0, false)
	var old_language := Loc.code()
	var old_transport := Net.transport
	for language in Loc.LANGS:
		Loc.apply(language[0])
		var result := {"won": false, "stage": stage, "report": report, "story": fact, "_settled": ""}
		if stage > 1:
			result.checkpoint_restore = [stage, 122, 1, 1]
		menu.report_info = menu._report_data(result, m)
		var outcome := Loc.t("Back to checkpoint · bout %d") % stage if stage > 1 else Loc.t("Campaign over")
		t.eq(menu.report_info.advice, Lesson.advice(fact) + " " + outcome, "one cause and the actual outcome")
		t.eq(menu.report_info.report.story_lines.count(menu.report_info.advice), 1, "identical single account in the full report")
		menu.report_wait = true
		if notice == PARTY:
			Net.transport = "test"
		menu.show_screen("report")
		Net.transport = old_transport
		# Allow the report's deferred height measurement and the parent containers to settle.
		for i in 6:
			await get_tree().process_frame
		_check_footer(menu, notice)
	Loc.apply(old_language)
	m.free()

func _check_footer(menu, expected_notice := "") -> void:
	var viewport: Rect2 = menu.panel.get_viewport_rect()
	var go: Button
	var controls: Array[Control] = []
	var notice: Label
	for node in menu.panel.find_children("*", "Label", true, false):
		if not expected_notice.is_empty() and node.text == expected_notice:
			notice = node
			controls.append(notice)
	for button in menu.panel.find_children("*", "Button", true, false):
		if button.text.begins_with(Loc.t("Continue")):
			go = button
		controls.append(button)
	if not t.check(go != null, "the loss report offers Continue"):
		return
	t.check(viewport.encloses(menu.panel.get_global_rect()), "%s panel fits the viewport (%s)" % [Loc.code(), menu.panel.get_global_rect()])
	t.check(not go.disabled and go.size.y <= 80, "Continue stays active and button-sized")
	if not expected_notice.is_empty():
		if t.check(notice != null, "the notice explains how to practise instead"):
			var lines := notice.get_line_count()
			t.check(lines in [1, 2] and notice.get_visible_line_count() == lines, "the full notice fits in two lines")
		t.eq(controls.size(), 5, "three feedback buttons, notice and Continue")
	else:
		t.eq(controls.size(), 6, "three feedback buttons, two practice choices and Continue")
		t.check(controls.any(func(c): return c.text == Loc.t("Practise from the start")), "full practice remains available")
		t.check(controls.any(func(c): return c.text == Loc.t("Practise where you fell")), "phase practice remains available")
	for i in controls.size():
		var rect := controls[i].get_global_rect()
		t.check(controls[i].is_visible_in_tree() and rect.has_area() and viewport.encloses(rect),
			"%s visible footer item %s" % [Loc.code(), controls[i].text])
		for j in i:
			t.check(not rect.intersects(controls[j].get_global_rect()), "separate footer items")
	go.pressed.emit()
	t.check(not menu.report_wait, "Continue releases the report")

func test_stale_lesson_does_not_stretch_continue_below_the_loss_report() -> void:
	await _exercise_loss(0, STALE)

func test_both_practice_choices_and_continue_fit_the_loss_report() -> void:
	await _exercise_loss(2)

func test_full_party_report_keeps_the_solo_practice_hint_and_continue_visible() -> void:
	await _exercise_loss(2, PARTY)

func test_practice_buttons_start_at_the_advertised_part_of_the_fight() -> void:
	var menu = _menu()
	Save.new_rules(true)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 48, "bout": 48, "evolution": true, "headless": true})
	m.set_physics_process(false)
	m.story_lesson.save_loss(m, {"phase": 3, "cause": "gaze"})
	var actions := VBoxContainer.new()
	add_child(actions)
	menu._practice_controls(actions, true)
	for b in actions.find_children("*", "Button", true, false):
		b.pressed.emit()
	t.eq(menu.started.map(func(o): return o.story_phase), [1, 3], "both real handlers, no phase number in either label")
	t.check(menu.started.all(func(o): return o.story_practice and o.role == "local"), "practice stays solo")
	var old_result := {"stage": 1, "won": false, "report": {}, "story": {"cause": "ko"}}
	menu.fell_back = 13
	var old := menu._report_data(old_result, m) as Dictionary
	t.eq(old.advice, Loc.t("A head injury ended your fight."), "an old result does not borrow a checkpoint")
	old_result.checkpoint_restore = [66, 122, 1, 1]
	t.eq(menu._report_data(old_result, m).advice, old.advice, "an invalid checkpoint is omitted")
	m.free()
