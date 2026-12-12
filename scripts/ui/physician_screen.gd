class_name PhysicianScreen
extends VBoxContainer

const Art = preload("res://scripts/ui/workshop_ui.gd")
## Medical stall and between-bout visit. Body owns prices and outcomes.
## The same group key connects a list action to each wound on the live model.

## A numbered mark on the body (and the same badge in the list): lit when its group is the one in hand.
class Pin extends Control:
	signal picked
	var n := 1
	var on := false
	var dim := false
	var hot := false    # the list's row for it is under the mouse

	func _init(num := 1, hit := true) -> void:
		n = num
		custom_minimum_size = Vector2(38, 38)
		size = Vector2(38, 38)
		mouse_filter = Control.MOUSE_FILTER_STOP if hit else Control.MOUSE_FILTER_IGNORE
		if hit:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			set_meta("mouse_only", true)   # (the list beside him does as much with the keys)

	func _draw() -> void:
		var c := size * 0.5
		var a := 0.5 if dim else 1.0
		if on:
			draw_circle(c, 19.0, Color(UIStyle.GOLD, 0.35 * a))
		if hot:
			draw_arc(c, 18.0, 0.0, TAU, 28, Color(1, 1, 1, 0.9 * a), 2.0, true)
		draw_circle(c, 17.0, Color(UIStyle.GOLD_LIGHT if on else Color("#d58064"), a))
		draw_circle(c, 15.5, Color(Color("#eac17d") if on else Color("#75271d"), a))
		var f := UIStyle.serif(0, 700)
		var t := str(n)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(f, Vector2(c.x - w * 0.5, c.y + 5.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIStyle.INK if on else Color(1, 0.95, 0.88, a))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			picked.emit()

var menu: Control
var panel: Control          # the panel it is drawn in: the yard's, or the visit's own
var b: Dictionary = {}
var news: Array = []
var stage_n := 1
var done: Callable
var done_text := ""
var changed: Callable
var supplies := false       # the stall in the yard also sells the supplies for the fight
var inner := Vector2(1392, 768)
var compact := false
var k := 1.0                # the writing a little larger where there is room
var groups: Array = []      # what can be done, by the part of him it is for: {key, part, title, offers}
var sel := ""
var man_stage: ArmourStage
var pins: Dictionary = {}
var list_col: VBoxContainer
var list_scroll: ScrollContainer
var purse: StationKit.Purse
var _layer: Control

## Builds the physician into `v` (inside `panel_`). `o`: body, news (what the fight left on him
## since), stage, done(body), done_text, changed(body), supplies. The yard's stall gives its leave
## button as v's first child; the visit between rounds (`done_text`) has a button of its own at the foot.
static func build(m: Control, v: VBoxContainer, panel_: Control, o: Dictionary) -> PhysicianScreen:
	var s := PhysicianScreen.new()
	s.menu = m
	s.panel = panel_
	s.b = o.body
	s.news = o.get("news", [])
	s.stage_n = int(o.get("stage", 1))
	s.done = o.done
	s.done_text = String(o.get("done_text", ""))
	s.changed = o.changed
	s.supplies = bool(o.get("supplies", false))
	var leave: Button = null
	if v.get_child_count() > 0 and v.get_child(0) is Button:
		leave = v.get_child(0)
		v.remove_child(leave)
	StationKit.take_msg(m, v)
	v.add_child(s)
	s.setup(leave)
	return s

func _fs(n: int) -> int:
	return int(round(n * k))

var offers: Array
var full: Dictionary = {}
var elixir: Dictionary = {}
var separate_price := 0
var tabs: VBoxContainer
var injuries: VBoxContainer
var stock: ScrollContainer
var _map: Control
var _last_angle := 0.0
var _last_size := Vector2.ZERO
var _paid := false
const IVORY := Color("#f9eacb")
const MUTED := Color("#d5c3af")
const GOLD := Color("#ecc48b")
const HAIR := Color("#84664499")

func setup(leave: Button) -> void:
	inner = StationKit.shop_size(panel, menu.get_viewport_rect().size)
	compact = inner.y < 640.0 or inner.x < 1140.0
	k = 0.85 if compact else clampf(inner.y / 768.0, 1.0, 1.25)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8 if compact else 16)
	b = Body.sanitize(b)
	offers = Body.offers(b, stage_n)
	for o in offers:
		match String(o.id).get_slice(":", 0):
			"heal": full = o
			"elixir": elixir = o
			"set", "stitch", "unstone": separate_price += int(o.price)
	_groups()
	if leave == null and done_text != "":
		leave = StationKit.button(done_text, func(): done.call(b))
		leave.set_meta("leave", true)
	purse = StationKit.shop_head(self, menu, "The physician", "heart", leave, compact)
	tabs = VBoxContainer.new()
	tabs.visible = supplies
	add_child(tabs)
	injuries = VBoxContainer.new()
	injuries.add_theme_constant_override("separation", 10 if compact else 18)
	injuries.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(injuries)
	stock = ScrollContainer.new()
	stock.follow_focus = true
	stock.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stock.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(stock)
	var selected := "injuries"
	if supplies and (menu.get_meta("physician_supplies", false) or (groups.is_empty() and elixir.is_empty())):
		selected = "supplies"
	menu.remove_meta("physician_supplies")
	_tab(selected)
	var line: Dictionary = menu.station_note
	menu.station_note = {}
	StationKit.show_note(panel, purse, line)

func _tab(id: String) -> void:
	var shopping := supplies and id == "supplies"
	if supplies:
		_empty(tabs)
		var links := StationKit.shop_tabs([["injuries", "Injuries"], ["supplies", "Supplies"]], id, _tab, compact)
		tabs.add_child(links)
		if StationKit.keys_on:
			StationKit.focus_back(tabs, "tab:" + id)
	injuries.visible = not shopping
	stock.visible = shopping
	if shopping:
		if stock.get_child_count() == 0:
			var wares := _supplies()
			wares.size_flags_horizontal = SIZE_EXPAND_FILL
			stock.add_child(wares)
	elif injuries.get_child_count() == 0:
		_clinic()

func _text(words: String, px: int, ink := IVORY, serif := false) -> Label:
	var l := UIStyle.label(words, _fs(px), ink)
	l.add_theme_font_override("font", UIStyle.serif(1, 600) if serif else UIStyle.body("medium"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _clinic() -> void:
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 15 if compact else 36)
	injuries.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.22
	left.add_theme_constant_override("separation", 7 if compact else 14)
	body.add_child(left)
	var intro := HBoxContainer.new()
	left.add_child(intro)
	var count := _text(Loc.t("Injuries") + " · " + str(groups.size()), 26, IVORY, true)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	intro.add_child(count)
	var guide := _text("Choose a number to see treatment options.", 19, MUTED)
	guide.visible = groups.size() > 1
	guide.size_flags_horizontal = SIZE_EXPAND_FILL
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	guide.custom_minimum_size.x = inner.x * 0.24
	intro.add_child(guide)
	list_scroll = ScrollContainer.new()
	list_scroll.follow_focus = true
	list_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(list_scroll)
	list_col = VBoxContainer.new()
	list_col.size_flags_horizontal = SIZE_EXPAND_FILL
	list_col.add_theme_constant_override("separation", 1)
	list_scroll.add_child(list_col)
	_rows()
	if not full.is_empty():
		var savings := StationKit.card(HAIR, 1, 8 if compact else 15, 1, Color("#241e1633"))
		var row := HBoxContainer.new()
		savings.add_child(row)
		var price := int(full.price)
		var total := _text(Loc.t("Separate treatments cost %d denarii.") % separate_price, 19, MUTED)
		var saved := _text(Loc.t("Save %d with full care") % (separate_price - price), 21, GOLD)
		saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for l in [total, saved]:
			l.custom_minimum_size.x = inner.x * 0.17
			l.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(l)
		left.add_child(savings)
		if Body.treat_all_count(b) < groups.size() or not elixir.is_empty():
			var scope := _text("Full care covers fractures, fresh wounds and stone limbs.", 17, MUTED)
			scope.custom_minimum_size.x = inner.x * 0.4
			left.add_child(scope)
		var action := _pay_button(full, Loc.t("Full care · %d denarii") % price, true)
		action.icon = Art.icon("medicine", _fs(24))
		action.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		StationKit.shop_footer(injuries, menu.coins(), price, action, compact)
	var divider := ColorRect.new()
	divider.color = HAIR
	divider.custom_minimum_size.x = 1
	body.add_child(divider)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(right)
	man_stage = ArmourStage.make("")
	man_stage.body = b
	# Stage3D updates its camera from drag input during _process. Project
	# markers afterwards, including the final frame when the drag stops.
	process_priority = man_stage.stage.process_priority + 1
	# Softer lighting keeps skin and wound details visible on the bare model.
	for source in man_stage.stage.vp.get_children():
		if source is DirectionalLight3D:
			source.light_energy *= 0.5
		elif source is WorldEnvironment:
			source.environment.ambient_light_energy = 0.46
	add_child(man_stage)
	man_stage.frame.custom_minimum_size = Vector2(200, 145 if compact else 240)
	man_stage.frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	right.add_child(man_stage.frame)
	_layer = man_stage.frame.get_meta("layer")
	_map = Control.new()
	_map.mouse_filter = MOUSE_FILTER_IGNORE
	_layer.add_child(_map)
	_map.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_map.draw.connect(_draw_map)
	var state := Body.summary(b)
	if not news.is_empty():
		state = ", ".join(news.map(func(n): return str(n)))
	if not news.is_empty() or (groups.is_empty() and state != Loc.t("whole")):
		var summary := _text(state, 16, MUTED)
		summary.custom_minimum_size.x = inner.x * 0.32
		summary.max_lines_visible = 2
		summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		summary.tooltip_text = state
		summary.mouse_filter = MOUSE_FILTER_PASS
		right.add_child(summary)
	man_stage.built.connect(_pins_on, CONNECT_ONE_SHOT)
	man_stage.dress([])

func _empty(c: Node) -> void:
	StationKit.keep_focus(c)
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()

# ---------- What can be done, by the part of the body ----------

func _groups() -> void:
	groups = []
	var by_key := {}
	for o in offers:
		var id := String(o.id)
		if id == "heal:all" or id == "elixir:all":
			continue
		var bits := id.split(":")
		var kind := bits[0]
		var n := bits[1] if bits.size() > 1 else ""
		var key := id
		var part := "torso"
		var title := Loc.t(String(o.name))
		match kind:
			"peg", "hook", "blade":
				key = "lost:" + n
				part = n
				title = Loc.t("%s lost") % Body.label(n)
			"glassEye":
				key = "eye:" + n
				part = "eye" + n
			"set":
				key = "bone:" + n
				title = Body.break_words(n, b.fractures[n])
				part = n
			"stitch":
				key = "wounds"
				part = b.fresh.keys()[0]
				title = Loc.t("Fresh wounds")
			"medicine":
				key = "scar:" + n
				part = n
			"unstone":
				# (A limb of stone: the pin goes on the arm or the thigh, where the man shows it; the part he is cured at is the limb's.)
				key = "stone:" + n
				part = String((Stone.GROUPS[n] as Array)[0]) if Stone.GROUPS.has(n) else "torso"
				title = Loc.t("%s turned to stone") % Body.stone_label(n)
		title = title.left(1).to_upper() + title.substr(1)
		if not by_key.has(key):
			var g := {"key": key, "part": part, "title": title, "offers": []}
			by_key[key] = g
			groups.append(g)
		by_key[key].offers.append(o)
	# A brain hurt: no needle or splint mends it, only the Elixir. It is told by its own pin on his head, with the Elixir to buy there.
	if Body.brain_hurt(b) > 0.0:
		var elx := offers.filter(func(o): return String(o.id) == "elixir:all")
		if not elx.is_empty():
			var cure: Dictionary = (elx[0] as Dictionary).duplicate()
			cure["desc"] = "A torn or bruised brain leaves a ringing that does not clear: slower on your feet, weaker in the arm, slow to see a blow coming. No needle or splint mends it. Only the god's own cure gives it back."
			var bt := Loc.t("a damaged brain")
			groups.append({"key": "brain", "part": "brain", "title": bt.left(1).to_upper() + bt.substr(1), "offers": [cure]})
	if sel == "" or not by_key.has(sel):
		sel = String(groups[0].key) if not groups.is_empty() else ""

func _cheapest(g: Dictionary) -> int:
	var low := 1 << 30
	for o in g.offers:
		low = mini(low, int(o.price))
	return low

# ---------- The list: each part of him, the one chosen opened ----------

func _rows() -> void:
	_empty(list_col)
	if groups.is_empty() and elixir.is_empty():
		var empty := _text("Nothing he needs to see to.", 24, StationKit.GOOD)
		list_col.add_child(empty)
	for i in groups.size():
		list_col.add_child(_group_row(i))
	# Brain injuries already show this offer, and an elixir may be the only
	# option after a fitting. It is never part of the ordinary care discount.
	if not elixir.is_empty() and not groups.any(func(g): return g.key == "brain"):
		var cure := _pay_button(elixir, Loc.t("%s · %d denarii") % [Loc.t(elixir.name), int(elixir.price)])
		list_col.add_child(cure)

func _pay_button(o: Dictionary, words: String, primary := false) -> Button:
	var price := int(o.price)
	var id := String(o.id)
	var btn := StationKit.button(words, _treat.bind(id, price), primary)
	btn.name = "Treat_" + id.replace(":", "_")
	btn.set_meta("key", "treatment:" + id)
	btn.disabled = price > menu.coins()
	var symbol: String = {"set":"repair", "stitch":"bandage", "unstone":"gem", "elixir":"elixir",
		"peg":"footing", "hook":"grip", "blade":"gladius", "eye":"eye"}.get(id.get_slice(":", 0), "medicine")
	btn.icon = Art.icon("lock" if btn.disabled else symbol, _fs(20))
	btn.tooltip_text = Loc.t(String(o.desc))
	if btn.disabled:
		btn.tooltip_text += Loc.t("  (%d more needed)") % (price - menu.coins())
	btn.accessibility_name = Loc.t("%s · %d denarii") % [Loc.t(String(o.name)), price]
	if not primary:
		StationKit.shrink(btn, _fs(17), 10, 7)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return btn

func _effect(o: Dictionary) -> String:
	var id := String(o.id)
	if id == "set:ribs":
		return Loc.t("Breathe freely in the next bout.")
	if id == "stitch:all":
		return Loc.t("Close fresh wounds before they scar.")
	if id.begins_with("set:") and not id in ["set:skull", "set:pelvis"]:
		return Loc.t("Use the limb again in the next bout.")
	return Loc.t(String(o.desc))

func _group_row(i: int) -> Control:
	var g: Dictionary = groups[i]
	var key := String(g.key)
	var active := key == sel
	var card := StationKit.card(GOLD if active else HAIR, 0, 9 if compact else 15, 0, Color("#a67a3936") if active else Color.TRANSPARENT)
	var border: StyleBoxFlat = card.get_theme_stylebox("panel")
	border.border_width_bottom = 1
	border.border_width_left = 3 if active else 0
	card.tooltip_text = Loc.t(g.offers[0].desc)
	var content := HBoxContainer.new()
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10 if compact else 19)
	card.add_child(content)
	var badge := Pin.new(i + 1, false)
	badge.on = active
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	content.add_child(badge)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 1)
	content.add_child(col)
	var heading := _text(g.title, 23, IVORY, true)
	heading.custom_minimum_size.x = inner.x * 0.2
	col.add_child(heading)
	for o in g.offers:
		var action_name := Loc.t(o.name)
		if action_name.to_lower() != String(g.title).to_lower():
			col.add_child(_text(action_name, 18, GOLD))
		var detail := _text(_effect(o), 19, MUTED)
		if not active:
			detail.max_lines_visible = 1
			detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(detail)
		if active and g.offers.size() > 1:
			col.add_child(_pay_button(o, Loc.t("%s · %d denarii") % [action_name, o.price]))
		if not active:
			break
	if active:
		if g.offers.size() == 1:
			var o: Dictionary = g.offers[0]
			var treat := _pay_button(o, Loc.t("Treat · %d") % o.price)
			treat.custom_minimum_size.x = 112 if compact else 145
			treat.size_flags_vertical = SIZE_SHRINK_CENTER
			content.add_child(treat)
		card.set_meta("on", true)
	else:
		var low := _cheapest(g)
		var coin := TextureRect.new()
		coin.texture = UIStyle.glyph("coin", _fs(22))
		coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		coin.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(coin)
		var amount := _text(str(low), 25, GOLD if low <= menu.coins() else StationKit.BAD, true)
		amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		content.add_child(amount)
		StationKit.pickable(card, _pick.bind(key), "row:" + key)
		card.accessibility_name = String(g.title)
		card.mouse_entered.connect(_hot.bind(key, true))
		card.mouse_exited.connect(_hot.bind(key, false))
		card.focus_entered.connect(_hot.bind(key, true))
		card.focus_exited.connect(_hot.bind(key, false))
	return card

## The row under the mouse lights its pin on the man.
func _hot(key: String, on: bool) -> void:
	for pin: Pin in pins.values():
		if pin.get_meta("group") == key:
			pin.hot = on
			pin.queue_redraw()

func _pick(key: String) -> void:
	if key == sel:
		return
	StationKit.tick()
	sel = key
	_rows()
	for pin: Pin in pins.values():
		pin.on = pin.get_meta("group") == sel
		pin.hot = false
		pin.queue_redraw()
	_map.queue_redraw()
	for c in list_col.get_children():
		if c.has_meta("on"):
			list_scroll.call_deferred("ensure_control_visible", c)
			if StationKit.keys_on:
				var first := StationKit.first_focus(c)
				if first == null:
					# An unaffordable treatment still needs a way back to the list.
					c.focus_mode = Control.FOCUS_ALL
					first = c
				first.grab_focus.call_deferred()

func _treat(id: String, price: int) -> void:
	if _paid or price > menu.coins() or not offers.any(func(o): return o.id == id and int(o.price) == price):
		return
	_paid = true
	menu.add_coins(-price)
	if Sfx:
		Sfx.play("pickup", Vector3.ZERO, 0.6)
	menu.station_note = {"rise": "−%d" % price}
	changed.call(Body.apply(b, id))

# ---------- The supplies for the fight ----------

## The medical stock shares the market's prices, item models and carry limits.
func _supplies() -> Control:
	var kit: Dictionary = menu.kit()
	var table: Dictionary = Data.shop.get("throwables", {})
	var wrap := VBoxContainer.new()
	wrap.size_flags_vertical = SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 10 if compact else 18)
	var intro := HBoxContainer.new()
	wrap.add_child(intro)
	var title := _text("Supplies for the fight", 27, IVORY, true)
	title.custom_minimum_size.x = inner.x * 0.38
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	intro.add_child(title)
	var count := _text(Loc.t("Your bag") + " · %d / %d" % [kit.size(), Throwables.BAG_KINDS], 21, GOLD)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	intro.add_child(count)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10 if compact else 22)
	grid.add_theme_constant_override("v_separation", 10 if compact else 18)
	wrap.add_child(grid)
	var px := 78 if compact else _fs(148)
	for id in table:
		if menu.kit_use(id) != "self":
			continue
		var it: Dictionary = table[id]
		var carry := StationKit.carry_of(kit, id)
		var none := String(carry.why) != ""
		var card := StationKit.card(UIStyle.BRONZE if kit.get(id, 0) > 0 else HAIR, 1, 10 if compact else 23, 4, Color("#1f1610b8"))
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.size_flags_vertical = SIZE_EXPAND_FILL
		grid.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 9 if compact else 22)
		card.add_child(h)
		var tex := TextureRect.new()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.custom_minimum_size = Vector2(px, px)
		tex.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(tex)
		tex.tree_entered.connect(func(): Thumbs.item(tex, id), CONNECT_ONE_SHOT)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 3 if compact else 10)
		h.add_child(col)
		var nm := _text(Loc.t(String(it.name)), 26, IVORY, true)
		nm.custom_minimum_size.x = maxf(120.0, inner.x * 0.47 - px - 85.0)
		col.add_child(nm)
		col.add_child(_text(String(it.get("desc", "")), 20, MUTED))
		col.add_child(_text(StationKit.carry_line(carry), 18, StationKit.BAD if none else GOLD))
		var price := int(it.price)
		var buy := StationKit.button(StationKit.carry_short(carry) if none else Loc.t("Buy · %d denarii") % price, _buy_supply.bind(id, price), price <= menu.coins() and not none)
		buy.disabled = price > menu.coins() or none
		buy.icon = Art.icon("bag" if none else ("lock" if buy.disabled else "cart"), 16 if compact else _fs(19))
		buy.tooltip_text = StationKit.carry_line(carry)
		buy.set_meta("key", "supply:" + id)
		buy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		StationKit.shrink(buy, 14 if compact else _fs(17), 8, 5 if compact else 10)
		col.add_child(buy)
	return wrap

func _buy_supply(id: String, price: int) -> void:
	if _paid:
		return
	menu.set_meta("physician_supplies", true)
	var kit: Dictionary = menu.kit()
	if price > menu.coins():
		menu.show_screen("physician", "Not enough denarii")
		return
	if not Throwables.bag_has_room(kit, id):
		menu.show_screen("physician", StationKit.carry_short(StationKit.carry_of(kit, id)))
		return
	_paid = true
	menu.add_coins(-price)
	kit[id] = int(kit.get(id, 0)) + 1
	menu.set_kit(kit)
	if Sfx:
		Sfx.play("pickup", Vector3.ZERO, 0.6)
	menu.station_note = {"rise": "−%d" % price}
	menu.show_screen("physician")

# ---------- The pins on the body ----------

## Where on him a group of treatments is for, in the world (the man stands at his build's own
## place, the camera goes round him): the part itself, or a spot on it (an eye, the ribs, the hip).
func _anchor(part: String) -> Vector3:
	var man := man_stage.man
	var fwd := Vector3.FORWARD
	var right := Vector3.RIGHT
	var have := man != null and is_instance_valid(man)
	if have:
		fwd = man.global_transform.basis.z
		right = man.global_transform.basis.x
	var p := part
	if p == "wounds" or p == "ribs" or p == "pelvis":
		p = "torso"
	elif p == "skull" or p == "brain" or p.begins_with("eye"):
		p = "head"
	var at := Vector3.ZERO
	if have and man.by_name.has(p):
		at = (man.by_name[p] as Node3D).global_position
	else:
		var a: Array = Data.body_def(p).get("pos", [0, 1, 0])
		at = Vector3(float(a[0]), float(a[1]), float(a[2]))
	match part:
		"eyeL": at += right * 0.04 + Vector3.UP * 0.03 + fwd * 0.1
		"eyeR": at += right * -0.04 + Vector3.UP * 0.03 + fwd * 0.1
		"skull": at += Vector3.UP * 0.1 + fwd * 0.02
		"brain": at += Vector3.UP * 0.15 + fwd * -0.03
		"ribs": at += Vector3.UP * 0.14 + fwd * 0.12 + right * -0.07
		"pelvis": at += Vector3.UP * -0.2 + fwd * 0.1
		"wounds": at += Vector3.UP * 0.02 + fwd * 0.12 + right * 0.1
		"torso": at += fwd * 0.1
	return at

func _pins_on() -> void:
	for i in groups.size():
		var g: Dictionary = groups[i]
		var parts: Array = b.fresh.keys() if g.key == "wounds" else [g.part]
		for j in parts.size():
			var pin := Pin.new(i + 1)
			var key := String(g.key)
			pin.on = key == sel
			pin.set_meta("part", parts[j])
			pin.set_meta("group", key)
			pin.tooltip_text = g.title
			pin.picked.connect(_pick.bind(key))
			_layer.add_child(pin)
			pins[key if j == 0 else key + "/" + parts[j]] = pin
	_place_pins()

func _process(_dt: float) -> void:
	if pins.is_empty() or not injuries.is_visible_in_tree():
		return
	if _last_angle != man_stage.stage.yaw or _last_size != _layer.size:
		_place_pins()

func _draw_map() -> void:
	var center := _map.size * 0.5
	for scale_ in [0.39, 0.44]:
		_map.draw_arc(center, minf(_map.size.x, _map.size.y) * scale_, 0, TAU, 96, Color(GOLD, 0.13), 1.0, true)
	var font := UIStyle.body("medium")
	var used: Array[Rect2] = []
	for pin: Pin in pins.values():
		if compact and not pin.on:
			continue
		var p := pin.position + pin.size * 0.5
		var part := String(pin.get_meta("part"))
		var word := Body.bone_label(part)
		if part == "brain" or part.begins_with("eye"):
			word = Body.label("head")
		word = word.left(1).to_upper() + word.substr(1)
		var px := _fs(19)
		while px > 12 and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > center.x * 0.55:
			px -= 1
		var width := minf(center.x * 0.62, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var side := -1.0 if p.x < center.x else 1.0
		var bend := Vector2(center.x + (center.x - width - 26.0) * side, clampf(p.y - 18, 16, _map.size.y - 30))
		var end := bend + Vector2(side * 16, 0)
		var box := Rect2(Vector2(end.x + (5 if side > 0 else -width - 5), end.y - px * 0.65), Vector2(width, px * 1.3))
		if used.any(func(r): return r.intersects(box)):
			continue
		used.append(box)
		var hue := GOLD if pin.on else Color(IVORY, 0.8)
		_map.draw_polyline(PackedVector2Array([p, bend, end]), hue, 1.0, true)
		_map.draw_string(font, Vector2(box.position.x, end.y + px * 0.32), word, HORIZONTAL_ALIGNMENT_LEFT, width + 1, px, hue)

func _place_pins() -> void:
	var stage := man_stage.stage
	var man := man_stage.man
	if stage.model == null or not is_instance_valid(man):
		return
	_last_size = _layer.size
	_last_angle = stage.yaw
	var cam := stage.cam
	var behind := man.global_transform.basis.z.dot(cam.global_position - man.global_position) < 0
	var at: Array[Vector2] = []
	var list := pins.values()
	var bounds := Rect2(Vector2.ZERO, _layer.size).grow(-19)
	for pin: Pin in list:
		var pos := cam.unproject_position(_anchor(pin.get_meta("part")))
		at.append(pos.clamp(bounds.position, bounds.end))
	for pass_n in 12:
		var moved := false
		for i in at.size():
			for j in range(i + 1, at.size()):
				var d := at[j] - at[i]
				if d.length() < 39:
					var dir := d.normalized() if d.length() > 0.5 else Vector2.RIGHT
					var push := (39 - d.length()) * 0.5 + 0.5
					at[i] = (at[i] - dir * push).clamp(bounds.position, bounds.end)
					at[j] = (at[j] + dir * push).clamp(bounds.position, bounds.end)
					moved = true
		if not moved:
			break
	for i in list.size():
		var pin: Pin = list[i]
		pin.position = at[i] - pin.size * 0.5
		if pin.dim != behind:
			pin.dim = behind
			pin.queue_redraw()
	_map.queue_redraw()
