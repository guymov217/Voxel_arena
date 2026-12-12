extends RefCounted
## The coach shows planned effects and handles the oldest personal reward first.
const Standard := preload("res://scripts/ui/skill_standard.gd")
const Skills = preload("res://scripts/game/evolution_skills.gd")
const Runtime = preload("res://scripts/game/evolution_skill_runtime.gd")

# Bronze-bound shield, crossed blades, a double axe and a horned skull.
# One square per voxel, with a shared ivory edge and bronze fittings.
const CRESTS := {
	"guard": ["84bcea",
		"......g......", "....ggigg....", "..ggiibbigg..", "ggibbbbbbbigg",
		"gibbbiibbbbdg", "gibbbgibbbbdg", "gibggggggbbdg", "gibbbgibbbbdg",
		".gibbgibbbdg.", ".gibbgibbbdg.", "..gibgibbdg..", "...gigibdg...",
		"....giggg....", ".....ggg.....", "......g......"],
	"duelist": ["7adac8",
		"i...........i", "ii.........ii", "ibi.......ibi", ".ibi.....ibi.",
		"..ibi...ibi..", "...ibi.ibi...", "....ibibi....", ".....ibi.....",
		"...gibibig...", "...gg...gg...", "..bggg.gggb..", ".b...g.g...b.",
		"gg.........gg", "g...........g", "............."],
	"berserker": ["ef7756",
		"......g......", "..i..gig..i..", ".ib...g...bi.", ".ibb..g..bbi.",
		"ibbbbgggbbbbi", "ibbbbgggbbbbi", "ibbbbgigbbbbi", "ibbbdgigdbbbi",
		".ibd..g..dbi.", ".id...g...di.", "..d...g...d..", "......d......",
		"......g......", ".....ggg.....", "......g......"],
	"hunter": ["b0cc71",
		"g...........g", "gg.........gg", "ig.........gi", "igg..iii..ggi",
		".iggiibbbggi.", "..iiibbbbbd..", ".iibbbbbbbbd.", ".ibddbbbddbd.",
		".ib...b...bd.", "..bd.dbd.db..", "...bbdddbb...", "...ibb.bbd...",
		"...ib...bd...", "...i.....d...", "............."],
}
const FAMILY_HINTS := {
	"guard": "Blocking and stamina",
	"duelist": "Footwork and precise hits",
	"berserker": "Low health and finishing blows",
	"hunter": "Boss openings and weak points",
}
static var _icons := {}

static func _icon(family: String) -> Texture2D:
	if _icons.has(family):
		return _icons[family]
	var pattern: Array = CRESTS[family]
	var tint := Color(pattern[0])
	var inks := {"i": Color("fff1ca"), "b": tint, "d": tint.darkened(0.44), "g": UIStyle.GOLD}
	var image := Image.create(45, 45, false, Image.FORMAT_RGBA8)
	for y in 15:
		var line: String = pattern[y + 1]
		for x in line.length():
			if inks.has(line[x]):
				image.fill_rect(Rect2i((x + 1) * 3, y * 3, 3, 3), inks[line[x]])
	_icons[family] = ImageTexture.create_from_image(image)
	return _icons[family]

static func _has_shield(menu) -> bool:
	if not menu.in_yard() or not menu.match_.me or not is_instance_valid(menu.match_.me.f):
		return false
	var f = menu.match_.me.f
	var runtime := Runtime.new({})
	return runtime.working_shield(f, "L") or runtime.working_shield(f, "R")

static func _inactive(id: String, shield: bool) -> bool:
	return not shield and id in ["shield_breath", "brace"]

static func _row(parent: Control, gap := 14) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

static func _text(parent: Control, text: String, size := 20, color := UIStyle.TEXT) -> Label:
	var label := UIStyle.label(text, size, color)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

static func _center(parent: Control, text: String, px: int, ink := UIStyle.TEXT, font: Font = null) -> Label:
	var label := _text(parent, text, px, ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font:
		label.add_theme_font_override("font", font)
	return label

static func _link(b: Button, image: String, compact: bool) -> void:
	UIStyle.quiet(b)
	b.icon = UIStyle.glyph(image, 20 if compact else 26)
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 17 if compact else 22)
	b.add_theme_constant_override("h_separation", 12)
	b.add_theme_color_override("font_color", Color("e4d7c2"))
	b.add_theme_color_override("icon_normal_color", Color.WHITE)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func _page(host: Container, gap: int) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", gap)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.add_child(page)
	return page

static func build(menu, v: VBoxContainer) -> void:
	var session = menu.evo_skill_session
	var personal: Dictionary = session.profile()
	var shield := _has_shield(menu)
	var canvas := v.get_viewport_rect().size
	var compact := canvas.y < 800 or canvas.x < 1260
	var width := minf(1450, canvas.x - (40 if compact else 112))
	var columns := minf(width, 1276)
	var pending: bool = not personal.pending.is_empty()
	var library: bool = not personal.ranks.is_empty() or not personal.trophies.is_empty()
	menu.panel.custom_minimum_size = Vector2(width, canvas.y - 2 * menu.PANEL_MARGIN_Y - 2)
	v.add_theme_constant_override("separation", 5 if compact else 10)
	# The host attaches the yard exit, including its keyboard binding, before building us.
	var leave: Button
	for control in v.get_children():
		if control.has_meta("leave"):
			leave = control
			break
	if not leave:
		leave = StationKit.button(Loc.t("Return to the yard"), menu._close_overlay)
		leave.set_meta("leave", true)
		v.add_child(leave)

	var header := _row(v, 8)
	header.custom_minimum_size.y = 0 if compact else 58
	var mark := TextureRect.new()
	mark.texture = UIStyle.glyph("shield", 23 if compact else 32)
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	header.add_child(mark)
	var title := _text(header, Loc.t("Combat skills"), 20 if compact else 27, Color("ffecc7"))
	title.add_theme_font_override("font", UIStyle.serif(2))
	title.custom_minimum_size.x = minf(width * 0.3, 312)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var nav := HFlowContainer.new()
	nav.alignment = FlowContainer.ALIGNMENT_END
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.size_flags_stretch_ratio = 2.4
	nav.add_theme_constant_override("h_separation", 12)
	header.add_child(nav)
	if menu._can_evo_lesson():
		var lesson := StationKit.button(Loc.t("Try the yard lesson"), menu._start_evo_lesson)
		_link(lesson, "book", compact)
		nav.add_child(lesson)
	var scroll := ScrollContainer.new()
	scroll.name = "CoachScroll"
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, int((width - columns) * 0.5))
	var pages := _page(pad, 0)

	# Keep the skill state and the action in sight while long collections scroll.
	var foot := _page(v, 5 if compact else 14)
	foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	foot.custom_minimum_size.x = columns
	_summary(foot, personal, shield, compact)
	var rule := ColorRect.new()
	rule.color = Color(UIStyle.GOLD, 0.36)
	rule.custom_minimum_size.y = 1
	foot.add_child(rule)
	var actions := _row(foot, 12)
	leave.reparent(actions)
	leave.text = Loc.t("Choose later" if pending else "Return to the yard")
	_link(leave, "exit", compact)
	actions.add_child(StationKit.spacer())
	var confirm := HBoxContainer.new()
	confirm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_child(confirm)
	var section := {}
	var tabs := {}
	if pending:
		section.Reward = _page(pages, 6 if compact else 10)
		_offer(section.Reward, personal, session, shield, confirm, compact)
	var intro := Loc.t("Defeat a boss and choose one reward. Equipped skills trigger automatically in campaign fights.")
	if library:
		section.Collection = _page(pages, 14)
		section.Collection.size_flags_vertical = Control.SIZE_EXPAND_FILL
		section.Collection.alignment = BoxContainer.ALIGNMENT_CENTER
		_center(section.Collection, intro, 18 if compact else 23)
		_collection(section.Collection, personal, session, shield)
	section.Preference = _page(pages, 14 if compact else 24)
	section.Preference.size_flags_vertical = Control.SIZE_EXPAND_FILL
	section.Preference.alignment = BoxContainer.ALIGNMENT_CENTER
	if not pending and not library:
		_center(section.Preference, intro, 18 if compact else 23)
	_style_choices(section.Preference, personal, session)
	# Keep the route visible while reading a reward or inspecting the loadout.
	# Small screens use the page heading in place of the current tab.
	var marks := {"Reward":"laurel", "Collection":"book", "Preference":"settings"}
	var show_page := func(key: String):
		mark.texture = UIStyle.glyph(marks[key], 23 if compact else 32)
		mark.name = "CoachRoute"
		for name in section:
			section[name].visible = name == key
			if tabs.has(name):
				var tab: Button = tabs[name]
				tab.visible = not compact or name != key
				tab.set_pressed_no_signal(name == key)
				tab.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if name == key else UIStyle.TEXT)
		confirm.visible = key == "Reward"
		scroll.scroll_vertical = 0
	if section.size() > 1:
		for spec in [["Reward", "Boss reward"], ["Collection", "Unlocked skills"], ["Preference", "Reward preference"]]:
			var key: String = spec[0]
			if not section.has(key):
				continue
			var open := func():
				show_page.call(key)
				var target := StationKit.first_focus(section[key])
				if target and StationKit.keys_on:
					target.grab_focus.call_deferred()
			var tab := StationKit.button(Loc.t(spec[1]), open)
			tab.name = "Coach" + key
			tab.set_meta("key", tab.name)
			tab.toggle_mode = true
			_link(tab, marks[key], compact)
			nav.add_child(tab)
			tabs[key] = tab
	show_page.call(section.keys()[0])

static func _summary(v: VBoxContainer, personal: Dictionary, shield: bool, compact: bool) -> void:
	var line := _row(v, 9 if compact else 19)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var slots := Skills.slots(personal.receipts.size())
	var count := Loc.t("Equipped skills · %d/%d") % [personal.equipped.size(), slots]
	var status := _text(line, count, 17 if compact else 22, Color("f5d498"))
	status.add_theme_font_override("font", UIStyle.body("bold"))
	status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# On very small canvases the Collection already lists every equipped
	# skill and shield warning. Keep the slot count in the fixed footer.
	if v.custom_minimum_size.x < 850 and not personal.equipped.is_empty():
		return
	var details := []
	for id in personal.equipped:
		var part := _name(id, personal.ranks[id])
		if _inactive(id, shield):
			part += " · " + Loc.t("Inactive · needs a working shield")
		details.append(part)
	if details.is_empty():
		if slots == 1:
			details.append(Loc.t("Your next slot unlocks after the second boss win."))
		elif slots == 2:
			details.append(Loc.t("Your next slot unlocks after the fourth boss win."))
		elif slots == 0:
			details.append(Loc.t("Slots unlock at your first, second, and fourth boss wins."))
	if not details.is_empty():
		var diamond := _text(line, "◆", 12, UIStyle.GOLD)
		diamond.autowrap_mode = TextServer.AUTOWRAP_OFF
		diamond.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		diamond.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var note := _text(line, "   ·   ".join(details), 16 if compact else 21, Color("d8c9b3"))
		# Center the pair when it fits. Otherwise let the row allocate the
		# remaining width, so reflowing translated text never widens the panel.
		var natural := note.get_theme_font("font").get_string_size(note.text, HORIZONTAL_ALIGNMENT_LEFT, -1, note.get_theme_font_size("font_size"))
		if natural.x < v.custom_minimum_size.x * 0.62:
			note.custom_minimum_size.x = ceilf(natural.x) + 4.0
			note.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

static func _section(parent: Control, title: String, subtitle := "") -> HBoxContainer:
	var row := _row(parent)
	var label := StationKit.heading(title, 24)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if subtitle != "":
		label.size_flags_stretch_ratio = 0.53
		_text(row, subtitle, 19, UIStyle.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return row

static func _style_choices(body: VBoxContainer, personal: Dictionary, session) -> void:
	var compact := body.get_viewport_rect().size.y < 800
	_center(body, Loc.t("Specialization"), 31 if compact else 46, Color("ffe1a3"), UIStyle.serif(2))
	_center(body, Loc.t("Specialization affects future reward choices only. It grants no bonus by itself."), 18 if compact else 23)
	var row := GridContainer.new()
	row.columns = 2 if body.get_viewport_rect().size.x < 920 else Skills.STYLES.size()
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 14)
	body.add_child(row)
	var group := ButtonGroup.new()
	for style in Skills.STYLES:
		var selected: bool = style == personal.style
		var title := Loc.t(String(Skills.STYLES[style]))
		var b := Standard.new(style, true)
		b.button_group = group
		b.button_pressed = selected
		b.pressed.connect(func(): session.request("style", {"id": style}))
		b.set_meta("key", "family:" + style)
		b.tooltip_text = (Loc.t("Selected: %s") % title) if selected else title
		b.accessibility_name = title
		b.accessibility_description = Loc.t(FAMILY_HINTS[style])
		b.body.alignment = BoxContainer.ALIGNMENT_CENTER
		b.body.add_theme_constant_override("separation", 7 if compact else 12)
		var crest := TextureRect.new()
		crest.texture = _icon(style)
		crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest.custom_minimum_size.y = 60 if compact else 88
		b.body.add_child(crest)
		_center(b.body, title, 21 if compact else 25, Color("fff0d6"), UIStyle.serif(0))
		var rule := Ornament.new("rule", Vector2(122, 12))
		rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.body.add_child(rule)
		_center(b.body, b.accessibility_description, 17 if compact else 21)
		row.add_child(b)
	if not personal.style.is_empty():
		var clear := UIStyle.button("No preference", func(): session.request("style", {"id": ""}))
		clear.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(clear)

# Open a choice only on a card that actually needs one. The action is sent
# once, after selecting a target. A new reward may also be kept in reserve.
static func _replacement(equipped: Array, change: Callable, reward := false) -> Button:
	var pick := MenuButton.new()
	pick.flat = false
	pick.add_theme_font_override("font", UIStyle.serif(1, 700))
	pick.focus_mode = Control.FOCUS_ALL
	pick.text = Loc.t("Choose" if reward else "Equip") + "…"
	pick.tooltip_text = Loc.t("Choose a skill to replace")
	pick.icon = UIStyle.glyph("swap", 18)
	pick.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var popup := pick.get_popup()
	if reward:
		pick.add_theme_stylebox_override("normal", StationKit.plate(UIStyle.GOLD, 2, 12, 8, UIStyle.RED))
		popup.add_icon_item(UIStyle.glyph("save", 20), Loc.t("Save for later"))
		popup.set_item_metadata(0, "")
	for id in equipped:
		var caption := Loc.t("Replace %s") % Loc.t(String(Skills.SKILLS[id][1]))
		popup.add_icon_item(_icon(Skills.SKILLS[id][0]), caption)
		popup.set_item_icon_max_width(popup.item_count - 1, 24)
		popup.set_item_tooltip(popup.item_count - 1, Loc.t("Choose a skill to replace"))
		popup.set_item_metadata(popup.item_count - 1, id)
	popup.index_pressed.connect(func(index: int): change.call(String(popup.get_item_metadata(index))))
	return pick

static func _effect(id: String, level: int) -> String:
	var spec: Array = Skills.SKILLS[id]
	return Loc.t(String(spec[2])) % spec[3][level - 1]

static func _name(id: String, level: int) -> String:
	return Loc.t("%s · rank %s") % [Loc.t(String(Skills.SKILLS[id][1])), "I" if level == 1 else "II"]

static func _cards(parent: Control, count := 3) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = mini(3, count) if parent.get_viewport_rect().size.x >= 900 else 1
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	parent.add_child(grid)
	return grid

static func _card(grid: GridContainer, id: String, level: int, shield: bool, action: Button, status := "") -> void:
	var skill := Skills.SKILLS.has(id)
	var family := String(Skills.SKILLS[id][0]) if skill else ""
	var tint := Color(CRESTS[family][0]) if skill else UIStyle.GOLD
	var card := StationKit.card(tint.darkened(0.36), 1, 17, 5, StationKit.CARD_BG.lerp(tint, 0.055))
	card.name = "Skill_" + id
	var active_slot := status == "Equipped"
	var border := card.get_theme_stylebox("panel") as StyleBoxFlat
	border.border_width_left = 5
	border.border_color = (StationKit.BAD if _inactive(id, shield) else tint) if active_slot else UIStyle.BRONZE_DARK
	if not active_slot:
		border.bg_color = StationKit.INSET_BG
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var action_parent: Container = column
	if skill:
		var head := _row(column, 10)
		var crest := TextureRect.new()
		crest.texture = _icon(family)
		crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crest.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		head.add_child(crest)
		var nameplate := VBoxContainer.new()
		nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nameplate.add_theme_constant_override("separation", 0)
		head.add_child(nameplate)
		var family_line := _row(nameplate, 8)
		_text(family_line, Loc.t(Skills.STYLES[family]).to_upper(), 17, tint)
		if status != "":
			var active := status == "Equipped" and not _inactive(id, shield)
			var marker := _text(family_line, Loc.t(status), 18, Color("b6d586") if active else (StationKit.BAD if active_slot else UIStyle.MUTED))
			marker.name = "SkillStatus"
			marker.size_flags_stretch_ratio = 0.7
			marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_text(nameplate, _name(id, level), 24, UIStyle.GOLD_LIGHT)
		if grid.columns == 1:
			action_parent = _row(column)
			action.custom_minimum_size.x = 190
			action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_parent.add_child(details)
		_text(details, _effect(id, level))
		if _inactive(id, shield):
			var warning := _text(details, Loc.t("Inactive · needs a working shield"), 19, StationKit.BAD)
			warning.name = "ShieldRequired"
			warning.add_theme_font_override("font", UIStyle.body("bold"))
	else:
		_text(column, Loc.t(Skills.FINISHES[id]), 24, UIStyle.GOLD_LIGHT)
		_text(column, Loc.t("A cosmetic finish for this boss and campaign lap."))
	StationKit.shrink(action, 19, 12, 8)
	action.set_meta("key", "skill:" + id + ":" + action.text)
	if grid.columns != 1:
		UIStyle.push_down(column)
	action_parent.add_child(action)

# The large stat comes from the same ranked value as its exact, localized trigger.
const BENEFITS := {
	"shield_breath": "+%d stamina", "cover": "+%d%% stamina recovery", "brace": "−%d%% stagger",
	"light_step": "−%d%% sprint cost", "spacing": "+%d%% stamina recovery", "precision": "+%d stamina",
	"resolve": "+%d stamina", "momentum": "+%d%% stamina recovery", "pressure": "+%d%% melee damage",
	"read_signs": "%.1f s highlight", "approach": "−%d%% sprint cost", "reset_stance": "+%d stamina",
}

static func _spaced(compact: bool) -> Font:
	var font := FontVariation.new()
	font.base_font = UIStyle.body("bold")
	font.spacing_glyph = 1 if compact else 2
	return font

static func _standard(id: String, rank: int, shield: bool, compact: bool) -> Button:
	var skill := Skills.SKILLS.has(id)
	var family := String(Skills.SKILLS[id][0]) if skill else id
	var level := mini(rank, 2)
	var card := Standard.new(family, compact)
	card.name = "Reward_" + id
	card.set_meta("key", "reward:" + id)
	var name := Loc.t(String(Skills.SKILLS[id][1] if skill else Skills.FINISHES[id]))
	var effect := _effect(id, level) if skill else Loc.t("A cosmetic finish for this boss and campaign lap.")
	var warning := Loc.t("Inactive · needs a working shield") if _inactive(id, shield) else ""
	card.accessibility_name = _name(id, level) if skill else name
	card.accessibility_description = effect + (" · " + warning if warning != "" else "")
	# An imported offer can contain a rank that was already maxed.
	card.disabled = rank > 2
	if card.disabled:
		card.modulate = Color(0.75, 0.75, 0.75, 0.6)
	var crest := TextureRect.new()
	var px := 60 if compact else 90
	crest.texture = _icon(family) if skill else UIStyle.glyph("trophy", px)
	if not skill:
		crest.self_modulate = {"bronze": Color("de985e"), "silver": Color("bacfe8"), "gold": Color("ffdc78")}[id]
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.custom_minimum_size = Vector2(px, px)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.body.add_child(crest)
	var caption := Loc.t("%s · rank %s") % [Loc.t(Skills.STYLES[family]), "I" if level == 1 else "II"] if skill else Loc.t("The trophy wall")
	var micro := _center(card.body, caption.to_upper(), 14 if compact else 17, Color("f4d9aa"), _spaced(compact))
	micro.add_theme_constant_override("line_spacing", 0)
	_center(card.body, name, 23 if compact else 31, Color("fff0d6"), UIStyle.serif(0))
	var rule := Ornament.new("rule", Vector2(130, 14) if compact else Vector2(216, 20))
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.color = Color("d9af68")
	card.body.add_child(rule)
	if skill:
		_center(card.body, Loc.t(BENEFITS[id]) % Skills.value(id, level), 21 if compact else 28, Color("f1c079"), UIStyle.body("bold"))
	_center(card.body, effect, 17 if compact else 22)
	if not warning.is_empty():
		_center(card.body, warning, 16 if compact else 19, Color("ffbd92"), UIStyle.body("bold"))
	return card

static func _confirm(host: Container, id: String, receipt: Dictionary, personal: Dictionary, session, compact: bool) -> Button:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()
	var choose := func(replace_id: String):
		session.request("choose", {"id": id, "receipt": receipt.id, "replace": replace_id})
	var full: bool = personal.equipped.size() >= Skills.slots(personal.receipts.size())
	var active: bool = personal.equipped.has(id)
	var action: Button
	if Skills.SKILLS.has(id) and full and not active:
		action = _replacement(personal.equipped, choose, true)
		action.text = Loc.t("Equip %s") % Loc.t(String(Skills.SKILLS[id][1])) + "…"
	else:
		var caption := Loc.t("Choose")
		if Skills.SKILLS.has(id):
			caption = Loc.t("Upgrade %s" if active else "Equip %s") % Loc.t(String(Skills.SKILLS[id][1]))
		action = UIStyle.button(caption, choose.bind(""), true)
	action.name = "RewardConfirm"
	action.set_meta("key", "confirm:" + id)
	action.icon = UIStyle.glyph("swap" if action is MenuButton else "check", 19 if compact else 25)
	action.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	action.add_theme_constant_override("h_separation", 15)
	action.custom_minimum_size = Vector2(270, 46) if compact else Vector2(316, 64)
	action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	StationKit.shrink(action, 16 if compact else 22, 15, 6)
	host.add_child(action)
	return action

static func _offer(body: VBoxContainer, personal: Dictionary, session, shield: bool, confirm: Container, compact := false) -> void:
	var receipt: Dictionary = personal.pending[0]
	var bout: Dictionary = Ladder.bout(int(receipt.bout))
	var boss_title := Ladder.foe_name(bout.get("foes", []))
	var line := boss_title + "   ◆   " + Loc.t("Boss reward")
	if personal.pending.size() > 1:
		line += "   ·   " + Loc.t("%d pending. You can return to the coach when you are ready.") % personal.pending.size()
	_center(body, line.to_upper(), 15 if compact else 18, Color("edc384"), _spaced(compact))
	var skills_only: bool = receipt.offer.all(func(id): return Skills.SKILLS.has(id))
	_center(body, Loc.t("Choose one skill" if skills_only else "Choose one reward"), 34 if compact else 55, Color("ffe1a3"), UIStyle.serif(2))
	var detail := _center(body, "", 18 if compact else 24)
	detail.name = "RewardHint"
	if not compact:
		var breath := Control.new()
		breath.custom_minimum_size.y = 5
		body.add_child(breath)
	var grid := _cards(body)
	grid.name = "RewardStandards"
	grid.add_theme_constant_override("h_separation", 12 if compact else 22)
	var group := ButtonGroup.new()
	var initial: Callable
	for id in receipt.offer:
		var card := _standard(id, int(personal.ranks.get(id, 0)) + 1, shield, compact)
		card.button_group = group
		grid.add_child(card)
		if card.disabled:
			continue
		var preview := func():
			card.button_pressed = true
			if Skills.FINISHES.has(id):
				detail.text = Loc.t("A cosmetic finish for this boss and campaign lap.")
			elif _inactive(id, shield):
				detail.text = Loc.t("Inactive · needs a working shield")
			elif personal.equipped.has(id):
				detail.text = Loc.t("Defeat a boss and choose one reward. Equipped skills trigger automatically in campaign fights.")
			elif personal.equipped.size() >= Skills.slots(personal.receipts.size()):
				detail.text = Loc.t("All slots are full. Choose which skill to replace.")
			else:
				detail.text = Loc.t("Your choice fills the open slot and activates automatically in campaign fights.")
			detail.set_meta("preview", id)
			detail.add_theme_color_override("font_color", StationKit.BAD if _inactive(id, shield) else UIStyle.TEXT)
			var action := _confirm(confirm, id, receipt, personal, session, compact)
			for pick in grid.get_children():
				if not pick.disabled and grid.columns == 3:
					pick.focus_neighbor_bottom = pick.get_path_to(action)
			action.focus_neighbor_top = action.get_path_to(card)
		card.pressed.connect(preview)
		if not initial.is_valid():
			initial = preview
			card.set_meta("start", true)
	if initial.is_valid():
		initial.call()
	else:
		detail.text = Loc.t("%d pending. You can return to the coach when you are ready.") % personal.pending.size()

static func _collection(body: VBoxContainer, personal: Dictionary, session, shield: bool) -> void:
	var slots := Skills.slots(personal.receipts.size())
	if not personal.ranks.is_empty():
		body.add_child(HSeparator.new())
		var full: bool = personal.equipped.size() >= slots
		var hint := ""
		if full and personal.ranks.size() > slots:
			hint = Loc.t("All slots are full. Choose which skill to replace.")
		elif slots < 3 and not personal.equipped.is_empty():
			hint = Loc.t("Slots unlock at your first, second, and fourth boss wins.")
		_section(body, Loc.t("Unlocked skills"), hint)
		var grid := _cards(body, personal.ranks.size())
		for id in personal.ranks:
			var equipped: bool = personal.equipped.has(id)
			var change := func(replace_id: String):
				session.request("equip", {"id": id, "replace": replace_id, "equipped": not equipped})
			var action := _replacement(personal.equipped, change) if full and not equipped else UIStyle.button("Unequip" if equipped else "Equip", change.bind(""))
			_card(grid, id, int(personal.ranks[id]), shield, action, "Equipped" if equipped else "In reserve")
	if not personal.trophies.is_empty():
		_section(body, Loc.t("Trophy finishes: %d") % personal.trophies.size())
		for receipt in personal.trophies.keys().slice(-16):
			var bits: PackedStringArray = String(receipt).split("/")
			var bout := Ladder.bout(bits[2].to_int())
			var title := Ladder.foe_name(bout.get("foes", []))
			var finish := String(Skills.FINISHES[personal.trophies[receipt]])
			_text(body, "%s · %s · %s" % [title, Loc.t(finish), bits[1]])
