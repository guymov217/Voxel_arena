extends Node
## A saved defeat can add a notice or two rematch actions above the arena picker.
const Lesson := preload("res://scripts/game/story_lesson.gd")
const RETIRED := "The arena or foe has changed. Use regular training."
var t

func _check_layout(panel: Control, state: String) -> void:
	var context := "%s %s" % [Loc.code(), state]
	var screen := panel.get_viewport_rect()
	t.check(screen.encloses(panel.get_global_rect()), "%s panel fits (%s)" % [context, panel.get_global_rect()])
	var titles := ["Tutorial", "Start training", "Back"]
	if state == "valid":
		titles.append((Loc.t("Last defeat · bout %d") % 48) + Loc.t(" · solo practice of group bout"))
		titles.append(Loc.t("Practise where you fell"))
	var buttons := {}
	for button in panel.find_children("*", "Button", true, false):
		buttons[button.text] = button
	var bounds: Array[Rect2] = []
	for title in titles:
		var action: Button = buttons.get(title)
		if not t.check(action != null, "%s has %s" % [context, title]):
			continue
		var box := action.get_global_rect()
		t.check(action.is_visible_in_tree() and not action.disabled and box.has_area() and screen.encloses(box),
			"%s can reach %s at %s" % [context, title, box])
		t.check(box.size.y < 100, "%s keeps %s compact (height %s)" % [context, title, box.size.y])
		for other in bounds:
			t.check(not box.intersects(other), "%s actions do not overlap" % context)
		bounds.append(box)
	for key in ["TrainingEquipment", "TrainingOptions", "Pick_enemy", "Pick_difficulty"]:
		var control := panel.find_child(key, true, false) as Button
		var box := control.get_global_rect()
		t.check(control.is_visible_in_tree() and not control.disabled and box.has_area() and screen.encloses(box),
			"%s can reach %s at %s" % [context, key, box])
		for other in bounds:
			t.check(not box.intersects(other), "%s controls do not overlap" % context)
		bounds.append(box)
	var warning: Label
	for label in panel.find_children("*", "Label", true, false):
		if label.text == RETIRED:
			warning = label
			break
	t.eq(warning != null, state == "retired", context + " shows the warning only for a retired lesson")
	if warning != null:
		var lines := warning.get_line_count()
		t.check(warning.is_visible_in_tree() and lines >= 1 and lines <= 2 and warning.get_visible_line_count() == lines,
			"%s shows the full warning in at most two lines (%d)" % [context, lines])
		for box in bounds:
			t.check(not box.intersects(warning.get_global_rect()), "%s warning clears the controls" % context)

func test_training_header_fits_with_and_without_a_saved_defeat() -> void:
	# Headless Godot otherwise defaults to a square viewport, hiding vertical overflow.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	viewport.disable_3d = true
	add_child(viewport)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	await get_tree().process_frame
	var record := {"version": Lesson.VERSION, "stage": 48, "bout": 48, "lap": 1,
		"arena": ArenaMap.COLOSSEUM, "signature": Lesson.signature(ArenaMap.COLOSSEUM, 48),
		"actor": Marshalls.variant_to_base64({"loadout": {}}, false), "phase": 3, "party": true, "gaze": true}
	var lessons := {"ordinary": {}, "retired": {"version": -1}, "valid": record}
	var previous := Loc.code()
	for language in Loc.LANGS:
		Loc.apply(language[0])
		for state in lessons:
			Save.data[Lesson.KEY] = lessons[state]
			menu.show_screen("training")
			for frame in 4:
				await get_tree().process_frame
			_check_layout(menu.panel, state)
			if state == "ordinary":
				await _check_panels(menu.panel)
	Loc.apply(previous)

func _check_panels(panel: Control) -> void:
	var screen := panel.get_viewport_rect()
	for id in ["options", "equipment"]:
		panel.find_child("Training" + id.capitalize(), true, false).pressed.emit()
		for frame in 3:
			await get_tree().process_frame
		var page := panel.find_child("Panel_" + id, true, false) as PanelContainer
		var box := page.get_global_rect()
		t.check(page.is_visible_in_tree() and box.has_area() and screen.encloses(box),
			"%s fits %s at %s" % [Loc.code(), id, box])
		for b: Button in page.find_children("*", "Button", true, false):
			var rect := b.get_global_rect()
			t.check(rect.position.x >= box.position.x and rect.end.x <= box.end.x, "%s %s controls fit" % [Loc.code(), id])
		page.find_child("Close_" + id, true, false).pressed.emit()
		t.check(not page.is_visible_in_tree(), "%s closes" % id)
