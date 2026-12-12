class_name ArmourBench
extends HBoxContainer
## The smith's bench for armour of the player's own making: where it goes, what it is made of
## and how much of the part it covers, set on the right; the gladiator, in the new look, turning
## in what he wears and in the piece as it would fit him; what it keeps out, weighs and costs on
## the left. Made, paid for and worn (Menu._forge_armour); or, while its bench is open
## (Armory.plate_bench_open), shaped plate by plate (ArmourForge).
## Drawing and asking only.

const Stats = preload("res://scripts/ui/armour_stats.gd")
var wear: Dictionary
var hands := 0.0
var impact: VBoxContainer
var drawing_name: Label
var menu: Control
var smith: Control
var stage: ArmourStage
var detail_card: PanelContainer
var controls: VBoxContainer
var worn: Array = []
var compact := false
var left_w := 520.0
var right_w := 800.0

static func build(m: Control, s: Control) -> ArmourBench:
	var a := ArmourBench.new()
	a.menu = m
	a.smith = s
	s.add_child(a)
	a.setup()
	return a

func setup() -> void:
	menu.bench_mode = "smith"
	compact = smith.compact
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 18)
	worn = menu.worn_armor()
	wear = menu.armor_wear()
	hands = Stats.hand_kg(Arms.loadout(menu.arms()))
	left_w = clampf(smith.inner.x * 0.38, 300.0, 580.0)
	right_w = smith.inner.x - left_w - 18.0
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = left_w
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	stage = Stats.fitting(wear)
	add_child(stage)
	stage.frame.size_flags_stretch_ratio = 9.0
	stage.frame.custom_minimum_size.y = 128.0 if compact else 220.0
	left.add_child(stage.frame)
	detail_card = StationKit.card(UIStyle.BRONZE_DARK, 1, 12, 8)
	detail_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_card.size_flags_stretch_ratio = 7.0
	detail_card.custom_minimum_size.y = 145.0 if compact else 185.0
	left.add_child(detail_card)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8 if compact else 16)
	add_child(right)
	var sc := ScrollContainer.new()
	sc.follow_focus = true
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	controls = VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation", 10 if compact else 16)
	sc.add_child(controls)
	impact = VBoxContainer.new()
	right.add_child(impact)
	_controls()
	_changed(true)

func _empty(c: Node) -> void:
	StationKit.keep_focus(c)
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()

func _def() -> Dictionary:
	var b: Dictionary = menu.bench
	return Armory.design_piece(b.region, b.mat, b.y0, b.y1, b.front, b.cap, b.name)

## Something on the bench changed: the numbers are drawn again, and the man is dressed in the piece.
func _changed(first := false) -> void:
	var def := _def()
	# Do not rename or replace an existing design merely by previewing it.
	var id := Armory.design_id(def)
	if not Data.armor.has(id):
		var ids := Armory.register([def])
		if ids.is_empty():
			return
		id = ids.front()
	var quote := Armory.buy(worn, id)
	_detail(def, id, quote)
	stage.dress(quote.get("worn", worn))
	if first:
		var note: Dictionary = menu.station_note
		menu.station_note = {}
		StationKit.show_note(menu, smith.purse, note)

func _group(title: String) -> VBoxContainer:
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 6 if compact else 10)
	g.add_child(StationKit.kicker(title, UIStyle.GOLD, 14 if compact else 17))
	controls.add_child(g)
	return g

func _controls() -> void:
	var b: Dictionary = menu.bench
	var where := _group("Where")
	var wk: Array = []
	for k in Armory.REGIONS.keys():
		wk.append([k, Armory.REGIONS[k].label, ""])
	var places := StationKit.pills(wk, String(b.region), func(id: String):
		b.region = id
		_redo(), compact)
	var icons := ["helmet", "steelLorica", "pauldrons", "vambraces", "cuisses", "steelGreaves"]
	for button: Button in places.get_children():
		button.icon = Stats.Art.texture(icons[button.get_index()])
		button.add_theme_constant_override("icon_max_width", 20 if compact else 28)
		StationKit.shrink(button, 14 if compact else 17, 8, 6)
	where.add_child(places)
	var mat := _group("Material")
	var mk: Array = []
	for k in Armory.BENCH_MATS:
		mk.append([k, String(k).capitalize(), ""])
	var metals := StationKit.pills(mk, String(b.mat), func(id: String):
		b.mat = id
		_redo(), compact)
	for button: Button in metals.get_children():
		var material: Dictionary = Data.material(Armory.BENCH_MATS[button.get_index()])
		var tint := Color.hex(int(material.color) << 8 | 0xff)
		var swatch := GradientTexture2D.new()
		swatch.width = 16 if compact else 22
		swatch.height = swatch.width
		swatch.gradient = Gradient.new()
		swatch.gradient.colors = PackedColorArray([tint.lightened(0.42), tint, tint.darkened(0.38)])
		button.icon = swatch
		StationKit.shrink(button, 14 if compact else 17, 8, 6)
	mat.add_child(metals)
	var covers := _group("Covers")
	for sl_def in [["From", "y0"], ["To", "y1"]]:
		var key: String = sl_def[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := UIStyle.label(Loc.t(sl_def[0]), 14 if compact else 18, UIStyle.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.custom_minimum_size.x = 56.0
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(b[key])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pct := UIStyle.label("%d%%" % int(round(sl.value * 100.0)), 14 if compact else 18, UIStyle.TEXT)
		pct.custom_minimum_size.x = 44.0 if compact else 58.0
		pct.autowrap_mode = TextServer.AUTOWRAP_OFF
		# Arrow keys change the slider without drag_ended. During a mouse
		# drag only the value label changes until release.
		sl.drag_started.connect(func(): sl.set_meta("dragging", true))
		sl.value_changed.connect(func(v: float):
			pct.text = "%d%%" % int(round(v * 100.0))
			if not sl.get_meta("dragging", false):
				b[key] = v
				_changed())
		sl.drag_ended.connect(func(changed: bool):
			sl.set_meta("dragging", false)
			if changed:
				b[key] = sl.value
				_changed())
		row.add_child(sl)
		row.add_child(pct)
		covers.add_child(row)
	var opts := _group("Shape")
	var fr := CheckBox.new()
	fr.add_theme_font_size_override("font_size", 15 if compact else 18)
	fr.text = Loc.t("Front and sides only")
	fr.custom_minimum_size.y = 32.0   # (a box and a line of writing a hand can hit)
	fr.button_pressed = b.front
	fr.toggled.connect(func(x):
		b.front = x
		_changed())
	opts.add_child(fr)
	var cp := CheckBox.new()
	cp.add_theme_font_size_override("font_size", 15 if compact else 18)
	cp.text = Loc.t("Cap the top")
	cp.custom_minimum_size.y = 32.0
	cp.button_pressed = b.cap
	cp.toggled.connect(func(x):
		b.cap = x
		_changed())
	opts.add_child(cp)
	var nm := _group("Its name")
	var edit := LineEdit.new()
	edit.add_theme_font_size_override("font_size", 15 if compact else 19)
	edit.placeholder_text = Loc.t(String(_def().name))
	edit.text = String(b.name)
	edit.max_length = 24
	edit.text_changed.connect(func(x):
		b.name = x
		if is_instance_valid(drawing_name):
			drawing_name.text = _def().name)
	nm.add_child(edit)

## A control was changed: the controls are drawn again (the lit one moves), the numbers and the
## man are made again.
func _redo() -> void:
	_empty(controls)
	_controls()
	_changed()

func _detail(def: Dictionary, id: String, quote: Dictionary) -> void:
	_empty(detail_card)
	# (The buttons are pinned under the writing, which scrolls if it is long: never cut off.)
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
	col.add_theme_constant_override("separation", 6)
	sc.add_child(col)
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 12)
	col.add_child(card)
	card.add_child(Stats.icon(id, 48 if compact else 72))
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = SIZE_EXPAND_FILL
	card.add_child(facts)
	drawing_name = StationKit.heading(String(def.name), 19 if compact else 25)
	facts.add_child(drawing_name)
	facts.add_child(UIStyle.label(Stats.details(id, wear), 14 if compact else 17, UIStyle.GOLD))
	facts.add_child(UIStyle.label(Stats.protection(id), 14 if compact else 17, UIStyle.TEXT))
	var price := Armory.design_price(def)
	var after: Array = quote.get("worn", worn)
	_empty(impact)
	var panel := StationKit.card(UIStyle.BRONZE_DARK, 1, 8 if compact else 12)
	impact.add_child(panel)
	var lines := VBoxContainer.new()
	panel.add_child(lines)
	var heading := Stats.replacement(worn, id, wear)
	if heading.is_empty():
		heading = Loc.t("Your own make")
	if quote.has("error"):
		heading = Loc.t(quote.error)
	else:
		heading += "   ·   " + (Loc.t("Purse after: %d") % (menu.coins() - int(quote.cost)) if menu.coins() >= price else Loc.t("%d more needed") % (price - menu.coins()))
	lines.add_child(UIStyle.label(heading, 14 if compact else 19, UIStyle.GOLD_LIGHT))
	lines.add_child(UIStyle.label(Stats.compare(worn, after, menu.felt_strength(), wear, hands), 14 if compact else 18, UIStyle.TEXT))
	var acts := HFlowContainer.new()
	acts.add_theme_constant_override("h_separation", 8)
	acts.add_theme_constant_override("v_separation", 8)
	outer.add_child(acts)
	# The smith requires the full price in hand. State the credit and net
	# purse separately so a discounted replacement cannot promise a purchase.
	if int(quote.get("refund", 0)) > 0:
		var credit := Loc.t("Swap · %d denarii back") % int(quote.refund)
		col.add_child(UIStyle.label(credit, 14 if compact else 17, StationKit.GOOD))
	var make := StationKit.button(Loc.t("Forge and wear · %d denarii") % price, func():
		menu._forge_armour(_def()), true)
	make.disabled = price > menu.coins() or quote.has("error")
	if compact:
		StationKit.shrink(make, 14, 9, 6)
	make.autowrap_mode = TextServer.AUTOWRAP_OFF
	acts.add_child(make)
	if Armory.plate_bench_open:
		var plate := StationKit.button("Shape it plate by plate", func(): menu._plate_bench(_def(), Stats.armour_kg(worn, wear)))
		StationKit.shrink(plate, 14, 12.0, 8.0)
		acts.add_child(plate)
