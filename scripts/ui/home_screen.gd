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
const Standard = preload("res://scripts/ui/arena_standard.gd")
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

func _draw_standard() -> void:
	for i in 12:
		_column.draw_rect(Rect2(39 - i * 2, 0, 544 + i * 4, 750 + i * 2), Color(0.04, 0.015, 0.008, 0.036))
	_column.draw_texture(Standard.cloth(), Vector2(36, 0))
	# A small woven laurel over the raised lettering.
	Standard.laurel(_column, Vector2i(315, 76))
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
