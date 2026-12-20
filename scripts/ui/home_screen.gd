extends Control
## The colosseum standard. Only the woven backing is a texture. Every action
## still has a native button, a translated name and a real focus neighbour.

const IVORY := Color("fff2d8")
const GOLD := Color("f2bd70")
const PALE := Color("f2dcb8")
const INK := Color("280a05")
const LEFT := 117
const WIDTH := 402
const ROW := 56
const FIRST_ROW := 364
const CLOTH_FOLDS := [
	0.70, 1.25, 1.02, 0.82, 0.87, 0.96, 1.14, 1.00, 0.95, 0.90, 0.81, 0.72, 0.83, 0.98,
	1.05, 1.10, 1.14, 1.06, 0.96, 0.94, 0.92, 1.00, 1.04, 1.08, 0.98, 0.86, 0.79, 0.75,
	0.72, 0.77, 0.84, 0.91, 0.96, 1.02, 1.04, 0.94, 0.88, 0.90, 0.98, 1.00, 1.05, 1.12,
	1.10, 1.02, 0.94, 0.91, 0.81, 0.78, 0.67, 0.73, 0.83, 0.94, 1.13, 1.23, 1.07, 0.88,
]
static var _cloth: ImageTexture
var _column := Control.new()
var _start: Button
var _selected: Button
var _brand := UIStyle.serif(-1, 880)

func build(title: String, subtitle: String, start: Callable, actions: Array, links: Array, player: String, purse: String) -> void:
	name = "HomeScreen"
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_EXPAND_FILL
	_column.name = "ArenaStandard"
	_column.size = Vector2(632, 900)
	_column.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_column)
	if not _cloth:
		_cloth = _weave()
	_column.draw.connect(_draw_standard)
	if Edition.demo():
		_label(_column, Loc.t("DEMO"), Rect2(LEFT, 165, WIDTH, 36), UIStyle.serif(3), 17, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_start = _button("Campaign", title, start, Rect2(79, 240, 466, 111), UIStyle.serif(1, 720), 33, Color("ffdc94"), 38, 43)
	_start.set_meta("start", true)
	_start.accessibility_description = subtitle
	var caption := _label(_start, subtitle, Rect2(38, 54, WIDTH + 12, 36), UIStyle.body("medium"), 21, PALE)
	caption.name = "CampaignStatus"
	_progress(_start)
	var stack: Array[Button] = [_start]
	# Tighter rows leave room for optional debug / event entries.
	var step := minf(ROW, 280.0 / actions.size())
	for i in actions.size():
		var a: Array = actions[i]
		var rect := Rect2(79, FIRST_ROW + roundf(i * step), 466, floorf(step))
		stack.append(_button(a[0], Loc.t(a[1]), a[2], rect, UIStyle.body("bold"), mini(31, int(step * 0.62)), IVORY, 38))
	_footer(links, stack)
	_purse(player, purse)
	_select(_start)
	resized.connect(_arrange)
	_arrange()

func _arrange() -> void:
	# The standard hangs from the top of the viewport, including on ultrawide.
	var k := minf(size.x / 1230.0, size.y / _column.size.y)
	if k > 0:
		_column.scale = Vector2.ONE * k
		_column.position.x = roundf(maxf(0, size.x - 1600.0 * k) * 0.12)

## Generate once. A local seed keeps the same weave on every visit without
## consuming the arena's random sequence. One textured quad draws all threads.
static func _weave() -> ImageTexture:
	var image := Image.create(560, 828, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5971
	for i in CLOTH_FOLDS.size():
		var hem := 756 + 5 * int((28 - absf(27.5 - i)) / 2)
		var edge := hem - (rng.randi_range(2, 6) * 4 if i % 11 == 0 else rng.randi_range(0, 2) * 3)
		for y in range(0, edge, 10):
			var col := Color("81261c").lerp(Color("420f0f"), minf(y / 530.0, 1.0))
			if i == 1 or i == 54 or (y >= hem - 39 and y < hem - 29):
				col = Color("cb8d43")
			elif i == 0 or i == 55:
				col = Color("330f0c")
			var light: float = CLOTH_FOLDS[i] * rng.randf_range(0.96, 1.04)
			image.fill_rect(Rect2i(i * 10, y, 10, mini(10, edge - y)), Color(col.r * light, col.g * light, col.b * light))
		if i > 1 and i < 54:
			image.fill_rect(Rect2i(i * 10, hem - 47, 10, 3), Color("a45a30"))
		for y in range(0, 728, 4):
			image.fill_rect(Rect2i(i * 10, y, 10, 1), image.get_pixel(i * 10, y).darkened(0.04))
	for x in [24, 529]:
		for y in range(0, 715, 10):
			image.fill_rect(Rect2i(x, y, 2, 6), image.get_pixel(x, y).lerp(Color("d09147"), 0.4))
	return ImageTexture.create_from_image(image)

func _draw_standard() -> void:
	for i in 12:
		_column.draw_rect(Rect2(39 - i * 2, 0, 544 + i * 4, 750 + i * 2), Color(0.04, 0.015, 0.008, 0.036))
	_column.draw_texture(_cloth, Vector2(36, 0))
	# A small woven laurel over the raised lettering.
	for side in [-1, 1]:
		for i in 7:
			var x: int = 315 + side * (i + 1) * 6
			var y := 76 - int(pow(i * 0.62, 2))
			_column.draw_rect(Rect2(x, y, 4, 3), Color("b86c33"))
			_column.draw_rect(Rect2(x + side * 3, y - 2, 4, 3), GOLD)
			if i % 2:
				_column.draw_rect(Rect2(x - side, y - 5, 4, 5), Color("e3a956"))
				_column.draw_rect(Rect2(x - side * 3, y - 9, 3, 4), GOLD)
				_column.draw_rect(Rect2(x + side * 5, y + 2, 5, 4), Color("d69040"))
				_column.draw_rect(Rect2(x + side * 8, y + 1, 6, 3), GOLD)
	_column.draw_rect(Rect2(312, 60, 9, 9), GOLD)
	var px := _fit(_brand, "WRECKSMITH", 61, 468)
	for i in range(6, -1, -1):
		var color := Color("ffe5a5") if i == 0 else (Color("542110") if i > 3 else Color("ab5f27"))
		_column.draw_string(_brand, Vector2(81 + floorf(i * 0.32), 155 + i), "WRECKSMITH", HORIZONTAL_ALIGNMENT_CENTER, 468, px, color)
	_column.draw_rect(Rect2(112, 203, 404, 2), Color("cb8b4590"))
	_column.draw_rect(Rect2(LEFT, 662, WIDTH, 1), Color("edc18b70"))
	if _selected == null:
		return
	if _selected.position.y > 662:
		_column.draw_rect(Rect2(_selected.position.x, 719, _selected.size.x, 2), GOLD)
	else:
		var center := 277.0 if _selected == _start else _selected.get_rect().get_center().y
		for i in 4:
			_column.draw_rect(Rect2(87 + i * 5, center - 13 + i * 4, 5, 26 - 8 * i), Color("ffca77"))

func _select(b: Button) -> void:
	if b != _selected:
		_selected = b
		_column.queue_redraw()

func _restore_selection() -> void:
	for child in _column.get_children():
		if child is Button and (child.is_hovered() or child.has_focus()):
			_select(child)
			return
	_select(_start)

static func _progress(b: Button) -> void:
	var total: int = Data.campaign.get("stages", []).size()
	if total == 0:
		return
	var completed := clampi(int(Save.get_value("stage", 1)) - 1, 0, total)
	var track := Control.new()
	track.name = "CampaignProgress"
	track.position = Vector2(38, 97)
	track.size = Vector2(384, 4)
	track.mouse_filter = MOUSE_FILTER_IGNORE
	track.draw.connect(func():
		var step := track.size.x / total
		for i in total:
			track.draw_rect(Rect2(i * step, 0, step * 0.67, 4), GOLD if i < completed else Color("dda05d42")))
	b.add_child(track)

static func _fit(font: Font, text: String, px: int, width: float) -> int:
	while px > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px

static func _label(parent: Control, text: String, rect: Rect2, font: Font, px: int, color: Color) -> Label:
	var l := Label.new()
	l.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", _fit(font, text, px, rect.size.x))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", INK)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = rect.position
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	# Assign the final size after the label inherits the menu theme. Before
	# entering the tree its cached minimum can still use the default font.
	l.size = rect.size
	return l

func _button(id: String, title: String, action: Callable, rect: Rect2, font: Font, px: int, color: Color, inset := 0, bottom := 0) -> Button:
	var b := UIStyle.button(title, action)
	b.name = "Home" + id
	b.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = inset
	empty.content_margin_bottom = bottom
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", _fit(font, title, px, rect.size.x - inset - 2))
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", Color("ffda8e"))
	b.add_theme_color_override("font_focus_color", Color("ffda8e"))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 1)
	b.position = rect.position
	b.size = rect.size
	b.focus_entered.connect(_select.bind(b))
	b.mouse_entered.connect(_select.bind(b))
	b.mouse_exited.connect(_restore_selection)
	b.focus_exited.connect(_restore_selection)
	_column.add_child(b)
	return b

func _footer(links: Array, stack: Array[Button]) -> void:
	var font := UIStyle.body("medium")
	var captions := PackedStringArray()
	for link in links:
		captions.append(Loc.t(link[1]))
	var px := _fit(font, "".join(captions), 23, WIDTH - 24 * links.size())
	var widths: Array[int] = []
	var spare := WIDTH
	for caption in captions:
		var width := maxi(58, ceili(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 4)
		widths.append(width)
		spare -= width
	var x := float(LEFT)
	var first := stack.size()
	for i in links.size():
		var rect := Rect2(roundf(x), 675, widths[i], 48)
		stack.append(_button(links[i][0], captions[i], links[i][2], rect, font, px, PALE))
		x += widths[i] + float(spare) / (links.size() - 1)
	for i in stack.size():
		var b := stack[i]
		b.focus_next = b.get_path_to(stack[(i + 1) % stack.size()])
		b.focus_previous = b.get_path_to(stack[i - 1])
		b.focus_neighbor_top = b.get_path_to(stack[first - 1]) if i >= first else b.focus_previous
		b.focus_neighbor_bottom = b.get_path_to(stack[0]) if i >= first else b.focus_next

func _purse(player: String, purse: String) -> void:
	var amount_face := UIStyle.body("medium")
	var amount_width := minf(234, ceilf(amount_face.get_string_size(purse, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x) + 6)
	var face := UIStyle.body("bold")
	var name_width := ceilf(face.get_string_size(player, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x) + 4
	var stacked := name_width * 0.75 > 468 - amount_width
	var name_rect := Rect2(LEFT, 819, 486, 34) if stacked else Rect2(LEFT, 826, minf(468 - amount_width, name_width), 42)
	var money_rect := Rect2(LEFT, 854, 486, 34) if stacked else Rect2(name_rect.end.x + 18, 826, amount_width, 42)
	_label(_column, player, name_rect, face, 24, IVORY).name = "ProfileName"
	_label(_column, purse, money_rect, amount_face, 22, GOLD).name = "ProfilePurse"
