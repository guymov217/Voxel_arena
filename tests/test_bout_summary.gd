extends Node
## The campaign summary reads the local row, keeps all other players and
## rewards one click away, and leaves the existing action bar in place.

var t

func _menu(size: Vector2i):
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.disable_3d = true
	add_child(viewport)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	return menu

func _settle() -> void:
	for i in 7:
		await get_tree().process_frame

func test_party_details_keep_the_local_summary_and_actions() -> void:
	var menu = _menu(Vector2i(1600, 900))
	Save.set_value("name", "Livia")
	var party := ["Marcus", "Livia", "Brutus", "Aelia", "Titus", "Valeria", "Gaius", "Nero"]
	var rep := BoutReport.build(party, {"Livia":{"dmg":274, "hurt":107, "kills":4}}, {"Livia":true}, {"Livia":68}, {"each":148, "crowd":28}, 20.0, true)
	menu.report_info = {"title":"Stage 3 cleared", "report":rep, "stage":3, "fb_id":4919}
	menu.report_wait = true
	menu.show_screen("report")
	await _settle()
	var open: LinkButton = menu.find_child("FullReport", true, false)
	var close: LinkButton = menu.find_child("CloseReport", true, false)
	var go: Button = menu.find_child("ContinueReport", true, false)
	var rating: Button = menu.find_child("Verdict1", true, false)
	var overview: ScrollContainer = menu.find_child("ReportOverview", true, false)
	for key in ["dmg", "hurt", "fav"]:
		var label: Label = overview.find_child("Stat_" + key, true, false)
		t.eq(label.text, str(rep.rows[1][key]), "the second player's own " + key)
	t.check(open.is_visible_in_tree() and not close.is_visible_in_tree(), "open on the short account")
	t.check(overview.get_global_rect().encloses(open.get_global_rect()), "full report reachable without scrolling")
	var rect := go.get_global_rect()
	rating.pressed.emit()
	open.pressed.emit()
	await _settle()
	var details: ReportScreen = menu.find_child("ReportDetails", true, false)
	t.check(details.is_visible_in_tree() and not overview.is_visible_in_tree(), "open the breakdown")
	t.eq(details.report.rows, rep.rows, "every party member is kept")
	t.eq(details.report.purse, rep.purse, "the complete purse is kept")
	t.check(menu.report_wait and go.get_global_rect() == rect and rating.button_pressed, "opening the report does not continue or reset feedback")
	close.pressed.emit()
	await _settle()
	t.check(menu.report_wait and overview.is_visible_in_tree() and not details.is_visible_in_tree(), "return to the same summary")
	open.pressed.emit()
	t.eq(menu.find_children("ReportDetails", "", true, false).size(), 1, "reuse the report")
	go.pressed.emit()
	t.check(not menu.report_wait, "Continue works from the breakdown")

func test_old_unread_loss_keeps_its_advice_at_large_ui_scale() -> void:
	var menu = _menu(Vector2i(1066, 600))
	var rep := BoutReport.build(["Livia"], {}, {}, {}, {}, 20.0, false)
	rep.story_lines = ["You bled out after the last blow. Make space to stop the bleeding.", "Rudiarius", "Balance 25"]
	menu.report_info = {"title":"You fall", "report":rep}
	menu.show_screen("report")
	await _settle()
	var overview: ScrollContainer = menu.find_child("ReportOverview", true, false)
	var labels := overview.find_children("*", "Label", true, false).map(func(l): return l.text)
	t.check(labels.has("You bled out after the last blow.") and labels.has("Make space to stop the bleeding."), "old receipts keep cause and advice")
	var view: Rect2 = menu.panel.get_viewport_rect()
	for button in menu.panel.find_children("*", "Button", true, false):
		t.check(view.encloses(button.get_global_rect()), "large UI keeps " + button.text + " visible")

func test_resizing_a_loss_keeps_the_report_open_and_continue_visible() -> void:
	var menu = _menu(Vector2i(1600, 900))
	var vp := menu.get_viewport() as SubViewport
	Save.set_value(preload("res://scripts/game/story_lesson.gd").KEY, {"signature":"retired"})
	var rep := BoutReport.build(["Livia"], {}, {}, {}, {}, 20.0, false)
	menu.report_info = {"title":"You fall", "practice":true, "report":rep, "fb_id":55}
	menu.report_wait = true
	menu.show_screen("report")
	await _settle()
	var rating := menu.find_child("Verdict1", true, false) as Button
	var go := menu.find_child("ContinueReport", true, false) as Button
	var book := menu.find_child("FullReport", true, false) as LinkButton
	rating.pressed.emit()
	book.pressed.emit()
	await _settle()
	var details := menu.find_child("ReportDetails", true, false) as ReportScreen
	for size in [Vector2i(1066, 600), Vector2i(1600, 900)]:
		vp.size = size
		await _settle()
		var canvas := go.get_viewport_rect().grow(1)
		for action in [rating, go, details]:
			t.check(action.is_visible_in_tree() and canvas.encloses(action.get_global_rect()), "%s fits at %s" % [action.name, size])
		t.check(rating.button_pressed and menu.report_wait, "no lost feedback or dismissed report")
		t.check(not rating.get_global_rect().intersects(go.get_global_rect()), "feedback clears Continue")
	go.pressed.emit()
	t.check(not menu.report_wait, "the same Continue still works")
