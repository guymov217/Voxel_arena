extends Node
## Real key events exercise the visible sheets, the original OptionButton
## item model, and the conflict swap used to rebind movement.
const Menu = preload("res://scripts/ui/menu.gd")
var t

func _settle() -> void:
	for i in 6:
		await get_tree().process_frame

func _tap(view: Viewport, code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	view.push_input(key, true)
	key.pressed = false
	view.push_input(key, true)
	await _settle()

func _find(menu: Menu, key: String) -> Control:
	for c in menu.panel.find_children("*", "Control", true, false):
		if c.get_meta("key", "") == key and c.is_visible_in_tree():
			return c
	return null

func test_settings_and_their_nested_lists_fit_and_keep_the_original_model() -> void:
	var previous := Loc.code()
	var saved := StationKit.keys_on
	var vp := SubViewport.new()
	vp.disable_3d = true
	add_child(vp)
	var menu := Menu.new()
	menu.backdrop_off = true
	vp.add_child(menu)
	for size in [Vector2i(1066, 600), Vector2i(1600, 900)]:
		vp.size = size
		Loc.apply("de" if size.x < 1500 else "en")
		for tab in Menu.OPTION_TABS:
			menu.options_tab = tab[0]
			menu.show_screen("options")
			await _settle()
			var screen := menu.panel.get_viewport_rect().grow(1.0)
			t.check(screen.encloses(menu.panel.get_global_rect()), "%s settings fit %s" % [tab[0], size])
			var sheet := menu.settings_sheet
			for key in sheet.options:
				var pick: OptionButton = sheet.options[key]
				var original := pick.selected
				pick.grab_focus()
				await _settle()
				t.check(screen.encloses(pick.get_global_rect()), key + " is on screen")
				await _tap(vp, KEY_ENTER)
				if not t.check(is_instance_valid(sheet.picker), key + " opens its own list"):
					pick.get_popup().hide()
					continue
				t.check(not pick.get_popup().visible, key + " has only one visible list")
				var choices := sheet.picker.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("choice"))
				t.eq(choices.size(), pick.item_count, key + " keeps all options")
				t.check(screen.encloses(menu.panel.get_global_rect()), key + " list fits")
				choices.back().grab_focus()
				await _settle()
				t.check(screen.encloses(choices.back().get_global_rect()), key + " scrolls to last option")
				await _tap(vp, KEY_ESCAPE)
				t.check(sheet.picker == null and pick.has_focus(), key + " returns to original control")
				t.eq(pick.selected, original, key + " cancel keeps value")
		menu.show_screen("controls")
		await _settle()
		t.check(menu.panel.get_viewport_rect().grow(1).encloses(menu.panel.get_global_rect()), "binding sheet fits")
		for action in Data.controls.actions:
			t.check(_find(menu, "binding:" + action.id) != null, "can rebind " + action.id)
		var pad := _find(menu, "tab:Pad")
		pad.grab_focus()
		await _tap(vp, KEY_ENTER)
		t.check(menu.panel.find_child("KeyScroll", true, false).scroll_vertical > 0, "pad guide scrolls into view")
	StationKit.keys_on = saved
	Loc.apply(previous)
	vp.queue_free()
	await _settle()

# A control can fit the page and still cut off the caption inside its own frame.
func _check_caption(b: Button) -> void:
	var space := b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
	if b is OptionButton:
		space -= b.get_theme_icon("arrow").get_width() + b.get_theme_constant("h_separation")
	var px := b.get_theme_font_size("font_size")
	var width := b.get_theme_font("font").get_string_size(Loc.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	t.check(width <= space, "full caption fits %s in %s" % [b.text, Loc.code()])

func test_compact_translated_settings_and_appearance_tabs() -> void:
	var previous := Loc.code()
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = Vector2i(1066, 600)
	add_child(vp)
	var menu := Menu.new()
	menu.backdrop_off = true
	vp.add_child(menu)
	for lang in ["ru", "pl", "uk"]:
		Loc.apply(lang)
		menu.show_screen("options")
		var stance: OptionButton = menu.settings_sheet.options["Fighting stance"]
		stance.select(0)
		await _settle()
		_check_caption(stance)
		for size in [Vector2i(1000, 562), Vector2i(1066, 600), Vector2i(1270, 730)]:
			vp.size = size
			menu.show_screen("gladiator")
			await _settle()
			var portrait = menu.panel.find_child("PortraitEditor", true, false)
			for tab: Button in portrait.buttons:
				_check_caption(tab)
			portrait.buttons.back().pressed.emit()
			await _settle()
			_check_caption(portrait.buttons.back())
		vp.size = Vector2i(1066, 600)
	Loc.apply(previous)
	vp.queue_free()
	await _settle()

func test_apply_and_swap_by_keyboard() -> void:
	var keys := StationKit.keys_on
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	menu._set_opt("gore", "full")
	menu._set_opt("bindings", {})
	menu.show_screen("options")
	await _settle()
	var vp := menu.get_viewport()
	var gore: OptionButton = menu.settings_sheet.options.Gore
	gore.grab_focus()
	await _tap(vp, KEY_ENTER)
	if t.check(menu.settings_sheet.picker != null, "Gore opens"):
		await _tap(vp, KEY_DOWN)
		await _tap(vp, KEY_ENTER)
		t.eq(Save.get_value("settings", {}).gore, "reduced", "selection saved")
		t.eq(gore.selected, 1, "value shown on return")
	menu.show_screen("controls")
	await _settle()
	_find(menu, "binding:forward").grab_focus()
	await _tap(vp, KEY_ENTER)
	t.eq(menu.rebinding, "forward", "listening")
	await _tap(vp, KEY_S)
	t.eq(menu.bindings().get("forward"), "KeyS", "key changed")
	t.eq(menu.bindings().get("back"), "KeyW", "conflicting key swapped")
	StationKit.keys_on = keys
	menu.queue_free()
	await _settle()
