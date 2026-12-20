extends VBoxContainer
## Training is free. The rack and the preview use the same fitting rules as
## the smith. A change dresses the existing stage without rebuilding the page.

const Stats = preload("res://scripts/ui/armour_stats.gd")

var menu: Control
var arena := false
var hands := 0.0
var compact := false
var narrow := false
var worn: Array
var man_stage: ArmourStage
var rack: ScrollContainer
var shelves: VBoxContainer
var fitted: ScrollContainer
var pieces: VBoxContainer
var slots: HBoxContainer
var status: Label
var weight: Label
var effect: Label
var clear_all: Button
var first_by_region := {}
var actions := {}
var strength := 1.0
var designs: Dictionary
var preview_item := ""

static func build(host: Control, v: VBoxContainer, endless := false) -> void:
	var page := new()
	page.menu = host
	page.arena = endless
	page.name = "TrainingArmour"
	v.add_child(page)
	page._setup()

func _label(text: String, px: int, tint: Color) -> Label:
	var l := UIStyle.label(text, px, tint)
	l.add_theme_font_override("font", UIStyle.body("medium"))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l

func _measure() -> Vector2:
	var inner := StationKit.shop_size(menu.panel, get_viewport_rect().size)
	# Below this width two cards leave barely 116 px for the comparison text.
	narrow = inner.x < 1140
	compact = inner.y < 640 or narrow
	return inner

func _setup() -> void:
	_measure()
	size_flags_vertical = SIZE_EXPAND_FILL
	var loadout: Dictionary = menu._endless_kit() if arena else menu._training_loadout()
	worn = Armory.sanitize(loadout.get("armor", []))
	hands = Stats.hand_kg({"main": menu._endless_arm("R"), "off": menu._endless_arm("L")} if arena else loadout)
	strength = menu.felt_strength()
	designs = {} if arena else Save.get_value("armor_designs", {})
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10 if compact else 20)
	add_child(head)
	var title := StationKit.heading(Loc.t("Armour" if arena else "Armour for training"), 25 if compact else 40)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	if not arena and Armory.plate_bench_open:
		var bench := menu.bench as Dictionary
		var create := UIStyle.button("Make a piece at the bench (free)", func():
			menu.bench_mode = "training"
			menu._plate_bench(Armory.design_piece(bench.region, bench.mat, bench.y0, bench.y1, bench.front, bench.cap, ""), menu._bench_worn_kg()))
		StationKit.shrink(create, 14 if compact else 17)
		head.add_child(create)
	elif not arena:
		var free := _label("Free in training", 16 if compact else 21, UIStyle.GOLD_LIGHT)
		free.size_flags_horizontal = SIZE_SHRINK_CENTER
		free.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.add_child(free)
	head.add_child(VSeparator.new())
	var back := UIStyle.quiet(UIStyle.button("Back", _back))
	back.add_theme_font_override("font", UIStyle.body("medium"))
	back.add_theme_font_size_override("font_size", 17 if compact else 22)
	head.add_child(back)
	add_child(HSeparator.new())

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12 if compact else 24)
	add_child(body)
	var stock := VBoxContainer.new()
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	stock.add_theme_constant_override("separation", 10)
	body.add_child(stock)
	var guide := _label("Nothing is paid for here. Click Wear on a piece; a piece that covers the same place takes the other off.", 14 if compact else 17, UIStyle.MUTED)
	stock.add_child(guide)
	slots = HBoxContainer.new()
	slots.add_theme_constant_override("separation", 7)
	stock.add_child(slots)
	rack = menu._smith_scroll(stock)
	rack.follow_focus = true
	shelves = VBoxContainer.new()
	shelves.size_flags_horizontal = SIZE_EXPAND_FILL
	shelves.add_theme_constant_override("separation", 10)
	rack.add_child(shelves)

	body.add_child(VSeparator.new())
	var view := VBoxContainer.new()
	view.add_theme_constant_override("separation", 6 if compact else 10)
	body.add_child(view)
	status = StationKit.heading("You wear", 17 if compact else 24)
	view.add_child(status)
	man_stage = Stats.fitting()
	add_child(man_stage)
	view.add_child(man_stage.frame)
	fitted = menu._smith_scroll(view)
	fitted.size_flags_vertical = SIZE_FILL
	fitted.follow_focus = true
	pieces = VBoxContainer.new()
	pieces.size_flags_horizontal = SIZE_EXPAND_FILL
	fitted.add_child(pieces)

	add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12 if compact else 24)
	add_child(footer)
	weight = _label("", 17 if compact else 22, UIStyle.GOLD_LIGHT)
	weight.size_flags_stretch_ratio = 0.45
	weight.max_lines_visible = 2
	weight.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(weight)
	footer.add_child(VSeparator.new())
	effect = _label("", 16 if compact else 20, UIStyle.TEXT)
	footer.add_child(effect)
	clear_all = StationKit.button("Take it all off", _set_worn.bind([], ""))
	StationKit.shrink(clear_all, 15 if compact else 18, 14, 7)
	clear_all.mouse_entered.connect(_preview.bind("*"))
	clear_all.mouse_exited.connect(_reset.bind("*"))
	clear_all.focus_entered.connect(_preview.bind("*"))
	clear_all.focus_exited.connect(_reset.bind("*"))
	footer.add_child(clear_all)
	_redraw_rack("")
	get_viewport().size_changed.connect(_fit.bind(guide, view))
	_fit(guide, view)

# Fit the existing rack and fitting room in place. Rebuilding the page on a
# resize would discard the preview angle and the player's place in the list.
func _fit(guide: Label, view: VBoxContainer) -> void:
	if not is_inside_tree():
		return
	var inner := _measure()
	add_theme_constant_override("separation", 6 if compact else 13)
	guide.custom_minimum_size.x = inner.x * 0.44
	view.custom_minimum_size.x = maxf(295, inner.x * 0.365)
	status.custom_minimum_size.x = view.custom_minimum_size.x
	man_stage.frame.custom_minimum_size.y = 125 if compact else 220
	effect.custom_minimum_size.x = inner.x * 0.4
	_fit_worn()
	for section in shelves.get_children():
		if section is GridContainer:
			section.columns = 1 if narrow else 2

func _fit_worn() -> void:
	fitted.custom_minimum_size.y = minf((29 if compact else 37) * worn.size(), 68 if compact else 152)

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

func _redraw_rack(keep: String) -> void:
	var y := rack.scroll_vertical
	_clear(slots)
	_clear(shelves)
	_clear(pieces)
	first_by_region.clear()
	actions.clear()
	var ids: Array = designs.keys().filter(func(id): return Armory.custom(id)) + Armory.SHOP.map(func(entry): return entry[0])
	menu._armour_sections(shelves, ids, worn, _offer, 1 if narrow else 2)
	for region in menu.ARMOUR_REGIONS:
		var key: String = region[0]
		var count := worn.filter(func(id): return menu._armour_region(id) == key).size()
		var slot := StationKit.button(Loc.t(key) + (" · " + str(count) if count else ""), _jump.bind(key))
		slot.set_meta("key", "slot:" + key)
		slot.size_flags_horizontal = SIZE_EXPAND_FILL
		slot.disabled = not first_by_region.has(key)
		slot.add_theme_font_override("font", UIStyle.body("bold"))
		StationKit.shrink(slot, 15 if compact else 19, 4, 5 if compact else 9)
		if count:
			slot.add_theme_stylebox_override("normal", StationKit.plate(UIStyle.GOLD, 1, 5, 4, Color("#47311c")))
			slot.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
		slots.add_child(slot)
	for id in worn:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8 if compact else 15)
		Stats.preview(row, id, 22 if compact else 28)
		var item := _label(Loc.t(Data.armor[id].name), 15 if compact else 19, UIStyle.TEXT)
		item.autowrap_mode = TextServer.AUTOWRAP_OFF
		item.clip_text = true
		item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		item.tooltip_text = item.text + "\n" + Stats.details(id) + "\n" + Stats.protection(id)
		row.add_child(item)
		var mass := _label(Loc.t("%.2f kg") % Armory.kg(id), 14 if compact else 18, UIStyle.GOLD)
		mass.autowrap_mode = TextServer.AUTOWRAP_OFF
		mass.size_flags_horizontal = SIZE_SHRINK_END
		row.add_child(mass)
		var off := UIStyle.quiet(StationKit.button("Take off", _equip.bind(id)))
		off.add_theme_font_override("font", UIStyle.body("medium"))
		StationKit.shrink(off, 13 if compact else 15, 8, 4)
		off.tooltip_text = Loc.t("Take off the %s") % Loc.t(Data.armor[id].name)
		off.mouse_entered.connect(_preview.bind(id))
		off.mouse_exited.connect(_reset.bind(id))
		off.focus_entered.connect(_preview.bind(id))
		off.focus_exited.connect(_reset.bind(id))
		row.add_child(off)
		pieces.add_child(row)
	clear_all.visible = not worn.is_empty()
	fitted.visible = clear_all.visible
	_fit_worn()
	status.text = Loc.t("You wear") + " · " + str(worn.size())
	_preview("")
	man_stage.dress(worn)
	_restore.call_deferred(keep, y)

func _restore(keep: String, y: int) -> void:
	if not is_inside_tree():
		return
	rack.scroll_vertical = y
	if StationKit.keys_on:
		var next: Button = actions.get(keep)
		if next == null:
			next = slots.get_child(0)
		next.grab_focus()

func _jump(region: String) -> void:
	var action: Button = first_by_region[region]
	var card := action.get_parent()
	while card != null and not card is PanelContainer:
		card = card.get_parent()
	rack.ensure_control_visible(card if card != null else action)
	if StationKit.keys_on:
		action.grab_focus()

func _offer(col: VBoxContainer, id: String, on: bool) -> void:
	for label: Label in col.find_children("*", "Label", true, false):
		var primary := label.get_theme_font_size("font_size") >= 16
		var size_px := (18 if compact else 22) if primary else (14 if compact else 16)
		label.add_theme_font_size_override("font_size", size_px)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 7)
	if col.get_parent() is HBoxContainer and not designs.has(id):
		row.size_flags_vertical = SIZE_SHRINK_CENTER
		row.custom_minimum_size.x = 88 if compact else 98
		col.get_parent().add_child(row)
	else:
		col.add_child(row)
	var action := StationKit.button("Take off" if on else "Wear", _equip.bind(id))
	action.add_theme_font_override("font", UIStyle.body("bold"))
	action.custom_minimum_size.x = 82 if compact else 96
	action.set_meta("key", "equipment:" + id)
	action.accessibility_name = Loc.t(action.text) + " " + Loc.t(Data.armor[id].name)
	StationKit.shrink(action, 15 if compact else 18, 14, 5)
	action.mouse_entered.connect(_preview.bind(id))
	action.mouse_exited.connect(_reset.bind(id))
	action.focus_entered.connect(_preview.bind(id))
	action.focus_exited.connect(_reset.bind(id))
	row.add_child(action)
	# The action moves below the copy when its translation needs more space.
	if row.get_parent() != col and action.get_combined_minimum_size().x > row.custom_minimum_size.x:
		row.get_parent().remove_child(row)
		row.custom_minimum_size.x = 0.0
		col.add_child(row)
	actions[id] = action
	var region: String = menu._armour_region(id)
	if not first_by_region.has(region):
		first_by_region[region] = action
	if designs.has(id):
		var remove := StationKit.button("Delete the design", _remove.bind(id))
		StationKit.shrink(remove, 13 if compact else 14, 7, 6)
		row.add_child(remove)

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
	weight.tooltip_text = weight.text
