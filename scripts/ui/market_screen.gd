class_name MarketScreen
extends VBoxContainer

## The six categories share one live, draggable 3D view. The other wares show
## availability and price. Quantity changes update the quote in place
## without replacing the model, the camera angle or the list position.

const Standard := preload("res://scripts/ui/arena_standard.gd")
const IVORY := Color("fff2d8")
const GOLD := Color("ffda88")
const PALE := Color("f2dcb8")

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
var shelf_rows: Control
var purse: StationKit.Purse
var stage: Stage3D
var frame: Control
var detail_card: PanelContainer
var pills_host: HBoxContainer
var grid_host: Control
var road_host: VBoxContainer
var bag_host: VBoxContainer
var buy_btn: Button = null

## Builds the market into `v` (Menu's column for the screen).
static func build(m: Control, v: VBoxContainer) -> MarketScreen:
	var s := MarketScreen.new()
	s.menu = m
	# Keep the actual yard exit and its keyboard / gamepad behaviour.
	var leave: Button = null
	if v.get_child_count() > 0 and v.get_child(0) is Button:
		leave = v.get_child(0)
		v.remove_child(leave)
	StationKit.take_msg(m, v)
	v.add_child(s)
	s.setup(leave)
	return s

func setup(leave: Button) -> void:
	inner = menu.get_viewport_rect().size
	compact = inner.y < 810 or inner.x < 1460
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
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
	# The counter is a single baked render of the voxel stall, without
	# merchandise. Only the selected item needs a live SubViewport.
	var stall := TextureRect.new()
	stall.name = "Stall"
	stall.texture = Arena.load_texture("res://art/market_stall.webp")
	stall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stall.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(stall)
	var left := VBoxContainer.new()
	stall.add_child(left)
	_place(left, 0.012, 0.022, 0.684, 0.987)
	left.add_theme_constant_override("separation", 3 if compact else 6)
	_header(left)
	grid_host = Control.new()
	grid_host.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(grid_host)
	shelf = ScrollContainer.new()
	shelf.name = "Wares"
	shelf.follow_focus = true
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelf.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_host.add_child(shelf)
	shelf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shelf_rows = Control.new()
	shelf_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	shelf_rows.size_flags_vertical = SIZE_EXPAND_FILL
	shelf.add_child(shelf_rows)
	frame = Control.new()
	grid_host.add_child(frame)
	_place(frame, 0.346, 0.0, 0.654, 0.61)
	stage = Stage3D.new()
	stage.set_meta("mouse_only", true)
	stage.modulate = Color("ffe7c7")
	frame.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bag_host = VBoxContainer.new()
	bag_host.custom_minimum_size.y = inner.y * 0.085
	bag_host.alignment = BoxContainer.ALIGNMENT_CENTER
	bag_host.draw.connect(_draw_tray)
	left.add_child(bag_host)
	road_host = VBoxContainer.new()
	road_host.hide()
	left.add_child(road_host)
	_receipt(stall, leave)
	_grid()
	_bag()
	_show_ware()
	var note: Dictionary = menu.station_note
	menu.station_note = {}
	StationKit.show_note(menu, purse, note)

# Anchor UI to the physical locations of the table and the hanging cloth.
static func _place(c: Control, x: float, y: float, right: float, bottom: float) -> void:
	c.set_anchor(SIDE_RIGHT, right)
	c.set_anchor(SIDE_BOTTOM, bottom)
	c.set_anchor(SIDE_LEFT, x)
	c.set_anchor(SIDE_TOP, y)
	c.offset_left = 0
	c.offset_right = 0
	c.offset_top = 0
	c.offset_bottom = 0

func _header(left: VBoxContainer) -> void:
	var margin := MarginContainer.new()
	left.add_child(margin)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 13 if compact else 31)
	var col := VBoxContainer.new()
	margin.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12 if compact else 24)
	col.add_child(head)
	var title := UIStyle.label("The market", 41 if compact else 67, Color("ffe5a5"))
	title.add_theme_font_override("font", UIStyle.serif(-1, 880))
	title.add_theme_color_override("font_shadow_color", Color("943b21"))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	road_button = UIStyle.quiet(StationKit.button("Trader's road", _toggle_road))
	road_button.add_theme_font_override("font", UIStyle.body("medium"))
	StationKit.shrink(road_button, 17 if compact else 24, 5, 3)
	road_button.tooltip_text = Loc.t("The trader's road · a new ware after every boss")
	road_button.set_meta("key", "market:road")
	road_button.size_flags_vertical = SIZE_SHRINK_CENTER
	road_button.name = "TraderRoad"
	head.add_child(road_button)
	var separator := VSeparator.new()
	separator.custom_minimum_size.y = 25
	separator.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(separator)
	var unit := UIStyle.label("Purse", 16 if compact else 23, PALE)
	unit.autowrap_mode = TextServer.AUTOWRAP_OFF
	unit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(unit)
	purse = StationKit.Purse.new(menu.coins(), 19 if compact else 26)
	purse.size_flags_vertical = SIZE_SHRINK_CENTER
	purse.unit.add_theme_font_size_override("font_size", 16 if compact else 22)
	purse.unit.add_theme_color_override("font_color", UIStyle.GOLD)
	purse.tooltip_text = String(Save.get_value("name", "")) + "   ·   " + Loc.t("Bout %d") % at.x
	purse.mouse_filter = MOUSE_FILTER_PASS
	head.add_child(purse)
	pills_host = HBoxContainer.new()
	pills_host.add_theme_constant_override("separation", 2)
	col.add_child(pills_host)
	_pills()

func _receipt(stall: Control, leave: Button) -> void:
	var cloth := Standard.new()
	stall.add_child(cloth)
	_place(cloth, 0.6975, 0, 0.9775, 0.915)
	cloth.draw.connect(func(): Standard.laurel(cloth, Vector2i(cloth.size.x * 0.5, cloth.size.y * 0.085)))
	var right := VBoxContainer.new()
	stall.add_child(right)
	_place(right, 0.731, 0.115, 0.944, 0.79)
	right.add_theme_constant_override("separation", 6 if compact else 14)
	detail_card = StationKit.card(Color.TRANSPARENT, 0, 0, 0, Color.TRANSPARENT)
	detail_card.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(detail_card)
	foot = VBoxContainer.new()
	foot.add_theme_constant_override("separation", 6 if compact else 14)
	right.add_child(foot)
	var ways := HBoxContainer.new()
	stall.add_child(ways)
	_place(ways, 0.704, 0.898, 0.971, 0.992)
	ways.add_theme_constant_override("separation", 5)
	var buttons := [leave] if leave != null else [
		StationKit.button("Back to the smith", func(): menu.show_screen("yard")),
		StationKit.button("Main menu", func(): menu.show_screen("main"))]
	for b: Button in buttons:
		UIStyle.quiet(b)
		b.add_theme_font_override("font", UIStyle.body("medium"))
		StationKit.shrink(b, (17 if compact else 24) if leave != null else (14 if compact else 18), 3, 3)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ways.add_child(b)

func _first_of(t: String) -> String:
	for id in Market.wares(t):
		if table.has(id):
			return id
	return ""

func _cost(id: String) -> int:
	return Market.price(id, int(table[id].price), at.x)

func _after(id: String) -> int:
	return 0 if Market.is_open(id, open) else Market.comes_after(id)

# ---------- The tabs ----------

func _pills() -> void:
	_empty(pills_host)
	for t in Market.TABS:
		var list: Array = (t[2] as Array).filter(func(i): return table.has(i))
		var here: int = list.filter(func(i): return Market.is_open(i, open)).size()
		var on: bool = t[0] == tab
		var b := UIStyle.quiet(StationKit.button(String(t[1]), _change_tab.bind(t[0])))
		b.set_meta("key", "tab:" + String(t[0]))
		b.tooltip_text = "%s   %d/%d" % [Loc.t(String(t[1])), here, list.size()]
		b.accessibility_name = b.tooltip_text
		b.add_theme_font_override("font", UIStyle.body("bold" if on else "medium"))
		StationKit.shrink(b, 16 if compact else 22, 3, 4 if compact else 8)
		b.add_theme_color_override("font_color", GOLD if on else IVORY)
		var bar := StationKit.plate(UIStyle.GOLD if on else Color(UIStyle.BRONZE_DARK, 0.67), 0, 3, 0, Color.TRANSPARENT)
		bar.border_width_bottom = 3 if on else 1
		b.add_theme_stylebox_override("normal", bar)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 32 if compact else 44
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pills_host.add_child(b)

func _change_tab(id: String) -> void:
	tab = id
	menu.market_tab = id
	sel = _first_of(id)
	menu.market_sel = sel
	qty = 1
	_pills()
	_grid()
	_show_ware()

# ---------- The wares ----------

func _grid() -> void:
	_empty(shelf_rows)
	var newest := String(Market.AFTER_BOSS[open - 1]) if open > 0 else ""
	var stock := Market.wares(tab).filter(func(i): return table.has(i))
	# Move the selected ware to the central turntable, leaving the rest
	# on the two wings. The tab's data and keyboard order stay intact.
	var middle := floori(stock.size() * 0.5)
	var chosen := stock.find(sel)
	for i in stock.size():
		var id := String(stock[i])
		var tile := _tile(id, id == newest, stock.size() > 5)
		shelf_rows.add_child(tile)
		var slot := middle if i == chosen else (chosen if i == middle else i)
		if slot == middle:
			_place(tile, 0.346, 0, 0.654, 1)
		elif slot < middle:
			var width := 0.346 / middle
			_place(tile, width * slot, 0, width * (slot + 1), 1)
		else:
			var width := 0.346 / (stock.size() - middle - 1)
			_place(tile, 0.654 + width * (slot - middle - 1), 0, 0.654 + width * (slot - middle), 1)

# A shallow, stepped block under each cached side view. The number and
# width of these blocks follow the wares, from three products to seven.
static func _display_block(layer: Control) -> void:
	var w := minf(layer.size.x * 0.87, layer.size.y * 0.265)
	var h := layer.size.y * 0.083
	var x := (layer.size.x - w) * 0.5
	var y := layer.size.y * 0.571
	layer.draw_rect(Rect2(x - 3, y + h * 0.65, w + 8, h * 0.57), Color("2a0d0399"))
	layer.draw_rect(Rect2(x, y, w, h * 1.1), Color("55290f"))
	layer.draw_rect(Rect2(x - 1, y + h * 0.88, w + 2, h * 0.09), Color("de9450"))
	layer.draw_rect(Rect2(x, y, w, h * 0.86), Color("793b23"))
	layer.draw_rect(Rect2(x + 3, y + 3, w - 6, h * 0.86 - 5), Color("59291d"))
	layer.draw_rect(Rect2(x + w * 0.15, y + h * 0.3, w * 0.7, h * 0.4), Color("30110973"))

func _tile(id: String, fresh: bool, dense: bool) -> Control:
	var it: Dictionary = table[id]
	var carry := StationKit.carry_of(kit, id)
	var after := _after(id)
	var on := id == sel
	var t := StationKit.card(Color.TRANSPARENT, 0, 0, 0, Color.TRANSPARENT)
	t.tooltip_text = Loc.t(String(it.name)) + "
" + (StationKit.carry_line(carry) if after <= 0 else Loc.t("After the boss of bout %d") % after)
	t.accessibility_name = t.tooltip_text
	var layer := Control.new()
	t.add_child(layer)
	if not on:
		var pic := Thumbs.preview_item(layer, id, 0)
		if pic != null:
			_place(pic, 0, 0.36 if dense else 0.335, 1, 0.735)
			pic.modulate = Color("c4a485") if after > 0 else Color("ffe3bf")
			layer.draw.connect(_display_block.bind(layer))
	else:
		layer.draw.connect(func():
			var p := Vector2(layer.size.x * 0.5, layer.size.y * 0.731)
			for i in 5:
				layer.draw_rect(Rect2(p.x - 12 + 2.5 * i, p.y + 3 * i, 24 - 5 * i, 3), GOLD))
	var copy := VBoxContainer.new()
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 0)
	layer.add_child(copy)
	_place(copy, 0.015, 0.785, 0.985, 1)
	copy.grow_vertical = GROW_DIRECTION_BEGIN
	var name_px := (19 if compact else 28) if on else ((14 if compact else 18) if dense else (16 if compact else 24))
	var nm := UIStyle.label(String(it.name), name_px, GOLD if on else IVORY)
	nm.add_theme_font_override("font", UIStyle.serif(1, 700) if on else UIStyle.body("bold"))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.add_child(nm)
	if after > 0:
		var lock := UIStyle.label(Loc.t("after bout %d") % after, 14 if compact else 18, PALE)
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		copy.add_child(lock)
	else:
		var cost := _cost(id)
		var price := UIStyle.label(Loc.t("%d denarii") % cost, 15 if compact else 21, PALE if cost <= menu.coins() else StationKit.BAD)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		copy.add_child(price)
		var bottom := HBoxContainer.new()
		bottom.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.add_child(bottom)
		if fresh:
			bottom.add_child(StationKit.kicker("NEW", UIStyle.GOLD, 12 if compact else 16))
		var badge := UIStyle.label("%d/%d" % [carry.have, carry.max], 13 if compact else 17, StationKit.BAD if carry.why != "" else PALE)
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		bottom.add_child(badge)
	if on:
		var hint := UIStyle.label("Drag to turn it", 13 if compact else 17, PALE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		copy.add_child(hint)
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
		stage.show_model(g, {"stand": "none", "yaw": -0.63, "pitch": 0.28, "spin": 0.24, "k": 1.07, "lift": 0.0})
		# Lower flat goods to the turntable without moving the player's camera.
		var span := stage.box.size
		var drop := 0.16 * maxf(0.0, 1.0 - span.y / maxf(0.01, maxf(span.x, span.z)))
		_place(frame, 0.346, drop, 0.654, drop + 0.61)
	else:
		stage.clear()
	_detail()

func _detail() -> void:
	_empty(detail_card)
	_empty(foot)
	var it: Dictionary = table[sel]
	var after := _after(sel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6 if compact else 15)
	detail_card.add_child(col)
	var title := UIStyle.label(String(it.name), 26 if compact else 41, GOLD)
	title.add_theme_font_override("font", UIStyle.serif(-1, 820))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	if after <= 0:
		var each := UIStyle.label(Loc.t("%d denarii") % _cost(sel), 17 if compact else 24, PALE)
		each.add_theme_font_override("font", UIStyle.body("bold"))
		each.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(each)
	col.add_child(HSeparator.new())
	var tv := preload("res://scripts/ui/menu_page.gd").scroll(col, "ItemDescription")
	tv.add_theme_constant_override("separation", 5 if compact else 15)
	var lines := [[it.get("desc", ""), IVORY]]
	# The Hand of Jupiter describes its own tap/hold actions, which differ from throwing a pot.
	if sel != "telekinesis":
		lines.append([menu.MARKET_USE[menu.kit_use(sel)], PALE])
	if menu.FRIENDLY_FIRE.has(sel) and sel != "thunderPot": # Its description already includes the warning.
		lines.append(["Hurts friends too", GOLD])
	for line in lines:
		var lab := UIStyle.label(String(line[0]), 15 if compact else 23, line[1])
		tv.add_child(lab)
	if sel == "thunderPot" or sel == "blastArrow":
		var radius: float = Throwables.THUNDER.radius if sel == "thunderPot" else Throwables.BLAST_ARROW.radius
		var stat := HBoxContainer.new()
		var what := UIStyle.label("Blast radius", 15 if compact else 20, PALE)
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		stat.add_child(what)
		var value := UIStyle.label(Loc.t("%.1f m") % radius, 15 if compact else 20, IVORY)
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		stat.add_child(value)
		value.add_theme_font_override("font", UIStyle.body("bold"))
		col.add_child(stat)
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
	var cl := UIStyle.label(StationKit.carry_line(carry), 15 if compact else 19, GOLD if carry.why != "" else PALE)
	col.add_child(cl)
	col.add_child(HSeparator.new())
	if most > 1:
		col.add_child(_stepper(most))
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
	buy_btn.custom_minimum_size.y = 42 if compact else 65
	StationKit.shrink(buy_btn, 17 if compact else 24, 8, 4)
	foot.add_child(buy_btn)
	var balance := int(menu.coins())
	var need := (total if most > 0 else 0) - balance
	var quote := Loc.t("Balance after · %s denarii") % StationKit.coin_text(balance if balance >= Save.UNLIMITED else -need)
	if need > 0:
		quote = Loc.t("You have %d · this costs %d (%d more needed)") % [balance, total, need]
	var note := UIStyle.label(quote, 14 if compact else 19, StationKit.BAD if need > 0 else PALE)
	note.name = "ProjectedBalance"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(note)

func _stepper(most: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5 if compact else 10)
	var amount := UIStyle.label("Quantity", 16 if compact else 22, IVORY)
	amount.size_flags_horizontal = SIZE_EXPAND_FILL
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(amount)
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
	n.add_theme_font_size_override("font_size", 18 if compact else 23)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for b: Button in [minus, plus]:
		b.custom_minimum_size = Vector2.ONE * (33 if compact else 43)
		StationKit.shrink(b, 18 if compact else 21, 4, 3)
		for state in ["disabled", "normal"]:
			var edge := UIStyle.BRONZE if state == "disabled" else UIStyle.GOLD
			b.add_theme_stylebox_override(state, StationKit.plate(edge, 1, 3, 2, Color("381b12")))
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
	road_button.text = "Your bag" if road_host.visible else "Trader's road"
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

func _draw_tray() -> void:
	# A full bag grows upwards, covering the decorative shelf trim.
	bag_host.draw_rect(Rect2(-26, -5, bag_host.size.x + 43, bag_host.size.y + 19), Color("241008ed"))
	bag_host.draw_rect(Rect2(-26, -5, bag_host.size.x + 43, 1), Color("a57039"))

func _bag() -> void:
	_empty(bag_host)
	var count := Throwables.hotbar_of(kit).size()
	var single_row := count in [1, 2, 3]
	var strip := StationKit.bag_strip(kit, 35 if compact else 49, not single_row)
	bag_host.add_child(strip)
	if single_row:
		var title := VBoxContainer.new()
		title.size_flags_vertical = SIZE_SHRINK_CENTER
		title.custom_minimum_size.x = inner.x * 0.113
		var text := UIStyle.label("Your bag", 16 if compact else 24, GOLD)
		text.add_theme_font_override("font", UIStyle.serif(1, 700))
		title.add_child(text)
		title.add_child(UIStyle.label("%d / %d" % [count, Throwables.BAG_KINDS], 14 if compact else 18, PALE))
		strip.add_child(title)
		strip.move_child(title, 0)
		strip.tooltip_text = Loc.t("Keys 1 to 9 take a ware in hand in the fight.")
		for slot in strip.get_meta("slots"):
			var model := slot.get_node_or_null("ModelPreview") as TextureRect
			if model:
				model.custom_minimum_size = Vector2.ONE * (40 if compact else 64)

func _empty(c: Node) -> void:
	StationKit.keep_focus(c)
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()
