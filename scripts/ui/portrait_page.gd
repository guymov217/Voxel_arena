extends VBoxContainer
## Keep the live fighter outside the panel. Each tab owns its controls, so
## changing colour or turning the preview never discards focus or scroll.
const Page = preload("res://scripts/ui/menu_page.gd")
const GROUPS := [
	["Skin", "palette", ["skin", "cloth", "cape"]],
	["Face", "face", ["face", "eyes", "eye_colour", "mouth", "nose", "scar"]],
	["Hair", "hair", ["hair", "hair_colour", "beard"]],
	["Hat", "hat", ["hat"]]
]
var host
var buttons: Array[Button] = []
var groups: Array[VBoxContainer] = []
var compact := false
var scroll: ScrollContainer

func build(menu) -> void:
	host = menu
	var view: Vector2 = menu.get_viewport_rect().size
	compact = view.x < 1250 or view.y < 720
	name = "PortraitEditor"
	menu.panel.custom_minimum_size = Vector2(clampf(view.x * 0.466, 490, 780), view.y - 80)
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 9 if compact else 16)
	var title := Page.heading(self, "Your gladiator", "hero", 27 if compact else 40)
	var dice := Page.link("Random", _random, "dice")
	StationKit.shrink(dice, 16 if compact else 20)
	title.add_child(dice)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 12)
	add_child(who)
	who.add_child(_mark("name"))
	var label := UIStyle.label("Name", 18, UIStyle.GOLD)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	who.add_child(label)
	var edit := LineEdit.new()
	edit.name = "GladiatorName"
	edit.accessibility_name = Loc.t("Name")
	edit.text = Save.get_value("name", "Gladiator")
	edit.max_length = 24
	edit.custom_minimum_size.y = 38 if compact else 48
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 19 if compact else 23)
	edit.text_changed.connect(func(tx):
		Save.set_value("name", tx)
		Net.my_name = tx)
	who.add_child(edit)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	add_child(nav)
	var body := Page.scroll(self, "PortraitChoices")
	scroll = body.get_parent()
	for i in GROUPS.size():
		var g: Array = GROUPS[i]
		var tab := UIStyle.button(g[0], _show_group.bind(i))
		tab.name = "Look_" + g[1]
		Page.mark_tab(tab, false, g[1])
		StationKit.shrink(tab, 16 if compact else 20, 7, 7)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.clip_text = true
		tab.tooltip_text = Loc.t(g[0])
		nav.add_child(tab)
		buttons.append(tab)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8 if compact else 12)
		body.add_child(col)
		groups.append(col)
		for field in g[2]:
			_choice(col, field)
	add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	add_child(row)
	for side in [-1, 1]:
		var turn := Page.link("◀  Turn" if side < 0 else "Turn  ▶", host._turn_hero.bind(side * PI / 4.0), "")
		StationKit.shrink(turn, 15 if compact else 18, 3, 5)
		turn.tooltip_text = Loc.t("or drag him round")
		row.add_child(turn)
	if not compact:
		var note := UIStyle.label("or drag him round", 17, UIStyle.MUTED)
		note.size_flags_horizontal = SIZE_EXPAND_FILL
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(note)
	else:
		row.add_child(StationKit.spacer())
	var done := UIStyle.button("Done  (Esc)", func(): host.show_screen("main"), true)
	StationKit.shrink(done, 16 if compact else 19, 17, 9)
	row.add_child(done)
	_show_group(host.portrait_group)

func _mark(key: String) -> TextureRect:
	var art := TextureRect.new()
	art.texture = UIStyle.glyph(key, 21 if compact else 26)
	art.size_flags_vertical = SIZE_SHRINK_CENTER
	art.mouse_filter = MOUSE_FILTER_IGNORE
	return art

func _choice(col: VBoxContainer, key: String) -> void:
	var card := StationKit.card(Color("#74502f"), 1, 9 if compact else 14, 3, Color("#1c1511d8"))
	col.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	card.add_child(stack)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	stack.add_child(row)
	var colors := key == "skin" or key == "cloth"
	var mark: String = {"skin":"palette", "cloth":"cape", "eyes":"eye"}.get(key, key)
	row.add_child(_mark(mark))
	var title := Loc.t("Loincloth and cape" if key == "cloth" else String(host.SLOT_NAMES.get(key, "Skin")))
	var text := UIStyle.label(title, 17 if compact else 21, UIStyle.TEXT)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)
	var selected: int = host.look()[key]
	if colors:
		host._swatches(stack, Fighter.SKINS if key == "skin" else host.CLOTH, selected, func(i): host._set_look(key, i), 30 if compact else 38)
		return
	var ob := OptionButton.new()
	ob.name = "LookPick_" + key
	ob.accessibility_name = title
	for id in host.LOOK_SLOTS[key]:
		var first := "Plain" if key in ["eyes", "mouth", "face"] else ("Natural" if key.ends_with("_colour") else ("Broad nose" if key == "nose" else "None"))
		var nm := Loc.t(first) if id == "" else Loc.t(String(Physique.FACES.get(id, Data.armor.get(id, {}).get("name", id))))
		if host.look_locked(id):
			var lock: Array = host.LOOK_LOCKS[id]
			ob.add_icon_item(UIStyle.glyph("lock", 17), Loc.t(String(lock[0])) % nm)
			ob.set_item_disabled(ob.item_count - 1, true)
			ob.set_item_tooltip(ob.item_count - 1, Loc.t(lock[1]))
		else:
			ob.add_item(nm)
	ob.fit_to_longest_item = false
	ob.clip_text = true
	ob.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ob.select(selected)
	ob.tooltip_text = ob.get_item_text(selected)
	ob.custom_minimum_size = Vector2(198 if compact else 280, 36 if compact else 44)
	ob.add_theme_font_size_override("font_size", 16 if compact else 21)
	ob.item_selected.connect(func(i):
		ob.tooltip_text = ob.get_item_text(i)
		host._set_look(key, i))
	row.add_child(ob)
	if key == "hat":
		for id in host.LOOK_LOCKS:
			if host.look_locked(id):
				stack.add_child(UIStyle.label(host.LOOK_LOCKS[id][1], 17, UIStyle.MUTED))

func _show_group(index: int) -> void:
	host.portrait_group = index
	for i in groups.size():
		groups[i].visible = i == index
		buttons[i].set_pressed_no_signal(i == index)
		buttons[i].add_theme_color_override("font_color", UIStyle.GOLD if i == index else UIStyle.TEXT)
		buttons[i].add_theme_stylebox_override("pressed", StationKit.plate(UIStyle.GOLD, 1, 6, 3, Color("#55391d")))
	scroll.scroll_vertical = 0
	host._frame_hero()

func _random() -> void:
	var r := {"v": host.LOOK_V, "skin": randi() % Fighter.SKINS.size(), "cloth": randi() % host.CLOTH.size(), "build": 0}
	for k in host.LOOK_SLOTS:
		r[k] = randi() % host.LOOK_SLOTS[k].size()
		if host.look_locked(host.LOOK_SLOTS[k][r[k]]):
			r[k] = 0
	Save.set_value("look", r)
	host._net_loadout()
	host.show_screen("gladiator")
