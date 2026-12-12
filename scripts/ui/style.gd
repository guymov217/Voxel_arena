class_name UIStyle
## The look of the menus: an imperial one. Inscribed Roman capitals (Cinzel) on dark stone
## plates framed in gold, a warm humanist sans (Alegreya Sans) for everything read, crimson for
## the one thing to press, laurel and gold rules for ornament. Every screen takes its controls
## from theme(), so the forge, the smith, the training ground and the options all match the
## title screen.

const BG := Color(0.08, 0.06, 0.045, 0.94)
const PANEL := Color(0.075, 0.058, 0.045, 0.9)
const STONE := Color("221c18")
const BRONZE := Color(0.79, 0.64, 0.35)
const BRONZE_DARK := Color(0.45, 0.32, 0.16)
const TEXT := Color("f8ecd3")
const MUTED := Color("cdbda5")
const RED := Color("912a1b")
const GOLD := Color("ebbf79")
const GOLD_LIGHT := Color("ffe1a5")
const INK := Color(0.14, 0.08, 0.025)

static var _theme: Theme
static var _cinzel: FontFile
static var _cinzel_read := false
static var _body := {}
static var _hooked := false

## A font of art/fonts: as the editor imported it, or (in a checkout it has not imported, where
## the engine has no loader for a .ttf: an error at every call, user, a lot of errors in the
## debugger) read from the file itself. Nothing: the file is not there.
static func _font(path: String) -> FontFile:
	if Arena.imported(path):
		return load(path) as FontFile
	if FileAccess.file_exists(path):
		var f := FontFile.new()
		if f.load_dynamic_font(path) == OK:
			Arena._as_it_is(path)
			return f
	return null

## The Roman capitals: Cinzel at weight `weight`, spaced out like an inscription. (Its small
## letters are small capitals, so "The forge" reads as an inscription too.)
static func serif(spacing := 2, weight := 700) -> Font:
	if not _cinzel_read:
		_cinzel_read = true
		_cinzel = _font("res://art/fonts/Cinzel.ttf")
	var v := FontVariation.new()
	if _cinzel:
		v.base_font = _cinzel
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	else:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Times New Roman", "Liberation Serif", "Serif"])
		sf.font_weight = weight
		v.base_font = sf
	v.spacing_glyph = spacing
	return v

## The face for reading: Alegreya Sans ("regular", "medium" or "bold").
static func body(cut := "regular") -> Font:
	if not _body.has(cut):
		var f := _font("res://art/fonts/AlegreyaSans-%s.ttf" % cut.capitalize())
		_body[cut] = f if f else ThemeDB.fallback_font
	return _body[cut]

static func _plate(bg: Color, border: Color, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(3)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = 22; s.content_margin_right = 22; s.content_margin_top = 12; s.content_margin_bottom = 12
	return s

## A plate for the theme's buttons: stone in a thin bronze frame, a little heavier along the
## top (light catching the edge of a carved slab).
static func _slab(bg: Color, border: Color, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.border_width_top = bw
	s.set_corner_radius_all(2)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = 16; s.content_margin_right = 16; s.content_margin_top = 9; s.content_margin_bottom = 9
	return s

## Little drawn pictures for the theme: a check box (empty and ticked), a slider's grabber (a
## gold diamond) and the arrow of a drop-down.
static func _icon(kind: String, px := 18) -> ImageTexture:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(px - 1) * 0.5
	for y in px:
		for x in px:
			var dx := x - c
			var dy := y - c
			match kind:
				"box", "ticked":
					if absf(dx) > c - 2.0 or absf(dy) > c - 2.0:
						img.set_pixel(x, y, GOLD if kind == "ticked" else BRONZE_DARK.lightened(0.2))
					else:
						img.set_pixel(x, y, Color(0.06, 0.045, 0.035))
					if kind == "ticked" and absf(dx) + absf(dy) < c - 3.5:
						img.set_pixel(x, y, GOLD_LIGHT)
				"diamond", "diamond_hi":
					var d := absf(dx) + absf(dy)
					if d < c:
						img.set_pixel(x, y, (GOLD_LIGHT if kind == "diamond_hi" else GOLD) if d < c - 1.5 else INK)
				"arrow":
					# A small chevron pointing down.
					if dy > -3.0 and dy < 3.0 and absf(absf(dx) - (3.0 - dy)) < 1.2:
						img.set_pixel(x, y, GOLD)
	return ImageTexture.create_from_image(img)

## Vector marks are rasterized on demand, once for each requested size.
const GLYPHS := {
	"arrow": "M4 12h16m-7-7 7 7-7 7",
	"chev": "m9 5 7 7-7 7",
	"check": "M4 12l5 5L21 5",
	"hero": "M5 17 4 9 Q4 2 13 3L20 6 18 12 20 14 16 14 16 20 12 17 10 13 10 22 5 19Z M10 13 12 9H18 M5 7 1 5Q10-2 19 2L21 5 19 7",
	"arena": "M2 21V7L22 3V21ZM2 11l20-3M2 15l20-2M6 7v3m5-5v5m6-6v5M6 21v-3a2 2 0 0 1 4 0v3m4 0v-4a2 2 0 0 1 4 0v4",
	"training": "M21 12a9 9 0 1 1-9-9M17 12a5 5 0 1 1-5-5M12 12 22 2M17 7V4l3-3v3h3l-3 3Z",
	"forge": "M2 7H22L19 11 15 12 14 15 17 19H6L9 15 8 12 4 11ZM7 7V5H22V7 M6 21H18",
	"people": "M12 22v-4a5 5 0 0 0-10 0v4M22 22v-4a5 5 0 0 0-8-4M10 7A3 3 0 1 1 4 7A3 3 0 1 1 10 7ZM19 7A3 3 0 1 1 13 7A3 3 0 1 1 19 7Z",
	"shield": "M12 2 3 5 4 14Q5 18 12 22Q19 18 20 14L21 5Z M12 6V18M7 10H17",
	"coin": "M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12ZM9 6V18Q21 12 9 6Z M7 11H12M7 14H12",
	"settings": "M3 5h18M3 12h18M3 19h18M8 2v6M16 9v6M10 16v6",
	"book": "M12 6Q9 3 2 4V19Q9 18 12 21Q15 18 22 19V4Q15 3 12 6V21",
	"exit": "M12 5V2H3V22H12V19M7 12H22M17 7L22 12 17 17",
	"pin": "M14 3 21 10 18 10 14 15 13 20 4 11 9 10 14 6Z M9 15 2 22",
	"undo": "M3 5V11H9M3 11Q5 3 13 4A8 8 0 1 1 6 17",
	"redo": "M21 5V11H15M21 11Q19 3 11 4A8 8 0 1 0 18 17",
	"save": "M5 3H19V22L12 17 5 22Z",
	"gladius": "M12 1 15 5 14 16 12 18 10 16 9 5Z M6 17H18M12 17V22 M10 22H14",
	"falx": "M5 22Q21 14 17 2Q23 12 8 21M6 16 11 22",
	"trident": "M12 1V23M6 3V10Q12 17 18 10V3M4 5L6 2 8 5M16 5L18 2 20 5",
	"mace": "M12 22V12M12 12 7 10 6 6 9 2H15L18 6 17 10ZM10 3V11M14 3V11M10 22H14",
	"axe": "M7 22 13 3M10 4 16 6 21 5 18 14 14 10 9 8Z",
	"back": "M20 12H4m7-7-7 7 7 7",
	"bag": "M4 7H20L21 21H3ZM8 8V6a4 4 0 0 1 8 0V8M8 14H16",
	"audio": "M2 9H6L11 4V20L6 15H2ZM15 8Q19 12 15 16M18 5Q25 12 18 19",
	"eye": "M2 12Q12-3 22 12Q12 27 2 12ZM15 12A3 3 0 1 1 9 12A3 3 0 1 1 15 12Z",
	"keys": "M2 5H22V19H2ZM6 9H7M10 9H11M14 9H15M18 9H19M6 12H7M10 12H11M14 12H15M18 12H19M8 15H16",
	"trophy": "M6 3H18V8Q18 15 12 16Q6 15 6 8ZM6 6H2Q2 12 7 12M18 6H22Q22 12 17 12M12 16V21M7 21H17",
	"heart": "M12 21L3 12C-2 5 7 0 12 7C17 0 26 5 21 12ZM4 12H9L11 10 13 14 15 12H20",
	# Navigation and rooms
	"door": "M4 21V4H17V20M4 4L13 2V22L4 20M9 12H10M16 20H21",
	"invite": "M13 21V19C13 12 2 12 2 19V21M12 7A4 4 0 1 1 4 7A4 4 0 1 1 12 7M15 11H22M18.5 7.5V14.5",
	"globe": "M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M2 12H22M12 2C6 7 6 17 12 22C18 17 18 7 12 2",
	"lock": "M5 10H19V21H5ZM8 10V7A4 4 0 0 1 16 7V10M12 14V17",
	"filter": "M2 4H22L14 13V19L10 21V13Z",
	"refresh": "M21 4V10H15M3 20V14H9M21 10C19 1 7 0 4 9M3 14C5 23 17 24 20 15",
	"copy": "M9 8H21V21H9ZM5 16H3V2H15V4",
	"chat": "M3 4H21V17H10L5 21V17H3ZM7 9H17M7 12H14",
	"network": "M9 2H15V8H9ZM2 16H8V22H2ZM16 16H22V22H16ZM12 8V12M5 16V12H19V16",
	"star": "M12 2L15 8.6 22 9.4 17 14.5 18.3 21.5 12 18 5.7 21.5 7 14.5 2 9.4 9 8.6Z",
	"crown": "M2 6L7.5 11 12 3 16.5 11 22 6 19 17H5ZM6 21H18M12 11V13",
	"mic": "M9 5A3 3 0 0 1 15 5V11A3 3 0 0 1 9 11ZM5 10V11A7 7 0 0 0 19 11V10M12 18V22M9 22H15",
	"mute": "M2 10H6L11 5V19L6 14H2ZM16 9L22 15M16 15L22 9",
	"steam": "M6 19H19A3 3 0 0 0 20 13Q22 6 15 7Q10 -1 5 8C0 8 1 17 6 16H10M10 12L13 15 10 18",
	"link": "M10 6L13 3A5.7 5.7 0 0 1 21 11L18 14M14 18L11 21A5.7 5.7 0 0 1 3 13L6 10M8 16L16 8",
	"clock": "M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M12 6V12L16 15",
	"server": "M3 3H21V10H3ZM3 14H21V21H3ZM6 6.5H7M6 17.5H7M13 6.5H17M13 17.5H17",
	"search": "M18 10A8 8 0 1 1 2 10A8 8 0 1 1 18 10M16 16L22 22",
	"reconnect": "M5 6Q12 0 19 6M2 9Q12 1 22 9M7 13Q12 9 17 13M15 17A4 4 0 1 0 15 21M12 17H16V14",
	"host": "M4 21V3M4 4L11 2 18 5 22 4V15L18 16 11 13 4 15M1 21H8M12 7V11M10 9H14",
	"play": "M6 3L21 12 6 21Z",
	"team": "M2 6L8 4 14 6V13L8 19 2 13ZM12 3L16 2 22 4V13L16 19 13 16M8 8V14M5 11H11",
	# Options and input
	"gamepad": "M6 6H18Q21 6 22 17Q22 22 17 17L15 15H9L7 17Q2 22 2 17Q3 6 6 6ZM5 11H10M7.5 8.5V13.5M15 11H15.5M18 9H18.5",
	"display": "M2 4H22V17H2ZM12 17V21M7 21H17",
	"pause": "M5 4H10V20H5ZM14 4H19V20H14Z",
	"warning": "M12 2L23 21H1ZM12 9V14M12 17V17.5",
	"music": "M9 17V5L21 2V14M9 17C9 13 2 14 2 18S9 22 9 17M21 14C21 10 14 11 14 15S21 19 21 14M9 8L21 5",
	"captions": "M2 5H22V19H2ZM10 10C5 6 5 18 10 14M18 10C13 6 13 18 18 14",
	"brightness": "M17 12A5 5 0 1 1 7 12A5 5 0 1 1 17 12M12 2V4M12 20V22M2 12H4M20 12H22M5 5L6 6M18 18L19 19M5 19L6 18M18 6L19 5",
	"speed": "M3 18A10 10 0 1 1 21 18H3ZM5 12L7 13M9 7L10 9M12 15L17 8M18 13L20 12",
	"sliders": "M5 2V8M5 12V22M2 8H8V12H2ZM12 2V14M12 18V22M9 14H15V18H9ZM19 2V5M19 9V22M16 5H22V9H16Z",
	"camera": "M2 7H7L9 4H15L17 7H22V20H2ZM16 13A4 4 0 1 1 8 13A4 4 0 1 1 16 13",
	"move": "M2 12H22M12 2V22M5 9L2 12 5 15M19 9L22 12 19 15M9 5L12 2 15 5M9 19L12 22 15 19",
	"language": "M2 6H14M8 3V6M12 6Q10 15 3 18M5 9Q6 13 11 15M12 21L17 9 22 21M14 17H20",
	"sound": "M2 10V14M6 6V18M10 2V22M14 7V17M18 5V19M22 11V13",
	"flash": "M14 2L4 14H11L9 22 21 9H13Z",
	# Workshop, trade, inventory
	"rename": "M3 16L16 3Q18 1 20 3Q23 6 21 8L8 21 2 22ZM14 5L19 10M13 21H22",
	"trash": "M3 6H21M9 6V3H15V6M5 6L7 22H17L19 6M10 10V18M14 10V18",
	"compare": "M12 2V22M8 5H3V19H8M16 5H21V19H16M7 10L5 12 7 14M17 10L19 12 17 14",
	"info": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12M11 11H12V17M10 17H14M12 7V7.5",
	"mirror": "M9 4L2 19H9ZM15 4L22 19H15ZM12 2V5M12 9V12M12 16V22",
	"rotate": "M5 10L2 14 6 17M2 14Q3 5 18 9Q27 13 16 17M12 4V20",
	"repair": "M7 3L10 7 7 10 3 7Q1 14 9 14L17 22 22 17 14 9Q14 1 7 3ZM17 17L18 18",
	"fire": "M10 2Q12 8 6 11L5 7Q-2 19 11 22Q8 17 14 13L15 21Q26 16 17 6L16 10Q16 4 10 2Z",
	"cart": "M2 3H5L8 16H19L22 7H6M11 20A1.5 1.5 0 1 1 8 20A1.5 1.5 0 1 1 11 20M20 20A1.5 1.5 0 1 1 17 20A1.5 1.5 0 1 1 20 20",
	"medicine": "M7 3H17V7H7ZM9 7L5 11V21H19V11L15 7M9 15H15M12 12V18",
	"gem": "M2 9L7 4H17L22 9 12 21ZM2 9H22M7 4L9 9 12 21 15 9 17 4M9 9L12 4 15 9",
	"scales": "M12 2V21M4 6H20M7 21H17M5 6L1 15Q5 20 9 15L5 6M19 6L15 15Q19 20 23 15L19 6M1 15H9M15 15H23",
	"cube": "M12 2L22 7V17L12 22 2 17V7ZM2 7L12 12 22 7M12 12V22",
	# Campaign and presentation
	"gate": "M3 21V5H7V8H10V5H14V8H17V5H21V21M8 21V16A4 4 0 0 1 16 16V21M3 11H21M2 21H8M16 21H22",
	"boss": "M7 7L2 3Q1 10 6 12L8 19 12 22 16 19 18 12Q23 10 22 3L17 7Q12 3 7 7ZM9 12L11 14M15 12L13 14M11 18H13",
	"laurel": "M15 22C6 18 3 12 6 4M9 22C18 18 21 12 18 4M6 7L8 3M18 7L16 3M6 12L2 9M18 12L22 9M7 15L8 10M17 15L16 10M8 17L3 16M16 17L21 16",
	"skull": "M8 21V17Q3 16 3 10C3 -1 21 -1 21 10Q21 16 16 17V21ZM10 11A1.6 1.6 0 1 0 7 11A1.6 1.6 0 1 0 10 11M17 11A1.6 1.6 0 1 0 14 11A1.6 1.6 0 1 0 17 11M12 18V21",
	"swap": "M2 7H21L17 3M21 7L17 11M22 17H3L7 13M3 17L7 21",
	"wound": "M3 14L14 3Q21 2 21 10L10 21Q3 22 3 14ZM7 10L14 17M10 7L17 14M6 15H6.5M9 18H9.5M15 6H15.5M18 9H18.5",
	"scroll": "M5 3H18Q22 3 22 8H18M18 4V18Q18 21 15 21H5Q2 21 2 17H14Q14 21 16 21M5 17V3M9 8H14M9 12H13",
	"vote": "M9 11L4 7 10 1 17 8 14 11M6 11H18M4 9L2 14V21H22V14L20 9M2 14H22",
	# Training grounds and loadouts
	"temple": "M2 8L12 2 22 8ZM4 11H20M6 11V18M12 11V18M18 11V18M4 18H20M2 21H22",
	"hippodrome": "M8 3H16A6 6 0 0 1 22 9V15A6 6 0 0 1 16 21H8A6 6 0 0 1 2 15V9A6 6 0 0 1 8 3M8 8H16V16H8ZM12 3V8",
	"twilight_forest": "M12 2L6 10H9L3 18H21L15 10H18ZM12 18V22",
	"marsh": "M2 18Q5 16 8 18T14 18T20 18M2 22Q5 20 8 22T14 22T20 22M9 16V6M8 6V2H10V6ZM15 16V9M14 9V5H16V9ZM6 15L3 10M18 14L21 11",
	"lava_cave": "M1 20L9 7H15L23 20ZM7 20L13 15 10 12 13 8M11 4L10 2M15 4L17 2M6 6L4 5",
	"frozen_lake": "M12 2V22M3 7L21 17M3 17L21 7M9 4L12 7 15 4M9 20L12 17 15 20M4 11L7 9V5M17 19V15L20 13M4 13L7 15V19M17 5V9L20 11",
	"dragon_lair": "M5 14L2 10 9 9 7 4 15 8 21 3 18 11 22 18 16 15 12 21 10 16H4ZM9 12H12M5 19L2 21",
	"dummy": "M9 3H15V8H9ZM12 8V21M4 11H20M7 11L8 17H16L17 11M8 21H16",
	"easy": "M3 18V12H7V18ZM11 18H21",
	"medium": "M3 18V12H7V18ZM10 18V8H14V18ZM18 18H21",
	"hard": "M3 18V12H7V18ZM10 18V8H14V18ZM17 18V4H21V18Z",
	"extreme": "M2 18L7 10 10 14 16 4 22 18ZM14 8L17 11 19 10",
	"armour": "M3 5L8 2Q12 9 16 2L21 5 18 11 19 20 12 22 5 20 6 11ZM6 11L12 13 18 11M12 13V21",
	"library": "M3 4H7V20H3ZM9 2H13V20H9ZM15 6L19 5 22 19 18 20ZM3 8H7M9 16H13",
	"right_hand": "M8 13V4Q8 1 11 3V10 2Q14 1 14 4V10 4Q17 3 17 6V11 7Q20 6 20 9V15L17 22H9L3 13Q3 10 6 11Z",
	"left_hand": "M16 13V4Q16 1 13 3V10 2Q10 1 10 4V10 4Q7 3 7 6V11 7Q4 6 4 9V15L7 22H15L21 13Q21 10 18 11Z",
	"empty": "M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M5 5L19 19",
	"walking": "M10 6A2 2 0 1 1 14 6A2 2 0 1 1 10 6M4 12L8 8 12 9 17 13 21 12M12 9L10 15 15 17 17 22M10 15L7 19H2",
	"stamina": "M11 5V13L7 18Q1 21 2 13Q4 6 8 7V13M13 5V13L17 18Q23 21 22 13Q20 6 16 7V13",
	# Character editor
	"face": "M5 4Q12 0 19 4L18 16 14 21H10L6 16ZM8 9H10M14 9H16M10 16Q12 18 14 16",
	"hair": "M4 15L2 8 5 9 6 4 10 6 14 2 15 5 22 3 20 10 18 15V10L13 8 9 12 7 10ZM5 18L9 21H15L19 18",
	"beard": "M3 7L5 12 9 10 12 11 15 10 19 12 21 7 20 15 16 20 12 22 8 20 4 15ZM9 15H15M6 4L8 5M18 4L16 5",
	"nose": "M11 3Q9 10 6 14Q5 18 9 17Q12 20 15 17Q19 18 18 14L16 10M10 21H15",
	"mouth": "M2 12L9 8 12 10 15 8 22 12Q13 23 2 12ZM4 12Q11 15 20 12",
	"scar": "M6 21L12 12 9 10 18 2M5 15L11 19M10 5L16 10",
	"palette": "M12 2C-2 2 -1 22 11 22Q14 22 13 18Q12 15 16 15C26 16 23 2 12 2ZM6 11H7M9 7H10M14 6H15M18 10H19",
	"cape": "M8 3H16L21 20Q16 17 12 21Q9 22 3 20ZM8 6H16M11 9L9 16",
	"hat": "M3 15L6 5 12 7 18 5 21 15Q12 19 3 15ZM1 15Q12 23 23 15M6 12Q12 14 18 12",
	"dice": "M2 6L18 2 22 18 6 22ZM7 9H8M12 12H12.5M16 15H17M14 7H15M9 17H10",
	"hair_colour": "M3 11Q9 3 17 2L13 7Q18 5 21 6L15 13 10 12 3 18ZM15 15L12 20Q16 25 19 20Z",
	"eye_colour": "M2 12Q12 0 22 12Q12 24 2 12M12 7V17A5 5 0 1 0 12 7",
	"name": "M4 20L9 3 14 20M6 14H12M17 4H22M19.5 4V20M17 20H22",
	"campaign": "M4 22V3M4 4Q9 0 14 4Q18 7 22 4L20 9 22 14Q18 17 14 14Q9 10 4 14M2 22H7",
	"checkpoint": "M3 21H21M6 21V7L12 2 18 7V21M9 11H15M9 15H14",
	"hourglass": "M5 3H19M5 21H19M7 3V7L12 12 17 7V3M7 21V17L12 12 17 17V21M9 18H15",
}
static var _glyphs := {}

static func glyph(kind: String, px := 24) -> Texture2D:
	if not GLYPHS.has(kind):
		return null
	var key := "%s_%d" % [kind, px]
	if not _glyphs.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#edc384" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"/></svg>' % GLYPHS[kind]
		var image := Image.new()
		if image.load_svg_from_string(svg, float(px) / 24.0) != OK:
			return null
		_glyphs[key] = ImageTexture.create_from_image(image)
	return _glyphs[key]

## An overlay shouldn't contribute a minimum size, take the focus or intercept a click.
static func gradient(parent: Control, colors: Array, offsets: Array, vertical := false) -> TextureRect:
	var stops := Gradient.new()
	stops.offsets = PackedFloat32Array(offsets)
	stops.colors = PackedColorArray(colors)
	var tex := GradientTexture2D.new()
	tex.gradient = stops
	tex.width = 2 if vertical else 256
	tex.height = 256 if vertical else 2
	tex.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
	var layer := TextureRect.new()
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.texture = tex
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(layer)
	return layer

## Secondary actions and tabs share the same footprint in every state.
static func quiet(b: Button) -> Button:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var st := StyleBoxFlat.new()
		st.bg_color = Color(GOLD, 0.13 if active else (0.07 if state == "hover" else 0.0))
		st.border_width_bottom = 2 if active else 1
		st.border_color = GOLD if active else Color(BRONZE, 0.42 if state == "hover" else 0.0)
		st.content_margin_left = 12
		st.content_margin_right = 12
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		b.add_theme_stylebox_override(state, st)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", GOLD_LIGHT)
	b.add_theme_constant_override("h_separation", 10)
	return b

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = body("regular")
	t.default_font_size = 18
	# Buttons: carved stone slabs, Roman capitals; a toggled one (a chosen tab, a picked base)
	# is gilded.
	var btn := _slab(Color(STONE, 0.94), Color("71583a"))
	var hov := _slab(Color(0.19, 0.14, 0.09, 0.97), GOLD)
	var prs := _slab(Color("50371f"), GOLD, 2)
	var dis := _slab(Color(0.09, 0.075, 0.06, 0.85), Color(0.25, 0.2, 0.14))
	var foc := StyleBoxFlat.new()
	foc.draw_center = false
	foc.border_color = Color("fff2c7")
	foc.set_border_width_all(2)
	foc.set_corner_radius_all(2)
	foc.set_expand_margin_all(2)
	var none := StyleBoxEmpty.new()
	for kind in ["Button", "OptionButton", "MenuButton", "CheckBox", "CheckButton"]:
		var plated: bool = kind == "Button" or kind == "OptionButton" or kind == "MenuButton"
		t.set_stylebox("normal", kind, btn if plated else none)
		t.set_stylebox("hover", kind, hov if plated else none)
		t.set_stylebox("pressed", kind, prs if plated else none)
		t.set_stylebox("hover_pressed", kind, prs if plated else none)
		t.set_stylebox("disabled", kind, dis if plated else none)
		t.set_stylebox("focus", kind, foc)
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_hover_color", kind, Color(1, 0.96, 0.86))
		t.set_color("font_pressed_color", kind, GOLD_LIGHT)
		t.set_color("font_hover_pressed_color", kind, GOLD_LIGHT)
		t.set_color("font_focus_color", kind, Color(1, 0.96, 0.86))
		t.set_color("font_disabled_color", kind, Color(MUTED, 0.45))
		t.set_color("font_outline_color", kind, Color(0, 0, 0, 0.55))
	t.set_font("font", "Button", serif(1, 700))
	t.set_font_size("font_size", "Button", 16)
	t.set_constant("outline_size", "Button", 2)
	# Drop-downs and check boxes carry values to read: the reading face.
	t.set_font("font", "OptionButton", body("medium"))
	t.set_font_size("font_size", "OptionButton", 17)
	t.set_icon("arrow", "OptionButton", _icon("arrow", 14))
	t.set_constant("arrow_margin", "OptionButton", 10)
	for kind in ["CheckBox", "CheckButton"]:
		t.set_font("font", kind, body("medium"))
		t.set_font_size("font_size", kind, 17)
		t.set_constant("h_separation", kind, 10)
	t.set_icon("unchecked", "CheckBox", _icon("box"))
	t.set_icon("checked", "CheckBox", _icon("ticked"))
	var cb_hover := StyleBoxFlat.new()
	cb_hover.bg_color = Color(GOLD, 0.08)
	cb_hover.set_corner_radius_all(2)
	t.set_stylebox("hover", "CheckBox", cb_hover)
	t.set_stylebox("hover_pressed", "CheckBox", cb_hover)
	# The pop-up list of a drop-down, and tooltips: dark, framed in bronze.
	var pop := StyleBoxFlat.new()
	pop.bg_color = Color(0.07, 0.054, 0.04, 0.98)
	pop.border_color = BRONZE_DARK
	pop.set_border_width_all(1)
	pop.border_width_top = 2
	pop.set_corner_radius_all(2)
	pop.content_margin_left = 8; pop.content_margin_right = 8; pop.content_margin_top = 6; pop.content_margin_bottom = 6
	t.set_stylebox("panel", "PopupMenu", pop)
	var pop_hover := StyleBoxFlat.new()
	pop_hover.bg_color = Color(GOLD, 0.18)
	t.set_stylebox("hover", "PopupMenu", pop_hover)
	t.set_font("font", "PopupMenu", body("medium"))
	t.set_font_size("font_size", "PopupMenu", 17)
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", GOLD_LIGHT)
	t.set_icon("radio_checked", "PopupMenu", _icon("diamond", 12))
	t.set_icon("checked", "PopupMenu", _icon("diamond", 12))
	t.set_stylebox("panel", "TooltipPanel", pop)
	t.set_font("font", "TooltipLabel", body("regular"))
	t.set_font_size("font_size", "TooltipLabel", 16)
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_color("font_color", "Label", TEXT)
	# Sliders: a sunk groove, gold where it is filled, a gold diamond to drag.
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.04, 0.03, 0.02, 0.9)
	groove.border_color = Color(0.32, 0.23, 0.12)
	groove.set_border_width_all(1)
	groove.set_corner_radius_all(2)
	groove.content_margin_top = 3; groove.content_margin_bottom = 3
	var fill := groove.duplicate()
	fill.bg_color = Color(0.62, 0.47, 0.22)
	fill.border_color = GOLD
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _icon("diamond", 20))
	t.set_icon("grabber_highlight", "HSlider", _icon("diamond_hi", 22))
	# Panels: a dark slab, a gold rule along the top.
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL
	panel.border_color = BRONZE_DARK
	panel.set_border_width_all(1)
	panel.border_width_top = 3
	panel.set_corner_radius_all(4)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 14
	panel.content_margin_left = 28; panel.content_margin_right = 28; panel.content_margin_top = 22; panel.content_margin_bottom = 22
	t.set_stylebox("panel", "PanelContainer", panel)
	var edit := StyleBoxFlat.new()
	edit.bg_color = Color(0.05, 0.04, 0.03, 0.95)
	edit.border_color = Color(0.4, 0.29, 0.15)
	edit.set_border_width_all(1)
	edit.set_corner_radius_all(2)
	edit.content_margin_left = 10; edit.content_margin_right = 10; edit.content_margin_top = 7; edit.content_margin_bottom = 7
	var edit_focus := edit.duplicate()
	edit_focus.border_color = GOLD
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", edit_focus)
	t.set_font("font", "LineEdit", body("medium"))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.6))
	t.set_color("caret_color", "LineEdit", GOLD_LIGHT)
	t.set_color("selection_color", "LineEdit", Color(GOLD, 0.35))
	# Scroll bars: a thin gold bar in a dark groove.
	for sb in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0, 0, 0, 0.3)
		track.set_corner_radius_all(3)
		track.content_margin_left = 3; track.content_margin_right = 3; track.content_margin_top = 3; track.content_margin_bottom = 3
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color(0.55, 0.42, 0.22, 0.9)
		bar.set_corner_radius_all(3)
		var bar_hi := bar.duplicate()
		bar_hi.bg_color = GOLD
		t.set_stylebox("scroll", sb, track)
		t.set_stylebox("grabber", sb, bar)
		t.set_stylebox("grabber_highlight", sb, bar_hi)
		t.set_stylebox("grabber_pressed", sb, bar_hi)
	var sep := StyleBoxLine.new()
	sep.color = Color(BRONZE_DARK, 0.7)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	var vsep := StyleBoxLine.new()
	vsep.color = Color(BRONZE_DARK, 0.7)
	vsep.thickness = 1
	vsep.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep)
	_theme = t
	return t

## A screen's heading: Roman capitals in gold over a gold rule with a diamond.
static func title(text: String, size := 44) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", serif(1, 700))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(1, int(size / 18)))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.custom_minimum_size.y = size * 1.3 + 12.0
	var rule := Ornament.new("rule", Vector2(minf(320.0, size * 7.0), 12))
	rule.anchor_top = 1.0
	rule.anchor_bottom = 1.0
	rule.offset_top = -12.0
	rule.offset_bottom = 0.0
	rule.offset_right = rule.custom_minimum_size.x
	rule.color = Color(GOLD, 0.85)
	l.add_child(rule)
	return l

## A label. One set in capitals in bronze is a section's heading ("THE ENEMY", "1 · PICK A
## BASE"): it is cut in the inscription face, spaced out, in gold.
## A gap that takes what height is left in a card, so the buttons below it sit along one line
## in every card of a row, whatever is written above them.
static func push_down(box: Container) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)

static func label(text: String, size := 16, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if color == BRONZE and text == text.to_upper() and text.strip_edges() != "":
		l.add_theme_font_override("font", serif(3, 700))
		l.add_theme_color_override("font_color", GOLD)
		l.add_theme_font_size_override("font_size", size + 1)
	return l

## A clock at the screen's bottom edge, in the middle, on a dark pill so it reads over a forge, a smith and the sand alike. A label that keeps to one line however little room it
## is given: `label` wraps at the control's width, which a label anchored to a point has none of until its text is set (the contest's clock at the top, in the middle, stood a
## letter to a line, over the forge's own buttons). Hidden until it has something to say.
static func clock_pill(size := 28) -> Label:
	var l := label("", size, GOLD_LIGHT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.036, 0.028, 0.88)
	s.border_color = BRONZE_DARK
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	l.add_theme_stylebox_override("normal", s)
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.offset_top = -20
	l.offset_bottom = -20
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	return l

static func button(text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	if primary:
		# The one to press: crimson, framed in gold.
		var s := _slab(RED, GOLD, 2)
		s.border_width_bottom = 3
		s.border_color = Color("eabc79")
		s.set_corner_radius_all(6)
		s.shadow_size = 5
		s.content_margin_left = 18; s.content_margin_right = 18; s.content_margin_top = 11; s.content_margin_bottom = 11
		b.add_theme_stylebox_override("normal", s)
		var h := s.duplicate()
		h.bg_color = Color("b33e25")
		h.border_color = GOLD_LIGHT
		b.add_theme_stylebox_override("hover", h)
		var p := s.duplicate()
		p.bg_color = RED.darkened(0.2)
		b.add_theme_stylebox_override("pressed", p)
		b.add_theme_color_override("font_color", Color(1, 0.94, 0.82))
	return b

## The title screen's buttons: dark stone plates framed in gold; the first one is gilded and
## marked with a diamond, the others get the diamond while the mouse is on them.
static func menu_button(text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	var cap := Loc.t(text).to_upper()   # (in the player's language first: a capitalized line has no translation)
	b.text = ("◆   " + cap) if primary else cap
	b.pressed.connect(cb)
	b.custom_minimum_size = Vector2(420, 56)
	b.add_theme_font_override("font", serif(3, 700))
	b.add_theme_font_size_override("font_size", 22)
	var normal := _plate(Color(0.42, 0.29, 0.11, 0.95) if primary else Color(0.075, 0.062, 0.05, 0.9), GOLD if primary else Color(0.55, 0.42, 0.22), 2)
	var hover := _plate(Color(0.52, 0.37, 0.14, 0.97) if primary else Color(0.16, 0.12, 0.08, 0.94), Color(1.0, 0.84, 0.5), 2)
	var press := _plate(Color(0.3, 0.2, 0.08, 0.97), GOLD, 2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", press)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78) if primary else Color(0.93, 0.86, 0.72))
	b.add_theme_color_override("font_hover_color", Color(1, 0.96, 0.85))
	b.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02))
	b.add_theme_constant_override("outline_size", 3)
	if not primary:
		b.mouse_entered.connect(func(): b.text = "◆   " + cap)
		b.mouse_exited.connect(func(): b.text = cap)
	return b

## The title screen's lesser entries: no plate, Roman capitals set left like a line cut in a
## list; under the mouse a band of gold light runs in from a gilded edge on the left, and a
## diamond marks it. `size` small (16) for the foot of the list (Settings, Quit).
static func menu_entry(text: String, cb: Callable, size := 22) -> Button:
	var b := Button.new()
	var cap := Loc.t(text).to_upper()
	b.text = cap
	b.pressed.connect(cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 30 + size)
	b.add_theme_font_override("font", serif(3, 700))
	b.add_theme_font_size_override("font_size", size)
	var rest := StyleBoxEmpty.new()
	rest.content_margin_left = 26
	rest.content_margin_right = 18
	var band := StyleBoxTexture.new()
	band.texture = _band()
	band.content_margin_left = 26
	band.content_margin_right = 18
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, rest)
	for st in ["hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, band)
	b.add_theme_color_override("font_color", Color(0.9, 0.84, 0.72) if size >= 20 else MUTED)
	b.add_theme_color_override("font_hover_color", GOLD_LIGHT)
	b.add_theme_color_override("font_focus_color", GOLD_LIGHT)
	b.add_theme_color_override("font_pressed_color", Color(1, 0.95, 0.8))
	b.add_theme_color_override("font_outline_color", Color(0.06, 0.035, 0.015))
	b.add_theme_constant_override("outline_size", 4)
	b.mouse_entered.connect(func(): b.text = "◆  " + cap)
	b.mouse_exited.connect(func(): b.text = cap)
	return b

static var _band_tex: GradientTexture2D
## A gilded edge on the left and gold light fading out to the right.
static func _band() -> GradientTexture2D:
	if _band_tex:
		return _band_tex
	var g := Gradient.new()
	g.set_color(0, Color(GOLD_LIGHT, 1.0))
	g.add_point(0.008, Color(GOLD_LIGHT, 1.0))
	g.add_point(0.011, Color(GOLD, 0.34))
	g.add_point(0.45, Color(GOLD, 0.12))
	g.set_color(g.get_point_count() - 1, Color(GOLD, 0.0))
	_band_tex = GradientTexture2D.new()
	_band_tex.gradient = g
	_band_tex.width = 512
	_band_tex.height = 2
	return _band_tex

## The great button of the title screen: a gilded plate, the thing to do in big capitals and,
## under it, where it leads in small ("Bout 5 · Legionary").
static func hero_button(text: String, sub: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = Loc.t(text).to_upper()
	b.pressed.connect(cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(440, 84)
	b.add_theme_font_override("font", serif(3, 700))
	b.add_theme_font_size_override("font_size", 26)
	var mk := func(bg: Color, edge: Color) -> StyleBoxFlat:
		var s := _plate(bg, edge, 2)
		s.border_width_left = 6
		s.content_margin_left = 30
		s.content_margin_top = 8
		s.content_margin_bottom = 26
		s.set_corner_radius_all(2)
		return s
	b.add_theme_stylebox_override("normal", mk.call(Color(0.42, 0.27, 0.09, 0.96), GOLD))
	b.add_theme_stylebox_override("hover", mk.call(Color(0.54, 0.36, 0.12, 0.98), GOLD_LIGHT))
	b.add_theme_stylebox_override("focus", mk.call(Color(0.54, 0.36, 0.12, 0.98), GOLD_LIGHT))
	b.add_theme_stylebox_override("pressed", mk.call(Color(0.3, 0.19, 0.07, 0.98), GOLD))
	b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8))
	b.add_theme_color_override("font_hover_color", Color(1, 0.98, 0.9))
	b.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02))
	b.add_theme_constant_override("outline_size", 4)
	if sub != "":
		var l := Label.new()
		l.text = Loc.t(sub).to_upper()
		l.add_theme_font_override("font", serif(3, 700))
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.6, 0.85))
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		l.offset_left = 31
		l.offset_top = -30
		l.offset_bottom = -10
		l.offset_right = 420
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	return b

## A frame laid over a panel: a gold hairline inset from its edge, a bracket at each corner with
## a diamond in it. Drawing only (Ornament "frame"); added as the panel's last child, ignored by
## its layout.
static func frame_over(p: Control, pad := Vector2(28, 22)) -> void:
	var f := Ornament.new("frame", Vector2.ZERO)
	f.pad = pad
	f.name = "Frame"
	p.add_child(f)

## Every button anywhere in the game lifts a little under the mouse and ticks when pressed.
## Hooked once, on the tree: buttons made later are caught as they are added.
static func hook(tree: SceneTree) -> void:
	if _hooked:
		return
	_hooked = true
	tree.node_added.connect(_on_node_added)

static func _on_node_added(n: Node) -> void:
	if not (n is BaseButton) or n.has_meta("ui_hooked"):
		return
	var b: BaseButton = n
	b.set_meta("ui_hooked", true)
	b.mouse_entered.connect(func(): _lift(b, 1.015))
	b.mouse_exited.connect(func(): _lift(b, 1.0))
	b.pressed.connect(func():
		Sfx.ui("tick")
		_lift(b, 0.97, 0.06))

static func _lift(b: BaseButton, to: float, back_after := 0.0) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree() or b.disabled:
		return
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE * to, 0.12 if back_after <= 0.0 else back_after)
	if back_after > 0.0:
		tw.tween_property(b, "scale", Vector2.ONE * (1.015 if b.is_hovered() else 1.0), 0.1)
