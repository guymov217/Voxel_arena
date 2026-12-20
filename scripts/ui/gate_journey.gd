extends Control
## A single coordinate space for the map, markers and gallery. Portraits
## keep their own render resolutions even in a small or ultrawide window.
const Standard := preload("res://scripts/ui/arena_standard.gd")
const Route := preload("res://scripts/ui/campaign_route.gd")
const PAPER := "res://art/courts/journey.png"
const LANDMARKS := "res://art/courts/landmarks.png"
const COURTS := ["colosseum", "twilight_forest", "marsh", "temple", "ruined_temple",
	"lava_cave", "frozen_lake", "hippodrome", "dragon_lair"]
const CANVAS := Vector2(1600, 900)
const INK := Color("412713")
const WINE := Color("882015")
const IVORY := Color("fff1d0")
const HONEY := Color("ffce79")

var gate
var route := Route.new()
var landmark: AtlasTexture
var court: Label
var vote_bar: ColorRect
var selected := -1

static func _put(parent: Control, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

static func fit_text(label: Label, text: String, px: int, width: float) -> void:
	var face := label.get_theme_font("font")
	if face is FontVariation and (face as FontVariation).spacing_glyph > 0:
		var spacing := (face as FontVariation).spacing_glyph
		while spacing > 0 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			spacing -= 1
			face = UIStyle.serif(spacing,700)
		label.add_theme_font_override("font", face)
	while px > (9 if label.name == "GateVotes" else 12) and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.text = text

static func inscription(parent: Control, text: String, rect: Rect2, px: int, color: Color, spacing := 1) -> Label:
	var label := UIStyle.label("", px, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UIStyle.serif(spacing, 700) if spacing >= 0 else UIStyle.body("medium"))
	_put(parent, label, rect)
	fit_text(label, text, px, rect.size.x - 2)
	return label

static func _picture(parent: Control, tex: Texture2D, rect: Rect2) -> TextureRect:
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.texture = tex
	_put(parent, pic, rect)
	return pic

func _button(text: String, rect: Rect2, cb: Callable, primary := false) -> Button:
	var b := UIStyle.button(text, cb)
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", UIStyle.serif(1, 800) if primary else UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 25 if primary else 21)
	for state in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		if primary:
			s.bg_color = Color("edbd6c") if state == "normal" else (Color("ffe2a0") if state == "hover" else Color("c1914d"))
			s.border_color = Color("ffe4a6")
			s.set_border_width_all(2)
			s.border_width_bottom = 4
			s.shadow_size = 6
			s.shadow_color = Color(0,0,0,0.44)
			s.shadow_offset = Vector2(0,3)
			s.set_corner_radius_all(2)
		else:
			s.bg_color = Color.TRANSPARENT if state == "normal" else Color("3e100b80")
		b.add_theme_stylebox_override(state, s)
		var prop: String = "font_color" if state == "normal" else "font_" + state + "_color"
		b.add_theme_color_override(prop, INK if primary else (IVORY if state == "normal" else HONEY))
	_put(self, b, rect)
	return b

# Keep the campaign stage fixed while the player browses different bouts.
static func _stage_banner(map: Control, stage: int, total: int) -> void:
	var ribbon := Control.new()
	ribbon.mouse_filter = MOUSE_FILTER_IGNORE
	_put(map, ribbon, Rect2(876, 35, 300, 50))
	ribbon.draw.connect(func():
		ribbon.draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0), Vector2(300, 0), Vector2(284, 25),
			Vector2(300, 50), Vector2(0, 50), Vector2(16, 25)
		]), WINE)
		for y in [4, 44]:
			ribbon.draw_rect(Rect2(12, y, 276, 2), HONEY))
	var text := (Loc.t("Stage %d") % stage) + " / %d" % total
	inscription(map, text, Rect2(902, 35, 248, 50), 32, IVORY).name = "GateProgress"

func configure(owner_gate: Control) -> void:
	gate = owner_gate
	name = "GateSheet"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = CANVAS
	var end := Edition.DEMO_STAGES if Edition.demo() else Ladder.BOUTS.size()
	var stage: int = clampi(gate.stage, 1, end)
	var map := Control.new()
	map.mouse_filter = MOUSE_FILTER_IGNORE
	_put(self, map, Rect2(0,0,1600,900))
	_picture(map, Arena.load_texture(PAPER), Rect2(0,0,1600,900))
	_stage_banner(map, stage, end)
	route.configure(stage, end)
	# The standard can flank the heading on the upper bends.
	var title_area := Rect2(785,86,482,56)
	var banner := route.banner_rect().grow(4)
	if title_area.intersects(banner):
		var inset := title_area.intersection(banner).size.x
		title_area = title_area.grow_individual(-inset, 0, -inset, 0)
	court = inscription(map, "", title_area, 41,INK)
	court.name = "GateHeading"
	landmark = AtlasTexture.new()
	landmark.atlas = Arena.load_texture(LANDMARKS)
	_picture(map, landmark, Rect2(850,75,352,334)).name = "Landmark"
	_put(map, route, Rect2(Vector2.ZERO, CANVAS))
	var length := 676 if gate.extras.is_empty() else 740
	var shadow := _picture(self, Standard.cloth(), Rect2(38,-4,448,length+4))
	shadow.modulate = Color(0,0,0,0.38)
	_put(self, Standard.new(), Rect2(27,-4,448,length))
	inscription(self, Loc.t("Campaign"), Rect2(63,43,376,68), 49,IVORY)
	var mode := Loc.t(CampaignRun.MODES[gate.run_mode].name)
	inscription(self, mode, Rect2(62,115,378,43), 24,HONEY,-1).name = "GateMode"
	var trim := Control.new()
	trim.mouse_filter = MOUSE_FILTER_IGNORE
	_put(self, trim, Rect2(0, 0, 470, length))
	trim.draw.connect(func():
		Standard.laurel(trim, Vector2i(248, 45))
		trim.draw_line(Vector2(94,179),Vector2(408,179),Color("cd904a"),2))
	var back := _button(Loc.t("◀  Back to the yard  (Esc)").trim_prefix("◀").strip_edges(), Rect2(62,516,378,52), gate.close)
	back.name = "GateBack"
	for x in gate.extras:
		if x is Array and x.size() == 2 and x[1] is Callable:
			var extra := _button(String(x[0]), Rect2(65,571,372,46), x[1])
			extra.add_theme_font_size_override("font_size", 17)
	if gate.party:
		_party_bar()

# The arrows flank the choices they cycle, even when two fights share a court.
func navigation(first: Control, last: Control) -> void:
	if first == last:
		return
	for d in [-1, 1]:
		var x: float = first.position.x - 48 if d < 0 else last.get_rect().end.x + 6
		var arrow := _button("‹" if d < 0 else "›", Rect2(x,675,42,68), func(): gate._focus(posmod(gate.at + d, gate.offers.size())))
		arrow.add_theme_font_size_override("font_size", 36)
		arrow.name = "PreviousOffer" if d < 0 else "NextOffer"
		for state in ["normal", "hover", "pressed"]:
			var style := arrow.get_theme_stylebox(state) as StyleBoxFlat
			style.bg_color = Color("351f14dd") if state == "normal" else WINE
			style.set_corner_radius_all(4)

func _party_bar() -> void:
	vote_bar = ColorRect.new()
	vote_bar.color = Color("341f15ed")
	vote_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_put(self, vote_bar, Rect2(520,506,1012,41))
	gate.votes_row = inscription(vote_bar, "", Rect2(12,0,988,41), 17,HONEY,-1)
	gate.votes_row.name = "GateVotes"
	show_votes("")

func show_votes(status: String) -> void:
	# A room limit blocks starting the match. It takes precedence over
	# the waiting list, while votes remain visible on their own cards.
	var message := String(gate.lead_block) if not gate.lead_block.is_empty() else status
	vote_bar.visible = not message.is_empty()
	fit_text(gate.votes_row, message, 17, 984)

func action(i: int) -> Button:
	var b := _button("", Rect2(75,432,352,65), func(): gate._press(i), true)
	b.name = "GateAction%d" % i
	if not gate.party or gate.host:
		var key := inscription(b, "Enter", Rect2(274, 17, 63, 31), 15, INK, 0)
		key.name = "GateEnter"
		key.draw.connect(func():
			key.draw_rect(Rect2(0,0,63,31), Color("804622"), false, 1.2))
	return b

func choose(i: int, arena: String) -> void:
	if selected == i:
		return
	selected = i
	var index := maxi(0, COURTS.find(arena))
	landmark.region = Rect2(400*(index%3),380*(index/3),400,380)
	# For the same boss in different arenas the decision is *where* to
	# fight. Name that opponent once and put the locations on the cards.
	var heading := String(gate.cards[i].roster) if gate.shared_boss else Loc.t(ArenaMap.name_of(arena))
	court.add_theme_font_override("font", UIStyle.serif(1, 700))
	fit_text(court, heading, 41, court.size.x - 6)

func fit(room: Vector2) -> void:
	var factor := minf(room.x / CANVAS.x, room.y / CANVAS.y)
	scale = Vector2.ONE * factor
	position = ((room-CANVAS*factor)*0.5).round()
