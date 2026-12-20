extends Control
## The training rack and endless kit share one fitting room. All measurements
## come from the combat loadout, including the weight in both hands.
const Stats = preload("res://scripts/ui/armour_stats.gd")
const Standard = preload("res://scripts/ui/arena_standard.gd")
const IVORY := Color("fff1d5")
const GOLD := Color("ffcd80")
const ROW_HEIGHT := 80
const SHELF_HEIGHT := ROW_HEIGHT * 5

var menu: Control
var arena := false
var hands := 0.0
var worn: Array
var man_stage: ArmourStage
var turn_hint: Label
var rack: ScrollContainer
var shelves: VBoxContainer
var fitted: ScrollContainer
var pieces: VBoxContainer
var slots: HBoxContainer
var weight: Label
var effect: Label
var clear_all: Button
var first_by_region := {}
var actions := {}
var strength := 1.0
var designs: Dictionary
var preview_item := ""
var canvas := Control.new()
var panel := Control.new()
var numbers := VBoxContainer.new()
var arena_view: Texture2D
var slot_y := {}
var initial_region := "Head"

static func build(host: Control, v: VBoxContainer, endless := false) -> void:
	var page := new()
	page.menu = host
	page.arena = endless
	page.name = "TrainingArmour"
	v.add_child(page)
	page._setup()

func _setup() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var loadout: Dictionary = menu._endless_kit() if arena else menu._training_loadout()
	worn = Armory.sanitize(loadout.get("armor", []))
	hands = Stats.hand_kg({"main": menu._endless_arm("R"), "off": menu._endless_arm("L")} if arena else loadout)
	strength = menu.felt_strength()
	designs = {} if arena else Save.get_value("armor_designs", {})
	if worn.any(func(id): return menu._armour_region(id) == "Body"):
		initial_region = "Body"
	var court := "colosseum" if arena else String(menu.training.get("arena", "colosseum"))
	if not ArenaMap.training_choices().has(court):
		court = "colosseum"
	var folder := "courts" if court in ["twilight_forest", "frozen_lake", "dragon_lair"] else "training"
	arena_view = Arena.load_texture("res://art/%s/%s.jpg" % [folder, court])
	UIStyle.gradient(self, [Color("0c060322"), Color("100a0618"), Color("0e0905ed"), Color("100907ff")], [0.0, 0.54, 0.75, 1.0])
	UIStyle.gradient(self, [Color("10080200"), Color("10080200"), Color("0f0905fd")], [0.0, 0.68, 1.0], true)
	add_child(canvas)
	canvas.draw.connect(_cloth)
	slots = HBoxContainer.new()
	slots.add_theme_constant_override("separation", 4)
	_place(canvas, slots, Rect2(87, 179, 380, 52))
	rack = _scroll(canvas, Rect2(78, 242, 401, SHELF_HEIGHT))
	shelves = _list(rack)
	rack.get_v_scroll_bar().value_changed.connect(_active_slot)
	clear_all = _action("Take it all off", _set_worn.bind([], ""), 22, 366)
	clear_all.add_theme_color_override("font_color", GOLD)
	_preview_on(clear_all, "*")
	_place(canvas, clear_all, Rect2(86, 666, 376, 51))
	var back := _action("Back", _back, 24, 255)
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place(canvas, back, Rect2(150, 821, 269, 54))
	_text(canvas, "ESC", Rect2(88, 828, 55, 40), 17, GOLD, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not arena and Armory.plate_bench_open:
		var button := _action("Make a piece at the bench (free)", _open_bench, 20, 366)
		_place(canvas, button, Rect2(86, 721, 376, 46))

	man_stage = Stats.fitting()
	man_stage.on_sand = true
	add_child(man_stage)
	man_stage.frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	canvas.add_child(man_stage.frame)
	# The shared fitting stage supplies a radial backdrop and a small
	# corner hint for shop windows. Here the fighter stands on the sand.
	var layer: Control = man_stage.frame.get_meta("layer")
	for item in layer.get_children():
		if item is TextureRect and item.texture is GradientTexture2D:
			item.hide()
		if item is Label and item.text == Loc.t("Drag to turn him"):
			item.hide()
	turn_hint = _text(canvas, Loc.t("Drag to turn him"), Rect2(0, 830, 400, 48), 23, IVORY)
	turn_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	man_stage.built.connect(_on_dressed)

	canvas.add_child(panel)
	panel.size = Vector2(380, 850)
	if not arena:
		_text(panel, Loc.t("Free in training").to_upper(), Rect2(0, 114, 360, 40), 18, GOLD, true)
	var title := _text(panel, Loc.t("You wear"), Rect2(0, 160, 370, 61), 36, IVORY, true)
	_size_text(title, 36, 370, UIStyle.serif(1, 770))
	weight = _text(panel, "", Rect2(0, 221, 370, 42), 24, GOLD)
	fitted = _scroll(panel, Rect2(0, 295, 365, 260))
	pieces = _list(fitted)
	_place(panel, numbers, Rect2(0, 594, 365, 144))
	numbers.add_theme_constant_override("separation", 6)
	effect = _text(panel, "", Rect2(0, 580, 365, 164), 24, UIStyle.TEXT)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.draw.connect(func():
		for y in [276, 573]:
			panel.draw_line(Vector2(0, y), Vector2(365, y), Color("f2b45870"), 1))
	resized.connect(_fit)
	_fit()
	_redraw_rack("")

func _open_bench() -> void:
	var bench := menu.bench as Dictionary
	menu.bench_mode = "training"
	menu._plate_bench(Armory.design_piece(bench.region, bench.mat, bench.y0, bench.y1, bench.front, bench.cap, ""), menu._bench_worn_kg())

func _on_dressed() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		preload("res://scripts/ui/gate_portrait_stage.gd").release_hidden_shells(man_stage.man)
	canvas.queue_redraw()

func _fit() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	# Use the additional width for the model on a wide monitor. Leave the
	# controls intact on narrower screens instead of rebuilding the fitting.
	var k := minf(size.x / 1430.0, size.y / 900.0)
	var width := size.x / k
	canvas.scale = Vector2.ONE * k
	canvas.size = Vector2(width, 900)
	panel.position = Vector2(width - 417, 16)
	var centre := (522.0 + panel.position.x) * 0.5
	var span := minf(735, panel.position.x - 522)
	man_stage.frame.position = Vector2(centre - span * 0.5, 18)
	man_stage.frame.size = Vector2(span, 798)
	turn_hint.position.x = centre - turn_hint.size.x * 0.5
	canvas.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if arena_view:
		var src := arena_view.get_size()
		var region := size / maxf(size.x / src.x, size.y / src.y)
		draw_texture_rect_region(arena_view, Rect2(Vector2.ZERO, size), Rect2((src - region) * 0.5, region))

func _cloth() -> void:
	canvas.draw_texture_rect(Standard.cloth(), Rect2(36, 0, 480, 818), false)
	Standard.laurel(canvas, Vector2i(272, 72))
	var title := Loc.t("Armour")
	var face := UIStyle.serif(0, 850)
	var px := _px(face, title, 50, 375)
	canvas.draw_string(face, Vector2(87, 140), title, HORIZONTAL_ALIGNMENT_CENTER, 375, px, Color("582215"))
	canvas.draw_string(face, Vector2(87, 136), title, HORIZONTAL_ALIGNMENT_CENTER, 375, px, UIStyle.GOLD_LIGHT)
	for y in [163, 653]:
		canvas.draw_line(Vector2(87, y), Vector2(467, y), Color("f4b2647f"), 1.5)
	canvas.draw_rect(Rect2(88, 828, 55, 40), Color("bc864b"), false, 1.5)
	# Soft contact underneath the transparent viewport, with clear space
	# for the rotation hint below the feet.
	var centre := turn_hint.get_rect().get_center()
	if is_instance_valid(man_stage.man):
		canvas.draw_set_transform(Vector2(centre.x, man_stage.frame.get_rect().end.y - 14), 0, Vector2(1, 0.13))
		for i in 14:
			canvas.draw_circle(Vector2.ZERO, 175 - i * 9, Color(0.04, 0.016, 0.008, 0.07))
		canvas.draw_set_transform(Vector2.ZERO)
	var width := turn_hint.get_theme_font("font").get_string_size(turn_hint.text, HORIZONTAL_ALIGNMENT_CENTER, -1, turn_hint.get_theme_font_size("font_size")).x
	for side in [-1, 1]:
		for i in 4:
			for dy in [-1, 1]:
				var point := centre + Vector2(side * (width * 0.5 + 39 - 3 * i), 3 * i * dy)
				canvas.draw_rect(Rect2(point.round() - Vector2(2, 2), Vector2(4, 4)), GOLD)

static func _place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size

static func _scroll(parent: Control, rect: Rect2) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.follow_focus = true
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(parent, sc, rect)
	return sc

static func _list(parent: Control) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	parent.add_child(list)
	return list

static func _px(face: Font, text: String, px: int, width: float) -> int:
	while px > 13 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px

static func _size_text(c: Control, px: int, width: float, font: Font) -> void:
	c.add_theme_font_override("font", font)
	c.add_theme_font_size_override("font_size", _px(font, c.text, px, width))

static func _text(parent: Control, text: String, rect: Rect2, px: int, color: Color, strong := false) -> Label:
	var l := Label.new()
	l.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color("180904c6"))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_size_text(l, px, rect.size.x, UIStyle.body("bold" if strong else "medium"))
	_place(parent, l, rect)
	return l

static func _action(key: String, cb: Callable, px: int, width: float) -> Button:
	var b := UIStyle.quiet(UIStyle.button(key, cb))
	b.add_theme_font_override("font", UIStyle.body("bold"))
	b.add_theme_font_size_override("font_size", _px(UIStyle.body("bold"), Loc.t(key), px, width))
	StationKit.shrink(b, b.get_theme_font_size("font_size"), 4, 5)
	return b

func _back() -> void:
	if arena:
		menu.show_screen("endless")
	else:
		menu.return_to_training_gear()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _preview_on(b: Button, id: String) -> void:
	b.mouse_entered.connect(_preview.bind(id))
	b.mouse_exited.connect(_reset.bind(id))
	b.focus_entered.connect(_preview.bind(id))
	b.focus_exited.connect(_reset.bind(id))

func _active_slot(y: float) -> void:
	var selected := ""
	for key: String in slot_y:
		if y >= float(slot_y[key]) - 0.5:
			selected = key
	for tab: Button in slots.get_children():
		tab.set_pressed_no_signal(tab.get_meta("key") == "slot:" + selected)

func _redraw_rack(keep: String) -> void:
	var y := -1 if actions.is_empty() else rack.scroll_vertical
	for list in [slots, shelves, pieces, numbers]:
		_clear(list)
	first_by_region.clear()
	actions.clear()
	slot_y.clear()
	var ids: Array = designs.keys().filter(func(id): return Armory.custom(id)) + Armory.SHOP.map(func(entry): return entry[0])
	var top := 0
	for region in menu.ARMOUR_REGIONS:
		var key: String = region[0]
		slot_y[key] = top
		for id: String in ids:
			if menu._armour_region(id) == key:
				_offer(id, worn.has(id))
				top += ROW_HEIGHT
				if not first_by_region.has(key):
					first_by_region[key] = actions[id]
		# A short shelf can still scroll to the top, even the last one.
		var gap: int = slot_y[key] + SHELF_HEIGHT - top
		if gap > 0:
			var filler := Control.new()
			filler.custom_minimum_size.y = gap
			shelves.add_child(filler)
			top += gap
		var count := worn.filter(func(id): return menu._armour_region(id) == key).size()
		var title := Loc.t(key) + (" · " + str(count) if count else "")
		var tab := _action(title, _jump.bind(key), 22, 82)
		tab.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		tab.toggle_mode = true
		tab.set_meta("key", "slot:" + key)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.disabled = not first_by_region.has(key)
		tab.add_theme_color_override("font_pressed_color", GOLD)
		slots.add_child(tab)
	for id in worn:
		_worn_row(id)
	if worn.is_empty():
		var help := _text(pieces, Loc.t("Nothing is paid for here. Click Wear on a piece; a piece that covers the same place takes the other off."), Rect2(0, 0, 352, 240), 21, IVORY)
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.add_theme_font_size_override("font_size", 21)
	clear_all.visible = not worn.is_empty()
	var kg := Stats.armour_kg(worn) + hands
	var cost := Armory.burden(kg, strength)
	_total("Total load", Loc.t("%.2f kg") % kg)
	_total("Pace", "%.1f%%" % (cost.pace * 100.0))
	_total("Stamina cost", "×%.2f" % cost.breath)
	_preview("")
	man_stage.dress(worn)
	_restore.call_deferred(keep, y)

func _total(key: String, value: String) -> void:
	var row := Control.new()
	row.custom_minimum_size.y = 44
	numbers.add_child(row)
	_text(row, Loc.t(key), Rect2(0, 0, 218, 44), 23, IVORY)
	_text(row, value, Rect2(224, 0, 139, 44), 26, GOLD, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _restore(keep: String, y: int) -> void:
	if not is_inside_tree():
		return
	rack.scroll_vertical = y if y >= 0 else slot_y[initial_region]
	_active_slot(rack.scroll_vertical)
	if StationKit.keys_on:
		var next: Button = actions.get(keep, slots.get_child(0))
		next.grab_focus()

func _jump(region: String) -> void:
	rack.scroll_vertical = slot_y[region]
	_active_slot(rack.scroll_vertical)
	if StationKit.keys_on:
		first_by_region[region].grab_focus()

func _offer(id: String, on: bool) -> void:
	var row := Control.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	shelves.add_child(row)
	var custom := designs.has(id)
	var b := _action("Take off" if on else "Wear", _equip.bind(id), 18, 78)
	_place(row, b, Rect2(0, 0, 378, 39 if custom else 76))
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.set_meta("key", "equipment:" + id)
	var title := Loc.t(Data.armor[id].name)
	b.accessibility_name = Loc.t(b.text) + " " + title
	b.add_theme_color_override("font_color", GOLD)
	if on:
		var st := b.get_theme_stylebox("pressed").duplicate() as StyleBoxFlat
		st.border_width_left = 4
		st.border_width_bottom = 0
		st.bg_color = Color("e7ad5840")
		b.add_theme_stylebox_override("normal", st)
	var photo := Stats.preview(b, id, 54)
	if photo:
		photo.position = Vector2(8, 11)
	var left := 68 if photo else 9
	_text(b, title, Rect2(left, 3, 286 - left, 36), 22, IVORY, true)
	var mass := Loc.t("%.2f kg") % Armory.kg(id)
	var reduction := Loc.t("Blunt") + (" −%.1f%%" % (100.0 * Stats.blocked(id)))
	var details := _text(row if custom else b, mass + "  ·  " + reduction,
		Rect2(left, 41 if custom else 37, 210 if custom else 286 - left, 31), 18, Color("f6d1ac"))
	details.name = "Protection"
	if custom:
		# Keep Delete out of the Wear hit area, even with a long design name.
		var remove := _action("Delete the design", _remove.bind(id), 15, 146)
		_place(row, remove, Rect2(222, 40, 156, 38))
	b.tooltip_text = title + "\n" + Stats.details(id) + "\n" + Stats.protection(id)
	var swapped := Stats.replacement(worn, id)
	if not swapped.is_empty():
		b.tooltip_text += "\n" + swapped
	_preview_on(b, id)
	actions[id] = b

func _worn_row(id: String) -> void:
	var row := Control.new()
	row.custom_minimum_size.y = 52
	pieces.add_child(row)
	var photo := Stats.preview(row, id, 35)
	if photo:
		photo.position = Vector2(0, 8)
	var title := Loc.t(Data.armor[id].name)
	_text(row, title, Rect2(41, 0, 213, 52), 21, IVORY)
	row.tooltip_text = title + "\n" + Stats.details(id) + "\n" + Stats.protection(id)
	var off := _action("Take off", _equip.bind(id), 17, 80)
	off.add_theme_color_override("font_color", GOLD)
	off.tooltip_text = Loc.t("Take off the %s") % title
	off.accessibility_name = off.tooltip_text
	_place(row, off, Rect2(260, 4, 88, 44))
	_preview_on(off, id)

func _remove(id: String) -> void:
	designs.erase(id)
	Save.set_value("armor_designs", designs)
	_set_worn(worn.filter(func(o): return o != id), "")

func _next(id: String) -> Array:
	if worn.has(id):
		return worn.filter(func(o): return o != id)
	return Armory.sanitize(Armory.buy(worn, id).get("worn", worn))

func _equip(id: String) -> void:
	_set_worn(_next(id), id)

func _set_worn(items: Array, keep: String) -> void:
	worn = items
	if arena:
		var kit: Dictionary = menu._endless_kit()
		kit.armor = worn
		menu._endless_keep()
	else:
		menu.training.armor = worn
		Save.set_value("training", menu.training)
	_redraw_rack(keep)

func _reset(id: String) -> void:
	if preview_item == id:
		_preview("")

func _preview(id: String) -> void:
	preview_item = id
	numbers.visible = id.is_empty()
	effect.visible = not id.is_empty()
	if id == "":
		var kg := Stats.armour_kg(worn)
		if worn.size() == 1:
			weight.text = Loc.t("Armour") + " · " + (Loc.t("%d piece · %.1f kg") % [1, kg])
		else:
			weight.text = Loc.t("Armour: %d pieces · %.1f kg") % [worn.size(), kg]
		effect.text = Stats.summary(worn, strength, {}, hands)
	else:
		var after := [] if id == "*" else _next(id)
		weight.text = Loc.t("Take it all off") if id == "*" else Loc.t("Take off" if worn.has(id) else "Wear") + " " + Loc.t(Data.armor[id].name)
		effect.text = Stats.compare(worn, after, strength, {}, hands)
	_size_text(weight, 24, 364, UIStyle.body("medium"))
	weight.tooltip_text = weight.text
