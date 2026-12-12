extends Button
## A selectable banner, with the native button's input, focus and accessible state.
## The cloth and trim stay the size of its contents as translated text wraps.

const HUES := {
	"guard": Color("365f8e"), "duelist": Color("266161"),
	"berserker": Color("883522"), "hunter": Color("496534"),
	"bronze": Color("8a5334"), "silver": Color("59677a"), "gold": Color("90722d"),
}
const CLOTH := Color("17130f")
const EDGE := Color("ffda91")
var cloth := GradientTexture2D.new()
var compact: bool
var body := VBoxContainer.new()
var _inset := MarginContainer.new()

func _init(tone: String, small: bool) -> void:
	compact = small
	focus_mode = FOCUS_ALL
	toggle_mode = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	size_flags_horizontal = SIZE_EXPAND_FILL
	# Avoid an animated zoom that would clip the border at the edge of a scroll view.
	set_meta("ui_hooked", true)
	pressed.connect(func(): Sfx.ui("tick"))
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var g := Gradient.new()
	g.colors = PackedColorArray([HUES[tone], CLOTH])
	cloth.gradient = g
	cloth.fill = GradientTexture2D.FILL_RADIAL
	cloth.fill_from = Vector2(0.5, 0)
	cloth.fill_to = Vector2(0.5, 0.68)
	cloth.width = 256
	cloth.height = 256
	add_child(_inset)
	_inset.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_inset.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_inset.add_theme_constant_override("margin_left", 13 if small else 25)
	_inset.add_theme_constant_override("margin_right", 13 if small else 25)
	_inset.add_theme_constant_override("margin_top", 13 if small else 22)
	_inset.add_theme_constant_override("margin_bottom", 24 if small else 39)
	body.add_theme_constant_override("separation", 3 if small else 11)
	_inset.add_child(body)
	_inset.minimum_size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	custom_minimum_size.y = maxf(279 if compact else 433, _inset.get_combined_minimum_size().y)

func _draw() -> void:
	var lit := is_hovered() or (has_focus() and StationKit.keys_on)
	var selected := button_pressed
	var shine := not disabled and (lit or selected)
	var w := size.x
	var h := size.y
	var tail := 17.0 if compact else 25.0
	var edge := EDGE if shine else Color("84643e")
	var inset := 2.0
	var hem := PackedVector2Array([Vector2(inset, inset), Vector2(w - inset, inset),
		Vector2(w - inset, h - tail), Vector2(w * 0.5, h - inset), Vector2(inset, h - tail), Vector2(inset, inset)])
	var ink := Color(1.21, 1.19, 1.16) if shine else Color.WHITE
	draw_texture_rect(cloth, Rect2(inset, inset, w - 2 * inset, h - tail - inset), false, ink)
	draw_colored_polygon(PackedVector2Array([hem[2], hem[3], hem[4]]), CLOTH * ink)
	# Fine vertical threads at the head of each standard.
	for x in range(5, int(w) - 4, 3):
		draw_line(Vector2(x, 4), Vector2(x, h * 0.48), Color(0.08, 0.02, 0.01, 0.085))
	draw_polyline(hem, edge, 3.0 if selected else (2.0 if lit else 1.0), true)
	var trim := PackedVector2Array([Vector2(10, 22), Vector2(10, 10), Vector2(w - 10, 10), Vector2(w - 10, 22)])
	draw_polyline(trim, EDGE if lit else Color("a78353"), 2 if lit else 1, true)
	var dot := Vector2(w - 29, 29) if compact else Vector2(w - 41, 41)
	var r := 11.0 if compact else 15.5
	draw_circle(dot, r, Color(0.09, 0.06, 0.04, 0.55))
	draw_circle(dot, r, Color("dfc891"), false, 2, true)
	if selected:
		draw_circle(dot, r * 0.51, EDGE, true, -1, true)
	if disabled:
		draw_line(dot - Vector2.ONE * r * 0.7, dot + Vector2.ONE * r * 0.7, edge, 2, true)
