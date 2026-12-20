class_name MarketScreen
extends VBoxContainer

## The six categories share one live, draggable 3D view. Product rows show
## availability and price. Quantity changes update the quote in place
## without replacing the model, the camera angle or the list position.

var menu: Control
var tab := "fire"
var sel := ""
var qty := 1
var at := Vector2i(1, 1)
var open := 0
var table: Dictionary = {}
var kit: Dictionary = {}
var inner := Vector2(1392, 768)
var compact := false
var foot: VBoxContainer
var road_button: Button
var shelf: ScrollContainer
var shelf_rows: VBoxContainer
var purse: StationKit.Purse
var stage: Stage3D
var frame: Control
var detail_card: PanelContainer
var pills_host: VBoxContainer
var grid_host: VBoxContainer
var road_host: VBoxContainer
var bag_host: VBoxContainer
var buy_btn: Button = null

## Builds the market into `v` (Menu's column for the screen).
static func build(m: Control, v: VBoxContainer) -> MarketScreen:
	var s := MarketScreen.new()
	s.menu = m
	# The way out Menu put first in the column goes up beside the purse.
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
	# Leave space for all five starting wares above a full bag at Large UI scale.
	compact = inner.y < 750.0 or inner.x < 1260.0
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5 if compact else 12)
	table = Data.shop.get("throwables", {})
	at = menu._market_at()
	open = Market.opened(Net.active(), at.x, at.y)
	kit = menu.kit()
	tab = menu.market_tab
	if Market.wares(tab).is_empty():
		tab = Market.TABS[0][0]
	sel = menu.market_sel
	if sel == "" or not Market.wares(tab).has(sel) or not table.has(sel):
		sel = _first_of(tab)
	purse = StationKit.shop_head(self, menu, "The market", leave, compact)
	pills_host = VBoxContainer.new()
	add_child(pills_host)
	_pills()
	add_child(HSeparator.new())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14 if compact else 36)
	add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.28
	left.add_theme_constant_override("separation", 5 if compact else 14)
	body.add_child(left)
	grid_host = VBoxContainer.new()
	grid_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(grid_host)
	shelf = ScrollContainer.new()
	shelf.name = "Wares"
	shelf.follow_focus = true
	shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_host.add_child(shelf)
	shelf_rows = VBoxContainer.new()
	shelf_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_rows.add_theme_constant_override("separation", 2 if compact else 4)
	shelf.add_child(shelf_rows)
	var rule := ColorRect.new()
	rule.color = UIStyle.BRONZE_DARK
	rule.custom_minimum_size.y = 1.0
	left.add_child(rule)
	bag_host = VBoxContainer.new()
	left.add_child(bag_host)
	road_host = VBoxContainer.new()
	road_host.hide()
	left.add_child(road_host)
	road_button = UIStyle.quiet(StationKit.button("The trader's road · a new ware after every boss", _toggle_road))
	road_button.add_theme_font_override("font", UIStyle.body("medium"))
	StationKit.shrink(road_button, 15 if compact else 18, 6, 3)
	road_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	road_button.set_meta("key", "market:road")
	road_button.name = "TraderRoad"
	left.add_child(road_button)
	body.add_child(VSeparator.new())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5 if compact else 13)
	body.add_child(right)
	stage = Stage3D.new()
	frame = StationKit.stage_frame(stage, "", "Drag to turn it")
	frame.size_flags_stretch_ratio = 1.24 if compact else 1.55
	frame.custom_minimum_size = Vector2(145, 86 if compact else 164)
	frame.add_theme_stylebox_override("panel", StationKit.plate(Color.TRANSPARENT, 0, 0, 2, Color("100c0966")))
	right.add_child(frame)
	detail_card = StationKit.card(Color.TRANSPARENT, 0, 0, 0, Color.TRANSPARENT)
	detail_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_card.custom_minimum_size.y = 108 if compact else 190
	right.add_child(detail_card)
	foot = VBoxContainer.new()
	foot.add_theme_constant_override("separation", 5 if compact else 13)
	add_child(foot)
	_grid()
	_bag()
	_show_ware()
	var note: Dictionary = menu.station_note
	menu.station_note = {}
	StationKit.show_note(menu, purse, note)
	if menu.in_yard() == false:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(StationKit.button("Back to the smith", func(): menu.show_screen("yard")))
		row.add_child(StationKit.button("Main menu", func(): menu.show_screen("main")))
		add_child(row)

func _first_of(t: String) -> String:
	for id in Market.wares(t):
		if table.has(id):
			return id
	return ""

func _tab_name(t: String) -> String:
	for x in Market.TABS:
		if x[0] == t:
			return String(x[1])
	return ""

func _cost(id: String) -> int:
	return Market.price(id, int(table[id].price), at.x)

func _after(id: String) -> int:
	return 0 if Market.is_open(id, open) else Market.comes_after(id)

# ---------- The tabs ----------

func _pills() -> void:
	_empty(pills_host)
	var items: Array = []
	for t in Market.TABS:
		var list: Array = (t[2] as Array).filter(func(i): return table.has(i))
		var here: int = list.filter(func(i): return Market.is_open(i, open)).size()
		items.append([t[0], t[1], "%d/%d" % [here, list.size()]])
	pills_host.add_child(StationKit.shop_tabs(items, tab, func(id: String):
		tab = id
		menu.market_tab = id
		sel = _first_of(id)
		menu.market_sel = sel
		qty = 1
		_pills()
		shelf.scroll_vertical = 0
		_grid()
		_show_ware(), compact))

# ---------- The wares ----------

func _grid() -> void:
	var pos := shelf.scroll_vertical
	_empty(shelf_rows)
	var newest := String(Market.AFTER_BOSS[open - 1]) if open > 0 else ""
	for id in Market.wares(tab):
		if table.has(id):
			shelf_rows.add_child(_tile(id, id == newest))
	shelf.scroll_vertical = pos

func _tile(id: String, fresh: bool) -> Control:
	var it: Dictionary = table[id]
	var carry := StationKit.carry_of(kit, id)
	var after := _after(id)
	var on := id == sel
	var border := UIStyle.GOLD if on else Color(UIStyle.BRONZE_DARK, 0.44)
	var t := StationKit.card(border, 0, 8 if compact else 13, 0, Color("46321db3") if on else Color.TRANSPARENT)
	var line := t.get_theme_stylebox("panel") as StyleBoxFlat
	line.border_width_left = 3 if on else 0
	line.border_width_bottom = 1
	line.content_margin_top = 1 if compact else 2
	line.content_margin_bottom = line.content_margin_top
	t.custom_minimum_size.y = 34 if compact else 64
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	t.tooltip_text = Loc.t(String(it.name)) + "\n" + (StationKit.carry_line(carry) if after <= 0 else Loc.t("After the boss of bout %d") % after)
	t.accessibility_name = t.tooltip_text
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8 if compact else 18)
	t.add_child(row)
	Thumbs.preview_item(row, id, 32 if compact else 60)
	var copy := VBoxContainer.new()
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 2)
	row.add_child(copy)
	var nm := StationKit.heading(String(it.name), 16 if compact else 21)
	nm.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if on else (UIStyle.MUTED if after > 0 else UIStyle.TEXT))
	copy.add_child(nm)
	if not compact:
		var blurb := UIStyle.label(String(it.get("desc", "")), 17, UIStyle.MUTED)
		blurb.max_lines_visible = 1
		blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		copy.add_child(blurb)
	if after > 0:
		var lock := UIStyle.label(Loc.t("after bout %d") % after, 15 if compact else 19, UIStyle.MUTED)
		lock.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(lock)
	else:
		if fresh:
			row.add_child(StationKit.kicker("NEW", UIStyle.GOLD))
		var badge := UIStyle.label("%d/%d" % [carry.have, carry.max], 15 if compact else 18, StationKit.BAD if carry.why != "" else UIStyle.MUTED)
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(badge)
		var cost := _cost(id)
		var price := UIStyle.label(Loc.t("%d denarii") % cost, 16 if compact else 20, UIStyle.GOLD if cost <= menu.coins() else StationKit.BAD)
		price.autowrap_mode = TextServer.AUTOWRAP_OFF
		price.custom_minimum_size.x = 80 if compact else 122
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(price)
	for n: Control in t.find_children("*", "Control", true, false):
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	StationKit.pickable(t, func(): _pick(id), "tile:" + id)
	if on:
		t.set_meta("start", true)
	return t

func _pick(id: String) -> void:
	if id == sel:
		return
	StationKit.tick()
	sel = id
	menu.market_sel = id
	qty = 1
	_grid()
	_show_ware()

# ---------- The ware on the stage ----------

func _show_ware() -> void:
	var type = Thumbs.item_type(sel)
	var g: Node3D = Items.visual(type) if type != null else null
	if g != null:
		Thumbs.lay_across(g)
		stage.show_model(g, {"stand": "plinth", "yaw": 0.5, "pitch": 0.26, "spin": 0.33})
	else:
		stage.clear()
	_detail()

func _detail() -> void:
	_empty(detail_card)
	_empty(foot)
	var it: Dictionary = table[sel]
	var after := _after(sel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4 if compact else 9)
	detail_card.add_child(col)
	var title := StationKit.heading(String(it.name), 21 if compact else 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var tv := preload("res://scripts/ui/menu_page.gd").scroll(col, "ItemDescription")
	tv.add_theme_constant_override("separation", 2 if compact else 6)
	var lines := [[it.get("desc", ""), UIStyle.TEXT], [menu.MARKET_USE[menu.kit_use(sel)], UIStyle.MUTED]]
	if menu.FRIENDLY_FIRE.has(sel):
		lines.append(["Hurts friends too", StationKit.BAD])
	for line in lines:
		var lab := UIStyle.label(String(line[0]), 15 if compact else 19, line[1])
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(lab)
	buy_btn = null
	if after > 0:
		var later := StationKit.button(Loc.t("After the boss of bout %d") % after, func(): pass)
		later.disabled = true
		later.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		StationKit.shrink(later, 14 if compact else 17)
		col.add_child(later)
		foot.add_child(HSeparator.new())
		var next_id := String(Market.AFTER_BOSS[open])
		var coming := HBoxContainer.new()
		coming.name = "NextWare"
		foot.add_child(coming)
		Thumbs.preview_item(coming, next_id, 30 if compact else 42)
		var notice := UIStyle.label(Loc.t("Next: %s after the boss of bout %d.") % [Loc.t(String(table[next_id].name)), Market.comes_after(next_id)], 16 if compact else 20, UIStyle.MUTED)
		notice.size_flags_horizontal = SIZE_EXPAND_FILL
		notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		coming.add_child(notice)
		return
	var carry := StationKit.carry_of(kit, sel)
	var most := mini(int(carry.more), 9)
	qty = clampi(qty, 1, maxi(1, most))
	var total := _cost(sel) * qty
	var can_pay: bool = total <= int(menu.coins())
	col.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var cl := UIStyle.label(StationKit.carry_line(carry), 15 if compact else 19, StationKit.BAD if carry.why != "" else UIStyle.TEXT)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cl)
	if most > 1:
		row.add_child(_stepper(most))
	var caption := Loc.t("Buy · %d denarii") % total if most > 0 else StationKit.carry_short(carry)
	buy_btn = StationKit.button(caption, _buy, can_pay and most > 0)
	buy_btn.set_meta("key", "buy")
	# The receipt lives alongside the item description. It scrolls with the
	# text on small displays, but the final charge always stays in the footer.
	if qty > 1:
		var receipt := UIStyle.label("%s   %d   ×   %d    ·    %s   %d" % [Loc.t("Unit price"), _cost(sel), qty, Loc.t("Order total"), total], 15 if compact else 20, UIStyle.GOLD)
		receipt.name = "OrderTotal"
		receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(receipt)
		tv.move_child(receipt, 0)
	buy_btn.disabled = not can_pay or most <= 0
	buy_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if most <= 0:
		buy_btn.tooltip_text = StationKit.carry_line(carry)
	StationKit.shop_footer(foot, menu.coins(), total if most > 0 else 0, buy_btn, compact)

func _stepper(most: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var minus := StationKit.button("−", func():
		qty = maxi(1, qty - 1)
		_detail())
	minus.disabled = qty <= 1
	minus.set_meta("key", "minus")
	row.add_child(minus)
	var n := UIStyle.label("%d" % qty, 18, UIStyle.TEXT)
	n.accessibility_name = Loc.t("Quantity") + " " + str(qty)
	n.add_theme_font_override("font", UIStyle.body("bold"))
	n.custom_minimum_size.x = 28.0
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(n)
	var plus := StationKit.button("+", func():
		qty = mini(most, qty + 1)
		_detail())
	plus.disabled = qty >= most
	plus.set_meta("key", "plus")
	row.add_child(plus)
	return row

## Buys what is asked: one after another while he can pay and the bag has room, as the old card
## did one at a time.
func _buy() -> void:
	if not table.has(sel) or _after(sel) > 0:
		return
	var from := buy_btn.get_global_rect() if buy_btn != null else Rect2()
	var id := sel
	var unit := _cost(id)
	var k2: Dictionary = menu.kit()
	var got := 0
	var why := ""
	for i in qty:
		if unit > menu.coins():
			why = "Not enough denarii"
			break
		if not Throwables.bag_has_room(k2, id):
			why = StationKit.carry_short(StationKit.carry_of(k2, id))
			break
		menu.add_coins(-unit)
		k2[id] = int(k2.get(id, 0)) + 1
		got += 1
	if got == 0:
		StationKit.warn(menu, purse, why)
		if buy_btn != null:
			StationKit.pulse(buy_btn)
		return
	menu.set_kit(k2)
	if Sfx:
		Sfx.play("pickup", Vector3.ZERO, 0.6)
	kit = menu.kit()
	StationKit.rise(menu, from.get_center() - Vector2(20, 24), "−%d" % (unit * got), StationKit.BAD)
	purse.set_value(menu.coins())
	qty = 1
	_grid()
	_detail()
	if road_host.visible:
		_toggle_road()
	_bag()
	if why != "":
		StationKit.warn(menu, purse, why)
	var strip := bag_host.get_child(0)
	var bar: Array = strip.get_meta("order")
	var slots: Array = strip.get_meta("slots")
	var k := bar.find(id)
	if k >= 0 and k < slots.size():
		StationKit.pulse(slots[k])

# ---------- The trader's road ----------

func _toggle_road() -> void:
	road_host.visible = not road_host.visible
	bag_host.visible = not road_host.visible
	road_button.text = "Your bag" if road_host.visible else "The trader's road · a new ware after every boss"
	if road_host.visible:
		_road()

func _road() -> void:
	_empty(road_host)
	var card := StationKit.card(UIStyle.BRONZE_DARK, 1, 3, 4)
	road_host.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var road: Array = Market.road(open)
	var head := HBoxContainer.new()
	var title := StationKit.kicker("The trader's road · a new ware after every boss", UIStyle.GOLD, 14 if compact else 17)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var brought := UIStyle.label(Loc.t("%d of %d brought") % [open, road.size()], 14 if compact else 17, UIStyle.MUTED)
	brought.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(brought)
	col.add_child(head)
	var px := 34.0 if compact else 46.0
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = px + 34.0
	col.add_child(scroll)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 6)
	scroll.add_child(strip)
	var next_tile: Control = null
	for r in road:
		var t := _road_tile(r, px)
		strip.add_child(t)
		if bool(r.next):
			next_tile = t
	var nxt := ""
	for r in road:
		if bool(r.next):
			nxt = Loc.t("Next: %s after the boss of bout %d.") % [Loc.t(String(table.get(r.id, {}).get("name", r.id))), int(r.bout)]
	if nxt != "" and not compact:
		col.add_child(UIStyle.label(nxt, 17, UIStyle.TEXT))
	# Show three complete entries. Keep the next reward between the last
	# unlock and the following one whenever both exist.
	scroll.resized.connect(func():
		var gap := strip.get_theme_constant("separation")
		var width := floorf((scroll.size.x - 2 * gap) / 3.0)
		for box: Control in strip.get_children():
			box.custom_minimum_size.x = width
		if is_instance_valid(next_tile):
			var start := maxi(0, next_tile.get_index() - 1)
			scroll.set_deferred("scroll_horizontal", int(width + gap) * start))

func _road_tile(r: Dictionary, px: float) -> Control:
	var id := String(r.id)
	var brought := bool(r.brought)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var title := Loc.t(String(table.get(id, {}).get("name", id)))
	var active := bool(r.next)
	var slot := StationKit.card(UIStyle.GOLD if active else UIStyle.BRONZE_DARK, 0, 0, 0, Color("33261190") if active else Color.TRANSPARENT)
	(slot.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 2 if active else 1
	slot.custom_minimum_size.y = px
	slot.tooltip_text = title + ("" if brought else " · " + Loc.t("after bout %d") % int(r.bout))
	slot.accessibility_name = slot.tooltip_text
	var nm := UIStyle.label(title, 15 if compact else 18, UIStyle.GOLD_LIGHT if active else (UIStyle.TEXT if brought else UIStyle.MUTED))
	nm.mouse_filter = MOUSE_FILTER_IGNORE
	nm.size_flags_horizontal = SIZE_EXPAND_FILL
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	slot.add_child(line)
	Thumbs.preview_item(line, id, int(px))
	line.add_child(nm)
	box.add_child(slot)
	var n := UIStyle.label(Loc.t("Bout %d") % int(r.bout), 14 if compact else 17, UIStyle.GOLD if active else UIStyle.MUTED)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(n)
	return box

# ---------- The bag ----------

func _bag() -> void:
	_empty(bag_host)
	var strip := StationKit.bag_strip(kit, 35 if compact else 49)
	bag_host.add_child(strip)

func _empty(c: Node) -> void:
	StationKit.keep_focus(c)
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()
