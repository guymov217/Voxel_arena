extends Control
## The title menu floats over the live arena. Buttons keep their native input,
## focus and accessibility, even where the plate has a second line of text.

const PLATE_SIZE := Vector2(516, 96)
const ENTRY_HEIGHT := 60
const IVORY := Color("#fff2d7")
static var _crest: Texture2D
static var _plate: Texture2D
var _column := Control.new()
var _profile := Control.new()

func build(title: String, subtitle: String, start: Callable, actions: Array, links: Array, player: String, purse: String) -> void:
	name = "HomeScreen"
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_EXPAND_FILL
	_column.size = Vector2(592, 764 + maxi(0, actions.size() - 5) * ENTRY_HEIGHT)
	add_child(_column)
	_brand()
	var campaign := _campaign(title, subtitle, start)
	campaign.position = Vector2(31, 258)
	_column.add_child(campaign)
	var y := 372
	var stack: Array[Button] = [campaign]
	for action in actions:
		var b := _entry(action)
		b.position = Vector2(31, y)
		stack.append(b)
		_column.add_child(b)
		y += ENTRY_HEIGHT
	var rule := ColorRect.new()
	rule.color = Color(UIStyle.GOLD, 0.40)
	rule.position = Vector2(36, y + 23)
	rule.size = Vector2(500, 1)
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	_column.add_child(rule)
	_footer(links, y + 39, stack)
	_profile.size = Vector2(530, 90)
	_profile.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_profile)
	_purse(player, purse)
	resized.connect(_arrange)
	_arrange()

func _arrange() -> void:
	# Keep the menu and the purse on opposite sides on ultrawide screens.
	# Reserve extra height when optional admin or circus actions are visible.
	var k := minf(1.1, minf(size.x / 1500.0, size.y / (_column.size.y + 136.0)))
	if k <= 0.0:
		return
	_column.scale = Vector2.ONE * k
	_column.position = Vector2(size.x * 0.0475, (size.y - _column.size.y * k) * 0.39).round()
	_profile.scale = _column.scale
	_profile.position = (size - _profile.size * k - Vector2(size.x * 0.05, 56 * k)).round()

static func _fit(font: Font, text: String, px: int, width: float) -> int:
	while px > 13 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px

static func _label(parent: Control, text: String, rect: Rect2, font: Font, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", _fit(font, text, px, rect.size.x))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.065, 0.03, 0.02, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 3)
	l.position = rect.position
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = rect.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func _svg(source: String) -> Texture2D:
	var image := Image.new()
	if image.load_svg_from_string(source, 2.0) != OK:
		return null
	return ImageTexture.create_from_image(image)

static func _picture(parent: Control, texture: Texture2D, rect: Rect2) -> void:
	var pic := TextureRect.new()
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.texture = texture
	pic.position = rect.position
	pic.size = rect.size
	parent.add_child(pic)

func _brand() -> void:
	if not _crest:
		var branch := '<path d="M53 73Q4 58 16 13" fill="none" stroke="#bc8c4b" stroke-width="2"/>'
		for i in 7:
			branch += '<path transform="rotate(%d 55 36)" d="M17 35Q5 27 7 15Q17 22 17 35M18 33Q17 20 27 14Q27 24 18 33"/>' % (-54 + i * 14)
		_crest = _svg('<svg xmlns="http://www.w3.org/2000/svg" width="110" height="78" viewBox="0 0 110 78" fill="#e5b765">%s<g transform="translate(110 0) scale(-1 1)">%s</g><path d="M55 3 62 16 58 48H52L48 16Z M43 47H67L70 52H40ZM52 51H58V63H52Z M55 61 60 66 55 71 50 66Z"/></svg>' % [branch, branch])
	_picture(_column, _crest, Rect2(241, 0, 110, 78))
	var logo := _label(_column, "WRECKSMITH", Rect2(0, 69, 592, 97), UIStyle.serif(-2, 800), 76, Color("#f6cf8a"))
	logo.add_theme_constant_override("shadow_outline_size", 6)
	_label(_column, "FORGE · FIGHT · FALL", Rect2(121, 169, 350, 31), UIStyle.serif(6, 600), 17, Color("#ebcc94"))
	for side in [0, 1]:
		var fade := Color("#c18741")
		var stops := [Color(fade, 0.0), fade]
		if side: stops.reverse()
		var line := UIStyle.gradient(_column, stops, [0.0, 1.0])
		line.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
		line.position = Vector2(469 if side else 31, 186)
		line.size = Vector2(92, 1)
	if Edition.demo():
		_label(_column, Loc.t("DEMO"), Rect2(0, 204, 592, 35), UIStyle.serif(3), 17, UIStyle.GOLD)

func _campaign(title: String, sub: String, action: Callable) -> Button:
	if not _plate:
		_plate = _svg('''<svg xmlns="http://www.w3.org/2000/svg" width="516" height="96" viewBox="0 0 516 96">
		<defs>
		<linearGradient id="metal" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#dfa035"/><stop offset=".42" stop-color="#ffe1a0"/><stop offset=".88" stop-color="#b57638"/><stop offset="1" stop-color="#fbc46f"/></linearGradient>
		<linearGradient id="paint" x1="0" y1="0" x2=".08" y2="1"><stop stop-color="#aa3721"/><stop offset=".42" stop-color="#902718"/><stop offset="1" stop-color="#6a1710"/></linearGradient>
		</defs>
		<path d="M9 0H507L516 9V87L507 96H9L0 87V9Z" fill="url(#metal)"/>
		<path d="M10 2H506L514 10V86L506 94H10L2 86V10Z" fill="url(#paint)"/>
		<path d="M4 11L11 4H505L512 11" stroke="#bd5236" stroke-width="2" fill="none"/>
		<path d="M4 85L11 92H505L512 85" stroke="#54100b" stroke-width="3" fill="none"/></svg>''')
	var b := UIStyle.button(title, action)
	b.name = "HomeCampaign"
	b.set_meta("start", true)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = PLATE_SIZE
	b.size = PLATE_SIZE
	var face := UIStyle.serif(0, 700)
	b.add_theme_font_override("font", face)
	b.add_theme_font_size_override("font_size", _fit(face, title, 25, 367))
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_outline_color", Color("#602010"))
	b.add_theme_constant_override("outline_size", 2)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := StyleBoxTexture.new()
		box.texture = _plate
		box.content_margin_left = 84
		box.content_margin_right = 62
		box.content_margin_top = 0
		box.content_margin_bottom = 29
		if state != "normal":
			box.modulate_color = Color(1.22, 1.22, 1.22) if state == "hover" else Color(0.82, 0.82, 0.82)
		b.add_theme_stylebox_override(state, box)
	_picture(b, UIStyle.glyph("campaign", 82), Rect2(23, 27, 41, 41))
	_picture(b, UIStyle.glyph("chev", 52), Rect2(466, 35, 26, 26))
	var caption := _label(b, sub, Rect2(84, 49, 372, 30), UIStyle.body(), 20, Color("#f6d4b1"), HORIZONTAL_ALIGNMENT_LEFT)
	caption.name = "CampaignStatus"
	var completed := int(Save.get_value("stage", 1)) - 1
	var total: int = Data.campaign.get("stages", []).size()
	if completed > 0 and total > 0:
		var line := ColorRect.new()
		line.name = "CampaignProgress"
		line.color = Color("ffe18e")
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.position = Vector2(84, 83)
		line.size = Vector2(368.0 * clampf(float(completed) / total, 0.0, 1.0), 3)
		b.add_child(line)
	b.accessibility_description = sub
	return b

func _entry(action: Array) -> Button:
	var b := UIStyle.button(Loc.t(action[1]), action[3])
	b.name = "Home" + action[0]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = UIStyle.glyph(action[2], 32)
	b.custom_minimum_size = Vector2(520, ENTRY_HEIGHT)
	b.size = b.custom_minimum_size
	var face := UIStyle.serif(1, 600)
	b.add_theme_font_override("font", face)
	b.add_theme_font_size_override("font_size", _fit(face, b.text, 26, 412))
	b.add_theme_constant_override("h_separation", 27)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_outline_color", Color("#24160d"))
	b.add_theme_constant_override("outline_size", 3)
	var rest := StyleBoxEmpty.new()
	rest.content_margin_left = 27
	var band := StyleBoxTexture.new()
	band.texture = UIStyle._band()
	band.content_margin_left = 31
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, rest if state == "normal" else band)
	return b

func _footer(links: Array, y: int, stack: Array[Button]) -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(36, y)
	row.add_theme_constant_override("separation", 7)
	_column.add_child(row)
	var font := UIStyle.body("medium")
	var captions := ""
	for link in links:
		captions += Loc.t(link[1])
	var px := _fit(font, captions, 22, 500 - 64 * links.size())
	for link in links:
		var b := UIStyle.quiet(UIStyle.button(Loc.t(link[1]), link[3]))
		b.name = "Home" + link[0]
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", px)
		b.icon = UIStyle.glyph(link[2], 23)
		row.add_child(b)
		stack.append(b)
	# Follow the list vertically and move across the three utility actions.
	var first := stack.size() - links.size()
	for i in stack.size():
		var b := stack[i]
		b.focus_next = b.get_path_to(stack[(i + 1) % stack.size()])
		b.focus_previous = b.get_path_to(stack[i - 1])
		b.focus_neighbor_top = b.get_path_to(stack[first - 1]) if i >= first else b.focus_previous
		b.focus_neighbor_bottom = b.get_path_to(stack[0]) if i >= first else b.focus_next

func _purse(player: String, purse: String) -> void:
	var who := _label(_profile, player, Rect2(0, 0, 530, 54), UIStyle.serif(1), 35, Color("#fff0cb"), HORIZONTAL_ALIGNMENT_RIGHT)
	who.name = "ProfileName"
	var font := UIStyle.body("medium")
	var amount := _label(_profile, purse, Rect2(42, 57, 488, 35), font, 24, Color("#f5d395"), HORIZONTAL_ALIGNMENT_RIGHT)
	amount.name = "ProfilePurse"
	var width := font.get_string_size(purse, HORIZONTAL_ALIGNMENT_LEFT, -1, amount.get_theme_font_size("font_size")).x
	_picture(_profile, UIStyle.glyph("coin", 56), Rect2(489 - width, 61, 28, 28))
