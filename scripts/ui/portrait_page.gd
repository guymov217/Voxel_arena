extends VBoxContainer
## Keep the live fighter outside the panel. Each tab owns its controls, so
## changing colour or turning the preview never discards focus or scroll.
const Page = preload("res://scripts/ui/menu_page.gd")
const TAB_PADDING := 7
const GROUPS := [
	["Skin", "palette", ["skin", "cloth", "cape"]],
	["Face", "face", ["face", "eyes", "eye_colour", "mouth", "nose", "scar"]],
	["Hair", "hair", ["hair", "hair_colour", "beard"]],
	["Hat", "hat", ["hat"]],
	["Style", "style", ["weave", "ink", "healed", "seal", "etch", "helm"]]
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
	# Reserve the same height for the brocade header in every tab.
	var title := Page.heading(self, "Your gladiator", 27 if compact else 40)
	title.custom_minimum_size.y = 42 if compact else 54
	var dice := Page.link("Random", _random)
	StationKit.shrink(dice, 16 if compact else 20)
	dice.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	title.add_child(dice)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 12)
	add_child(who)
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
		Page.mark_tab(tab, false)
		StationKit.shrink(tab, 16 if compact else 20, TAB_PADDING, TAB_PADDING)
		# Reserve each translated caption before sharing the remaining space.
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.tooltip_text = Loc.t(g[0])
		nav.add_child(tab)
		buttons.append(tab)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6 if g[1] == "style" else (8 if compact else 12))
		body.add_child(col)
		groups.append(col)
		if g[1] == "style":
			col.add_child(UIStyle.label("Cosmetic only. Defeat a boss to earn its buckle.", 16 if compact else 19, UIStyle.MUTED))
		for field in g[2]:
			_choice(col, field)
		if g[1] == "style":
			var sample := CheckButton.new()
			sample.name = "PreviewFinish"
			sample.text = Loc.t("Preview with helmet and shield")
			sample.button_pressed = host.preview_gear
			sample.toggled.connect(func(on):
				host.preview_gear = on
				host._dress_hero())
			col.add_child(sample)
	add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	add_child(row)
	for side in [-1, 1]:
		var turn := Page.link("◀  Turn" if side < 0 else "Turn  ▶", host._turn_hero.bind(side * PI / 4.0))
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

func _choice(col: VBoxContainer, key: String) -> void:
	var inset := 5 if key in GROUPS[4][2] else (9 if compact else 14)
	var card := StationKit.card(Color("#815932"), 1, inset, 1, Color("#100d0bbb"))
	col.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	card.add_child(stack)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	stack.add_child(row)
	var colors := key == "skin" or key == "cloth"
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
		if host.Personal.LABELS.has(id):
			nm = Loc.t(host.Personal.LABELS[id])
		if key == "seal" and id != "":
			nm = host.CampaignStory.boss_title(ob.item_count * 4)
			if host.look_locked(id):
				ob.add_item(Loc.t("%s (locked)") % nm)
				ob.set_item_disabled(ob.item_count - 1, true)
				continue
		if host.look_locked(id):
			var lock: Array = host.LOOK_LOCKS[id]
			ob.add_item(Loc.t(String(lock[0])) % nm)
			ob.set_item_disabled(ob.item_count - 1, true)
			ob.set_item_tooltip(ob.item_count - 1, Loc.t(lock[1]))
		else:
			ob.add_item(nm)
	ob.fit_to_longest_item = false
	ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ob.select(selected)
	ob.tooltip_text = ob.get_item_text(selected)
	ob.custom_minimum_size = Vector2(198 if compact else 280, 36 if compact else 44)
	ob.add_theme_font_size_override("font_size", 16 if compact else 21)
	ob.item_selected.connect(func(i):
		ob.tooltip_text = ob.get_item_text(i)
		if key in ["helm", "etch"] and i > 0:
			_preview(true)
		elif key in ["ink", "healed", "seal", "weave"]:
			_preview(false)
		host._set_look(key, i))
	row.add_child(ob)
	if key == "hat":
		for id in host.LOOK_LOCKS:
			if host.look_locked(id):
				stack.add_child(UIStyle.label(host.LOOK_LOCKS[id][1], 17, UIStyle.MUTED))

func _preview(on: bool) -> void:
	host.preview_gear = on
	var toggle := find_child("PreviewFinish", true, false) as CheckButton
	if toggle != null:
		toggle.set_pressed_no_signal(on)

func _show_group(index: int) -> void:
	host.portrait_group = index
	if host.preview_gear and GROUPS[index][1] != "style":
		_preview(false)
		host._dress_hero()
	for i in groups.size():
		groups[i].visible = i == index
		buttons[i].set_pressed_no_signal(i == index)
		buttons[i].add_theme_color_override("font_color", UIStyle.GOLD if i == index else UIStyle.TEXT)
		var tab := StationKit.plate(Color("d69b50"), 0, TAB_PADDING, 1, Color("703122"))
		tab.border_width_bottom = 3
		buttons[i].add_theme_stylebox_override("pressed", tab)
		buttons[i].add_theme_stylebox_override("hover_pressed", tab)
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
