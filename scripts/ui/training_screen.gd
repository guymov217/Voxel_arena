extends Control
## The postcards and the accessible arena list in Options share one selection.
## A change updates only this page, never the player's other training choices.

const Standard := preload("res://scripts/ui/arena_standard.gd")
const Duel := preload("res://scripts/ui/training_duel.gd")
const Page := preload("res://scripts/ui/menu_page.gd")
const Stats := preload("res://scripts/ui/armour_stats.gd")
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
# Photographed with a clear strip of floor under both combatants.
const STAGE_IMAGES := {"temple": "temple_steps", "marsh": "marsh_causeway", "lava_cave": "lava_gallery"}
const IVORY := Color("#fff1d5")
const GOLD := Color("#f2bd70")

var menu
var training: Dictionary
var arenas := ArenaMap.training_choices()
var stage := Control.new()
var front := Control.new()
var rules := Label.new()
var duel: Duel
var shade: TextureRect
var image := TextureRect.new()
var index: Label
var title := Label.new()
var hint := Label.new()
var cards: Array[Button] = []
var equipment := Button.new()
var summary := Label.new()
var summary_models := HBoxContainer.new()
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
	_fill(stage, image)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if not menu.backdrop_off and DisplayServer.get_name() != "headless":
		var focus := ShaderMaterial.new()
		focus.shader = preload("res://shaders/training_court.gdshader")
		image.material = focus
		image.stretch_mode = TextureRect.STRETCH_SCALE
		duel = Duel.new()
		duel.stage = Duel.Stage.new()
		stage.add_child(duel)
		# A same-aspect window resize can leave the design canvas unchanged.
		get_viewport().size_changed.connect(_arrange)
		# The thumbnail covers only the first load. Stop drawing it behind the court.
		duel.stage.visibility_changed.connect(image.hide, CONNECT_ONE_SHOT)
		visibility_changed.connect(_release_preview)
	shade = UIStyle.gradient(stage, [Color("#13090100"), Color("#13090137"), Color("#110905e5"), Color("#0d0805f8")], [0.58, 0.69, 0.82, 1.0], true)
	stage.add_child(front)
	front.mouse_filter = MOUSE_FILTER_IGNORE
	front.size = Vector2(1600, 900)
	add_child(overlay)
	_arrange()
	overlay.hide()
	overlay.color = Color(0.025, 0.018, 0.01, 0.74)
	overlay.mouse_filter = MOUSE_FILTER_STOP
	overlay.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close())
	_settings()
	_toolbar()
	_gear()
	_rail()
	_refresh()
	_select(arena_pick.selected)
	if StationKit.keys_on:
		_focus_if_open.call_deferred(cards[arena_pick.selected])

# Starting a bout hides the menu but can keep its panel alive. Retire the
# preview then, including a half-built foe, so it cannot follow into play.
func _release_preview() -> void:
	if duel and not is_visible_in_tree():
		duel.queue_free()
		duel = null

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
	var factor := minf(size.x / 1600.0, size.y / 900.0)
	stage.size = size / factor
	stage.scale = Vector2.ONE * factor
	# Keep the original drawer scale on large displays. Rescaling the
	# scroll view above 1:1 shifts keyboard focus past the last bag entry.
	overlay.scale = Vector2.ONE * minf(factor, 1.0)
	overlay.size = size / overlay.scale
	front.position.x = roundf((stage.size.x - 1600) * 0.5)
	# Keep the bottom rail readable on a 4:3 or 5:4 canvas, too.
	if shade:
		var k := 900.0 / stage.size.y
		shade.texture.gradient.offsets = PackedFloat32Array([0.58 * k, 0.69 * k, 0.82 * k, k])
	if duel:
		duel.position.x = (stage.size.x - 1600.0) * 0.5 + 520.0
		duel.stage.arrange(stage.size)
		_sync_ground()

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

static func _link(words: String, callback: Callable) -> Button:
	var b := UIStyle.quiet(UIStyle.button(words, callback))
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 23)
	b.custom_minimum_size.y = 44
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b

# The buttons stay native (including the popup lists and keyboard focus).
# Gold thread and the small chevrons are drawn on the standard itself.
static func _fit(font: Font, words: String, px: int, width: float, smallest := 14) -> int:
	while px > smallest and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px

func _place(control: Control, box: Rect2, parent := front) -> void:
	parent.add_child(control)
	control.position = box.position
	control.size = box.size
	if control is Label:
		control.add_theme_color_override("font_shadow_color", Color("#190904d9"))
		control.add_theme_constant_override("shadow_offset_y", 2)

func _button(b: Button, box: Rect2, font: Font, px: int, color := IVORY, inset := 0) -> void:
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = inset
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_stylebox_override("focus", StationKit.plate(Color("#ffdf9e"), 2, 0, 1, Color("#ffc57314")))
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_focus_color", Color("#ffde91"))
	b.add_theme_color_override("font_hover_color", Color("#ffde91"))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_outline_color", Color("#230902bb"))
	b.add_theme_constant_override("outline_size", 1)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", _fit(font, Loc.t(b.text), px, box.size.x - inset - 4))
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place(b, box)

func _banner() -> void:
	var cloth := Standard.new()
	_place(cloth, Rect2(36, 0, 480, 818))
	cloth.draw.connect(func():
		var face := UIStyle.serif(1, 850)
		var words := Loc.t("Training").to_upper()
		var px := _fit(face, words, 49, 384)
		for i in range(5, -1, -1):
			var ink := Color("ffe4ab") if i == 0 else (Color("562210") if i > 3 else Color("a05927"))
			cloth.draw_string(face, Vector2(48 + floorf(i * 0.3), 137 + i), words, HORIZONTAL_ALIGNMENT_CENTER, 384, px, ink)
		for y in [170, 391, 601]:
			cloth.draw_rect(Rect2(60, y, 360, 1), Color("dd995874"))
		Standard.laurel(cloth, Vector2i(238, 65)))

func _step(pick: OptionButton, direction: int) -> void:
	var next := wrapi(pick.selected + direction, 0, pick.item_count)
	pick.select(next)
	pick.item_selected.emit(next)

static func _chevron(b: Button, point: Vector2, direction: int) -> void:
	b.draw.connect(func():
		for i in 4:
			for side in [-1, 1]:
				var offset := Vector2(-direction * i * 3, side * i * 3) - Vector2(2, 2)
				b.draw_rect(Rect2(point + offset, Vector2(4, 4)), IVORY if b.is_hovered() or b.has_focus() else GOLD))

func _arrow(pick: OptionButton, direction: int, x: int, y: int) -> void:
	var b := UIStyle.button("", _step.bind(pick, direction))
	b.name = ("Previous_" if direction < 0 else "Next_") + String(pick.name).trim_prefix("Pick_")
	b.accessibility_name = Loc.t("Previous" if direction < 0 else "Next") + " · " + pick.accessibility_name
	_button(b, Rect2(x, y, 40, 48), UIStyle.body(), 18)
	_chevron(b, Vector2(20 + direction * 5, 24), direction)

func _selector(label: String, key: String, keys: Array, names: Array, y: int) -> void:
	var caption := _small(label)
	caption.add_theme_font_size_override("font_size", _fit(caption.get_theme_font("font"), caption.text, 18, 352))
	_place(caption, Rect2(102, y, 355, 27))
	var pick := _pick(front, label, key, keys, names)
	pick.add_theme_icon_override("arrow", ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8)))
	pick.add_theme_constant_override("h_separation", 0)
	var font := UIStyle.body("bold")
	_button(pick, Rect2(97, y + 23, 285, 48), font, 33, IVORY, 5)
	var update := func(i: int):
		pick.add_theme_font_size_override("font_size", _fit(font, pick.get_item_text(i), 33, 270, 18))
		if key == "enemy":
			_refresh()
	update.call(pick.selected)
	pick.item_selected.connect(update)
	_arrow(pick, -1, 388, y + 23)
	_arrow(pick, 1, 428, y + 23)

func _entry(button: Button, label: String, line: Label, y: int) -> void:
	button.name = "Training" + label
	button.accessibility_name = Loc.t(label)
	_button(button, Rect2(96, y, 369, 82), UIStyle.body("bold"), 30)
	_chevron(button, Vector2(353, 24), 1)
	var caption := _text(Label.new(), Loc.t(label), UIStyle.body("bold"), 30)
	caption.add_theme_font_size_override("font_size", _fit(UIStyle.body("bold"), caption.text, 30, 245))
	_place(caption, Rect2(6, 2, 247, 43), button)
	_text(line, "", UIStyle.body("medium"), 20, Color("f2dcb8"))
	line.clip_text = true
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(line, Rect2(6, 42, 356, 30), button)
	button.mouse_entered.connect(func(): caption.modulate = Color("ffdc98"))
	button.mouse_exited.connect(func(): caption.modulate = Color.WHITE)

func _toolbar() -> void:
	_banner()
	var foes: Array = Data.campaign.enemies.keys().map(func(k): return "foe:" + k)
	var beast_name := func(k: String) -> String: return String(Data.beasts[k].name).trim_prefix("The ") if Loc.code() == "en" else Loc.t(String(Data.beasts[k].name))
	var beasts: Array = Data.beasts.keys()
	beasts.sort_custom(func(a, b): return beast_name.call(a) < beast_name.call(b))
	var who: Array = (["none", "gladiator"] + foes + beasts).filter(func(k): return Edition.foe_open(k))
	if duel:
		duel.roster = who
	if not who.has(training.get("enemy")):
		training.enemy = "gladiator"
	_selector("Opponent", "enemy", who, who.map(func(k): return "Nobody" if k == "none" else ("Gladiator" if k == "gladiator" else (Data.campaign.enemies[k.trim_prefix("foe:")].get("label", k) if k.begins_with("foe:") else beast_name.call(k)))), 199)
	var levels := [0.25, 0.5, 0.75, 1.0]
	var was := float(training.get("difficulty", 0.5))
	var near_l: float = levels[0]
	for lv in levels:
		if absf(float(lv) - was) < absf(near_l - was):
			near_l = lv
	training.difficulty = near_l
	_selector("Difficulty", "difficulty", levels, ["Easy", "Medium", "Hard", "Extreme"], 296)
	equipment.pressed.connect(_show_gear)
	_entry(equipment, "Equipment", summary, 410)
	summary_models.name = "TrainingHands"
	summary_models.mouse_filter = MOUSE_FILTER_IGNORE
	summary_models.add_theme_constant_override("separation", 0)
	_place(summary_models, Rect2(251, 4, 78, 39), equipment)
	options = UIStyle.button("", _show_settings)
	_entry(options, "Options", rules, 499)
	var start := UIStyle.button("Start training", menu._start_training)
	_button(start, Rect2(83, 619, 390, 58), UIStyle.serif(1, 735), 31, Color("ffdd92"), 41)
	start.draw.connect(func():
		for i in 4:
			start.draw_rect(Rect2(8 + 4 * i, 18 + 3 * i, 4, 22 - i * 6), Color("ffdd92")))
	_button(UIStyle.button("Tutorial", menu._tutorial), Rect2(96, 677, 355, 43), UIStyle.body("medium"), 23, Color("f2dcb8"), 6)
	var esc := _text(Label.new(), "ESC", UIStyle.body("bold"), 17, GOLD)
	esc.add_theme_stylebox_override("normal", StationKit.plate(Color("#b39568a8"), 1, 4, 0, Color("#18120e8a")))
	esc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(esc, Rect2(95, 829, 49, 34))
	_button(UIStyle.button("Back", _back), Rect2(150, 821, 300, 50), UIStyle.body("medium"), 23, IVORY, 8)
	var practice := _column(front, 0)
	practice.position = Vector2(568, 22)
	practice.size = Vector2(980, 1)
	menu._practice_controls(practice, false)
	if practice.get_child_count():
		var notice := practice.get_child(0) as Label
		if notice:
			notice.add_theme_stylebox_override("normal", StationKit.plate(Color.TRANSPARENT, 0, 8, 2, Color("#100b08db")))
			notice.add_theme_color_override("font_color", IVORY)
			notice.add_theme_font_size_override("font_size", 20)

func _rail() -> void:
	title.name = "ArenaTitle"
	hint.name = "ArenaHint"
	_place(_text(title, "", UIStyle.serif(1, 735), 38), Rect2(570, 677, 354, 60))
	_place(_text(hint, "", UIStyle.body("medium"), 22, Color("f2dcb8")), Rect2(935, 679, 453, 60))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_constant_override("line_spacing", -3)
	index = _text(Label.new(), "", UIStyle.body("bold"), 21, GOLD)
	index.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(index, Rect2(1441, 684, 78, 50))
	_arrow(arena_pick, -1, 1399, 685)
	_arrow(arena_pick, 1, 1520, 685)
	var strip := _row(front, 6)
	strip.position = Vector2(566, 748)
	strip.size = Vector2(984, 124)
	var group := ButtonGroup.new()
	for id: String in arenas:
		var card := Button.new()
		card.name = "Arena_" + id
		card.accessibility_name = Loc.t(ArenaMap.name_of(id))
		card.tooltip_text = Loc.t(TIPS[id])
		card.custom_minimum_size.y = 124
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.toggle_mode = true
		card.button_group = group
		var plain := StationKit.plate(Color("#756248"), 1, 0, 0, Color("#15110f"))
		var selected := StationKit.plate(Color("#ffce74"), 2, 0, 0, Color("#3c2b18"))
		card.add_theme_stylebox_override("normal", plain)
		var hover := StationKit.plate(GOLD, 1, 0, 0, Color("#261e15"))
		for border in [plain, selected, hover]:
			border.expand_margin_bottom = -49
		card.add_theme_stylebox_override("hover", hover)
		card.add_theme_stylebox_override("pressed", selected)
		card.add_theme_stylebox_override("hover_pressed", selected)
		var ring := StationKit.plate(IVORY, 2, 0, 0, Color.TRANSPARENT)
		card.add_theme_stylebox_override("focus", ring)
		strip.add_child(card)
		var photo := TextureRect.new()
		photo.name = "Thumbnail"
		_fill(card, photo)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		# Leave the focus and selection borders inside the tile.
		photo.offset_left = 4
		photo.offset_right = -4
		photo.offset_top = 4
		photo.offset_bottom = -53
		var folder := "courts" if id in ["twilight_forest", "frozen_lake", "dragon_lair"] else "training"
		photo.texture = Arena.load_texture("res://art/%s/%s.jpg" % [folder, STAGE_IMAGES.get(id, id)])
		photo.flip_h = id == "lava_cave"
		var caption := _text(Label.new(), card.accessibility_name.trim_prefix("The "), UIStyle.body("medium"), 18)
		caption.name = "Caption"
		_fill(card, caption)
		caption.anchor_top = 1
		caption.offset_top = -49
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_constant_override("line_spacing", -3)
		caption.add_theme_font_size_override("font_size", _fit(UIStyle.body("bold"), caption.text, 18, 115, 15))
		card.pressed.connect(_choose.bind(cards.size()))
		card.mouse_entered.connect(func(): photo.modulate.a = 1.0)
		card.mouse_exited.connect(func(): photo.modulate.a = 1.0 if card.button_pressed else 0.82)
		cards.append(card)

func _choose(i: int) -> void:
	arena_pick.select(i)
	arena_pick.item_selected.emit(i)

# Map both the photograph and the fighter lighting to the same floor.
func _sync_ground() -> void:
	if not duel or not image.texture:
		return
	var gate := image.texture.get_size().aspect() < 1.5
	var crop := Vector4(1.0, stage.size.y / 900.0, 0.0, 0.0)
	if gate:
		crop.y *= 0.703125
		crop.w = 0.245
	if duel._court == "temple":
		crop.z = -0.16
	if duel._court == "lava_cave":
		crop.x = -1.0
		crop.z = 1.0
	var fire := float(duel._court in ["temple", "lava_cave"])
	image.material.set_shader_parameter("court_crop", crop)
	image.material.set_shader_parameter("fire", fire)
	duel.backdrop(image.texture, stage.get_global_rect(), crop, fire)

func _select(i: int) -> void:
	var id: String = arenas[i]
	if not menu.backdrop_off:
		ArenaMap.prefetch(id)
	arena_pick.tooltip_text = Loc.t(ArenaMap.name_of(id)) + "\n" + Loc.t(TIPS[id])
	index.text = "%02d / %02d" % [i + 1, arenas.size()]
	title.text = Loc.t(ArenaMap.name_of(id))
	title.add_theme_font_size_override("font_size", _fit(UIStyle.serif(1, 735), title.text, 38, 354))
	hint.text = Loc.t(TIPS[id])
	hint.add_theme_font_size_override("font_size", _fit(UIStyle.body("medium"), hint.text, 22, 811, 16))
	if duel:
		duel.light(id)
	image.texture = cards[i].get_node("Thumbnail").texture
	_sync_ground()
	for card in cards:
		var active := card == cards[i]
		card.set_pressed_no_signal(active)
		card.get_node("Thumbnail").modulate.a = 1.0 if active else 0.82
		card.get_node("Caption").add_theme_font_override("font", UIStyle.body("bold" if active else "medium"))
		card.get_node("Caption").add_theme_color_override("font_color", Color("#ffe3ac") if active else IVORY)

func _pick(parent: Control, label: String, key: String, keys: Array, names: Array) -> OptionButton:
	var pick := OptionButton.new()
	pick.name = "Pick_" + key
	pick.accessibility_name = Loc.t(label)
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pick.custom_minimum_size.y = 48
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	pick.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		pick.add_theme_stylebox_override(state, StationKit.plate(Color("#8f734c") if state == "normal" else GOLD, 1, 11, 2, Color("#1d1814")))
	for i in names.size():
		pick.add_item(Loc.t(String(names[i])))
	if key in ["my_main", "my_off"]:
		var main := key == "my_main"
		var campaign = Arms.loadout(menu.arms()).get("main" if main else "off")
		var built: Dictionary = Save.get_value("training_weapon" if main else "training_off_weapon", {})
		var choices := []
		for value in keys:
			match value:
				"campaign": choices.append(campaign if campaign != null else {})
				"built": choices.append(built)
				"fists", "none": choices.append({})
				_: choices.append(value)
		Thumbs.weapon_choices(pick, choices)
	pick.get_popup().add_theme_constant_override("v_separation", 8 if key in ["my_main", "my_off"] else 11)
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
	if parent != front:
		var row := _row(parent, 12)
		row.size_flags_vertical = SIZE_SHRINK_CENTER
		var text := _text(Label.new(), label, UIStyle.body("medium"), 23, Color("#cdbfa8"))
		row.add_child(text)
		text.custom_minimum_size.x = 135
		row.add_child(pick)
	return pick

func _refresh() -> void:
	if not options:
		return
	var numbers := ["One opponent", "Two opponents", "Three opponents"]
	var behaviour: OptionButton = settings_page.find_child("Pick_behaviour", true, false)
	rules.text = Loc.t("Nobody") if training.enemy == "none" else Loc.t(numbers[training.count - 1]) + " · " + behaviour.get_item_text(behaviour.selected)
	rules.add_theme_font_size_override("font_size", _fit(UIStyle.body("medium"), rules.text, 20, 351, 16))
	options.tooltip_text = rules.text
	options.accessibility_description = rules.text
	if duel:
		duel.show_pair(menu)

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
	# Match the neighbouring pickers even after scaling the 1600 px canvas.
	option.custom_minimum_size.y = 48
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
	var fm := _link("Forge main hand", menu._training_forge)
	fm.tooltip_text = "Build a weapon for the main hand: free in training"
	primary.add_child(fm)
	var fo := _link("Forge off hand", func(): menu._training_forge("L"))
	fo.tooltip_text = "Build a weapon for the off hand: free in training"
	secondary.add_child(fo)
	for button in [fm, fo]:
		button.add_theme_font_size_override("font_size", 20)
	left.add_child(_link("Weapons from My designs", func(): menu.show_screen("training_designs")))
	left.add_child(HSeparator.new())
	var armour := Armory.sanitize(training.get("armor", []))
	var mass := 0.0
	for id in armour:
		mass += Armory.kg(id)
	left.add_child(UIStyle.label((Loc.t("Armour: %d pieces · %.1f kg") % [armour.size(), mass]) if not armour.is_empty() else "Armour: none", 21))
	left.add_child(_link("Armour (free in training)", func(): menu.show_screen("training_armour")))
	burden.name = "TrainingBurden"
	burden.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text(burden, "", UIStyle.body("medium"), 18, GOLD)
	left.add_child(burden)
	training.bag = menu._bag_clean(training.get("bag", {}))
	_summary()

func _summary() -> void:
	var lo: Dictionary = menu._training_loadout()
	Page.hand_pair(summary_models, [lo.main, lo.off], 38)
	var names := PackedStringArray()
	for key in ["main", "off"]:
		var item = lo[key]
		if item is Dictionary:
			names.append(str(item.get("name", Loc.t("My designs"))))
		elif item != "":
			names.append(Loc.t(Data.preset(item).get("name", item)))
		elif key == "main":
			names.append(Loc.t("Bare hands"))
	if lo.armor.size() > 0:
		names.append(Loc.t("1 armour piece") if lo.armor.size() == 1 else Loc.t("%d armour pieces") % lo.armor.size())
	summary.text = " · ".join(names)
	summary.add_theme_font_size_override("font_size", _fit(UIStyle.body("medium"), summary.text, 20, 351, 16))
	equipment.tooltip_text = summary.text + "\n" + Loc.t("Armour") + " · " + Loc.t("Your bag")
	equipment.accessibility_description = equipment.tooltip_text

func _show_gear() -> void:
	# Defer weapon previews until this sheet is opened.
	if bag.get_child_count() == 0:
		_preview("main")
		_preview("off")
		menu._training_bag(bag)
	_open(gear_page, equipment, "Pick_my_main")

func _show_settings() -> void:
	_open(settings_page, options, "Pick_count")

func _open(page: PanelContainer, opener: Button, first: String) -> void:
	if duel:
		duel.covered = true
	current_button = opener
	front.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	overlay.show()
	page.show()
	if StationKit.keys_on:
		_focus_if_open.call_deferred(page.find_child(first, true, false))

func _close() -> void:
	if duel:
		duel.covered = false
	if gear_page.visible:
		_summary()
	_refresh()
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
