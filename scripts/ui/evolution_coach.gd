extends RefCounted
## The coach shows planned effects and handles the oldest personal reward first.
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

static func build(menu, v: VBoxContainer) -> void:
	var session = menu.evo_skill_session
	var personal: Dictionary = session.profile()
	var shield := _has_shield(menu)
	var canvas := v.get_viewport_rect().size
	menu.panel.custom_minimum_size.x = minf(1296, canvas.x - 112)
	menu.panel.get_parent().size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var header := _row(v)
	var title := UIStyle.title("Combat skills", 37)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(title)
	if menu._can_evo_lesson():
		var lesson := UIStyle.button("Try the yard lesson", menu._start_evo_lesson)
		StationKit.shrink(lesson, 18, 16, 9)
		lesson.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(lesson)
	# Reuse the yard's actual way out, including its focus metadata and callback.
	var leave: Button
	for control in v.get_children():
		if control.has_meta("leave"):
			leave = control
			leave.reparent(header)
			leave.text = leave.text.trim_prefix("◀").strip_edges()
			for state in ["normal", "hover", "pressed"]:
				leave.remove_theme_stylebox_override(state)
			break
	if not leave:
		leave = UIStyle.button("Return to the yard", menu._close_overlay)
		leave.set_meta("leave", true)
		header.add_child(leave)
	leave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	StationKit.shrink(leave, 17, 16, 9)
	_text(v, Loc.t("Defeat a boss and choose one reward. Equipped skills trigger automatically in campaign fights."), 20)
	_summary(v, personal, shield)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	_style_choices(body, personal, session)
	if not personal.pending.is_empty():
		_offer(body, personal, session, shield)
	_collection(body, personal, session, shield)
	# Fit short collections exactly. Only the longer ones scroll, leaving the
	# equipped slots and way out in view even while browsing late-run skills.
	var fit := func():
		var limit := canvas.y - 164.0
		for node in v.get_children():
			if node != scroll:
				limit -= node.get_combined_minimum_size().y + 12
		scroll.custom_minimum_size.y = clampf(body.get_combined_minimum_size().y + 2, 120, limit)
	for node in v.get_children():
		if node != scroll:
			node.minimum_size_changed.connect(fit)
	body.minimum_size_changed.connect(fit)
	fit.call()

static func _summary(v: VBoxContainer, personal: Dictionary, shield: bool) -> void:
	var strip := StationKit.card(UIStyle.BRONZE_DARK, 1, 12, 4, StationKit.INSET_BG)
	v.add_child(strip)
	var line := _row(strip)
	var slots := Skills.slots(personal.receipts.size())
	var count := Loc.t("Equipped skills · %d/%d") % [personal.equipped.size(), slots]
	var status := _text(line, count, 21, UIStyle.GOLD)
	status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	for id in personal.equipped:
		line.add_child(VSeparator.new())
		var inactive := _inactive(id, shield)
		var text := _name(id, personal.ranks[id])
		if inactive:
			text += "\n" + Loc.t("Inactive · needs a working shield")
		_text(line, text, 19, StationKit.BAD if inactive else UIStyle.TEXT)
	if personal.equipped.is_empty():
		_text(line, Loc.t("Slots unlock at your first, second, and fourth boss wins."), 19, UIStyle.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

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
	var line := _section(body, Loc.t("Specialization"), Loc.t("Specialization affects future reward choices only. It grants no bonus by itself."))
	if not personal.style.is_empty():
		var clear := UIStyle.button("No preference", func(): session.request("style", {"id": ""}))
		StationKit.shrink(clear, 16)
		line.add_child(clear)
	var row := GridContainer.new()
	row.columns = Skills.STYLES.size()
	row.add_theme_constant_override("h_separation", 14)
	body.add_child(row)
	for style in Skills.STYLES:
		var selected: bool = style == personal.style
		var title := Loc.t(String(Skills.STYLES[style]))
		var b := UIStyle.button(("◆  " if selected else "") + title, func(): session.request("style", {"id": style}))
		b.set_meta("key", "family:" + style)
		b.tooltip_text = (Loc.t("Selected: %s") % title) if selected else title
		b.icon = _icon(style)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		b.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if selected else UIStyle.TEXT)
		b.add_theme_constant_override("h_separation", 12)
		var plate := StationKit.plate(UIStyle.GOLD if selected else UIStyle.BRONZE_DARK, 2 if selected else 1, 12, 5, Color("51391e") if selected else Color("2a211a"))
		b.add_theme_stylebox_override("normal", plate)
		b.add_theme_stylebox_override("hover", StationKit.plate(UIStyle.GOLD_LIGHT, 2, 12, 5, Color("493523")))
		row.add_child(b)
	for style in Skills.STYLES:
		_text(row, Loc.t(FAMILY_HINTS[style]), 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# Open a choice only on a card that actually needs one. The action is sent
# once, after selecting a target. A new reward may also be kept in reserve.
static func _replacement(equipped: Array, change: Callable, reward := false) -> Button:
	var pick := MenuButton.new()
	pick.flat = false
	pick.add_theme_font_override("font", UIStyle.serif(1, 700))
	pick.focus_mode = Control.FOCUS_ALL
	pick.text = Loc.t("Choose" if reward else "Equip") + "…"
	pick.tooltip_text = Loc.t("Choose a skill to replace")
	var popup := pick.get_popup()
	if reward:
		pick.add_theme_stylebox_override("normal", StationKit.plate(UIStyle.GOLD, 2, 12, 8, UIStyle.RED))
		popup.add_item(Loc.t("Save for later"))
		popup.set_item_metadata(0, "")
	for id in equipped:
		var caption := Loc.t("Replace %s") % Loc.t(String(Skills.SKILLS[id][1]))
		popup.add_item(caption)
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
	grid.columns = mini(3, count)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	parent.add_child(grid)
	return grid

static func _card(grid: GridContainer, id: String, level: int, shield: bool, action: Button, status := "") -> void:
	var skill := Skills.SKILLS.has(id)
	var family := String(Skills.SKILLS[id][0]) if skill else ""
	var tint := Color(CRESTS[family][0]) if skill else UIStyle.GOLD
	var card := StationKit.card(tint.darkened(0.36), 1, 17, 5, StationKit.CARD_BG.lerp(tint, 0.055))
	card.get_theme_stylebox("panel").border_width_top = 4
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
			var marker := _text(family_line, Loc.t(status), 18, Color("b6d586") if active else UIStyle.MUTED)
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
			_text(details, Loc.t("Inactive · needs a working shield"), 19, StationKit.BAD)
	else:
		_text(column, Loc.t(Skills.FINISHES[id]), 24, UIStyle.GOLD_LIGHT)
		_text(column, Loc.t("A cosmetic finish for this boss and campaign lap."))
	StationKit.shrink(action, 19, 12, 8)
	action.set_meta("key", "skill:" + id + ":" + action.text)
	if grid.columns != 1:
		UIStyle.push_down(column)
	action_parent.add_child(action)

static func _offer(body: VBoxContainer, personal: Dictionary, session, shield: bool) -> void:
	var receipt: Dictionary = personal.pending[0]
	var bout: Dictionary = Ladder.bout(int(receipt.bout))
	var boss_title := Ladder.foe_name(bout.get("foes", []))
	body.add_child(HSeparator.new())
	_section(body, Loc.t("Boss reward · %s") % boss_title, Loc.t("%d pending. You can return to the coach when you are ready.") % personal.pending.size())
	var full: bool = personal.equipped.size() >= Skills.slots(personal.receipts.size())
	var grid := _cards(body)
	for id in receipt.offer:
		var select := func(replace_id: String):
			session.request("choose", {"id": id, "receipt": receipt.id, "replace": replace_id})
		# A stale offer from an imported save can refer to an already maxed skill.
		var level := int(personal.ranks.get(id, 0)) + 1
		var swap: bool = full and level <= 2 and Skills.SKILLS.has(id) and not personal.equipped.has(id)
		var action := _replacement(personal.equipped, select, true) if swap else UIStyle.button("Choose", select.bind(""), true)
		action.disabled = level > 2
		_card(grid, id, mini(level, 2), shield, action)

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
