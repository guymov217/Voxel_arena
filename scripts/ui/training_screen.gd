extends Control
## The postcards and the accessible arena list in Options share one selection.
## A change updates only this page, never the player's other training choices.

const Page := preload("res://scripts/ui/menu_page.gd")
const Stats := preload("res://scripts/ui/armour_stats.gd")
const GROUND_MARK := {"colosseum": "arena", "temple": "temple", "hippodrome": "hippodrome",
	"twilight_forest": "twilight_forest", "marsh": "marsh", "lava_cave": "lava_cave",
	"frozen_lake": "frozen_lake", "dragon_lair": "dragon_lair"}
const TIPS := {
	"colosseum": "Open sand. No arena hazards.",
	"temple": "Step off the gold when it starts to glow.",
	"hippodrome": "When the horn sounds, clear the track.",
	"twilight_forest": "A creaking tree is about to fall. Watch its path.",
	"marsh": "Stay on dry paths to keep your speed.",
	"lava_cave": "Leave the circle before the rock hits.",
	"frozen_lake": "Cracked ice gives you better grip.",
	"dragon_lair": "The rocks at the sides offer shelter.",
}
const IVORY := Color("#fff1d5")
const GOLD := Color("#e7bf83")

var menu
var training: Dictionary
var arenas := ArenaMap.training_choices()
var stage := Control.new()
var front := MarginContainer.new()
var image := TextureRect.new()
var index: Label
var title := Label.new()
var hint := Label.new()
var cards: Array[Button] = []
var equipment := Button.new()
var summary := Label.new()
var options: Button
var overlay := ColorRect.new()
var settings_page: PanelContainer
var gear_page: PanelContainer
var arena_pick: OptionButton
var bag: VBoxContainer
var previews := {}
var burden := Label.new()
var current_button: Button

func build(host) -> void:
	menu = host
	training = host.training
	name = "TrainingScreen"
	size_flags_vertical = SIZE_EXPAND_FILL
	add_child(stage)
	resized.connect(_arrange)
	_arrange()
	_fill(stage, image)
	image.anchor_bottom = 0.86
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UIStyle.gradient(stage, [Color("#100e0bcc"), Color("#100e0b00")], [0.0, 0.23], true)
	UIStyle.gradient(stage, [Color("#0b0908f8"), Color("#120e0baf"), Color("#120e0b00")], [0.0, 0.3, 0.66])
	UIStyle.gradient(stage, [Color("#110b0800"), Color("#110b0873"), Color("#100d0af2"), Color("#090908")], [0.37, 0.60, 0.81, 0.98], true)
	_fill(stage, front)
	for edge in ["left", "right"]:
		front.add_theme_constant_override("margin_" + edge, 77)
	front.add_theme_constant_override("margin_top", 55)
	front.add_theme_constant_override("margin_bottom", 43)
	var column := _column(front, 0)
	_header(column)
	var before := StationKit.spacer(true)
	before.size_flags_stretch_ratio = 0.82
	column.add_child(before)
	_hero(column)
	menu._practice_controls(column, false)
	UIStyle.push_down(column)
	_cards(column)
	_toolbar(column)
	front.minimum_size_changed.connect(_arrange)
	_fill(stage, overlay)
	overlay.hide()
	overlay.color = Color(0.025, 0.018, 0.01, 0.74)
	overlay.mouse_filter = MOUSE_FILTER_STOP
	overlay.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close())
	_settings()
	_gear()
	_select(arena_pick.selected)
	if StationKit.keys_on:
		_focus_if_open.call_deferred(cards[arena_pick.selected])

# A nested page can reopen the drawer before the arena rail has settled.
# Never steal its keyboard focus for a covered control.
func _focus_if_open(button: Control) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree() and button.get_focus_mode_with_override() != FOCUS_NONE:
		button.grab_focus()

# A 1600 x 900 design canvas normally expands with the window. At high UI
# scale or in a smaller subviewport, fit the complete page with its footer.
func _arrange() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var needed := front.get_combined_minimum_size().max(Vector2(1490, 800))
	var factor := minf(1.0, minf(size.x / needed.x, size.y / needed.y))
	stage.size = size / factor
	stage.scale = Vector2.ONE * factor

static func _fill(parent: Control, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	child.mouse_filter = MOUSE_FILTER_IGNORE

static func _column(parent: Control, gap: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", gap)
	parent.add_child(col)
	return col

static func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

static func _gap(parent: Control, height: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	parent.add_child(gap)

static func _text(label: Label, words: String, font: Font, px: int, color := IVORY) -> Label:
	label.text = words
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

static func _small(words: String) -> Label:
	var font := FontVariation.new()
	font.base_font = UIStyle.body("bold")
	font.spacing_glyph = 3
	return _text(Label.new(), Loc.t(words).to_upper(), font, 19, GOLD)

static func _link(words: String, callback: Callable, symbol := "") -> Button:
	var b := UIStyle.quiet(UIStyle.button(words, callback))
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 23)
	b.custom_minimum_size.y = 44
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	if symbol != "":
		b.icon = UIStyle.glyph(symbol, 26)
		b.add_theme_constant_override("h_separation", 13)
	return b

func _header(column: Control) -> void:
	var row := _row(column, 15)
	var icon := TextureRect.new()
	icon.texture = UIStyle.glyph("training", 28)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	row.add_child(_text(Label.new(), "Training", UIStyle.serif(2, 600), 27))
	row.add_child(StationKit.spacer())
	row.add_child(_link("Tutorial", menu._tutorial, "scroll"))
	var dot := TextureRect.new()
	dot.texture = UIStyle._icon("diamond", 12)
	dot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(dot)
	var esc := _text(Label.new(), "ESC", UIStyle.body("bold"), 18, GOLD)
	esc.add_theme_stylebox_override("normal", StationKit.plate(Color("#b39568a8"), 1, 4, 3, Color("#18120e8a")))
	esc.custom_minimum_size.x = 50
	esc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esc.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(esc)
	row.add_child(_link("Back", _back))

func _hero(column: Control) -> void:
	var row := _row(column, 13)
	var line := ColorRect.new()
	line.color = Color("#aa8a58")
	line.custom_minimum_size = Vector2(31, 2)
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(line)
	index = _small("Training ground")
	row.add_child(index)
	title.name = "ArenaTitle"
	hint.name = "ArenaHint"
	column.add_child(_text(title, "", UIStyle.serif(1, 700), 69))
	column.add_child(_text(hint, "", UIStyle.body("medium"), 28))
	for line_label in [title, hint]:
		line_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		line_label.add_theme_constant_override("shadow_offset_y", 3)
	_gap(column, 10)

func _cards(column: Control) -> void:
	column.add_child(_small("Choose an arena"))
	_gap(column, 17)
	var strip := _row(column, 12)
	var group := ButtonGroup.new()
	for id: String in arenas:
		var card := Button.new()
		card.name = "Arena_" + id
		card.accessibility_name = Loc.t(ArenaMap.name_of(id))
		card.tooltip_text = Loc.t(TIPS[id])
		card.custom_minimum_size.y = 145
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.toggle_mode = true
		card.button_group = group
		var plain := StationKit.plate(Color("#756248"), 1, 0, 0, Color("#15110f"))
		var selected := StationKit.plate(Color("#ffce74"), 2, 0, 0, Color("#3c2b18"))
		selected.set_expand_margin_all(4)
		card.add_theme_stylebox_override("normal", plain)
		card.add_theme_stylebox_override("hover", StationKit.plate(GOLD, 1, 0, 0, Color("#261e15")))
		card.add_theme_stylebox_override("pressed", selected)
		card.add_theme_stylebox_override("hover_pressed", selected)
		var ring := StationKit.plate(IVORY, 2, 0, 0, Color.TRANSPARENT)
		ring.set_expand_margin_all(6)
		card.add_theme_stylebox_override("focus", ring)
		strip.add_child(card)
		var photo := TextureRect.new()
		photo.name = "Thumbnail"
		_fill(card, photo)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.offset_left = 1
		photo.offset_right = -1
		photo.offset_top = 1
		photo.offset_bottom = -49
		var folder := "courts" if id in ["twilight_forest", "frozen_lake", "dragon_lair"] else "training"
		photo.texture = Arena.load_texture("res://art/%s/%s.jpg" % [folder, id])
		var badge := PanelContainer.new()
		badge.name = "ArenaBadge"
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", StationKit.plate(Color("#92734788"), 1, 4, 3, Color("#130f0bdb")))
		card.add_child(badge)
		badge.position = Vector2(8, 8)
		var mark := TextureRect.new()
		mark.texture = UIStyle.glyph(GROUND_MARK.get(id, "arena"), 21)
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		badge.add_child(mark)
		var caption := _text(Label.new(), card.accessibility_name.trim_prefix("The "), UIStyle.body("medium"), 21)
		caption.name = "Caption"
		_fill(card, caption)
		caption.anchor_top = 1
		caption.offset_top = -49
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_constant_override("line_spacing", -3)
		if caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x > 150:
			caption.add_theme_font_size_override("font_size", 17)
		var marker := TextureRect.new()
		marker.name = "Marker"
		marker.texture = UIStyle._icon("diamond", 24)
		marker.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(marker)
		marker.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE)
		marker.position.y = -12
		card.pressed.connect(_choose.bind(cards.size()))
		card.mouse_entered.connect(func(): photo.modulate.a = 1.0)
		card.mouse_exited.connect(func(): photo.modulate.a = 1.0 if card.button_pressed else 0.82)
		cards.append(card)

func _choose(i: int) -> void:
	arena_pick.select(i)
	arena_pick.item_selected.emit(i)

func _select(i: int) -> void:
	var id: String = arenas[i]
	if not menu.backdrop_off:
		ArenaMap.prefetch(id)
	arena_pick.tooltip_text = Loc.t(ArenaMap.name_of(id)) + "\n" + Loc.t(TIPS[id])
	index.text = Loc.t("Training ground").to_upper() + " %02d / %02d" % [i + 1, arenas.size()]
	title.text = Loc.t(ArenaMap.name_of(id))
	hint.text = Loc.t(TIPS[id])
	image.texture = cards[i].get_node("Thumbnail").texture
	for card in cards:
		var active := card == cards[i]
		card.set_pressed_no_signal(active)
		card.get_node("Marker").visible = active
		card.get_node("Thumbnail").modulate.a = 1.0 if active else 0.82
		card.get_node("Caption").add_theme_color_override("font_color", Color("#ffe3ac") if active else IVORY)

func _pick(parent: Control, label: String, key: String, keys: Array, names: Array, width := 0) -> OptionButton:
	var row := _row(parent, 12)
	row.size_flags_vertical = SIZE_SHRINK_CENTER
	var text := _text(Label.new(), label, UIStyle.body("medium"), 23, Color("#cdbfa8"))
	row.add_child(text)
	if width == 0:
		text.custom_minimum_size.x = 135
	var pick := OptionButton.new()
	pick.name = "Pick_" + key
	pick.accessibility_name = Loc.t(label)
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.custom_minimum_size = Vector2(width, 48)
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	pick.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		pick.add_theme_stylebox_override(state, StationKit.plate(Color("#8f734c") if state == "normal" else GOLD, 1, 11, 2, Color("#1d1814")))
	for i in names.size():
		var mark := ""
		match key:
			"arena": mark = GROUND_MARK.get(keys[i], "arena")
			"difficulty": mark = ["easy", "medium", "hard", "extreme"][i]
			"behaviour": mark = ["hero", "shield", "dummy", "walking"][i]
		if mark.is_empty():
			pick.add_item(Loc.t(String(names[i])))
		else:
			pick.add_icon_item(UIStyle.glyph(mark, 21), Loc.t(String(names[i])))
	pick.get_popup().add_theme_constant_override("v_separation", 11)
	# Numeric counts arrive as floats from JSON.
	var at := keys.find(training.get(key))
	if at < 0 and training.get(key) is float:
		at = keys.find(int(training[key]))
	at = maxi(0, at)
	training[key] = keys[at]
	pick.select(at)
	pick.tooltip_text = pick.get_item_text(at)
	pick.item_selected.connect(func(i):
		training[key] = keys[i]
		pick.tooltip_text = pick.get_item_text(i))
	row.add_child(pick)
	return pick

func _toolbar(column: Control) -> void:
	_gap(column, 26)
	column.add_child(HSeparator.new())
	_gap(column, 21)
	var row := _row(column, 24)
	var foes: Array = Data.campaign.enemies.keys().map(func(k): return "foe:" + k)
	var beast_name := func(k: String) -> String: return String(Data.beasts[k].name).trim_prefix("The ") if Loc.code() == "en" else Loc.t(String(Data.beasts[k].name))
	var beasts: Array = Data.beasts.keys()
	beasts.sort_custom(func(a, b): return beast_name.call(a) < beast_name.call(b))
	var who: Array = (["none", "gladiator"] + foes + beasts).filter(func(k): return Edition.foe_open(k))
	if not who.has(training.get("enemy")):
		training.enemy = "gladiator"
	_pick(row, "Opponent", "enemy", who, who.map(func(k): return "Nobody" if k == "none" else ("Gladiator" if k == "gladiator" else (Data.campaign.enemies[k.trim_prefix("foe:")].get("label", k) if k.begins_with("foe:") else beast_name.call(k)))), 174)
	var levels := [0.25, 0.5, 0.75, 1.0]
	var was := float(training.get("difficulty", 0.5))
	var near_l: float = levels[0]
	for lv in levels:
		if absf(float(lv) - was) < absf(near_l - was):
			near_l = lv
	training.difficulty = near_l
	_pick(row, "Difficulty", "difficulty", levels, ["Easy", "Medium", "Hard", "Extreme"], 165)
	equipment.name = "TrainingEquipment"
	equipment.accessibility_name = Loc.t("Equipment")
	equipment.icon = UIStyle.glyph("bag", 30)
	equipment.alignment = HORIZONTAL_ALIGNMENT_LEFT
	equipment.custom_minimum_size = Vector2(245, 62)
	equipment.size_flags_vertical = SIZE_SHRINK_CENTER
	equipment.add_theme_stylebox_override("normal", StationKit.plate(GOLD, 1, 12, 2, Color("#251d13")))
	equipment.pressed.connect(_show_gear)
	row.add_child(equipment)
	var lines := VBoxContainer.new()
	_fill(equipment, lines)
	lines.offset_left = 56
	lines.offset_right = -8
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	lines.add_child(_text(Label.new(), "Equipment", UIStyle.body("bold"), 23, IVORY))
	summary.clip_text = true
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(_text(summary, "", UIStyle.body("medium"), 17, GOLD))
	options = _link("Options", _show_settings, "settings")
	options.name = "TrainingOptions"
	row.add_child(options)
	row.add_child(StationKit.spacer())
	var start := UIStyle.button("Start training", menu._start_training, true)
	start.custom_minimum_size = Vector2(305, 65)
	start.icon = UIStyle.glyph("arrow", 24)
	start.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	start.add_theme_constant_override("h_separation", 16)
	start.add_theme_font_size_override("font_size", 22)
	row.add_child(start)

func _panel(key: String, words: String, width: int) -> PanelContainer:
	var frame := StationKit.card(GOLD, 1, 30, 4, Color("#130f0afa"))
	frame.name = "Panel_" + key
	frame.custom_minimum_size.x = width
	frame.mouse_filter = MOUSE_FILTER_STOP
	overlay.add_child(frame)
	frame.set_anchors_preset(PRESET_CENTER)
	frame.grow_horizontal = GROW_DIRECTION_BOTH
	frame.grow_vertical = GROW_DIRECTION_BOTH
	var column := _column(frame, 20)
	var row := _row(column, 16)
	var icon := TextureRect.new()
	icon.texture = UIStyle.glyph("bag" if key == "equipment" else "settings", 35)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	row.add_child(_text(Label.new(), words, UIStyle.serif(1), 34))
	row.add_child(StationKit.spacer())
	var close := UIStyle.button("Done", _close, true)
	close.name = "Close_" + key
	close.custom_minimum_size.x = 145
	row.add_child(close)
	column.add_child(HSeparator.new())
	frame.hide()
	return frame

func _settings() -> void:
	settings_page = _panel("options", "Options", 804)
	var column := settings_page.get_child(0)
	arena_pick = _pick(column, "Arena", "arena", arenas, arenas.map(func(k): return ArenaMap.name_of(k)))
	arena_pick.item_selected.connect(_select)
	_pick(column, "How many", "count", [1, 2, 3], ["One", "Two", "Three"])
	_pick(column, "Behaviour", "behaviour", ["fights", "defends", "still", "moves"], ["Fights back", "Defends only", "Stands still (a dummy)", "Walks about, never attacks"])
	column.add_child(HSeparator.new())
	_check(column, "immortal", "I cannot die")
	_check(column, "respawn", "The enemy comes back")

func _check(column: Control, key: String, words: String) -> void:
	var option := CheckBox.new()
	option.name = "Check_" + key
	option.text = words
	option.icon = UIStyle.glyph("heart" if key == "immortal" else "refresh", 22)
	option.button_pressed = training[key]
	option.toggled.connect(func(on): training[key] = on)
	option.add_theme_font_size_override("font_size", 23)
	column.add_child(option)

func _hand(parent: Control, key: String) -> VBoxContainer:
	var frame := StationKit.card(Color("#796040"), 1, 14, 4, Color("#211a14"))
	parent.add_child(frame)
	var slot := Page.HandSlot.new(key, 114)
	frame.add_child(slot)
	previews[key] = slot.stage
	return slot.controls

func _preview(key: String) -> void:
	var loadout: Dictionary = menu._training_loadout()
	burden.text = Stats.summary(loadout.armor, menu.felt_strength(), {}, Stats.hand_kg(loadout))
	Page.show_hand(previews[key], loadout[key], key)

func _gear() -> void:
	gear_page = _panel("equipment", "Equipment", 1420)
	var columns := _row(gear_page.get_child(0), 25)
	var left := _column(columns, 10)
	left.custom_minimum_size.x = 544
	columns.add_child(VSeparator.new())
	bag = _column(columns, 14)
	bag.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_child(_small("Free in training"))
	var built: Dictionary = Save.get_value("training_weapon", {})
	var mains := ["built", "campaign", "fists", "gladius", "longsword", "zweihander", "falx", "axe", "executionerAxe", "mace", "warhammer", "hammer", "spear", "trident", "dagger", "plank", "chicken", "bow", "ram"]
	var main_names := mains.map(func(k):
		if k == "built":
			return Loc.t("Forged: %s") % (String(built.name) if built.has("name") else Loc.t("none yet"))
		if k == "campaign":
			return "Your campaign arms"
		return "Bare hands" if k == "fists" else Data.preset(k).get("name", k))
	# Show what the fighter will actually hold when no custom design exists.
	if built.is_empty() and training.my_main == "built":
		training.my_main = "gladius"
	var primary := _hand(left, "main")
	var main := _pick(primary, "Main hand", "my_main", mains, main_names)
	main.set_item_disabled(mains.find("built"), built.is_empty())
	var built_off: Dictionary = Save.get_value("training_off_weapon", {})
	if built_off.is_empty() and training.my_off == "built":
		training.my_off = "none"
	var secondary := _hand(left, "off")
	var off := _pick(secondary, "Off hand", "my_off", ["none", "roundShield", "scutum", "dagger", "gladius", "axe", "mace", "spear", "longsword", "campaign", "built"],
		["Nothing", "Round shield", "Scutum", "Dagger", "Gladius", "Axe", "Mace", "Spear", "Longsword", "Your campaign arms", Loc.t("Design: %s") % (String(built_off.name) if built_off.has("name") else Loc.t("none yet"))])
	off.set_item_disabled(off.item_count - 1, built_off.is_empty())
	main.item_selected.connect(func(_i): _preview("main"))
	off.item_selected.connect(func(_i): _preview("off"))
	var fm := _link("Forge main hand", menu._training_forge, "right_hand")
	fm.tooltip_text = "Build a weapon for the main hand: free in training"
	primary.add_child(fm)
	var fo := _link("Forge off hand", func(): menu._training_forge("L"), "left_hand")
	fo.tooltip_text = "Build a weapon for the off hand: free in training"
	secondary.add_child(fo)
	for button in [fm, fo]:
		button.add_theme_font_size_override("font_size", 20)
	left.add_child(_link("Weapons from My designs", func(): menu.show_screen("training_designs"), "library"))
	left.add_child(HSeparator.new())
	var armour := Armory.sanitize(training.get("armor", []))
	var mass := 0.0
	for id in armour:
		mass += Armory.kg(id)
	left.add_child(UIStyle.label((Loc.t("Armour: %d pieces · %.1f kg") % [armour.size(), mass]) if not armour.is_empty() else "Armour: none", 21))
	left.add_child(_link("Armour (free in training)", func(): menu.show_screen("training_armour"), "armour"))
	burden.name = "TrainingBurden"
	burden.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text(burden, "", UIStyle.body("medium"), 18, GOLD)
	left.add_child(burden)
	training.bag = menu._bag_clean(training.get("bag", {}))
	_summary()

func _summary() -> void:
	var lo: Dictionary = menu._training_loadout()
	var names := PackedStringArray()
	for key in ["main", "off"]:
		var item = lo[key]
		if item is Dictionary:
			names.append(str(item.get("name", Loc.t("My designs"))))
		elif item != "":
			names.append(Loc.t(Data.preset(item).get("name", item)))
		elif key == "main":
			names.append(Loc.t("Bare hands"))
	summary.text = " · ".join(names)
	equipment.tooltip_text = summary.text + "\n" + Loc.t("Armour") + " · " + Loc.t("Your bag")
	equipment.accessibility_description = equipment.tooltip_text

func _show_gear() -> void:
	# The 3D item previews are an expense only when the bag is actually opened.
	if bag.get_child_count() == 0:
		_preview("main")
		_preview("off")
		menu._training_bag(bag)
	_open(gear_page, equipment, "Pick_my_main")

func _show_settings() -> void:
	_open(settings_page, options, "Pick_count")

func _open(page: PanelContainer, opener: Button, first: String) -> void:
	current_button = opener
	front.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	overlay.show()
	page.show()
	if StationKit.keys_on:
		_focus_if_open.call_deferred(page.find_child(first, true, false))

func _close() -> void:
	if gear_page.visible:
		_summary()
	settings_page.hide()
	gear_page.hide()
	overlay.hide()
	front.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	if StationKit.keys_on:
		current_button.grab_focus()

func _back() -> void:
	if overlay.visible:
		_close()
	else:
		menu.show_screen("main")

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
