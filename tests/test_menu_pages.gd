extends Node
## Secondary screens share a panel with full-screen pages. Test real routes,
## large text, keyboard access and translated labels without a live arena.

const Menu = preload("res://scripts/ui/menu.gd")
var t

func _settle() -> void:
	for i in 5:
		await get_tree().process_frame

func _menu(size: Vector2i) -> Menu:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	add_child(vp)
	var menu := Menu.new()
	menu.backdrop_off = true
	vp.add_child(menu)
	return menu

func test_navigation_resets_margins_and_keeps_controls_reachable() -> void:
	var previous := Loc.code()
	for size in [Vector2i(1600, 900), Vector2i(1000, 562)]:
		var menu := _menu(size)
		for lang in ["en", "de", "ru"]:
			Loc.apply(lang)
			for page in ["main", "campaign_mode", "mp", "fights", "options", "controls", "credits", "gladiator", "training", "options"]:
				menu.show_screen(page)
				await _settle()
				var panel := menu.panel
				var canvas := panel.get_viewport_rect()
				var where := "%s %s %s" % [size, lang, page]
				t.check(canvas.grow(1.0).encloses(panel.get_global_rect()), "%s fits (%s)" % [where, panel.get_global_rect()])
				t.eq(panel._framed, page not in Menu.OPEN_SCREENS, "%s resets frame" % where)
				t.eq(panel._portrait, page == "gladiator", "%s resets portrait heading" % where)
				if page in Menu.OPEN_SCREENS:
					t.check(panel.get_global_rect().is_equal_approx(canvas), "%s fills canvas" % where)
				for button: Button in panel.find_children("*", "Button", true, false):
					if not button.is_visible_in_tree():
						continue
					var rect := button.get_global_rect()
					var parent := button.get_parent()
					var scrolled := false
					while parent != panel:
						if parent is ScrollContainer:
							scrolled = true
							t.check(parent.follow_focus, "%s scroll follows focus for %s" % [where, button.text])
							break
						parent = parent.get_parent()
					if not scrolled:
						t.check(canvas.grow(2.0).encloses(rect), "%s shows %s at %s" % [where, button.text, rect])
			menu.options_tab = "graphics"
			menu.show_screen("options")
			await _settle()
			var sc: ScrollContainer = menu.panel.find_child("SettingsScroll", true, false)
			t.check(sc.get_v_scroll_bar().max_value > sc.size.y, "long settings have a scrollbar")
			var actions := sc.find_children("*", "OptionButton", true, false)
			var last: OptionButton = actions.back()
			last.grab_focus()
			await _settle()
			t.check(sc.get_global_rect().grow(1).encloses(last.get_global_rect()), "keyboard reaches the last option")
			menu.options_tab = "game"
		menu.get_parent().queue_free()
		await _settle()
	Loc.apply(previous)

func test_campaign_mode_selection_does_not_start_or_write_until_confirmed() -> void:
	var menu := _menu(Vector2i(1600, 900))
	menu.show_screen("campaign_mode")
	await _settle()
	var rules: OptionButton = menu.panel.find_child("CampaignRules", true, false)
	var hard: Button = menu.panel.find_child("ironman", true, false)
	var regular: Button = menu.panel.find_child("legionary", true, false)
	var before := Save.data.duplicate(true)
	var desc: Label = menu.panel.find_child("LegionaryDescription", true, false)
	t.eq(desc.text, CampaignRun.SOLO_DESC, "new solo Evolution shows the two-bout rule")
	rules.select(1)
	rules.item_selected.emit(1)
	t.eq(desc.text, CampaignRun.MODES.legionary.desc, "Original shows the four-bout rule")
	hard.button_pressed = true
	hard.pressed.emit()
	t.check(not regular.button_pressed and hard.button_pressed, "only Ironman selected")
	t.eq(rules.selected, 1, "selection keeps Original rules")
	t.eq(Save.data, before, "no save changes before confirmation")
	t.check(menu.panel.find_children("*", "Button", true, false).any(func(b): return b.text == "Begin as an ironman"), "primary action names Ironman")
	t.check(menu.match_ == null, "the run is not started by a preview")
