class_name StationKit
extends RefCounted
## What the yard's stalls are built from (the trader's table, the smith, the trainer, the
## physician): cards and a dark stage to show a thing on, the purse with its coins, a stat bar,
## the contents of the bag, the price that rises from the purse and the short
## red word when a deed cannot be done. Drawing only: what is bought, mended or taught is Menu's,
## as it was.

const CARD_BG := Color(0.1, 0.075, 0.055, 0.95)
const INSET_BG := Color(0.05, 0.04, 0.03, 0.92)
const GOOD := Color(0.62, 0.8, 0.45)
const BAD := Color(1.0, 0.55, 0.45)
const BLUE := Color(0.55, 0.72, 0.9)

## A framed panel: a card for a ware, a tile, a list's row.
static func card(border := UIStyle.BRONZE_DARK, width := 1, pad := 10, radius := 6, bg := CARD_BG) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", plate(border, width, pad, radius, bg))
	return c

static func plate(border := UIStyle.BRONZE_DARK, width := 1, pad := 10, radius := 6, bg := CARD_BG) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

## A small heading in bronze capitals (the serif of the inscriptions, UIStyle.label).
static func kicker(text: String, color := UIStyle.BRONZE, size := 12, shrink := false) -> Label:
	var l := UIStyle.label(Loc.t(text).to_upper(), size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	if shrink:
		# (It takes what width there is and is cut off with dots, never widening what it is in.)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## A ware's or a weapon's name in gold.
static func heading(text: String, size := 28) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UIStyle.serif(2, 700))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.GOLD)
	l.add_theme_color_override("font_outline_color", UIStyle.INK)
	l.add_theme_constant_override("outline_size", maxi(2, int(size / 12)))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func spacer(h := false) -> Control:
	var s := Control.new()
	if h:
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s

## The dark stage a 3D view stands on: a warm glow behind it, the thing, a tag in the corner and a
## hint on turning it. Returns the frame; `stage` is the view.
static func stage_frame(stage: Stage3D, tag := "", hint := "Drag to turn it") -> Control:
	var frame := PanelContainer.new()
	var st := plate(UIStyle.BRONZE_DARK, 1, 0, 8, INSET_BG)
	frame.add_theme_stylebox_override("panel", st)
	frame.clip_contents = true
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(240, 170)
	var layer := Control.new()
	layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(layer)
	var glow := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.34, 0.22, 0.1, 0.62))
	g.set_color(1, Color(0.34, 0.22, 0.1, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.58)
	gt.fill_to = Vector2(1.0, 0.0)
	gt.width = 256
	gt.height = 256
	glow.texture = gt
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(glow)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(stage)
	if tag != "":
		var t := UIStyle.label(Loc.t(tag).to_upper(), 12, UIStyle.BRONZE)
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", plate(UIStyle.BRONZE_DARK, 1, 6, 3, Color(0.05, 0.04, 0.03, 0.85)))
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tp.add_child(t)
		tp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
		tp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		layer.add_child(tp)
		frame.set_meta("tag", t)
	if hint != "":
		var h := UIStyle.label(Loc.t(hint), 12, UIStyle.MUTED)
		h.autowrap_mode = TextServer.AUTOWRAP_OFF
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
		h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		h.grow_vertical = Control.GROW_DIRECTION_BEGIN
		layer.add_child(h)
	frame.set_meta("layer", layer)
	return frame

## A button cut down to fit tight: the font and the padding smaller (the theme's own plates).
static func shrink(b: Button, font := 13, mx := 9.0, my := 4.0) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var base: StyleBox = b.get_theme_stylebox(st) if b.has_theme_stylebox_override(st) else UIStyle.theme().get_stylebox(st, "Button")
		if base is StyleBoxFlat:
			var c := (base as StyleBoxFlat).duplicate() as StyleBoxFlat
			c.content_margin_left = mx
			c.content_margin_right = mx
			c.content_margin_top = my
			c.content_margin_bottom = my
			b.add_theme_stylebox_override(st, c)
	b.add_theme_font_size_override("font_size", font)

## Tabs as pill buttons, ready to go into any container (a flow of the header's, a row).
## `items`: [[id, name, count_text]]. The current one is lit.
static func pill_buttons(items: Array, current: String, cb: Callable, small := false) -> Array:
	var out: Array = []
	for it in items:
		var id: String = it[0]
		var text := Loc.t(String(it[1]))
		if it.size() > 2 and String(it[2]) != "":
			text += "  " + String(it[2])
		var b := button(text, cb.bind(id), id == current)
		b.set_meta("key", "tab:" + id)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		if small:
			shrink(b)
		out.append(b)
	return out

## The pills in a flow of their own.
static func pills(items: Array, current: String, cb: Callable, small := false) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6 if small else 8)
	row.add_theme_constant_override("v_separation", 6 if small else 8)
	for b in pill_buttons(items, current, cb, small):
		row.add_child(b)
	return row

## Every yard counter keeps the same title, purse and exit in sight. The size
## returned here excludes Menu's panel padding. The pause visit uses it too.
static func shop_size(panel: Control, vp: Vector2) -> Vector2:
	panel.custom_minimum_size = Vector2(maxf(640.0, vp.x - 144.0), maxf(420.0, minf(vp.y - 80.0, vp.x * 0.62)))
	return panel.custom_minimum_size - Vector2(64, 52)

static func shop_head(parent: Control, menu: Control, title: String, leave: Button, compact: bool) -> Purse:
	var head := HBoxContainer.new()
	head.name = "ShopHeading"
	head.add_theme_constant_override("separation", 10 if compact else 20)
	parent.add_child(head)
	var name_ := heading(title, 25 if compact else 41)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(name_)
	if not compact:
		var who := UIStyle.label("", 19, UIStyle.MUTED)
		who.text = String(Save.get_value("name", "")) + "   ·   " + Loc.t("Bout %d") % menu._market_at().x
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		who.autowrap_mode = TextServer.AUTOWRAP_OFF
		who.custom_minimum_size.x = 210
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(who)
		head.add_child(VSeparator.new())
	var purse := Purse.new(menu.coins(), 20 if compact else 26)
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(purse)
	if leave:
		leave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		leave.add_theme_font_override("font", UIStyle.body("medium"))
		shrink(leave, 15 if compact else 19, 8, 5)
		head.add_child(leave)
	return purse

static func shop_tabs(items: Array, current: String, cb: Callable, compact := false) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6 if compact else 17)
	row.add_theme_constant_override("v_separation", 2)
	for b: Button in pill_buttons(items, current, cb, compact):
		var on: bool = b.get_meta("key") == "tab:" + current
		UIStyle.quiet(b)
		b.add_theme_font_override("font", UIStyle.body("bold" if on else "medium"))
		shrink(b, 16 if compact else 22, 6 if compact else 9, 4 if compact else 8)
		b.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if on else UIStyle.MUTED)
		var bar := plate(UIStyle.GOLD if on else Color(UIStyle.BRONZE_DARK, 0.55), 0, 0, 0, Color.TRANSPARENT)
		bar.border_width_bottom = 3 if on else 1
		bar.content_margin_left = 6 if compact else 9
		bar.content_margin_right = bar.content_margin_left
		bar.content_margin_top = 4 if compact else 8
		bar.content_margin_bottom = bar.content_margin_top
		b.add_theme_stylebox_override("normal", bar)
		row.add_child(b)
	return row

static func shop_footer(parent: Control, balance: int, cost: int, action: Button, compact: bool) -> HBoxContainer:
	parent.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.name = "ShopFooter"
	row.add_theme_constant_override("separation", 12 if compact else 20)
	parent.add_child(row)
	var unlimited := balance >= Save.UNLIMITED
	var need := cost - balance
	var text := Loc.t("Balance after · %s denarii") % coin_text(balance if unlimited else -need)
	if not unlimited and need > 0:
		text = Loc.t("You have %d · this costs %d (%d more needed)") % [balance, cost, need]
	var note := UIStyle.label(text, 16 if compact else 21, BAD if need > 0 and not unlimited else UIStyle.MUTED)
	note.name = "ProjectedBalance"
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)
	if action != null:
		action.custom_minimum_size = Vector2(200, 38) if compact else Vector2(310, 55)
		shrink(action, 15 if compact else 20, 12 if compact else 24, 5 if compact else 10)
		row.add_child(action)
	return row

## A purse as it reads: the number, or an infinity for the friends' (an Arena room's) which has no limit.
static func coin_text(n: int) -> String:
	return "∞" if n >= Save.UNLIMITED else str(n)

## The purse shows the available denarii. A number that changes counts to it, and flashes red
## (less) or green (more).
class Purse extends HBoxContainer:
	var value := 0
	var shown := 0.0
	var num: Label
	var unit: Label
	var _tw: Tween = null

	func _init(n := 0, px := 22) -> void:
		add_theme_constant_override("separation", 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		num = UIStyle.label(StationKit.coin_text(n), px, UIStyle.GOLD)
		num.add_theme_font_override("font", UIStyle.body("bold"))
		num.autowrap_mode = TextServer.AUTOWRAP_OFF
		add_child(num)
		unit = UIStyle.label(Loc.t("denarii"), maxi(11, px - 8), UIStyle.MUTED)
		unit.autowrap_mode = TextServer.AUTOWRAP_OFF
		unit.size_flags_vertical = Control.SIZE_SHRINK_END
		add_child(unit)
		value = n
		shown = float(n)

	func set_value(n: int, animate := true) -> void:
		if n == value:
			return
		var up := n > value
		var was := value
		value = n
		if not animate or not is_inside_tree() or n >= Save.UNLIMITED or was >= Save.UNLIMITED:
			shown = float(n)
			num.text = StationKit.coin_text(n)
			return
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_method(func(x: float):
			shown = x
			num.text = str(int(round(x))), shown, float(n), 0.45)
		num.add_theme_color_override("font_color", GOOD if up else BAD)
		_tw.parallel().tween_property(num, "theme_override_colors/font_color", UIStyle.GOLD, 0.7)

## A bar of a value 0..1, with the part about to be added drawn lighter after it (`ghost`), and a
## tick at `cap` (what is allowed): the abilities, a weapon's four numbers.
class Bar extends Control:
	var value := 0.0
	var ghost := -1.0
	var cap := -1.0
	var fill := UIStyle.GOLD
	var back := Color(0, 0, 0, 0.55)
	var _tw: Tween = null

	func _init(h := 8.0, colour := UIStyle.GOLD) -> void:
		custom_minimum_size = Vector2(40, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill = colour

	func set_value(v: float, animate := true) -> void:
		v = clampf(v, 0.0, 1.0)
		if not animate or not is_inside_tree():
			value = v
			queue_redraw()
			return
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_method(func(x: float):
			value = x
			queue_redraw(), value, v, 0.5)

	func _draw() -> void:
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), back)
		if ghost > value:
			draw_rect(Rect2(0, 0, size.x * clampf(ghost, 0.0, 1.0), h), Color(fill, 0.38))
		draw_rect(Rect2(0, 0, size.x * clampf(value, 0.0, 1.0), h), fill)
		if cap >= 0.0:
			var x := size.x * clampf(cap, 0.0, 1.0)
			draw_rect(Rect2(x - 1.0, -2.0, 2.0, h + 4.0), Color(UIStyle.TEXT, 0.85))

## A line a ware's price: "30 denarii" in gold, in red when he cannot pay.
static func price(n: int, can: bool, size := 20) -> Label:
	var l := UIStyle.label("%d %s" % [n, Loc.t("denarii")], size, UIStyle.GOLD if can else BAD)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

## A text that rises from a point and fades (a price paid, a gain): over the whole menu.
static func rise(host: Control, at: Vector2, text: String, colour := UIStyle.GOLD, size := 20) -> void:
	var l := UIStyle.label(text, size, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.top_level = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 50
	l.add_theme_color_override("font_outline_color", UIStyle.INK)
	l.add_theme_constant_override("outline_size", 5)
	host.add_child(l)
	l.global_position = at
	var tw := l.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "global_position:y", at.y - 46.0, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)

## The frames a screen just built needs before its places are known (the containers sort at the
## end of the frame): after them every control is where the player sees it.
static func _laid_out(host: Control) -> void:
	for i in 2:
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
		await host.get_tree().process_frame

## A text that rises from under a control (the purse), once the screen has been laid out.
static func rise_from(host: Control, anchor: Control, text: String, colour := BAD, size := 20) -> void:
	await _laid_out(host)
	if is_instance_valid(host) and is_instance_valid(anchor) and anchor.is_inside_tree():
		rise(host, anchor.get_global_position() + Vector2(0, 40), text, colour, size)

## The reason a deed could not be done ("Not enough denarii"): a short red line that hangs under a
## control (the purse), stays a moment and goes. Nothing is said in it but the reason.
static func warn(host: Control, anchor: Control, text: String) -> void:
	if text == "":
		return
	if host.has_meta("warn") and is_instance_valid(host.get_meta("warn")):
		(host.get_meta("warn") as Control).queue_free()
	var p := PanelContainer.new()
	var st := plate(BAD, 1, 9, 6, Color(0.16, 0.05, 0.04, 0.97))
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 5
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.top_level = true
	p.z_index = 55
	p.modulate.a = 0.0
	var l := UIStyle.label(Loc.t(text), 14, BAD)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	host.add_child(p)
	host.set_meta("warn", p)
	await _laid_out(host)
	if not is_instance_valid(p) or not is_instance_valid(anchor) or not anchor.is_inside_tree():
		if is_instance_valid(p):
			p.queue_free()
		return
	# (Its right edge under the control's, and never off the screen; a long reason is broken into
	# lines rather than left to run off it.)
	var room: Vector2 = host.get_viewport_rect().size
	var r := anchor.get_global_rect()
	var wide := minf(460.0, room.x - 40.0)
	p.reset_size()
	if p.size.x > wide:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wide - 18.0
		p.reset_size()
	p.global_position = Vector2(clampf(r.end.x - p.size.x, 8.0, maxf(8.0, room.x - p.size.x - 8.0)), minf(r.end.y + 4.0, maxf(8.0, room.y - p.size.y - 8.0)))
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_interval(2.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

## What Menu put over a stall's screen when it was drawn again after a deed that failed ("Not
## enough denarii", a bag too full): taken off the column, for the stall to show as a warning.
static func take_msg(m: Control, v: VBoxContainer) -> void:
	if v.get_child_count() > 0 and v.get_child(0) is Label:
		var msg: Label = v.get_child(0)
		m.station_note = {"warn": msg.text}
		v.remove_child(msg)
		msg.queue_free()

## What a deed left to be shown when its screen is drawn again (Menu's station_note): the price
## that rises from the purse, or why it could not be done. Spent here.
static func show_note(host: Control, purse: Control, note: Dictionary) -> void:
	if String(note.get("rise", "")) != "":
		rise_from(host, purse, String(note.rise), BAD)
	if String(note.get("warn", "")) != "":
		warn(host, purse, String(note.warn))

## A soft tick for a thing chosen from a list.
static func tick() -> void:
	if Sfx:
		Sfx.play("tick", Vector3.ZERO, 0.4)

## Briefly brighten the changed slot or purchase button.
static func pulse(c: Control) -> void:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return
	# Brighten the text in place so adjacent numbers stay legible in a full bag.
	c.modulate = Color(1.45, 1.35, 1.2)
	c.create_tween().set_trans(Tween.TRANS_SINE).tween_property(c, "modulate", Color.WHITE, 0.32)

## What a bag takes of a ware, for the player to read: {have, max (the most of it he can hold),
## more (how many more fit now), why}. `why` is "" while some fit, "most" when he already holds the
## most of it, "slots" when it would be a new kind and every slot of the bag is taken.
static func carry_of(kit: Dictionary, id: String) -> Dictionary:
	var have := int(kit.get(id, 0))
	var most := Throwables.stack_max(id)
	var why := ""
	if have >= most:
		why = "most"
	elif not Throwables.bag_has_room(kit, id):
		why = "slots"
	return {"have": have, "max": most, "more": 0 if why != "" else most - have, "why": why}

## The sentence for it: how many he carries and how many more fit, or why none do.
static func carry_line(c: Dictionary) -> String:
	match String(c.why):
		"most":
			return Loc.t("Carrying %d of %d · the most you can hold") % [int(c.have), int(c.max)]
		"slots":
			return Loc.t("All %d slots are taken · nothing new fits") % Throwables.BAG_KINDS
	return Loc.t("Carrying %d of %d · room for %d more") % [int(c.have), int(c.max), int(c.more)]

## The short form, for a button or a warning, when none fit ("" when some do).
static func carry_short(c: Dictionary) -> String:
	match String(c.why):
		"most":
			return Loc.t("Most you can hold (%d)") % int(c.max)
		"slots":
			return Loc.t("All %d slots are taken") % Throwables.BAG_KINDS
	return ""

## Ordered by the same hotkeys as the HUD. List only occupied slots so empty
## inventory space never competes with the next decision.
static func bag_strip(kit: Dictionary, size := 54, show_labels := true) -> HBoxContainer:
	var compact := size < 45
	var row := HBoxContainer.new()
	row.name = "BagContents"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4 if compact else 7)
	row.add_child(col)
	var bar := Throwables.hotbar_of(kit)
	var slots := []
	var table: Dictionary = Data.shop.get("throwables", {})
	if show_labels:
		var title := HBoxContainer.new()
		col.add_child(title)
		var heading := kicker("Your bag", UIStyle.GOLD, 15 if compact else 19, true)
		heading.add_theme_font_override("font", UIStyle.body("bold"))
		title.add_child(heading)
		var count := UIStyle.label("%d / %d" % [bar.size(), Throwables.BAG_KINDS], 15 if compact else 18, UIStyle.TEXT)
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.add_child(count)
		row.tooltip_text = Loc.t("Keys 1 to 9 take a ware in hand in the fight.")
		if bar.is_empty():
			col.add_child(UIStyle.label(row.tooltip_text, 14 if compact else 16, UIStyle.MUTED))
	var list := GridContainer.new()
	list.columns = clampi(bar.size(), 1, 3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation", 10 if compact else 22)
	list.add_theme_constant_override("v_separation", 1 if compact else 3)
	col.add_child(list)
	for i in bar.size():
		var id := String(bar[i])
		var item := Loc.t(String(table[id].name))
		var quantity := int(kit[id])
		var slot := HBoxContainer.new()
		slot.name = "BagSlot%d" % (i + 1)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_constant_override("separation", 3 if compact else 6)
		slot.tooltip_text = "%d   %s   ×%d" % [i + 1, item, quantity]
		slot.accessibility_name = slot.tooltip_text
		list.add_child(slot)
		slots.append(slot)
		var fields := [str(i + 1), item, "×%d" % quantity]
		for idx in fields.size():
			if idx == 1:
				Thumbs.preview_item(slot, id, 22 if compact else 26)
			var label := UIStyle.label(fields[idx], 14 if compact else 19, [UIStyle.GOLD, UIStyle.TEXT, UIStyle.MUTED][idx])
			label.name = ["Hotkey", "ItemName", "Quantity"][idx]
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if idx == 1:
				label.clip_text = true
				label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				label.add_theme_font_override("font", UIStyle.body("bold"))
			slot.add_child(label)
	row.set_meta("slots", slots)
	row.set_meta("order", bar)
	return row

# ---------- The keys and the pad ----------
# The stalls were made for the mouse: a card is clicked, a tab pressed. A man with only the keys or a
# pad (the Deck's sticks and buttons) reaches them too: every card takes the focus (the arrows or the
# stick go from one to the next), Enter, Space or the pad's A picks it, a ring shows where it is, and
# what he had in hand stays in hand when the part of the screen it is in is drawn again.

## Whether the last thing he used was a key or a button of the pad, not the mouse: then a ring is drawn
## where the keys are, and a stall that opens takes the focus.
static var keys_on := false
const LIT := Color(1.1, 1.06, 1.0)

## The pad's A accepts and its B cancels in the menus: the engine's own ui_accept and ui_cancel have the
## keys (and the sticks and the D-pad for moving), not these two buttons, so a man on a pad could reach
## a button and not press it. (Fights have their own actions on them: the menus are not open then.)
static func pad_menu_keys() -> void:
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = pair[1]
		if InputMap.has_action(pair[0]) and not InputMap.action_has_event(pair[0], ev):
			InputMap.action_add_event(pair[0], ev)

## Menu hands every input to it: a key or a pad's button says the keys are in use, the mouse moving
## or clicking says they are not.
static func note_input(e: InputEvent) -> void:
	var on := keys_on
	if e is InputEventKey:
		if e.pressed and not e.is_echo():
			on = true
	elif e is InputEventJoypadButton:
		if e.pressed:
			on = true
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) > 0.6:
			on = true
	elif e is InputEventMouseButton:
		on = false
	elif e is InputEventMouseMotion:
		if e.relative.length() > 0.5:
			on = false
	if on == keys_on:
		return
	keys_on = on
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for c in tree.get_nodes_in_group("pick_card"):
			_ring(c as Control)

## The ring round a card the keys have reached: a thicker, lighter border with a glow, drawn only
## while he uses the keys (the mouse shows where it is by itself).
static func _ring(c: Control) -> void:
	if c == null or not is_instance_valid(c) or not c.has_meta("plain"):
		return
	var plain: StyleBox = c.get_meta("plain")
	if c.has_focus() and keys_on and plain is StyleBoxFlat:
		var st := (plain as StyleBoxFlat).duplicate() as StyleBoxFlat
		st.border_color = UIStyle.GOLD_LIGHT
		st.set_border_width_all(maxi(3, (plain as StyleBoxFlat).border_width_left + 1))
		st.shadow_color = Color(UIStyle.GOLD_LIGHT, 0.45)
		st.shadow_size = 6
		c.add_theme_stylebox_override("panel", st)
	else:
		c.add_theme_stylebox_override("panel", plain)

## A card (a tile, a row) that is picked by a click, or with the keys and the pad: it takes the focus,
## Enter, Space or the pad's A picks it, it lights under the mouse and wears the ring where the keys
## are. `key` names it for the focus to find it again when the part of the screen it is in is drawn
## again (`keep_focus`).
static func pickable(c: Control, cb: Callable, key := "") -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.focus_mode = Control.FOCUS_ALL
	if key != "":
		c.set_meta("key", key)
	if c is PanelContainer and c.has_theme_stylebox_override("panel"):
		c.set_meta("plain", c.get_theme_stylebox("panel"))
		c.add_to_group("pick_card")
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			cb.call()
		elif e.is_action_pressed("ui_accept"):
			c.accept_event()
			cb.call())
	c.mouse_entered.connect(func(): c.modulate = LIT)
	c.mouse_exited.connect(func(): c.modulate = Color.WHITE)
	c.focus_entered.connect(func(): _ring(c))
	c.focus_exited.connect(func(): _ring(c))

## The bold ring a button the keys have reached wears (the theme's own is a hair of a line).
static func _ring_box() -> StyleBoxFlat:
	var r := StyleBoxFlat.new()
	r.draw_center = false
	r.border_color = UIStyle.GOLD_LIGHT
	r.set_border_width_all(3)
	r.set_corner_radius_all(4)
	r.set_expand_margin_all(3)
	r.shadow_color = Color(UIStyle.GOLD_LIGHT, 0.35)
	r.shadow_size = 5
	return r

const MIN_BUTTON_H := 32.0

## A button of the stalls: the theme's, not less than a hand can hit (MIN_BUTTON_H), its words legible
## when it is off (they say why), and the bold ring where the keys are (not after a click).
static func button(text: String, cb: Callable, primary := false) -> Button:
	var b := UIStyle.button(text, cb, primary)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, MIN_BUTTON_H)
	b.add_theme_color_override("font_disabled_color", Color(UIStyle.MUTED, 0.75))
	b.focus_entered.connect(func(): b.add_theme_stylebox_override("focus", _ring_box() if keys_on else StyleBoxEmpty.new()))
	return b

## Whether the keys can reach it now.
static func _focusable(c: Control) -> bool:
	# (Only what the keys reach: the 3D view of a stall takes the focus by a click and no more.)
	return c.is_visible_in_tree() and c.get_focus_mode_with_override() == Control.FOCUS_ALL and not (c is BaseButton and (c as BaseButton).disabled)

## The first thing under `host` the keys can reach (the way out is the last choice: a stall opens on
## what it sells, not on the door).
static func first_focus(host: Node) -> Control:
	var door: Control = null
	var first: Control = null
	for n in host.find_children("*", "Control", true, false):
		var c := n as Control
		if not _focusable(c):
			continue
		if c.has_meta("start"):
			return c
		if c.has_meta("leave"):
			door = door if door != null else c
		elif first == null:
			first = c
	return first if first != null else door

## The top of the menu `host` is in.
static func _top(host: Node) -> Node:
	var n := host
	while n.get_parent() != null and not n.has_method("show_screen"):
		n = n.get_parent()
	return n

## What under `host` has the focus, by its name (its meta "key"), or by where it stands when it has
## none: for `focus_back` to give the focus to the same thing once the part of the screen is drawn again
## (a ware picked, a ware bought, a tab chosen draw again the part they are in, and where the keys were
## must not go with it).
static func focus_key(host: Node) -> String:
	if host == null or not host.is_inside_tree():
		return ""
	var f := host.get_viewport().gui_get_focus_owner()
	if f == null or f == host or not host.is_ancestor_of(f):
		return ""
	if f.has_meta("key"):
		return String(f.get_meta("key"))
	var path := PackedStringArray()
	var n: Node = f
	while n != host:
		path.insert(0, str(n.get_index()))
		n = n.get_parent()
	return "@" + "/".join(path)

## Gives the focus back to what `key` names (or the first thing the keys can reach, if it is gone or
## off), once the part has been drawn again. Only while the keys are in use and nothing else has the
## focus by then.
static func focus_back(host: Node, key: String) -> void:
	if key == "" or not keys_on or host == null or not host.is_inside_tree():
		return
	await _laid_out(host)
	if not is_instance_valid(host) or not host.is_inside_tree() or host.get_viewport().gui_get_focus_owner() != null:
		return
	var want: Control = null
	if key.begins_with("@"):
		var n: Node = host
		for i in key.substr(1).split("/", false):
			if n == null or int(i) >= n.get_child_count():
				n = null
				break
			n = n.get_child(int(i))
		want = n as Control
	else:
		for c in host.find_children("*", "Control", true, false):
			if c.has_meta("key") and String(c.get_meta("key")) == key:
				want = c
				break
	if want == null or not _focusable(want):
		want = first_focus(host)
	if want == null:
		want = first_focus(_top(host))
	if want != null:
		want.grab_focus()

## Called as a part of a screen is about to be drawn again.
static func keep_focus(host: Node) -> void:
	if keys_on:
		focus_back(host, focus_key(host))

## A stall drawn: in place (`key`: what had the focus) it goes back to it; newly opened, with the keys
## in use, the focus goes to what the stall offers first.
static func settle_focus(host: Control, key: String, stall: bool) -> void:
	if not keys_on:
		return
	if key != "":
		focus_back(host, key)
	elif stall:
		await _laid_out(host)
		if is_instance_valid(host) and host.is_inside_tree() and host.get_viewport().gui_get_focus_owner() == null:
			var c := first_focus(host)
			if c != null:
				c.grab_focus()
