extends Button
## A selectable reward standard, a family banner, or one node in the coach's
## collection. The same cached cloth as the arena menu backs every banner.
const Textile = preload("res://scripts/ui/arena_standard.gd")
enum Kind { REWARD, FAMILY, NODE }
const BRASS := Color("a16c3e")
const GOLD := Color("ffc971")
const SPRIG := [
	[3,2,5,5], [7,5,5,6], [11,9,11,6], [17,4,4,8], [21,12,5,7],
	[25,15,10,4], [31,9,4,12], [32,17,10,5], [1,10,5,4], [6,12,4,2],
	[12,18,10,3], [25,22,9,3],
]

var kind: Kind
var acquired := false
var equipped := false
var body := Control.new()

func _init(type: Kind) -> void:
	kind = type
	set_meta("ui_hooked", true)
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	toggle_mode = true
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(body)
	body.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	pressed.connect(func(): Sfx.ui("tick"))
	toggled.connect(_refresh.unbind(1))
	mouse_entered.connect(_refresh)
	mouse_exited.connect(_refresh)
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)

func _refresh() -> void:
	body.position.y = _offset()
	queue_redraw()

func _offset() -> int:
	return 7 if kind == Kind.REWARD and (button_pressed or is_hovered()) else 0

static func gem(canvas: Control, p: Vector2, r: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		p + Vector2.UP * r, p + Vector2.RIGHT * r, p + Vector2.DOWN * r, p + Vector2.LEFT * r]), color)

func _draw() -> void:
	var bright := not disabled and (is_hovered() or has_focus())
	if kind == Kind.NODE:
		var center := Vector2(28, size.y / 2)
		if button_pressed or bright:
			draw_rect(Rect2(0, 0, size.x, size.y - 3), Color("9e5a2c38" if button_pressed else "a7703621"))
			draw_line(Vector2(51, size.y - 4), Vector2(size.x - 12, size.y - 4), Color("c18a4a"), 2)
		draw_line(center + Vector2.LEFT * 40, center, BRASS, 2)
		gem(self, center, 17, Color("1b100a"))
		if equipped:
			gem(self, center, 16, Color("d3a167"))
			gem(self, center, 15, Color("3f2311"))
		gem(self, center, 12, GOLD if equipped or bright else BRASS)
		gem(self, center, 9, Color("a88150" if acquired else "311e11"))
		if equipped:
			gem(self, center, 8, GOLD)
	else:
		var rect := Rect2(0, _offset(), size.x, size.y)
		var cloth := Textile.cloth()
		draw_texture_rect(cloth, Rect2(rect.position + Vector2(1, 5), size), false, Color("0803019f"))
		if kind == Kind.FAMILY and button_pressed:
			# Gold cloth distinguishes a saved preference from a hover or a
			# keyboard focus ring. Retain the common weave and stepped hem.
			var hem := size.y - 9
			draw_rect(Rect2(0, 0, size.x, hem), Color("ffda89" if bright else "f9cb70"))
			draw_texture_rect(cloth, rect, false, Color(1.85, 4.75, 2.45, 0.47))
			draw_rect(Rect2(0, 0, size.x, 3), Color("ffe8aa"))
			draw_rect(Rect2(0, hem - 3, size.x, 3), GOLD)
		else:
			var tint := Color(1.25, 1.29, 1.22) if button_pressed else Color(0.70, 0.87, 1.00)
			draw_texture_rect(cloth, rect, false, tint * (1.14 if bright else 1.0))
			var edge := Color("f0b465" if button_pressed or bright else "996539")
			draw_rect(Rect2(rect.position, Vector2(size.x, 3)), edge)
		if kind == Kind.REWARD:
			var mid := rect.position + Vector2(size.x / 2, 148)
			for direction in [Vector2.RIGHT, Vector2.LEFT]:
				draw_line(mid + direction * 13, mid + direction * 106, Color("dbac5d99"))
			gem(self, mid, 6.5, Color("eab068"))
			var sprig := rect.position + Vector2(size.x / 2 - 46, 381)
			for leaf in SPRIG:
				draw_rect(Rect2(sprig + Vector2(leaf[0],leaf[1]), Vector2(leaf[2],leaf[3])), GOLD)
				draw_rect(Rect2(sprig + Vector2(92-leaf[0]-leaf[2],leaf[1]), Vector2(leaf[2],leaf[3])), GOLD)
			draw_rect(Rect2(sprig + Vector2(43,9), Vector2(6,6)), GOLD)
	if has_focus() and StationKit.keys_on:
		draw_rect(Rect2(Vector2.ZERO, size).grow(3), UIStyle.GOLD_LIGHT, false, 2)
