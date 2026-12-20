extends RefCounted
## Ornament for the settings sheet. The switches are native CheckBoxes and
## the selectors are OptionButtons, so the art never owns input or focus.

const GOLD := Color("f2bd70")
const IVORY := Color("fff2d8")
static var _switches := {}

static func switch_texture(on: bool) -> Texture2D:
	if _switches.has(on):
		return _switches[on]
	var img := Image.create(59, 26, false, Image.FORMAT_RGBA8)
	img.fill(Color("86582e") if on else Color("514337"))
	img.fill_rect(Rect2i(2, 2, 55, 22), Color("513015") if on else Color("231e1a"))
	if on:
		img.fill_rect(Rect2i(6, 11, 20, 4), Color("cd8844"))
	var x := 32 if on else 3
	var top := Color("ffdb8b") if on else Color("c4b199")
	var bottom := Color("aa6b30") if on else Color("745f48")
	for i in 7:
		img.fill_rect(Rect2i(x, 2 + i * 3, 24, 3), top.lerp(bottom, i / 7.0))
	img.fill_rect(Rect2i(x, 2, 24, 2), Color("fff1c9") if on else Color("dfcdb3"))
	img.fill_rect(Rect2i(x, 23, 24, 2), bottom.darkened(0.2))
	_switches[on] = ImageTexture.create_from_image(img)
	return _switches[on]

static func fit(label: Control, text: String, width: float, px: int, minimum := 14) -> void:
	var font := label.get_theme_font("font")
	while px > minimum and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size", px)

static func wreath(cloth: Control) -> void:
	var cx := roundi(cloth.size.x * 0.5)
	var cy := roundi(cloth.size.y * 0.108)
	for side in [-1, 1]:
		for i in 7:
			var x: int = cx + side * (i + 1) * 5
			var y := cy - int(pow(i * 0.53, 2))
			cloth.draw_rect(Rect2(x, y, 4, 3), Color("b86c33"))
			cloth.draw_rect(Rect2(x + side * 2, y - 2, 3, 3), GOLD)
			if i % 2:
				cloth.draw_rect(Rect2(x - side, y - 5, 4, 5), Color("e3a956"))
				cloth.draw_rect(Rect2(x - side * 3, y - 8, 3, 4), GOLD)
				cloth.draw_rect(Rect2(x + side * 5, y + 2, 5, 4), Color("d69040"))
				cloth.draw_rect(Rect2(x + side * 7, y + 1, 5, 3), GOLD)
	cloth.draw_rect(Rect2(cx - 2, cy - 13, 7, 7), GOLD)
	cloth.draw_rect(Rect2(cx - cloth.size.x * 0.34, roundi(cloth.size.y * 0.265), cloth.size.x * 0.68, 1), Color("e9ad637a"))

static func tab_marker(button: Button) -> void:
	if not button.button_pressed:
		return
	for i in 4:
		button.draw_rect(Rect2(9 + i * 4, roundi(button.size.y / 2) - 10 + i * 3, 4, 21 - 6 * i), GOLD)

static func feedback_marker(b: Button, inset: int) -> void:
	b.draw_rect(Rect2(inset, 1, b.size.x - 2 * inset, 1), Color("c98a464f"))
	var direction := -1 if b.button_pressed else 1
	var center := Vector2(b.size.x - 2 * inset - 9, roundi(b.size.y * 0.5))
	for i in 4:
		for side in [-1, 1]:
			b.draw_rect(Rect2(center + Vector2(side * (9 - i * 3) - 2, (i * 3 - 5) * direction), Vector2(4, 3)), GOLD)

static func key_caption(b: Button, key: String, compact: bool) -> void:
	var cap := UIStyle.label(key, 14 if compact else 17, Color("e5ca9e"))
	cap.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cap.add_theme_font_override("font", UIStyle.body("bold"))
	cap.autowrap_mode = TextServer.AUTOWRAP_OFF
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_stylebox_override("normal", StationKit.plate(Color("aa8454"), 1, 0, 1, Color("251b13a8")))
	cap.size = Vector2(46 if key == "ESC" else 65, 27 if compact else 31)
	b.add_child(cap)
	cap.set_anchors_preset(Control.PRESET_CENTER_LEFT, true)
	cap.offset_top = -0.5 * cap.size.y
	cap.offset_bottom = -cap.offset_top

static var _glow: GradientTexture2D

static func highlight(frame: PanelContainer, inset: int) -> void:
	if not _glow:
		var stops := Gradient.new()
		stops.offsets = PackedFloat32Array([0.0, 0.06, 0.84, 1.0])
		stops.colors = PackedColorArray([Color("cb7a2900"), Color("cb7a2930"), Color("cb7a291d"), Color("cb7a2900")])
		_glow = GradientTexture2D.new()
		_glow.gradient = stops
		_glow.width = 256
		_glow.height = 2
	frame.draw_texture_rect(_glow, Rect2(Vector2.ZERO, frame.size), false)
	frame.draw_rect(Rect2(inset, 10, 3, frame.size.y - 20), GOLD)
