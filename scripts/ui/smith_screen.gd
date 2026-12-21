class_name SmithScreen
extends VBoxContainer

## A service is a card: pointed at, it shows its quote on the anvil; pressed, it is paid for (one button for one thing).
## The smith's catalogue, armour rack and design bench keep their own transactions.

const GROUPS := [["arms", "Your arms", ""], ["sale", "For sale", ""], ["works", "Masterworks", ""], ["designs", "Your designs", ""]]
const TABS := [["weapons", "Weapons", ""], ["armour", "Armour", ""], ["bench", "Design armour", ""]]
const HAIR := Color("645133")

var menu: Control
var tab := "weapons"
var sel: Dictionary = {}
var group := "arms"
var inner := Vector2(1392, 768)
var compact := false
var left_w := 520.0
var right_w := 800.0
var purse: StationKit.Purse
var stage: Stage3D
var pills_host: VBoxContainer
var list_host: VBoxContainer
var catalogue_scroll: ScrollContainer
var _catalogue_marks := {}
var detail_card: VBoxContainer
var stats_host: HBoxContainer
var footer: VBoxContainer
var caption: Label
var hammer: Node3D
var busy := false
var a: Dictionary = {}
var service := ""
var quote: Dictionary = {}
var commit: Button
var smithy: Node3D

static func build(m: Control, v: VBoxContainer) -> SmithScreen:
	var s := SmithScreen.new()
	s.menu = m
	var leave: Button = null
	if v.get_child_count() > 0 and v.get_child(0) is Button:
		leave = v.get_child(0)
		v.remove_child(leave)
	# (Whatever Menu says over the screen, "Not enough denarii", is shown as a warning.)
	StationKit.take_msg(m, v)
	v.add_child(s)
	s.setup(leave)
	return s


func setup(leave: Button) -> void:
	inner = StationKit.shop_size(menu.panel, menu.get_viewport_rect().size)
	compact = inner.y < 640 or inner.x < 1140
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8 if compact else 14)
	a = menu.arms()
	tab = menu.smith_tab
	purse = StationKit.shop_head(self, menu, "The smith", leave, compact)
	var tabs := HBoxContainer.new()
	add_child(tabs)
	var nav := StationKit.shop_tabs(TABS, tab, _switch_tab, compact)
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(nav)
	var all_: Dictionary = Armory.mend_all(menu.armor_wear(), menu.worn_armor())
	if int(all_.cost) > 0:
		var mend_all := StationKit.button(Loc.t("Mend all armour · %d denarii") % int(all_.cost), menu._mend_all_armour, true)
		mend_all.disabled = int(all_.cost) > menu.coins()
		mend_all.autowrap_mode = TextServer.AUTOWRAP_OFF
		mend_all.tooltip_text = Loc.t("The armourer puts back every plate your armour has lost.") + (Loc.t(" Purse after: %d") % (menu.coins() - int(all_.cost)) if int(all_.cost) <= menu.coins() else Loc.t(" %d more needed") % (int(all_.cost) - menu.coins()))
		if compact:
			StationKit.shrink(mend_all, 13, 10.0, 4.0)
		tabs.add_child(mend_all)

	if not menu.last_result.is_empty():
		var l := UIStyle.label(String(menu.last_result.get("text", "")), 14, UIStyle.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = l.text
		add_child(l)


	if tab == "armour":
		ArmourShop.build(menu, self)
		return
	if tab == "bench":
		ArmourBench.build(menu, self)
		return
	group = menu.smith_group
	sel = menu.smith_sel
	_sync_selection()
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gap := roundi(inner.x * 0.032)
	body.add_theme_constant_override("separation", gap)
	add_child(body)
	left_w = floorf(inner.x * 0.532)
	right_w = inner.x - left_w - 2 * gap - 1
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = left_w
	left.add_theme_constant_override("separation", 11 if compact else 19)
	body.add_child(left)
	pills_host = VBoxContainer.new()
	left.add_child(pills_host)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 11 if compact else 21)
	scroll.add_child(content)
	list_host = VBoxContainer.new()
	content.add_child(list_host)
	detail_card = VBoxContainer.new()
	detail_card.add_theme_constant_override("separation", 0)
	content.add_child(detail_card)
	var rule := ColorRect.new()
	rule.color = HAIR
	rule.custom_minimum_size.x = 1
	body.add_child(rule)
	_preview_frame(body)
	footer = VBoxContainer.new()
	add_child(footer)
	_pills()
	_list()
	_show()
	var note: Dictionary = menu.station_note
	menu.station_note = {}
	StationKit.show_note(menu, purse, note)

func _switch_tab(id: String) -> void:
	if not busy:
		menu.smith_tab = id
		menu.show_screen("yard")

func _sync_selection() -> void:
	var kinds := {"arms": ["arm", "rack", "pro"], "sale": ["base"], "works": ["odd"], "designs": ["design"]}
	if not kinds.has(group):
		group = "arms"
	if not kinds[group].has(sel.get("kind")) or not _valid(sel):
		match group:
			"sale": sel = {"kind": "base", "key": Arms.bases()[0].key}
			"works": sel = {"kind": "odd", "i": 0} if not Arms.oddities(menu.run_seed(), _stage()).is_empty() else {"kind": "empty"}
			"designs":
				var designs := _design_rows()
				sel = designs[0] if not designs.is_empty() else {"kind": "empty"}
			_:
				var rows := _arm_rows()
				sel = rows[0] if not rows.is_empty() else {"kind": "empty"}
		menu.smith_sel = sel

func _pills() -> void:
	_empty(pills_host)
	pills_host.add_child(StationKit.shop_tabs(GROUPS, group, _switch_group, compact))

func _switch_group(id: String) -> void:
	if busy or group == id:
		return
	group = id
	menu.smith_group = id
	_sync_selection()
	_pills()
	_list()
	_show()

func _stage() -> int:
	return int(Save.get_value("coop_stage" if Net.active() else "stage", 1))

# ---------- What can be picked ----------

## His arms: the two hands, what hangs on the smith's rack, his prosthetics.
func _arm_rows() -> Array:
	# (Only the hands he has: a hand lost, or with a prosthetic in its place, is not a hand to fill: its prosthetic is below.)
	var hands: Dictionary = Arms.hands_of(menu.body())
	var rows: Array = []
	for side in ["R", "L"]:
		if hands[side]:
			rows.append({"kind": "arm", "side": side})
	for i in (a.rack as Array).size():
		rows.append({"kind": "rack", "i": i})
	var pros: Dictionary = Body.smith_prosthetics(menu.body())
	for part in pros:
		rows.append({"kind": "pro", "part": String(part)})
	return rows

func _design_rows() -> Array:
	var out: Array = []
	var designs: Array = load("res://scripts/ui/forge.gd").gallery()
	for i in designs.size():
		if not Arms.buy_design(a, designs[i], "", -1, "", Arms.hands_of(menu.body())).has("error"):
			out.append({"kind": "design", "i": i})
	return out

func _valid(s: Dictionary) -> bool:
	match String(s.get("kind", "")):
		"arm": return ["R", "L"].has(String(s.get("side", ""))) and bool(Arms.hands_of(menu.body()).get(String(s.get("side", "")), false))
		"rack": return int(s.get("i", -1)) >= 0 and int(s.get("i", -1)) < (a.rack as Array).size()
		"base": return not Arms.base(String(s.get("key", ""))).is_empty()
		"odd": return int(s.get("i", -1)) >= 0 and int(s.get("i", -1)) < Arms.oddities(menu.run_seed(), _stage()).size()
		"design": return int(s.get("i", -1)) >= 0 and int(s.get("i", -1)) < (load("res://scripts/ui/forge.gd").gallery() as Array).size()
		"pro": return Body.smith_prosthetics(menu.body()).has(String(s.get("part", "")))
	return false

## The row always shows the item in hand. The anvil and confirmation can
## use the same view of a quote, which may have repaired or changed it.
static func hand_design(arms: Dictionary, side: String) -> Dictionary:
	var held = arms.get("main" if side == "R" else "off")
	if not held is Dictionary or not held.get("voxels") is Array:
		return {}
	var missing: Array = arms.get("wear", {}).get(side, [])
	if missing.is_empty():
		return held
	var design: Dictionary = held.duplicate()
	var chips := {}
	for i in missing:
		chips[int(i)] = true
	var intact := []
	for i in held.voxels.size():
		if not chips.has(i):
			intact.append(held.voxels[i])
	design.voxels = intact
	return design

## The weapon a pick stands for (null: an empty hand, or a prosthetic).
func _weapon_of(s: Dictionary) -> Variant:
	match String(s.kind):
		"arm": return a.main if String(s.side) == "R" else a.off
		"rack":
			var stored: Dictionary = a.rack[int(s.i)]
			return hand_design({"main":stored, "wear":{"R":stored.get("rack_wear", [])}}, "R")
		"base": return Data.preset(String(s.key))
		"odd": return Arms.oddities(menu.run_seed(), _stage())[int(s.i)]
		"design": return (load("res://scripts/ui/forge.gd").gallery() as Array)[int(s.i)]
	return null

func _pick(s: Dictionary) -> void:
	if busy or s == sel:
		return
	StationKit.tick()
	var previous := sel
	sel = s
	menu.smith_sel = s
	# Keep the actual cards in place. Replacing the scroll container can
	# reset the shelf when focus is restored after the layout pass.
	if catalogue_scroll:
		for item in [previous, s]:
			var key := _key_of(item)
			if _catalogue_marks.has(key):
				_catalogue_marks[key].call(item == s)
	else:
		_list()
	_show()

func _list() -> void:
	_catalogue_marks.clear()
	_empty(list_host)
	catalogue_scroll = null
	var box := list_host
	if group == "arms":
		var hands := _grid()
		hands.columns = 2
		box.add_child(hands)
		for r in _arm_rows():
			var cell: Control = _hand(r) if r.kind == "arm" else _row(r)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # (beside the one hand, the prosthetic as wide as a hand: it was squeezed to its icon)
			hands.add_child(cell)
		return
	# Keep the selected ware and its actions above a long catalogue.
	var scroll := ScrollContainer.new()
	# At large UI scales show two complete shelves, plus the heading
	# where present and the link beneath the three masterworks.
	if compact:
		var shelves := 2 * 58 + 10
		var heading := 0 if group == "sale" else 22
		var link := 40 if group == "works" else 0
		scroll.custom_minimum_size.y = shelves + heading + link
	else:
		scroll.custom_minimum_size.y = clampf(inner.y * 0.34, 126, 335)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_host.add_child(scroll)
	catalogue_scroll = scroll
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	match group:
		"sale":
			var grid := _grid()
			box.add_child(grid)
			for b in Arms.bases():
				grid.add_child(_sale_tile(b))
		"works":
			box.add_child(StationKit.kicker("Vulcanus's masterworks · this bout only, one of each", UIStyle.GOLD, 12, true))
			var grid := _grid()
			box.add_child(grid)
			var key := "%d:%d" % [menu.run_seed(), _stage()]
			var sold: Array = (Save.get_value("oddities_sold", {}) as Dictionary).get(key, [])
			var list := Arms.oddities(menu.run_seed(), _stage())
			for i in list.size():
				grid.add_child(_odd_tile(list[i], i, sold.has(int(list[i].oddity.i))))
		"designs":
			var rows := _design_rows()
			if rows.is_empty():
				var none := UIStyle.label("You have made no designs yet: draw one at the forge and the smith will make it to order.", 14, UIStyle.MUTED)
				none.custom_minimum_size.x = left_w - 40.0
				box.add_child(none)
			box.add_child(StationKit.kicker("Your designs · made to order", UIStyle.BRONZE, 12, true))
			var grid := _grid()
			box.add_child(grid)
			for r in rows:
				grid.add_child(_design_tile(r))

	box.add_child(_link("Forge a new weapon from nothing", func(): menu._scratch_forge()))

func _link(title: String, action: Callable) -> Button:
	var b := StationKit.button(title, func():
		if not busy:
			action.call())
	UIStyle.quiet(b)
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.custom_minimum_size.y = 34 if compact else 48
	b.add_theme_font_size_override("font_size", 16 if compact else 21)
	b.add_theme_constant_override("h_separation", 8)
	return b

func _hand(r: Dictionary) -> PanelContainer:
	var on := r == sel
	var d := hand_design(a, r.side)
	var card := StationKit.card(UIStyle.GOLD if on else HAIR, 1, 0, 0, Color("261b10bd") if on else Color("110d097d"))
	card.custom_minimum_size.y = 57 if compact else 80
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10 if compact else 18)
	card.add_child(row)
	if not Thumbs.preview_weapon(row, d, 53 if compact else 74):
		var gap := Control.new()
		gap.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(gap)
	var col := VBoxContainer.new()
	col.size_flags_vertical = SIZE_SHRINK_CENTER
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(_small("Main hand" if r.side == "R" else "Off hand"))
	var title := _roman(String(d.get("name", "?")) if d else "Empty", 18 if compact else 25)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	card.tooltip_text = title.text
	if d:
		card.tooltip_text += " · " + (Loc.t("condition %d%%") % roundi(Arms.condition(a, r.side) * 100))
		var coat: String = Arms.COATING_NAMES.get(d.get("imbue", ""), "")
		card.tooltip_text += " · " + Loc.t("%s%d voxels") % [(Loc.t(coat) + " · ") if coat != "" else "", d.voxels.size()]
	StationKit.pickable(card, func(): _pick(r), "row:" + _key_of(r))
	if on:
		card.set_meta("start", true)
	return card

func _small(text_: String) -> Label:
	var l := StationKit.kicker(text_, UIStyle.MUTED, 12 if compact else 16, true)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UIStyle.body("bold"))
	return l

func _roman(text_: String, px: int, color := UIStyle.TEXT) -> Label:
	var l := UIStyle.label(Loc.t(text_), px, color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UIStyle.serif(0, 600))
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2 if left_w >= 445 else 1
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	return g

## What names a thing of the smith's (an arm, a rack's place, a ware) for the focus to find it again.
func _key_of(r: Dictionary) -> String:
	return "%s:%s" % [r.get("kind", ""), r.get("key", r.get("i", r.get("side", r.get("part", ""))))]

## A rack entry or a fitted prosthetic, at its current upgrade level.
func _row(r: Dictionary) -> Control:
	var on := r == sel
	var d: Variant = _weapon_of(r)
	var kind := String(r.kind)
	var card := StationKit.card(UIStyle.GOLD if on else UIStyle.BRONZE_DARK, 2 if on else 1, 8, 8)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var px := 46 if compact else 58
	var title := ""
	var name_ := ""
	var sub := ""
	var full := ""
	match kind:
		"rack":
			Thumbs.preview_weapon(row, d, px)
			title = "Kept for you"
			name_ = str(d.get("name", "?"))
			sub = Loc.t("%d voxels") % (d.voxels as Array).size()
		"pro":
			var part := String(r.part)
			var pk: String = Body.smith_prosthetics(menu.body())[part]
			var lv := Body.pro_level(menu.body(), part)
			Thumbs.preview_prosthetic(row, pk, part, lv, px)
			title = Body.label(part)
			name_ = Loc.t(String(Body.PROSTHETICS[pk].name))
			var step := Loc.t(String(Body.PRO_STEPS[lv - 1].label)) if lv > 0 else Loc.t("As the physician made it")
			var pct := roundi(Body.pro_fn(pk, lv) * 100.0)
			full = Loc.t("%s · works %d%% as well as a limb of your own") % [step, pct]
			sub = "%d%% · %s" % [pct, step] if compact else full
	row.add_child(col)
	# The rack already scrolls vertically. Wrap the entire label instead of
	# cutting off translated headings or player-made weapon names.
	var heading := StationKit.kicker(title, UIStyle.BRONZE, 12)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(heading)
	var n := UIStyle.label(name_, 16 if compact else 18, UIStyle.TEXT)
	col.add_child(n)
	var sl := UIStyle.label(sub, 12, UIStyle.MUTED)
	col.add_child(sl)
	card.tooltip_text = n.text + " · " + (full if full != "" else sl.text)
	card.accessibility_name = card.tooltip_text
	StationKit.pickable(card, func(): _pick(r), "row:" + _key_of(r))
	if on:
		card.set_meta("start", true)
	return card

func _tile_frame(r: Dictionary, border: Color, width := 1) -> PanelContainer:
	var t := StationKit.card(border, 0, 9 if compact else 13, 0, Color("170f0d70"))
	var rule := t.get_theme_stylebox("panel") as StyleBoxFlat
	rule.border_width_bottom = 1
	rule.content_margin_top = 5 if compact else 7
	rule.content_margin_bottom = rule.content_margin_top
	t.custom_minimum_size.y = 56 if compact else 76
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var key := _key_of(r)
	StationKit.pickable(t, func(): _pick(r), "tile:" + key)
	_catalogue_marks[key] = func(on: bool):
		rule.border_color = UIStyle.GOLD if on else border
		rule.bg_color = Color("302211cf") if on else Color("170f0d70")
		rule.border_width_left = 3 if on else (width if width > 1 else 0)
		if on:
			t.set_meta("start", true)
		elif t.has_meta("start"):
			t.remove_meta("start")
		var title := t.find_child("StockTitle", true, false)
		if title:
			title.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if on else UIStyle.TEXT)
		StationKit._ring(t)
	_catalogue_marks[key].call(r == sel)
	return t

func _tile_body(t: PanelContainer, d: Dictionary, name_: String, sub: String, sub_color: Color) -> void:
	var row := HBoxContainer.new()
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.add_theme_constant_override("separation", 7 if compact else 12)
	t.add_child(row)
	Thumbs.preview_weapon(row, d, 44 if compact else 60)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2 if compact else 4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var title := UIStyle.label(name_, 17 if compact else 21, UIStyle.GOLD_LIGHT if t.has_meta("start") else UIStyle.TEXT)
	title.name = "StockTitle"
	title.add_theme_font_override("font", UIStyle.body("bold"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	col.add_child(UIStyle.label(sub, 15 if compact else 18, sub_color))
	t.tooltip_text = Loc.t(name_) + " · " + sub
	t.accessibility_name = t.tooltip_text

func _sale_tile(b: Dictionary) -> Control:
	var key: String = b.key
	var r := {"kind": "base", "key": key}
	var cost := _base_cost(key)
	var t := _tile_frame(r, UIStyle.BRONZE_DARK)
	_tile_body(t, Data.preset(key), str(b.name), "%d %s" % [Arms.base_price(b), Loc.t("denarii")], UIStyle.GOLD if cost.afford else StationKit.BAD)
	return t

## What a base costs him now: whether he can pay, the trade-in on what he hands over.
func _base_cost(key: String) -> Dictionary:
	var b := Arms.base(key)
	var pre := Arms.buy(a, key, "", "", Arms.hands_of(menu.body()))
	return _purchase_quote(pre, Arms.base_price(b), a, menu.coins())

## A design goes into one eligible hand. Never offer credit for selling
## both or for a piece the actual transaction will leave equipped.
static func _purchase_quote(pre: Dictionary, price: int, arms: Dictionary, coins: int) -> Dictionary:
	var choose: bool = pre.has("choose")
	var trade := 0
	if choose:
		for sd in pre.choose:
			trade = maxi(trade, int(pre.credits[sd]) if pre.has("credits") else Arms.sale_price(arms.main if sd == "R" else arms.off))
	else:
		trade = int(pre.get("trade_in", 0))
	return {"pre": pre, "choose": choose, "trade": trade, "afford": not pre.has("error") and price <= coins + trade}

func _odd_tile(d: Dictionary, i: int, sold: bool) -> Control:
	var tier := int(d.oddity.get("tier", 1))
	var r := {"kind": "odd", "i": i}
	var t := _tile_frame(r, Masterworks.colour(tier), 2 if tier < 4 else 3)
	var price := Arms.oddity_price(d)
	var sub := Loc.t("Sold") if sold else "%d %s" % [price, Loc.t("denarii")]
	_tile_body(t, d, str(d.get("name", "?")), sub, UIStyle.MUTED if sold else UIStyle.GOLD)
	if sold:
		t.modulate = Color(1, 1, 1, 0.55)
	return t

func _design_tile(r: Dictionary) -> Control:
	var d: Dictionary = (load("res://scripts/ui/forge.gd").gallery() as Array)[int(r.i)]
	var t := _tile_frame(r, UIStyle.BRONZE_DARK)
	_tile_body(t, d, str(d.get("name", "?")), "%d %s" % [Arms.design_price(d), Loc.t("denarii")], UIStyle.GOLD)
	return t

func _preview_frame(parent: Control) -> void:
	var shell := StationKit.card(HAIR, 1, 1, 0, Color("120d0ad9"))
	shell.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(shell)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	shell.add_child(stack)
	var frame := Control.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.clip_contents = true
	stack.add_child(frame)
	stage = Stage3D.new()
	frame.add_child(stage)
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.tooltip_text = Loc.t("Drag to turn the anvil")
	UIStyle.gradient(frame, [Color("110c0999"), Color.TRANSPARENT, Color.TRANSPARENT, Color("110c09bb")], [0.0, 0.22, 0.79, 1.0], true)
	caption = _small("")
	frame.add_child(caption)
	caption.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	caption.offset_left = 14 if compact else 22
	caption.offset_top = 12 if compact else 18
	caption.offset_right = -caption.offset_left
	caption.offset_bottom = caption.offset_top + 26
	caption.add_theme_color_override("font_color", UIStyle.GOLD)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = HAIR
	stack.add_child(rule)
	stats_host = HBoxContainer.new()
	stats_host.custom_minimum_size.y = 65 if compact else 98
	stack.add_child(stats_host)
	_scenery()

## Only the north wall and hearth are visible. Keep them outside the moving pivot,
## dimmed on a separate light layer so the weapon's colour stays true.
func _scenery() -> void:
	if DisplayServer.get_name() == "headless":
		return
	smithy = Node3D.new()
	stage.vp.add_child(smithy)
	VoxelArt.place(smithy, "forge_room", Vector3.ZERO, 0)
	VoxelArt.place(smithy, "forge_hearth", Vector3(-2.4, 0, -3.8), 0)
	for mi in smithy.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for light in stage.vp.find_children("*", "DirectionalLight3D", true, false):
		light.light_cull_mask = 1
	var fire := OmniLight3D.new()
	smithy.add_child(fire)
	fire.position = Vector3(-2.4, 1.36, -2.7)
	fire.light_cull_mask = 2
	fire.light_color = Color("ff782d")
	fire.light_energy = 3.6
	fire.omni_range = 6
	smithy.rotation.y = -0.32

func _figure(label: String, value: String, changed := false) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.size_flags_vertical = SIZE_SHRINK_CENTER
	col.size_flags_stretch_ratio = 1.44 if changed else 1.0
	stats_host.add_child(col)
	var key := _small(label)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(key)
	var amount := _roman(value, 19 if compact else 27, UIStyle.GOLD_LIGHT if changed else UIStyle.TEXT)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(amount)

func _stats(d: Dictionary) -> void:
	var stats := ForgeLib.compute_stats(d)
	if service == "whetstone":
		_figure("Sharpness", "%d%% → %d%%" % [quote.before, quote.after], true)
	elif service == "temper":
		_figure("Steel voxels", "%d → %d" % [quote.before, quote.after], true)
	elif sel.kind == "arm":
		var pct := roundi(Arms.condition(a, sel.side) * 100)
		_figure("Condition", "%d%% → 100%%" % pct if service == "repair" else "%d%%" % pct, service == "repair")
	else:
		_figure("Voxels", str(stats.voxelCount))
	_figure("Mass", "%.2f kg" % stats.mass)
	_figure("Reach", "%d cm" % roundi(stats.reach * 100))
	var tips := PackedStringArray()
	var bars := ForgeLib.five_bars(d)
	for r in ForgeLib.bar_rows(d):
		tips.append("%s   %d" % [Loc.t(r[1]), roundi(100 * bars[r[0]])])
	stage.tooltip_text = Loc.t("Drag to turn the anvil") + "\n" + "\n".join(tips)

func _show() -> void:
	service = ""
	quote = {}
	_empty(footer)
	commit = null
	_detail()
	_model()

## Derive the preview from the actual proposed loadout. Upgrades leave chips
## in place. Remove only those cells on a copy, never on the saved design.
func _model(working := false) -> void:
	_empty(stats_host)
	var d = _weapon_of(sel)
	var root := Node3D.new()
	caption.text = Loc.t("Your arms").to_upper() if group == "arms" else ""
	var opts := {"stand": "plinth", "yaw": 0.32, "pitch": 0.13, "spin": 0.0, "exact": true, "k": 1.15, "lift": 0.0}
	if sel.kind == "pro":
		var part := String(sel.part)
		var pk: String = Body.smith_prosthetics(menu.body())[part]
		root.add_child(Thumbs.prosthetic_model(pk, part, Body.pro_level(menu.body(), part)))
		_figure(Body.label(part), Loc.t(Body.PROSTHETICS[pk].name))
	elif d is Dictionary and not (d.get("voxels", []) as Array).is_empty():
		if sel.kind == "arm":
			d = hand_design(quote.get("arms", a), sel.side)
			if service != "":
				caption.text = Loc.t(quote.caption).to_upper()
		_stats(d)
		if not d.voxels.is_empty():
			root.free()
			root = Thumbs.model(d)
	else:
		caption.text = Loc.t("Empty").to_upper()
		_figure("Condition", "—")
	if working:
		if sel.kind != "pro" and root.get_child_count() > 0:
			Stage3D.lay_flat(root)
		opts.merge({"stand": "anvil", "pitch": 0.42, "k": 1.12}, true)
	stage.show_model(root, opts)
	if smithy:
		var unit := maxf(0.6, stage.whole.size.length())
		smithy.scale = Vector3.ONE * unit
		smithy.position.y = stage.whole.position.y - 0.75 * unit
	if working:
		_hammer()

const HAMMER_UP := 1.3      # the hammer raised: the head out to the side and back
const HAMMER_HIT := 2.4     # and struck: the head down on the blade

func _aim() -> Vector3:
	var s: float = hammer.get_meta("s", 0.3)
	return Vector3(stage.box.size.x * 0.12, stage.box.position.y + stage.box.size.y + s * 0.1, 0.0)

func _hammer() -> void:
	var s := clampf(maxf(stage.box.size.x, stage.box.size.z) * 0.5, 0.2, 0.6)
	hammer = Stage3D.hammer_node(s)
	stage.pivot.add_child(hammer)
	hammer.set_meta("s", s)
	# Held over the blade from the right, the head up till it falls.
	var aim := _aim()
	hammer.position = aim + Vector3(0.675 * s, 0.737 * s, 0.0)
	hammer.rotation.z = HAMMER_UP
	stage.refit(AABB(aim + Vector3(-0.3 * s, 0.0, -0.2 * s), Vector3(1.6 * s, 1.2 * s, 0.4 * s)))

func _work(then: Callable, strikes := 3, cost := 0) -> void:
	if busy:
		return
	busy = true
	_model(true)
	if commit:
		commit.disabled = true
	var aim := _aim()
	var tw := create_tween()
	for i in strikes:
		tw.tween_property(hammer, "rotation:z", HAMMER_UP, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(hammer, "rotation:z", HAMMER_HIT, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			stage.bump(0.9)
			stage.sparks(aim + Vector3(randf_range(-0.04, 0.04), 0.0, 0.0))
			if Sfx:
				Sfx.play(ClashSound.kind_of("anvil"), Vector3.ZERO, 0.8))
	tw.tween_property(hammer, "rotation:z", HAMMER_UP, 0.2)
	tw.tween_callback(func():
		busy = false
		menu.station_note = {"rise": ("−%d" % cost) if cost > 0 else ""}
		then.call())

func _detail() -> void:
	_empty(detail_card)
	var col := detail_card
	col.add_theme_constant_override("separation", 0 if sel.kind == "arm" else 6)
	match String(sel.kind):
		"arm": _detail_arm(col)
		"rack": _detail_rack(col)
		"base": _detail_base(col)
		"odd": _detail_odd(col)
		"design": _detail_design(col)
		"pro": _detail_pro(col)

func _head(col: VBoxContainer, kicker: String, name_: String, sub: String) -> void:
	col.add_child(StationKit.kicker(kicker, UIStyle.BRONZE, 12, true))
	col.add_child(StationKit.heading(name_, 22 if compact else 26))
	if sub != "":
		var l := UIStyle.label(sub, 13, UIStyle.MUTED)
		l.custom_minimum_size.x = left_w - 50.0
		col.add_child(l)

func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	return f

## Arms.upgrade may write to the supplied design. A quote must own that copy.
static func service_quote(arms: Dictionary, side: String, id: String) -> Dictionary:
	var d: Dictionary = arms.main if side == "R" else arms.off
	if id == "repair":
		var result := Arms.repair(arms, side)
		var count: int = arms.wear[side].size()
		result.merge({"title": "Mend", "caption": "After repair", "desc": Loc.t("Restore the %d missing voxels.") % count,
			"why": "Sound" if count == 0 else "", "before": roundi(100 * Arms.condition(arms, side)), "after": 100})
		return result
	var why := Arms.upgrade_why_not(id, d)
	var q := {"title": Arms.UPGRADES[id].label, "why": why, "cost": 0, "desc": ""}
	if why != "":
		return q
	q.merge(Arms.upgrade(arms.duplicate(true), side, id), true)
	var next: Dictionary = q.arms.main if side == "R" else q.arms.off
	if id == "whetstone":
		q.caption = "After honing"
		q.before = roundi(100 * float(d.get("sharpness", 0.0)))
		q.after = roundi(100 * float(next.sharpness))
		q.desc = Loc.t("Raise sharpness from %d%% to %d%%.") % [q.before, q.after]
	else:
		q.caption = "After tempering"
		q.before = 0
		q.after = 0
		var iron := false
		var bronze := false
		for i in d.voxels.size():
			var old: String = d.voxels[i][3]
			var metal: String = next.voxels[i][3]
			if old == "steel":
				q.before += 1
			if metal == "steel":
				q.after += 1
				iron = iron or old == "iron"
				bronze = bronze or old == "bronze"
		q.desc = Loc.t("Replace iron and bronze with harder steel." if iron and bronze else ("Replace iron with harder steel." if iron else "Replace bronze with harder steel."))
	return q

func _select_service(id: String) -> void:
	if busy or id == service:
		return
	StationKit.tick()
	service = id
	_empty(footer)
	_detail()
	_model()

func _job(id: String, q: Dictionary, cb: Callable) -> Control:
	var available: bool = q.why == ""
	var ok: bool = available and q.cost <= menu.coins()
	var active := service == id
	var card := PanelContainer.new()
	var st := StationKit.plate(HAIR, 0, 0, 0, Color("241b107f") if active else Color.TRANSPARENT)
	st.border_width_bottom = 1
	st.border_width_left = 3 if active else 0
	st.border_color = UIStyle.GOLD if active else HAIR
	st.content_margin_left = 16 if compact else 24
	st.content_margin_right = 14 if compact else 20
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", st)
	card.custom_minimum_size.y = 62 if compact else 86
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 9)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.size_flags_vertical = SIZE_SHRINK_CENTER
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	var title := _roman(q.title, 18 if compact else 25, UIStyle.GOLD_LIGHT if active else UIStyle.TEXT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	var desc := UIStyle.label(q.desc if available else Loc.t(q.why), 16 if compact else 21, UIStyle.MUTED)
	desc.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(desc)
	if available:
		if active:
			UIStyle.gradient(card, [Color("a06e2b30"), Color.TRANSPARENT], [0.0, 1.0])
		var cost := _roman(str(q.cost), 19 if compact else 26, StationKit.BAD if not ok else UIStyle.TEXT)
		cost.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(cost)
		# One button for one thing (user: "why are there two buttons to buy the same thing? the master's work did nothing"):
		# the card is the purchase. Pointed at or reached by the keys it shows on the anvil what it would make; pressed, it is paid for.
		StationKit.pickable(card, func(): _buy_job(id, q, ok, cb), "job:" + q.title)
		card.mouse_entered.connect(func(): _preview_service(id, q))
		card.focus_entered.connect(func(): _preview_service(id, q))
		card.tooltip_text = (Loc.t("%s · %d denarii") % [Loc.t(q.title), q.cost]) if ok else Loc.t("You have %d · this costs %d (%d more needed)") % [menu.coins(), q.cost, q.cost - menu.coins()]
	else:
		card.modulate = Color(1, 1, 1, 0.73)
	card.set_meta("job", q.title)
	card.set_meta("ok", ok)
	card.set_meta("cb", cb)
	if active:
		quote = q
		_footer_note(q)
	return card

## The card pointed at: its work shown on the anvil, and the purse after it, nothing paid.
func _preview_service(id: String, q: Dictionary) -> void:
	if busy or id == service:
		return
	service = id
	quote = q
	_footer_note(q)
	_model()

## The card pressed: paid for, once, if the purse holds it.
func _buy_job(id: String, q: Dictionary, ok: bool, cb: Callable) -> void:
	if busy or not ok:
		return
	if service != id:
		service = id
		quote = q
	cb.call()

func _footer_note(q: Dictionary) -> void:
	_empty(footer)
	StationKit.shop_footer(footer, menu.coins(), q.cost, null, compact)

func _commit(id: String, side: String, price: int) -> void:
	if busy or price > menu.coins() or price <= 0 or service != id:
		return
	_work(func():
		var current: Dictionary = menu.arms()
		menu._pay(Arms.repair(current, side) if id == "repair" else Arms.upgrade(current.duplicate(true), side, id), "weapon_repair" if id == "repair" else "forge", id), 3, price)

func _detail_arm(col: VBoxContainer) -> void:
	var side := String(sel.side)
	var d = a.main if side == "R" else a.off
	if d == null:
		col.add_child(UIStyle.label("Empty: buy a shield or a dagger from the rack, or have one made", 17, UIStyle.MUTED))
		col.add_child(_link("Forge a weapon for the off hand", func(): menu._scratch_forge(side)))
		return
	var jobs := {}
	for id in ["repair", "whetstone", "temper"]:
		var q := service_quote(a, side, id)
		jobs[id] = q
		if service == "" and q.why == "" and q.cost <= menu.coins():
			service = id
	if service == "":
		for id in jobs:
			if jobs[id].why == "":
				service = id
				break
	for id in jobs:
		col.add_child(_job(id, jobs[id], _commit.bind(id, side, jobs[id].cost)))
	var links := _flow()
	col.add_child(links)
	links.add_child(_link("Reshape in the forge", func(): menu.open_forge(side)))
	var nw := _link("Forge a new one for this hand", func(): menu._scratch_forge(side))
	nw.tooltip_text = Loc.t("A new weapon from nothing for the %s: the one there now is traded in for half its worth") % Loc.t("main hand" if side == "R" else "off hand")
	links.add_child(nw)
	var sl := _link("Sell", func(): menu._sell_confirm(side))
	sl.disabled = Arms.is_stick(d)
	sl.tooltip_text = Loc.t("Sell · the stick fetches nothing") if sl.disabled else Loc.t("Sell · you get %d denarii") % Arms.sale_price(d)
	links.add_child(sl)

func _detail_rack(col: VBoxContainer) -> void:
	var i := int(sel.i)
	var d: Dictionary = _weapon_of(sel)
	_head(col, "Kept for you", str(d.get("name", "?")), Loc.t("%d voxels") % d.voxels.size())
	var hands: Dictionary = Arms.hands_of(menu.body())
	var racts := _flow()
	col.add_child(racts)
	for hs in ["R", "L"]:
		var side_: String = hs
		var tb := StationKit.button("Take it in the main hand" if hs == "R" else "Take it in the off hand", func(): menu._pay(Arms.take_from_rack(menu.arms(), i, side_), "weapon", "rack"))
		tb.disabled = not hands[hs]
		tb.tooltip_text = Loc.t("Your right hand cannot hold it" if hs == "R" else "Your left hand cannot hold it") if not hands[hs] else Loc.t("Off the rack into that hand; what the hand holds now goes up in its place")
		racts.add_child(tb)

func _detail_pro(col: VBoxContainer) -> void:
	var part := String(sel.part)
	var b: Dictionary = menu.body()
	var kind: String = Body.smith_prosthetics(b)[part]
	var lv := Body.pro_level(b, part)
	_head(col, Body.label(part), Loc.t(String(Body.PROSTHETICS[kind].name)), "")
	var made := Loc.t(String(Body.PRO_STEPS[lv - 1].label)) if lv > 0 else Loc.t("As the physician made it")
	var info := UIStyle.label(Loc.t("%s · works %d%% as well as a limb of your own") % [made, int(round(Body.pro_fn(kind, lv) * 100.0))], 13, UIStyle.GOLD if lv > 0 else UIStyle.MUTED)
	info.custom_minimum_size.x = left_w - 50.0
	col.add_child(info)
	if lv < Body.PRO_STEPS.size():
		var step: Dictionary = Body.PRO_STEPS[lv]
		var price := Body.pro_step_price(kind, lv)
		service = "prosthetic"
		var job := {"title": step.label, "desc": Loc.t(step.desc), "why": "", "cost": price}
		col.add_child(_job(service, job, func():
			if price <= menu.coins():
				_work(func(): menu._pay_body(Body.upgrade_prosthetic(menu.body(), part)), 3, price)))
	else:
		col.add_child(UIStyle.label("Nothing finer can be made", 16, UIStyle.MUTED))

## The price he pays for a thing, and what he would have in his purse after, as lines.
func _cost_lines(col: VBoxContainer, price: int, trade := 0, trade_what := "") -> void:
	var pay := maxi(0, price - trade)
	var short: int = pay - int(menu.coins())
	var l := UIStyle.label((Loc.t("Costs %d · you have %d") % [pay, menu.coins()]) + ((Loc.t(" (%d more needed)") % short) if short > 0 else ""), 15, UIStyle.GOLD if short <= 0 else StationKit.BAD)
	l.custom_minimum_size.x = left_w - 50.0
	if trade > 0:
		l.tooltip_text = Loc.t("%d, less %d for %s") % [price, trade, Loc.t(trade_what)]
	col.add_child(l)

func _detail_base(col: VBoxContainer) -> void:
	var key := String(sel.key)
	var b := Arms.base(key)
	var c := _base_cost(key)
	var pre: Dictionary = c.pre
	_head(col, "For sale", str(b.name), "")
	var goes := "both hands full: you pick which one he takes" if c.choose else ("into both hands" if pre.get("sold", []).size() > 1 else ("into the main hand" if pre.get("side", "R") == "R" else "into the off hand"))
	var gl := UIStyle.label(goes, 13, UIStyle.MUTED)
	gl.custom_minimum_size.x = left_w - 50.0
	col.add_child(gl)
	_cost_lines(col, Arms.base_price(b), int(c.trade), "your old one" if c.choose else "what you hand in")
	var row := _flow()
	col.add_child(row)
	var buy := StationKit.button("Buy", func():
		var r := Arms.buy(menu.arms(), key, "", "", Arms.hands_of(menu.body()))
		if r.has("choose"):
			menu._sell_choice(str(b.name), func(sd): return Arms.buy(menu.arms(), key, sd, "", Arms.hands_of(menu.body())), r.choose, Callable(), Data.preset(key), "weapon", key)
		else:
			menu._pay(r, "weapon", key), bool(c.afford))
	buy.disabled = not bool(c.afford)
	buy.tooltip_text = "" if c.afford else "Not enough in your purse"
	row.add_child(buy)
	if Arms.off_hand_ok(key) and Arms.hands_of(menu.body()).L and Arms.hands_of(menu.body()).R:
		var pre_l := Arms.buy(a, key, "", "L")
		var afford_l: bool = Arms.base_price(b) <= menu.coins() + int(pre_l.get("trade_in", 0))
		var buy_l := StationKit.button("For the off hand", func(): menu._pay(Arms.buy(menu.arms(), key, "", "L"), "weapon", key), afford_l)
		buy_l.disabled = not afford_l
		buy_l.tooltip_text = (Loc.t("Into the off hand, %s") % Loc.t("handing in what is there" if int(pre_l.get("trade_in", 0)) > 0 else "the main hand keeps its weapon")) if afford_l else "Not enough in your purse"
		row.add_child(buy_l)

func _detail_odd(col: VBoxContainer) -> void:
	var i := int(sel.i)
	var d: Dictionary = Arms.oddities(menu.run_seed(), _stage())[i]
	var idx := int(d.oddity.i)
	var tier := int(d.oddity.get("tier", 1))
	var key := "%d:%d" % [menu.run_seed(), _stage()]
	var sold: Array = (Save.get_value("oddities_sold", {}) as Dictionary).get(key, [])
	var price := Arms.oddity_price(d)
	var quote_cost := _purchase_quote(Arms.buy_design(a, d, "", price, "", Arms.hands_of(menu.body())), price, a, menu.coins())
	_head(col, Masterworks.title(tier), str(d.get("name", "?")), "")
	var gems: Array = []
	for v in d.voxels:
		if Weapon.GEMS.has(v[3]) and not gems.has(v[3]):
			gems.append(v[3])
	if not gems.is_empty():
		var gl := UIStyle.label(Loc.t("Set with %s") % ", ".join(gems), 13, UIStyle.MUTED)
		gl.custom_minimum_size.x = left_w - 50.0
		col.add_child(gl)
	if sold.has(idx):
		col.add_child(UIStyle.label("Sold", 15, UIStyle.MUTED))
	else:
		_cost_lines(col, price, quote_cost.trade, "your old one" if quote_cost.choose else "what you hand in")
	var row := _flow()
	col.add_child(row)
	if not sold.has(idx):
		var mark_sold := func():
			var all: Dictionary = Save.get_value("oddities_sold", {})
			var got: Array = all.get(key, [])
			if not got.has(idx):
				got.append(idx)
			all[key] = got
			Save.set_value("oddities_sold", all)
		var buy := StationKit.button("Buy", func():
			var r := Arms.buy_design(menu.arms(), d, "", price, "", Arms.hands_of(menu.body()))
			if r.has("choose"):
				menu._sell_choice(str(d.get("name", "it")), func(sd): return Arms.buy_design(menu.arms(), d, sd, price, "", Arms.hands_of(menu.body())), r.choose, mark_sold, d, "weapon", "oddity")
			else:
				if not (r.has("error") or int(r.get("cost", 0)) > menu.coins()):
					mark_sold.call()
				menu._pay(r, "weapon", "oddity"), true)
		buy.disabled = not quote_cost.afford
		row.add_child(buy)
	var keep := d.duplicate(true)
	keep.erase("oddity")
	var saved: bool = load("res://scripts/ui/forge.gd").gallery().any(func(o): return o.get("voxels") == keep.voxels)
	var sv := StationKit.button("In My designs" if saved else "Save to My designs", func():
		var mine: Array = load("res://scripts/ui/forge.gd").gallery()
		if not mine.any(func(o): return o.get("voxels") == keep.voxels):
			mine.push_front(keep)
			Save.set_value("forge_gallery", mine.slice(0, 24))
		menu.show_screen("yard"))
	sv.disabled = saved
	row.add_child(sv)

func _detail_design(col: VBoxContainer) -> void:
	var d: Dictionary = (load("res://scripts/ui/forge.gd").gallery() as Array)[int(sel.i)]
	var price := Arms.design_price(d)
	var quote_cost := _purchase_quote(Arms.buy_design(a, d, "", price, "", Arms.hands_of(menu.body())), price, a, menu.coins())
	_head(col, "Your design · made to order", str(d.get("name", "?")), Loc.t("%d blocks · made to order") % d.voxels.size())
	_cost_lines(col, price, quote_cost.trade, "your old one" if quote_cost.choose else "what you hand in")
	var buy := StationKit.button("Have it made", func():
		var r := Arms.buy_design(menu.arms(), d, "", -1, "", Arms.hands_of(menu.body()))
		if r.has("choose"):
			menu._sell_choice(str(d.get("name", "it")), func(sd): return Arms.buy_design(menu.arms(), d, sd, -1, "", Arms.hands_of(menu.body())), r.choose, Callable(), d, "forge", "design")
		else:
			menu._pay(r, "forge", "design"), true)
	buy.disabled = not quote_cost.afford
	col.add_child(buy)

func _empty(c: Node) -> void:
	StationKit.keep_focus(c)
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()
