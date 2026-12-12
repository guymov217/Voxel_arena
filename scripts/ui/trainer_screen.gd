class_name TrainerScreen
extends VBoxContainer

const Art = preload("res://scripts/ui/workshop_ui.gd")
const EMBLEM := {"vis":"weight", "ictus":"blow", "spiritus":"wind", "corium":"durable",
	"sanguis":"drop", "firmitas":"footing", "virtus":"trophy"}
## Select a session, compare its effect with the current training and confirm
## the price once. Training owns all session rules, limits and prices.

## The six abilities on a hexagon: rings, the cap this bout, what he has, and
## what one more session would give (`ghost`).
class Radar extends Control:
	var ids: Array = []
	var selected := 0
	var compact := false
	var titles: Array = []
	var levels: Array = []      # the polygon as drawn (tweened)
	var target: Array = []
	var caps: Array = []
	var ghost: Array = []       # projected levels when a session is available
	var scale_max := 45.0
	var pulse_i := -1
	var pulse_t := 0.0
	var _tw: Tween = null

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(170, 132)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_target(values: Array, animate := true) -> void:
		target = values.duplicate()
		if levels.is_empty():
			levels = values.duplicate()
		if not animate or not is_inside_tree():
			levels = values.duplicate()
			queue_redraw()
			return
		var from := levels.duplicate()
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_method(func(t: float):
			for i in from.size():
				levels[i] = lerpf(float(from[i]), float(target[i]), t)
			queue_redraw(), 0.0, 1.0, 0.7)

	func pulse(i: int) -> void:
		pulse_i = i
		pulse_t = 0.0
		var tw := create_tween()
		tw.tween_method(func(t: float):
			pulse_t = t
			queue_redraw(), 0.0, 1.0, 0.8)
		tw.tween_callback(func(): pulse_i = -1)

	func _pt(i: int, frac: float, radius: float, c: Vector2) -> Vector2:
		var a := -PI * 0.5 + TAU * float(i) / float(ids.size())
		return c + Vector2(cos(a), sin(a)) * radius * frac

	func _draw() -> void:
		var n := ids.size()
		if n < 3:
			return
		var c := size * 0.5
		var font := UIStyle.body("bold")
		var px := 15 if compact else 21
		var widest := 0.0
		for title in titles:
			widest = maxf(widest, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var margin := minf(widest + 14.0, size.x * 0.34)
		var radius := minf(size.x * 0.5 - margin, size.y * 0.5 - px * 1.9)
		if radius < 8:
			return
		var ring := Color(UIStyle.BRONZE_DARK, 0.55)
		for k in [0.25, 0.5, 0.75, 1.0]:
			var pts := PackedVector2Array()
			for i in n:
				pts.append(_pt(i, k, radius, c))
			pts.append(pts[0])
			draw_polyline(pts, ring if k < 1.0 else Color(UIStyle.BRONZE, 0.5), 1.0)
		for i in n:
			draw_line(c, _pt(i, 1.0, radius, c), Color(UIStyle.BRONZE_DARK, 0.5), 1.0)
		# The dashed polygon is the current bout limit, including the demo cap.
		var capp := PackedVector2Array()
		for i in n:
			capp.append(_pt(i, float(caps[i]) / scale_max, radius, c))
		for i in n:
			if capp[i] != capp[(i + 1) % n]:
				draw_dashed_line(capp[i], capp[(i + 1) % n], Color(UIStyle.GOLD, 0.7), 1.5, 5.0)
		var poly := PackedVector2Array()
		for i in n:
			poly.append(_pt(i, float(levels[i]) / scale_max, radius, c))
		# A new character may have one or no trained axes. Fill each non-empty
		# wedge separately so coincident points at the centre remain well defined.
		for i in n:
			var a := poly[i]
			var b := poly[(i + 1) % n]
			if absf((a - c).cross(b - c)) > 0.1:
				draw_colored_polygon(PackedVector2Array([c, a, b]), Color("91632d"))
		if not ghost.is_empty():
			var point := _pt(selected, float(ghost[selected]) / scale_max, radius, c)
			for j in [(selected + 1) % n, (selected + n - 1) % n]:
				var p := poly[j]
				if absf((point - p).cross(poly[selected] - p)) > 0.1:
					draw_colored_polygon(PackedVector2Array([p, point, poly[selected]]), Color(StationKit.GOOD, 0.55))
				draw_line(p, point, StationKit.GOOD, 3.0, true)
			draw_circle(point, 4.0, StationKit.GOOD)
		var closed := poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, UIStyle.GOLD, 2.5, true)
		for i in n:
			draw_circle(poly[i], 3.7, UIStyle.GOLD_LIGHT)
		if pulse_i >= 0:
			draw_arc(poly[pulse_i], 6.0 + 26.0 * pulse_t, 0.0, TAU, 32, Color(UIStyle.GOLD_LIGHT, 1.0 - pulse_t), 2.5)
		for i in n:
			var p := _pt(i, 1.0, radius + px * 1.2, c)
			var offset := 0.5 if i in [0, 3] else (1.0 if i > 3 else 0.0)
			var available := size.x if i in [0, 3] else minf(p.x, size.x - p.x)
			var fs := px
			var width := font.get_string_size(titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			while width > available and fs > 12:
				fs -= 1
				width = font.get_string_size(titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x := clampf(p.x - width * offset, 0, size.x - width)
			draw_string(font, Vector2(x, p.y + fs * 0.33), titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, StationKit.GOOD if i == selected else Color("e8d3b5"))

class SessionBar extends StationKit.Bar:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("65544665"))
		draw_rect(Rect2(0, 0, value * size.x, size.y), UIStyle.GOLD)
		if ghost > value:
			draw_rect(Rect2(value * size.x, 0, (ghost - value) * size.x, size.y), StationKit.GOOD)
		draw_rect(Rect2(cap * size.x - 1, -4, 2, size.y + 8), Color("dfc28c"))

var menu: Control
var inner := Vector2(1392, 768)
var compact := false
var stage_n := 1
var st: Dictionary = {}
var purse: StationKit.Purse
var radar: Radar
var selected := "vis"
var entries := {}
var tabs: HFlowContainer
var body := HBoxContainer.new()
var foot := VBoxContainer.new()
var effect: Label
var projected: Label
var next: Label
var description: Label
var limit: Label
var cta: Button
var _spent := false

static func build(m: Control, v: VBoxContainer) -> TrainerScreen:
	var s := TrainerScreen.new()
	s.menu = m
	var leave: Button = null
	if v.get_child_count() > 0 and v.get_child(0) is Button:
		leave = v.get_child(0)
		v.remove_child(leave)
	StationKit.take_msg(m, v)
	v.add_child(s)
	s.setup(leave)
	return s

func setup(leave: Button) -> void:
	inner = StationKit.shop_size(menu.panel, menu.get_viewport_rect().size)
	compact = inner.y < 640 or inner.x < 1140
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6 if compact else 12)
	stage_n = _stage()
	st = menu.training_stats()
	var line: Dictionary = menu.station_note
	menu.station_note = {}
	selected = line.get("ability", "vis")
	if selected == "virtus" and Training.cap("virtus", stage_n) == 0:
		selected = "vis"
	purse = StationKit.shop_head(self, menu, "The trainer", "training", leave, compact)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18 if compact else 42)
	add_child(body)
	add_child(foot)
	_draw_page()
	StationKit.show_note(menu, purse, line)
	if int(line.get("axis", -1)) >= 0 and radar:
		radar.pulse(int(line.axis))
	if not menu.in_yard() and leave == null:
		add_child(StationKit.button("Back", func(): menu.show_screen("yard")))

func _stage() -> int:
	return menu._market_at().x

func _clear(host: Control) -> void:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()

func _tab(id: String) -> void:
	if id == "skills":
		menu._open_evo_coach()
		return
	if (id == "virtus") != (selected == "virtus"):
		selected = "virtus" if id == "virtus" else "vis"
		_draw_page()
	if StationKit.keys_on:
		entries[selected].button.grab_focus()

func _label(parent: Control, text: String, px: int, ink := UIStyle.TEXT) -> Label:
	var l := UIStyle.label(text, px, ink)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func _scroll() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	body.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	scroll.add_child(col)
	return col

func _draw_page() -> void:
	var permanent := selected == "virtus"
	var items := [["sessions", "Training sessions"]]
	if menu.evo_skill_session.active() and menu.in_yard():
		items.append(["skills", "Combat skills"])
	if Training.cap("virtus", stage_n) > 0:
		items.append(["virtus", "Virtus"])
	if tabs:
		remove_child(tabs)
		tabs.queue_free()
	tabs = StationKit.shop_tabs(items, "virtus" if permanent else "sessions", _tab, compact)
	if not CampaignRun.unbroken() and not Edition.demo():
		tabs.get_child(0).tooltip_text = Loc.t("Virtus") + " · " + Loc.t("Only for the Unbroken (Ironman)")
	add_child(tabs)
	move_child(tabs, body.get_index())
	_clear(body)
	entries.clear()
	var list := _scroll()
	list.get_parent().size_flags_stretch_ratio = 1.32
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 30 if compact else 44
	list.add_child(header)
	var heading := _label(header, Loc.t("Ability").to_upper(), 14 if compact else 18, UIStyle.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.add_theme_font_override("font", UIStyle.body("bold"))
	limit = _label(header, "", 14 if compact else 18, UIStyle.GOLD)
	limit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	limit.size_flags_stretch_ratio = 2.5
	limit.add_theme_font_override("font", UIStyle.body("bold"))
	for id in (["virtus"] if permanent else Training.ORDER):
		_row(list, id)
	var divider := ColorRect.new()
	divider.color = Color(UIStyle.GOLD, 0.32)
	divider.custom_minimum_size.x = 1
	body.add_child(divider)
	var preview := _scroll()
	preview.add_theme_constant_override("separation", 6 if compact else 12)
	radar = null
	if permanent:
		var medal := TextureRect.new()
		medal.texture = UIStyle.glyph("trophy", 80 if compact else 142)
		medal.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		preview.add_child(medal)
	else:
		radar = Radar.new()
		radar.compact = compact
		radar.custom_minimum_size.y = 138 if compact else 228
		preview.add_child(radar)
		radar.scale_max = Training.STEP
		var now := []
		var prev: Dictionary = menu.trainer_prev
		for id in Training.ORDER:
			radar.ids.append(id)
			radar.titles.append(Loc.t(Training.ABILITIES[id].title))
			radar.caps.append(Training.cap(id, stage_n))
			radar.scale_max = maxf(radar.scale_max, maxf(radar.caps[-1], Training.level(st, id)))
			now.append(float(Training.level(st, id)))
			if not prev.is_empty():
				radar.levels.append(float(Training.level(prev, id)))
		radar.set_target(now, not prev.is_empty())
	menu.trainer_prev = {}
	next = _label(preview, "", 14 if compact else 18, UIStyle.GOLD)
	next.add_theme_font_override("font", UIStyle.body("bold"))
	var comparison := HFlowContainer.new()
	comparison.alignment = FlowContainer.ALIGNMENT_CENTER
	comparison.add_theme_constant_override("h_separation", 10 if compact else 19)
	preview.add_child(comparison)
	effect = _label(comparison, "", 24 if compact else 35, Color("ffe1a3"))
	effect.add_theme_font_override("font", UIStyle.serif(1))
	projected = _label(comparison, "", 24 if compact else 35, StationKit.GOOD)
	projected.add_theme_font_override("font", UIStyle.body("bold"))
	for item in [effect, projected]:
		item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		item.autowrap_mode = TextServer.AUTOWRAP_OFF
	description = _label(preview, "", 17 if compact else 24)
	_select(selected)

func _cell(parent: Control, text: String, width: float, px: int, ink: Color) -> Label:
	var label := _label(parent, text, px, ink)
	label.custom_minimum_size.x = width
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func _row(parent: Control, id: String) -> void:
	var ability: Dictionary = Training.ABILITIES[id]
	var lv := Training.level(st, id)
	var cap := Training.cap(id, stage_n)
	var maximum := int(ability.max)
	var title := Loc.t(ability.title)
	var cost := Training.price(st, id)
	var btn := StationKit.button("", _select.bind(id))
	btn.name = "Ability_" + id
	btn.focus_mode = Control.FOCUS_ALL
	btn.set_meta("key", "ability:" + id)
	# Keep the full-width selector inside its scroll viewport on hover.
	btn.set_meta("ui_hooked", true)
	btn.pressed.connect(func(): Sfx.ui("tick"))
	btn.custom_minimum_size.y = 48 if compact else 70
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL if id != "virtus" else Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.toggle_mode = true
	btn.accessibility_name = "%s · %s · +%d%%" % [title, ability.name, Training.shown(id, lv)]
	btn.accessibility_description = Loc.t(ability.desc) + " · " + (Loc.t("%d denarii") % cost)
	btn.tooltip_text = btn.accessibility_description
	# Mouse hover previews an axis, without changing the purchase target.
	btn.mouse_entered.connect(func():
		if not StationKit.keys_on:
			_project(id))
	btn.mouse_exited.connect(func(): _project(selected))
	btn.focus_entered.connect(func():
		if StationKit.keys_on and selected != id:
			_select(id))
	parent.add_child(btn)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var plate := StyleBoxFlat.new()
		var active: bool = state in ["pressed", "hover_pressed"]
		plate.bg_color = Color(UIStyle.GOLD, 0.07 if state.begins_with("hover") else 0.0)
		plate.border_width_bottom = 1
		plate.border_width_left = 4 if active else 0
		plate.border_color = UIStyle.GOLD if active else Color(UIStyle.GOLD, 0.32)
		btn.add_theme_stylebox_override(state, plate)
	var shade := UIStyle.gradient(btn, [Color("b577323e"), Color("cc843610")], [0, 1])
	var row := HBoxContainer.new()
	row.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gap := 8 if compact else 16
	row.offset_left = gap
	row.offset_right = -gap
	row.add_theme_constant_override("separation", gap)
	btn.add_child(row)
	if inner.x >= 875:
		var emblem := Art.picture(EMBLEM[id], 21 if compact else 28)
		emblem.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(emblem)
	var name_l := _cell(row, title, inner.x * 0.113, 17 if compact else 24, UIStyle.TEXT)
	name_l.add_theme_font_override("font", UIStyle.serif(1))
	if inner.x >= 800:
		_cell(row, ability.name, 65 if compact else 90, 15 if compact else 20, Color("d8c9b3"))
	var bar := SessionBar.new(7 if compact else 9)
	bar.value = float(lv) / maximum
	bar.cap = float(cap) / maximum
	row.add_child(bar)
	var level := _cell(row, "+%d%%" % Training.shown(id, lv), 48 if compact else 68, 17 if compact else 24, UIStyle.GOLD)
	level.add_theme_font_override("font", UIStyle.body("bold"))
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var price := _cell(row, "%d d." % cost if lv < maximum else "—", 56 if compact else 82, 15 if compact else 20, UIStyle.MUTED)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.minimum_size_changed.connect(func(): btn.custom_minimum_size.y = maxf(48 if compact else 70, row.get_combined_minimum_size().y + 8))
	entries[id] = {"button": btn, "bar": bar, "shade": shade, "title": name_l}

func _project(id: String) -> void:
	if not radar or id == "virtus":
		return
	radar.selected = Training.ORDER.find(id)
	radar.ghost = []
	if not Training.buy(st, id, stage_n, menu.coins()).has("error"):
		radar.ghost = radar.target.duplicate()
		radar.ghost[radar.selected] = Training.level(st, id) + Training.step(id)
	radar.queue_redraw()

func _select(id: String) -> void:
	selected = id
	var skill: Dictionary = Training.ABILITIES[id]
	var title := Loc.t(skill.title)
	var lv := Training.level(st, id)
	var cap := Training.cap(id, stage_n)
	var gain := Training.step(id)
	var coins: int = menu.coins()
	var offer := Training.buy(st, id, stage_n, coins)
	var available := not offer.has("error")
	var cost := Training.price(st, id)
	for key in entries:
		var entry: Dictionary = entries[key]
		var active: bool = key == id
		var b: Button = entry.button
		b.set_pressed_no_signal(active)
		if active:
			b.set_meta("start", true)
		elif b.has_meta("start"):
			b.remove_meta("start")
		entry.shade.visible = active
		entry.title.add_theme_color_override("font_color", UIStyle.GOLD if active else UIStyle.TEXT)
		entry.bar.ghost = float(lv + gain) / float(skill.max) if active and available else -1.0
		entry.bar.queue_redraw()
	_project(id)
	limit.text = (Loc.t("Bout %d · current limit +%d%%") % [stage_n, Training.shown(id, cap)]).to_upper()
	next.text = (Loc.t("Next session · %s") % skill.name).to_upper() if lv < int(skill.max) else Loc.t("Mastered")
	effect.text = "%s   +%d%%" % [title, Training.shown(id, lv)]
	projected.visible = lv < int(skill.max)
	projected.text = "→   +%d%%" % Training.shown(id, lv + gain) if projected.visible else ""
	projected.add_theme_color_override("font_color", StationKit.GOOD if available else UIStyle.MUTED)
	description.text = Loc.t(skill.desc)
	var caption := Loc.t("Train · %d denarii") % cost
	if not available:
		if lv >= int(skill.max):
			caption = Loc.t("Mastered")
		elif lv >= cap:
			caption = Loc.t("Wait for bout %d") % Training.bout_for(lv + gain) if not Edition.demo() or lv < Training.DEMO_MAX else Loc.t("The rest of the training is in the full game")
		else:
			description.text += "\n" + Loc.t(offer.error)
	_clear(foot)
	cta = StationKit.button(caption, _buy.bind(id), true)
	cta.set_meta("key", "train:" + id)
	cta.icon = Art.icon(EMBLEM[id] if available else ("trophy" if lv >= int(skill.max) else "lock"), 19 if compact else 24)
	cta.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cta.disabled = not available
	cta.accessibility_description = effect.text + " " + projected.text + " · " + description.text
	StationKit.shop_footer(foot, coins, cost if lv < cap else 0, cta, compact)
	for entry in entries.values():
		entry.button.focus_neighbor_right = entry.button.get_path_to(cta)
	cta.focus_neighbor_left = cta.get_path_to(entries[id].button)
	cta.focus_neighbor_top = cta.focus_neighbor_left

func _buy(id: String) -> void:
	if _spent or id != selected or cta.disabled or not is_inside_tree():
		return
	_spent = true
	var current: Dictionary = menu.training_stats()
	var result := Training.buy(current, selected, _stage(), menu.coins())
	if result.has("error") or Training.level(current, selected) != Training.level(st, selected):
		menu.station_note = {"ability": selected, "warn": result.get("error", "")}
		menu.show_screen("trainer")
		return
	menu.trainer_prev = current
	menu.add_coins(-int(result.cost))
	menu.set_training_stats(result.stats)
	if int(result.stats[selected]) >= int(Training.ABILITIES[selected].max):
		Achievements.unlock("trained")
	menu.station_note = {"rise": "−%d" % int(result.cost), "axis": Training.ORDER.find(selected), "ability": selected}
	Sfx.play("thump", Vector3.ZERO, 0.7)
	menu.show_screen("trainer")
