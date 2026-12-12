extends RefCounted
## Pick a saved template for either training slot. The rail reads the same
## loadout the match receives, including campaign gear and empty hands.

const Forge := preload("res://scripts/ui/forge.gd")
const Page := preload("res://scripts/ui/menu_page.gd")

static func build(menu, v: VBoxContainer) -> void:
	var vp: Vector2 = menu.get_viewport_rect().size
	var small := vp.x < 1280 or vp.y < 760
	menu.panel.custom_minimum_size = Vector2(minf(1330, vp.x - 144), vp.y - 80)
	v.add_theme_constant_override("separation", 12 if small else 20)
	var head := Page.heading(v, "My designs", "library", 31 if small else 42)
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
	grid.add_theme_constant_override("v_separation", 14)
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
		Thumbs.weapon(card.find_child("Thumbnail", true, false), d, "gallery:%d" % d.hash())
	if entries.is_empty():
		grid.hide()
		var empty := VBoxContainer.new()
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty.alignment = BoxContainer.ALIGNMENT_CENTER
		empty.add_theme_constant_override("separation", 20)
		scroll.add_child(empty)
		var icon := TextureRect.new()
		icon.texture = UIStyle.glyph("save", 44)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		empty.add_child(icon)
		var message := UIStyle.label("Nothing saved yet: save a design in the forge first", 23, UIStyle.TEXT)
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_child(message)
	elif families.size() > 2:
		var filter := OptionButton.new()
		filter.name = "TrainingDesignFilter"
		filter.fit_to_longest_item = false
		filter.clip_text = true
		filter.custom_minimum_size.x = 148
		for family in families:
			filter.add_item(Loc.t("All types" if family == "" else String(family).capitalize()))
		filter.item_selected.connect(func(i):
			for card in grid.get_children():
				card.visible = i == 0 or card.get_meta("family") == families[i]
			scroll.scroll_vertical = 0)
		bar.add_child(filter)
	columns.add_child(VSeparator.new())
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 250 if small else 330
	side.add_theme_constant_override("separation", 14)
	columns.add_child(side)
	var rail := Page.scroll(side, "CurrentTrainingGear")
	var stats := preload("res://scripts/ui/armour_stats.gd")
	rail.add_child(StationKit.heading("Equipment", 21 if small else 26))
	for key in ["main", "off"]:
		var item = gear[key]
		var d: Dictionary = item if item is Dictionary else (Data.preset(item) if item else {})
		rail.add_child(UIStyle.label("Main hand" if key == "main" else "Off hand", 17, UIStyle.GOLD))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		rail.add_child(line)
		if not d.is_empty():
			var icon := _thumbnail(58 if small else 83)
			icon.custom_minimum_size.x = icon.custom_minimum_size.y
			line.add_child(icon)
			Thumbs.weapon(icon, d, "gallery:%d" % d.hash())
		var title := UIStyle.label(str(d.get("name", "Bare hands" if key == "main" else "Nothing")), 20)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(title)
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
		b.custom_minimum_size.x = side.custom_minimum_size.x
		side.add_child(b)

static func _thumbnail(height: int) -> TextureRect:
	var tex := TextureRect.new()
	tex.name = "Thumbnail"
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size.y = height
	return tex

static func _card(menu, d: Dictionary, gear: Dictionary, small: bool) -> PanelContainer:
	var main: bool = gear.main is Dictionary and gear.main == d
	var off: bool = gear.off is Dictionary and gear.off == d
	var card := StationKit.card(UIStyle.GOLD if main or off else UIStyle.BRONZE_DARK, 2 if main or off else 1, 12, 3, Color("362717ef" if main or off else "1c1611ee"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	card.add_child(col)
	col.add_child(_thumbnail(86 if small else 125))
	var title := UIStyle.label(str(d.get("name", "?")), 18 if small else 22)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.add_theme_font_override("font", UIStyle.serif(0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var st := ForgeLib.compute_stats(d)
	var info := UIStyle.label(Loc.t("%.1f kg · reach %.1f m%s") % [float(st.mass), float(st.reach), Loc.t(" · two hands") if d.get("twoHanded", false) else ""], 17, UIStyle.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(info)
	UIStyle.push_down(col)
	if main or off:
		var mark := UIStyle.label(Loc.t("In both hands") if main and off else Loc.t("In your %s") % Loc.t("main hand" if main else "off hand"), 16, UIStyle.GOLD)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(mark)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for hand in ["main", "off"]:
		var action := UIStyle.button("Main hand" if hand == "main" else "Off hand", func():
			Save.set_value("training_weapon" if hand == "main" else "training_off_weapon", d.duplicate(true))
			menu.training["my_" + hand] = "built"
			menu.return_to_training_gear())
		action.icon = UIStyle.glyph("right_hand" if hand == "main" else "left_hand", 18)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.add_theme_font_override("font", UIStyle.body("medium"))
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		StationKit.shrink(action, 17 if small else 19, 5, 7)
		row.add_child(action)
	return card
