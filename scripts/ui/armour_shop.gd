class_name ArmourShop
extends HBoxContainer
## The smith's rack of armour: the gladiator, in the new look, turning in the light in what he
## wears, and in what he is thinking of buying, a piece at a time; the pieces on the right, by
## the part of the body they are for; what a piece does, what it costs and what it takes off him
## on the left. Asking and drawing only: what is bought, mended or taken off is Armory's and
## Menu's, as it was.

const Stats = preload("res://scripts/ui/armour_stats.gd")
const REGIONS := [["all", "All"], ["worn", "WORN"], ["Head", "Head"], ["Body", "Body"], ["Arms", "Arms"], ["Legs", "Legs"], ["My designs", "My designs"]]

var menu: Control
var smith: Control
var sel := ""
var wear: Dictionary
var designs: Dictionary
var hands := 0.0
var tiles := {}
var region := "all"
var worn: Array = []
var ids: Array = []
var stage: ArmourStage
var detail_card: PanelContainer
var pills_host: VBoxContainer
var list_host: VBoxContainer
var total_host: VBoxContainer
var compact := false
var left_w := 520.0
var right_w := 800.0

static func build(m: Control, s: Control) -> ArmourShop:
	var a := ArmourShop.new()
	a.menu = m
	a.smith = s
	s.add_child(a)
	a.setup()
	return a

func setup() -> void:
	compact = smith.compact
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 18)
	worn = menu.worn_armor()
	wear = menu.armor_wear()
	hands = Stats.hand_kg(Arms.loadout(menu.arms()))
	designs = Save.get_value("armor_designs", {})
	ids = designs.keys().filter(func(i): return Armory.custom(String(i))) + Armory.SHOP.map(func(r): return r[0])
	ids = ids.filter(func(i): return not (Data.armor.get(i, {}) as Dictionary).is_empty())
	sel = menu.armour_sel
	if not ids.has(sel):
		sel = String(worn[0]) if not worn.is_empty() and ids.has(worn[0]) else (String(ids[0]) if not ids.is_empty() else "")
	region = menu.armour_region
	if _matches().is_empty():
		region = "all"
		menu.armour_region = "all"
	if not ids.is_empty() and not _matches().has(sel):
		sel = String(_matches().front())
	left_w = clampf(smith.inner.x * 0.38, 300.0, 580.0)
	right_w = smith.inner.x - left_w - 18.0
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = left_w
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	stage = Stats.fitting(wear)
	add_child(stage)
	stage.frame.size_flags_stretch_ratio = 9.0
	stage.frame.custom_minimum_size.y = 117.0 if compact else 200.0
	left.add_child(stage.frame)
	detail_card = StationKit.card(UIStyle.BRONZE_DARK, 1, 12, 8)
	detail_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_card.size_flags_stretch_ratio = 6.0
	detail_card.custom_minimum_size.y = 154.0 if compact else 216.0
	left.add_child(detail_card)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	add_child(right)
	pills_host = VBoxContainer.new()
	right.add_child(pills_host)
	list_host = VBoxContainer.new()
	list_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(list_host)
	total_host = VBoxContainer.new()
	right.add_child(total_host)
	_pills()
	_list()
	_pick_done(true)

func _region_of(id: String) -> String:
	return "My designs" if designs.has(id) else String(menu._armour_region(id))

func _empty(c: Node) -> void:
	StationKit.keep_focus(c)
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()

func _matches() -> Array:
	if region == "all":
		return ids
	if region == "worn":
		return ids.filter(func(i): return worn.has(i))
	return ids.filter(func(i): return _region_of(String(i)) == region)

func _pills() -> void:
	_empty(pills_host)
	var items: Array = []
	for r in REGIONS:
		var n := ids.size()
		if r[0] == "worn":
			n = worn.size()
		elif r[0] != "all":
			n = ids.filter(func(i): return _region_of(String(i)) == r[0]).size()
		if n:
			items.append([r[0], r[1], str(n) if not compact else ""])
	pills_host.add_child(Stats.choices(items, region, _filter, compact))

func _filter(key: String) -> void:
	region = key
	menu.armour_region = key
	var options := _matches()
	if not options.has(sel):
		sel = String(options.front())
		menu.armour_sel = sel
	_pills()
	_list()
	_pick_done(false)

func _list() -> void:
	tiles.clear()
	_empty(list_host)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 72.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_host.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3 if right_w > 1050 else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 7 if compact else 10)
	scroll.add_child(grid)
	for id in _matches():
		var tile := _tile(String(id))
		tiles[id] = tile
		grid.add_child(tile)
		if id == sel:
			scroll.ensure_control_visible.call_deferred(tile)
	_total()

func _tile_style(id: String, selected: bool) -> StyleBoxFlat:
	var edge := UIStyle.GOLD if selected else (UIStyle.BRONZE if worn.has(id) else UIStyle.BRONZE_DARK)
	var bg := Color("#3b2b1d") if selected else StationKit.CARD_BG
	var box := StationKit.plate(edge, 1, 10 if compact else 15, 5, bg)
	if selected:
		box.border_width_left = 4
	return box

func _tile(id: String) -> Control:
	var on := worn.has(id)
	var chosen := id == sel
	var t := PanelContainer.new()
	t.add_theme_stylebox_override("panel", _tile_style(id, chosen))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2 if compact else 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6 if compact else 12)
	t.add_child(row)
	Stats.preview(row, id, 42 if compact else 64, wear)
	row.add_child(col)
	var title := Loc.t(String(Data.armor[id].name))
	var nm := UIStyle.label(title, 18 if compact else 23, UIStyle.GOLD_LIGHT if on else UIStyle.TEXT)
	nm.name = "PieceName"
	nm.add_theme_font_override("font", UIStyle.body("bold"))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(nm)
	var facts := Stats.details(id, wear)
	var benefit := Stats.protection(id)
	for line in [facts, benefit]:
		var sub := UIStyle.label(line, 14 if compact else 17, UIStyle.MUTED if line == facts else UIStyle.TEXT)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(sub)
	var tag: Label
	if on:
		var damaged := wear.has(id)
		tag = UIStyle.label(Loc.t("WORN") + " · %d%%" % int(Armory.condition(id, wear) * 100.0), 14 if compact else 17, StationKit.BAD if damaged else UIStyle.GOLD)
	else:
		var cost: int = int(Armory.buy(worn, id).get("cost", Armory.price(id)))
		tag = StationKit.price(cost if cost > 0 else -cost, cost <= menu.coins(), 14 if compact else 17)
		if cost <= 0:
			tag.text = Loc.t("Swap · %d denarii back") % -cost
	tag.name = "PriceOrCondition"
	tag.add_theme_font_override("font", UIStyle.body("bold"))
	tag.add_theme_font_size_override("font_size", 15 if compact else 19)
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.accessibility_name = " · ".join([title, facts, benefit, tag.text])
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tag)
	StationKit.pickable(t, func(): _pick(id), "tile:" + id)
	if chosen:
		t.set_meta("start", true)
	return t

func _pick(id: String) -> void:
	if id == sel:
		return
	StationKit.tick()
	var previous := sel
	sel = id
	menu.armour_sel = id
	# Selection does not change the inventory. Leave the focused control,
	# the scroll position and all other tiles intact.
	for key in [previous, id]:
		if not tiles.has(key):
			continue
		var tile: PanelContainer = tiles[key]
		var chosen: bool = key == id
		tile.set_meta("plain", _tile_style(key, chosen))
		if chosen:
			tile.set_meta("start", true)
		else:
			tile.remove_meta("start")
		StationKit._ring(tile)
	_total()
	_pick_done(false)

## What he is shown in: what he wears, and the piece he is looking at in place of what it clashes with.
func _preview() -> Array:
	if sel == "" or worn.has(sel):
		return worn
	var t: Dictionary = Armory.buy(worn, sel)
	return t.get("worn", worn)

func _pick_done(first: bool) -> void:
	_detail()
	stage.dress(_preview())
	if first:
		var note: Dictionary = menu.station_note
		menu.station_note = {}
		StationKit.show_note(menu, smith.purse, note)

func _detail() -> void:
	_empty(detail_card)
	if sel == "":
		return
	# (What he does with it is pinned under the writing, which scrolls if it is long: the buttons
	# are never cut off.)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	detail_card.add_child(outer)
	var sc := ScrollContainer.new()
	sc.follow_focus = true
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size.y = 60.0
	outer.add_child(sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3 if compact else 6)
	sc.add_child(col)
	var a: Dictionary = Data.armor.get(sel, {})
	var on := worn.has(sel)
	# On short screens the same region and worn state are already on
	# the selected card. Keep the protection line above the action.
	if not compact:
		var kick := _region_of(sel)
		col.add_child(StationKit.kicker(Loc.t(kick) + ("  ·  " + Loc.t("WORN") if on else ""), UIStyle.BRONZE, 15, true))
	col.add_child(StationKit.heading(Loc.t(String(a.get("name", sel))), 22 if compact else 26))
	var where := []
	for k in Armory.parts_of(sel):
		if not where.has(menu.ARMOUR_PARTS.get(k, k)):
			where.append(menu.ARMOUR_PARTS.get(k, k))
	var l1 := UIStyle.label(Stats.details(sel, wear) + " · " + ", ".join(where.map(func(w): return Loc.t(String(w)))), 14 if compact else 17, UIStyle.GOLD)
	l1.custom_minimum_size.x = left_w - 50.0
	col.add_child(l1)
	var l2 := UIStyle.label(Stats.protection(sel), 14 if compact else 17, UIStyle.TEXT)
	l2.custom_minimum_size.x = left_w - 50.0
	col.add_child(l2)
	var blurb := UIStyle.label(String(Armory.BLURB.get(sel, "Your own design, from the bench.")), 13 if compact else 16, UIStyle.MUTED)
	blurb.custom_minimum_size.x = left_w - 50.0
	col.add_child(blurb)
	var acts := HFlowContainer.new()
	acts.add_theme_constant_override("h_separation", 8)
	acts.add_theme_constant_override("v_separation", 8)
	outer.add_child(acts)
	var price := Armory.price(sel)
	if on:
		var aw: Dictionary = menu.armor_wear()
		var lost: Array = Armory.plates_lost(sel, aw)
		if int(lost[0]) > 0:
			var mc_ := Armory.mend_cost(sel, aw)
			var dmg := UIStyle.label(Loc.t("%d of %d plates knocked off · condition %d%%") % [lost[0], lost[1], int(Armory.condition(sel, aw) * 100.0)], 13, StationKit.BAD)
			dmg.custom_minimum_size.x = left_w - 50.0
			col.add_child(dmg)
			var mend := StationKit.button(Loc.t("Mend · %d denarii") % mc_, func():
				var m: Dictionary = Armory.mend(menu.armor_wear(), sel)
				if int(m.cost) > menu.coins():
					menu.show_screen("yard", "Not enough denarii")
					return
				menu.add_coins(-int(m.cost), "armour_repair", sel)
				menu.set_armor_wear(m.wear)
				menu._armour_on_him()
				menu.station_note = {"rise": "−%d" % int(m.cost)}
				menu.show_screen("yard"), true)
			mend.disabled = mc_ > menu.coins()
			mend.tooltip_text = Loc.t("The armourer puts back every plate it has lost.") + (Loc.t(" Purse after: %d") % (menu.coins() - mc_) if mc_ <= menu.coins() else Loc.t(" %d more needed") % (mc_ - menu.coins()))
			mend.focus_entered.connect(_total.bind(true))
			mend.mouse_entered.connect(_total.bind(true))
			mend.mouse_exited.connect(_total)
			mend.focus_exited.connect(_total)
			acts.add_child(mend)
		var off := StationKit.button(Loc.t("Take off · %d denarii back") % (price / 2), func():
			var t: Dictionary = Armory.take_off(menu.worn_armor(), sel)
			if not t.has("error"):
				menu.add_coins(-int(t.cost), "armour", sel)
				menu.set_worn_armor(t.worn)
			menu.show_screen("yard"))
		acts.add_child(off)
	else:
		var b: Dictionary = Armory.buy(worn, sel)
		var cost: int = int(b.get("cost", price))
		var btn := StationKit.button((Loc.t("Buy · %d denarii") % cost) if cost > 0 else (Loc.t("Swap · %d denarii back") % -cost), func():
			var t: Dictionary = Armory.buy(menu.worn_armor(), sel)
			if t.has("error"):
				menu.show_screen("yard", t.error)
			elif int(t.cost) > menu.coins():
				menu.show_screen("yard", "Not enough denarii")
			else:
				menu.add_coins(-int(t.cost), "armour", sel, int(t.get("refund", 0)))
				menu.set_worn_armor(t.worn)
				menu.station_note = {"rise": ("−%d" % int(t.cost)) if int(t.cost) > 0 else ""}
				menu.show_screen("yard"), true)
		btn.disabled = cost > menu.coins()
		btn.tooltip_text = (Loc.t("Purse after: %d") % (menu.coins() - cost)) if cost <= menu.coins() else (Loc.t("%d more needed") % (cost - menu.coins()))
		acts.add_child(btn)
	if compact:
		for button: Button in acts.get_children():
			StationKit.shrink(button, 14, 8, 6)

## The mannequin wears the selection. For a worn item the comparison
## anticipates taking it off, or restoring its missing plates on Mend.
func _total(mending := false) -> void:
	_empty(total_host)
	if sel == "":
		return
	var on := worn.has(sel)
	var after := _preview()
	var title := Loc.t("Mend" if mending else ("Take off" if on else "Wear")) + " · " + Loc.t(Data.armor[sel].name)
	if on and not mending:
		after = Armory.take_off(worn, sel).worn
	var swap := Stats.replacement(worn, sel, wear)
	if not swap.is_empty():
		title += "   ·   " + swap
	var card := StationKit.card(UIStyle.BRONZE_DARK, 1, 7 if compact else 12, 8)
	total_host.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var heading := UIStyle.label(title, 14 if compact else 19, UIStyle.GOLD_LIGHT)
	heading.add_theme_font_override("font", UIStyle.body("bold"))
	col.add_child(heading)
	var change := Stats.compare(worn, after, menu.felt_strength(), wear, hands, sel if mending else "")
	col.add_child(UIStyle.label(change, 14 if compact else 18, UIStyle.TEXT))
