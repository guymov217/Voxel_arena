extends Node

var t

## Walk actual menus and their nested controls, including hidden tabs.
func test_menu_actions_use_labels_and_native_selection() -> void:
	var menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	for route in ["main", "gladiator", "training", "training_armour", "training_designs", "fights", "mp", "options", "controls", "credits"]:
		menu.show_screen(route)
		await get_tree().process_frame
		var controls: Array = menu.panel.find_children("*", "Button", true, false)
		t.check(not controls.is_empty(), "found controls for " + route)
		for b: Button in controls:
			t.check(b.icon == null, "%s action has no pictogram: %s" % [route, b.name])
			for state in ["focus", "hover", "pressed", "hover_pressed"]:
				var st := b.get_theme_stylebox(state) as StyleBoxFlat
				if st:
					for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
						t.check(st.get_expand_margin(side) <= 0, "%s %s %s border stays inside button" % [route, b.name, state])
			if b is OptionButton:
				for i in b.item_count:
					t.check(b.get_item_icon(i) == null, "%s option %s" % [route, b.get_item_text(i)])
		for e: LineEdit in menu.panel.find_children("*", "LineEdit", true, false):
			# PopupMenu creates a native filter field inside its own Window.
			if e.get_viewport() != menu.get_viewport():
				continue
			t.check(e.right_icon == null, "%s field %s" % [route, e.name])
	menu.queue_free()
	await get_tree().process_frame

func test_campaign_choice_exposes_both_named_rulesets() -> void:
	var rules := preload("res://scripts/ui/menu_page.gd").campaign_rules()
	t.eq(rules.item_count, 2, "same two rules available")
	for i in rules.item_count:
		t.check(not rules.get_item_text(i).is_empty() and rules.get_item_icon(i) == null, "rule explained by name")
		rules.select(i)
		t.eq(rules.selected, i, "selection order preserved")
	rules.free()

func test_ctrl_shortcuts_do_not_lower_or_strafe_the_forge_camera() -> void:
	var node := Control.new()
	add_child(node)
	var k := InputEventKey.new()
	for code in [KEY_Z, KEY_Y, KEY_A]:
		k.keycode = KEY_CTRL
		k.pressed = true
		FlyCam.observe(node, k)
		t.check(FlyCam._shortcut_pending(node, 0.02, true), "camera waits for the command")
		k.keycode = code
		k.ctrl_pressed = true
		FlyCam.observe(node, k)
		k.pressed = false
		FlyCam.observe(node, k)
		for i in 20:
			t.check(FlyCam._shortcut_pending(node, 0.02, true), "no drift until Ctrl is released")
		k.keycode = KEY_CTRL
		k.ctrl_pressed = false
		FlyCam.observe(node, k)
		t.check(not FlyCam._shortcut_pending(node, 0.01, false), "release restores movement")
	k.keycode = KEY_CTRL
	k.pressed = true
	FlyCam.observe(node, k)
	for i in 10:
		FlyCam._shortcut_pending(node, 0.02, true)
	t.check(not FlyCam._shortcut_pending(node, 0.02, true), "holding Ctrl alone still moves")
	k.keycode = KEY_Z
	k.ctrl_pressed = true
	FlyCam.observe(node, k)
	t.check(not FlyCam._shortcut_pending(node, 0.01, false), "missed release on focus loss is recovered")
	node.free()

func test_escape_follows_the_same_route_as_back() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1067, 600)
	view.disable_3d = true
	add_child(view)
	var menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	view.add_child(menu)
	await get_tree().process_frame
	menu.fight_pick = "ffa"
	menu.kit_for = "endless"
	menu.endless_back = "fight_setup"
	for pair in [["campaign_mode", "main"], ["mp", "main"], ["fights", "main"], ["ff_setup", "fights"], ["endless", "fight_setup"], ["fight_setup", "fights"]]:
		menu.show_screen(pair[0])
		for i in 4:
			await get_tree().process_frame
		var back := menu.panel.find_child("PageBack", true, false) as Button
		t.check(back != null and back.is_visible_in_tree() and not back.text.is_empty(), "visible way back from %s" % pair[0])
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = true
		view.push_input(key, true)
		key.pressed = false
		view.push_input(key, true)
		await get_tree().process_frame
		t.eq(menu.screen, pair[1], "Esc from %s" % pair[0])
	view.queue_free()
	await get_tree().process_frame

func test_full_width_button_feedback_stays_inside_its_row() -> void:
	UIStyle.hook(get_tree())
	var row := Control.new()
	row.size = Vector2(700, 52)
	row.theme = UIStyle.theme()
	add_child(row)
	var b := UIStyle.button("Continue", func(): pass)
	row.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.mouse_entered.emit()
	for i in 24:
		await get_tree().process_frame
	t.check(row.get_global_rect().encloses(b.get_global_rect()), "hover keeps a full width row inside its bounds")
	b.pressed.emit()
	for i in 30:
		await get_tree().process_frame
		t.check(row.get_global_rect().grow(0.1).encloses(b.get_global_rect()), "press and release stay inside the row")
	t.check(b.scale.is_equal_approx(Vector2.ONE), "release restores the full button")
	for kind in ["Button", "CheckButton", "CheckBox", "MenuButton", "OptionButton"]:
		var focus := row.theme.get_stylebox("focus", kind) as StyleBoxFlat
		for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			t.eq(focus.get_expand_margin(side), 0.0, "%s focus stays inside the frame" % kind)
	row.free()

func test_standard_navigation_survives_resize_and_long_profile_names() -> void:
	var view := SubViewport.new()
	view.disable_3d = true
	add_child(view)
	Save.data.name = "Cassius Maximus Valerius Severus"
	Save.data.coins = 999999
	Save.data.stage = 13
	var menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	view.add_child(menu)
	var banner := menu.panel.find_child("ArenaStandard", true, false) as Control
	var buttons := banner.find_children("*", "Button", false, false)
	var destinations := ["Campaign", "Arena", "Multiplayer", "Training", "Forge", "Gladiator", "Settings", "Credits", "Quit"]
	t.eq(buttons.size(), destinations.size(), "all home actions on the standard")
	for i in buttons.size():
		var b := buttons[i] as Button
		t.eq(str(b.name), "Home" + destinations[i], "home action order")
		t.eq(b.get_node(b.focus_next), buttons[(i + 1) % buttons.size()], "Tab follows the standard")
		t.eq(b.get_node(b.focus_previous), buttons[i - 1], "Shift + Tab reverses it")
	var training := banner.get_node("HomeTraining") as Button
	training.grab_focus()
	for dims in [Vector2i(1000, 562), Vector2i(1600, 900), Vector2i(1280, 1024), Vector2i(2560, 1080)]:
		view.size = dims
		for i in 4:
			await get_tree().process_frame
		var screen := view.get_visible_rect().grow(1.0)
		t.eq(view.gui_get_focus_owner(), training, "keyboard selection survives resize")
		var boxes: Array[Rect2] = []
		for child: Control in banner.get_children():
			var box := child.get_global_rect()
			t.check(screen.encloses(box), "%s visible at %s" % [child.name, dims])
			for other in boxes:
				t.check(not other.grow(-0.01).intersects(box), "%s %s vs %s at %s" % [child.name, box, other, dims])
			boxes.append(box)
	training.pressed.emit()
	t.eq(menu.screen, "training", "native callback still opens training")
	t.eq(menu.shade.modulate.a, 1.0, "normal contrast restored on the next screen")
