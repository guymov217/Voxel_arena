extends RefCounted
## Pick a saved template for either training slot. The rail reads the same
## loadout the match receives, including campaign gear and empty hands.

const Forge := preload("res://scripts/ui/forge.gd")
const Page := preload("res://scripts/ui/menu_page.gd")

static func build(menu, v: VBoxContainer) -> void:
	var vp: Vector2 = menu.get_viewport_rect().size
	var small := vp.x < 1280 or vp.y < 760
	v.add_theme_constant_override("separation", 12 if small else 20)
	var head := Page.heading(v, "My designs", 31 if small else 42)
	head.add_child(Page.link("Back", menu.return_to_training_gear))
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18 if small else 32)
	v.add_child(columns)
	var library := VBoxContainer.new()
	library.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	library.add_theme_constant_override("separation", 12)
	columns.add_child(library)
	var bar := HBoxContainer.new()
	library.add_child(bar)
	var hint := UIStyle.label("Pick a weapon you saved in the forge for either hand", 17 if small else 21, UIStyle.TEXT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.name = "TrainingDesigns"
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	library.add_child(scroll)
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("v_separation", 10)
	grid.add_theme_constant_override("h_separation", 14)
	grid.columns = 2
	scroll.add_child(grid)
	scroll.resized.connect(func(): grid.columns = 2 if scroll.size.x >= 535 else 1)
	var gear: Dictionary = menu._training_loadout()
	var entries := Forge.gallery()
	var families := [""]
	for d: Dictionary in entries:
		var family := Arms.family(d)
		if family not in families:
			families.append(family)
		var card := _card(menu, d, gear, small)
		card.set_meta("family", family)
		grid.add_child(card)
	if entries.is_empty():
		grid.hide()
		var empty := VBoxContainer.new()
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty.alignment = BoxContainer.ALIGNMENT_CENTER
		empty.add_theme_constant_override("separation", 20)
		scroll.add_child(empty)
		var message := UIStyle.label("Nothing saved yet: save a design in the forge first", 23, UIStyle.TEXT)
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_child(message)
	elif families.size() > 2:
		var filter := OptionButton.new()
		filter.name = "TrainingDesignFilter"
		filter.fit_to_longest_item = false
		filter.clip_text = true
		filter.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		filter.custom_minimum_size.x = 148
		for family in families:
			filter.add_item(Loc.t("All types" if family == "" else String(family).capitalize()))
		filter.tooltip_text = filter.get_item_text(0)
		filter.item_selected.connect(func(i):
			filter.tooltip_text = filter.get_item_text(i)
			for card in grid.get_children():
				card.visible = i == 0 or card.get_meta("family") == families[i]
			scroll.scroll_vertical = 0)
		bar.add_child(filter)
	columns.add_child(VSeparator.new())
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 14)
	columns.add_child(side)
	# Keep the selected filter, card focus and scroll position when resizing.
	# This builder is static, so disconnect its callback when the page closes.
	var changed: Signal = menu.get_viewport().size_changed
	var fit := func():
		var room := v.get_viewport_rect().size
		menu.panel.custom_minimum_size = Vector2(minf(1330, room.x - 144), room.y - 80)
		side.custom_minimum_size.x = 250 if room.x < 1280 or room.y < 760 else 330
	changed.connect(fit)
	v.tree_exiting.connect(func(): changed.disconnect(fit), CONNECT_ONE_SHOT)
	fit.call()
	var rail := Page.scroll(side, "CurrentTrainingGear")
	rail.add_theme_constant_override("separation", 7 if small else 14)
	var stats := preload("res://scripts/ui/armour_stats.gd")
	rail.add_child(StationKit.heading("Equipment", 21 if small else 26))
	for key in ["main", "off"]:
		var item = gear[key]
		var d: Dictionary = item if item is Dictionary else (Data.preset(item) if item else {})
		var slot := HBoxContainer.new()
		slot.name = "Equipped_" + key
		slot.add_theme_constant_override("separation", 10)
		rail.add_child(slot)
		Thumbs.preview_weapon(slot, d, 56 if small else 72)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_child(copy)
		copy.add_child(UIStyle.label("Main hand" if key == "main" else "Off hand", 17, UIStyle.GOLD))
		var title := UIStyle.label(str(d.get("name", "Bare hands" if key == "main" else "Nothing")), 20)
		if item is Dictionary:
			title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		copy.add_child(title)
		rail.add_child(HSeparator.new())
	rail.add_child(UIStyle.label("Free in training", 18, UIStyle.GOLD))
	var ids: Array = gear.armor
	if not ids.is_empty():
		rail.add_child(HSeparator.new())
		rail.add_child(UIStyle.label(Loc.t("Armour: %d pieces · %.1f kg") % [ids.size(), stats.armour_kg(ids)], 18, UIStyle.GOLD))
		rail.add_child(UIStyle.label(stats.summary(ids, menu.felt_strength(), {}, stats.hand_kg(gear)), 17, UIStyle.TEXT))
	for b in [UIStyle.button("Forge a new one", menu._training_forge, entries.is_empty()), UIStyle.button("Forge one for the off hand", func(): menu._training_forge("L"))]:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_override("font", UIStyle.body("medium"))
		b.add_theme_font_size_override("font_size", 18 if small else 21)
		side.add_child(b)

static func _card(menu, d: Dictionary, gear: Dictionary, small: bool) -> PanelContainer:
	var main: bool = gear.main is Dictionary and gear.main == d
	var off: bool = gear.off is Dictionary and gear.off == d
	var card := StationKit.card(UIStyle.GOLD if main or off else UIStyle.BRONZE_DARK, 0, 10, 0, Color("362717bd" if main or off else "1c161170"))
	var rule := card.get_theme_stylebox("panel") as StyleBoxFlat
	rule.border_width_top = 2 if main or off else 1
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var summary := HBoxContainer.new()
	summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	summary.add_theme_constant_override("separation", 10)
	col.add_child(summary)
	Thumbs.preview_weapon(summary, d, 72 if small else 82)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	summary.add_child(copy)
	var title := UIStyle.label(str(d.get("name", "?")), 20 if small else 24, UIStyle.GOLD_LIGHT if main or off else UIStyle.TEXT)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.add_theme_font_override("font", UIStyle.serif(0))
	copy.add_child(title)
	var st := ForgeLib.compute_stats(d)
	var info := UIStyle.label(Loc.t("%.1f kg · reach %.1f m%s") % [float(st.mass), float(st.reach), Loc.t(" · two hands") if d.get("twoHanded", false) else ""], 17, UIStyle.MUTED)
	copy.add_child(info)
	if main or off:
		var mark := UIStyle.label(Loc.t("In both hands") if main and off else Loc.t("In your %s") % Loc.t("main hand" if main else "off hand"), 16, UIStyle.GOLD)
		copy.add_child(mark)
	col.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for hand in ["main", "off"]:
		var action := UIStyle.button("Main hand" if hand == "main" else "Off hand", func():
			Save.set_value("training_weapon" if hand == "main" else "training_off_weapon", d.duplicate(true))
			menu.training["my_" + hand] = "built"
			menu.return_to_training_gear())
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.accessibility_name = Loc.t(action.text) + " · " + title.text
		action.add_theme_font_override("font", UIStyle.body("medium"))
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		StationKit.shrink(action, 17 if small else 19, 5, 7)
		row.add_child(action)
	return card
