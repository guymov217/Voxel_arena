extends Node
## The actual trophy station, including its keyboard exit and the menu's paddings.
var t
const Wall = preload("res://scripts/ui/story_wall.gd")
const Skills = preload("res://scripts/game/evolution_skills.gd")

static func fill_wall() -> void:
	var trophies := {}
	for i in 16:
		trophies[str((i + 1) * 4)] = {"count": 100 + i, "lap": 100 + i}
	Save.set_value("rep", 2100)
	Save.set_value("personal_story", {"nickname": "Wall of the arena", "trophies": trophies})
	Save.set_value("story", {"name": "Aurelius Severus Maximus", "kind": "recruit", "slot": 1, "stage": 1, "invited": false})

func _settle() -> void:
	for i in 20:
		await get_tree().process_frame

func _menu():
	var menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	var yard := Match.new()
	yard.set_physics_process(false)
	yard.mode = "yard"
	add_child(yard)
	menu.match_ = yard
	return menu

func test_all_boss_names_fit_at_small_and_large_sizes() -> void:
	fill_wall()
	var menu = _menu()
	var window := get_tree().root
	var original := window.content_scale_size
	var language := Loc.code()
	var aspect := window.content_scale_aspect
	# Headless windows are square. Keep the requested aspect and actual height.
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var sizes := {"en": Vector2i(1600, 900), "ru": Vector2i(960, 540), "pt_BR": Vector2i(680, 383)}
	for locale in Loc.LANGS:
		Loc.apply(locale[0])
		var size: Vector2i = sizes.get(locale[0], Vector2i(1067, 600))
		window.content_scale_size = size
		menu.show_screen("trophies")
		await _settle()
		var panel: Control = menu.panel
		var viewport := panel.get_viewport_rect()
		var grid := panel.find_child("TrophyGrid", true, false) as GridContainer
		var scroll := panel.find_child("WallScroll", true, false) as ScrollContainer
		t.check(viewport.grow(1).encloses(panel.get_global_rect()), "%s panel within %s" % [locale[0], size])
		t.eq(grid.get_child_count(), 16, "all bosses have a place")
		t.eq(grid.columns, 1 if size.x < 700 else 2, "one column when narrow, two otherwise")
		for line in scroll.find_children("*", "Control", true, false):
			if line is Label or line is Button:
				var rect := (line as Control).get_global_rect()
				t.check(rect.position.x >= scroll.global_position.x and rect.end.x <= scroll.get_global_rect().end.x, "inside station width: " + line.text)
				if line is Label:
					t.check(line.get_visible_line_count() >= line.get_line_count(), "enough height for " + line.text)
		for tile in grid.get_children():
			var label := tile.find_child("Boss", true, false) as Label
			var badge := tile.find_child("Wins", true, false) as Label
			t.check(label.size.x >= 150, "full-width boss name in " + tile.name)
			t.check(label.get_line_count() <= 3, "no single-letter columns")
			t.check(label.get_global_rect().end.x < badge.get_global_rect().position.x, "separate badge")
			t.check(tile.get_global_rect().encloses(badge.get_global_rect()), "badge lies within the row")
		t.check(not scroll.get_h_scroll_bar().visible, "no horizontal scrolling")
		if size.y <= 540:
			t.check(scroll.get_v_scroll_bar().visible, "short view can scroll")
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await _settle()
		t.check(scroll.get_global_rect().grow(1).encloses(grid.get_child(15).get_global_rect()), "bottom trophy reachable")
	window.content_scale_size = original
	window.content_scale_aspect = aspect
	Loc.apply(language)
	menu.match_ = null

func test_live_resize_and_long_names_wrap_without_moving_the_badge() -> void:
	fill_wall()
	var menu = _menu()
	var window := get_tree().root
	var original := window.content_scale_size
	menu.show_screen("trophies")
	await _settle()
	var grid := menu.panel.find_child("TrophyGrid", true, false) as GridContainer
	var label := grid.get_child(0).find_child("Boss", true, false) as Label
	var badge := grid.get_child(0).find_child("Wins", true, false) as Label
	label.text = "Aurelius".repeat(15)
	window.content_scale_size = Vector2i(640, 400)
	await _settle()
	t.eq(grid.columns, 1, "existing grid adapts during resize")
	t.check(label.get_line_count() > 1 and label.get_line_count() == label.get_visible_line_count(), "unbroken long name reflows")
	t.eq(badge.text, "×100", "count intact")
	t.check(label.get_global_rect().end.x < badge.get_global_rect().position.x, "badge remains separate")
	t.check(grid.get_child(2).global_position.y >= label.get_global_rect().end.y, "next row stays clear")
	window.content_scale_size = Vector2i(1600, 900)
	await _settle()
	t.eq(grid.columns, 2, "existing grid expands again")
	window.content_scale_size = original
	menu.match_ = null

func _press(menu, title: String) -> void:
	for button in menu.panel.find_children("*", "Button", true, false):
		if button.text == title:
			button.pressed.emit()
			return
	t.check(false, "missing button " + title)

func test_nickname_and_invitation_controls_still_work() -> void:
	var menu = _menu()
	menu.show_screen("trophies")
	await _settle()
	t.eq(menu.panel.find_children("Boss", "Label", true, false).size(), 16, "empty wall still lists each boss")
	t.eq(menu.panel.find_children("Wins", "Label", true, false).size(), 0, "no badges before a win")
	fill_wall()
	menu.show_screen("trophies")
	await _settle()
	_press(menu, "Hide nickname")
	await _settle()
	t.check(Save.get_value("personal_story").hidden, "hidden")
	_press(menu, "Show nickname")
	await _settle()
	t.check(not Save.get_value("personal_story").hidden, "visible")
	_press(menu, "Invite a rematch")
	await _settle()
	t.check(Save.get_value("story").invited, "invitation accepted")
	fill_wall()
	menu.show_screen("trophies")
	await _settle()
	_press(menu, "Part ways")
	await _settle()
	t.eq(Save.get_value("story"), null, "invitation declined")
	menu.match_ = null

func test_saved_boss_finishes_change_emblems_without_changing_the_layout() -> void:
	Save.new_rules(true)
	fill_wall()
	var run := Save.evolution_run()
	var player := "30303030303030303030303030303030"
	var early := Skills.receipt_key(run, 2, 4, player)
	var later := Skills.receipt_key(run, 10, 4, player)
	var other := Skills.receipt_key(run, 3, 8, player)
	var finishes := {later: "silver", early: "bronze", other: "gold"}
	var kept := Skills.state({}, run)
	kept.receipts = {early: true, later: true, other: true}
	kept.trophies = finishes
	Save.set_value("evo_skills", kept)
	t.eq(Wall.latest_finishes(finishes), {4: "silver", 8: "gold"}, "most recently earned finish per boss, independent of dictionary order")
	var menu = _menu()
	menu.show_screen("trophies")
	await _settle()
	var grid := menu.panel.find_child("TrophyGrid", true, false) as GridContainer
	var first := grid.get_child(0) as Control
	var icon = first.get_child(0).get_child(0)
	t.eq(icon.tones, Wall.FINISH_TONES.silver, "the real trophy emblem is silver")
	t.eq(first.tooltip_text, Loc.t("Silver trophy finish"), "a localized name accompanies the color")
	t.eq(first.find_child("Wins", true, false).text, "×100", "the cosmetic never changes the win count")
	t.eq(grid.get_child_count(), 16, "the wall retains one cell per boss")
	menu.match_ = null
