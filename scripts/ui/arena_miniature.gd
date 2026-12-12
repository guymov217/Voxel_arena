extends Control
## A top-down view of the selected court in the gate's portrait.

const Layout := preload("res://scripts/game/evolution_arenas.gd")
const SIZE := Vector2(116, 72)
const FRAME := Color("#a58a58")
const INK := Color("#181715")
const COVER := Color("#222927")
const STONE := Color("#c1b69a")
const WARNING := Color("#ffbe66")

var _map: String
var _limit: Vector2
var _zoom: float
var _cover: Array
var _ground: Color

func _init(id: String) -> void:
	_map = id
	var spec: Dictionary = Layout.MAPS[id]
	_limit = spec.half
	_zoom = minf((SIZE.x - 16.0) / (2.0 * _limit.x), (SIZE.y - 12.0) / (2.0 * _limit.y))
	_cover = Layout.preview_cover(id)
	_ground = spec.ground.lerp(Color("#b8ac8c"), 0.38)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE

func _draw() -> void:
	var frame := Rect2(Vector2.ZERO, SIZE)
	draw_style_box(_backplate(), frame)
	var court := _rect(Rect2(-_limit, 2.0 * _limit))
	draw_rect(court, _ground)
	match _map:
		"marsh":
			for zone in Layout.water_zones():
				draw_rect(_rect(zone), Color("#42646c"))
			for s in [-1.0, 1.0]:
				draw_rect(_rect(Rect2(-14.5, s * Layout.DRY_Z - 1.2, 29.0, 2.4)), Color("#bcaa83"))
		"frozen_lake":
			for strip in Layout.ICE_STRIPS:
				draw_rect(_rect(strip), Color("#527b91"))
				draw_line(_point(strip.position + Vector2(0, 0.15)), _point(Vector2(strip.end.x, strip.position.y + 0.15)), Color("#baf1ff"), 1.0, true)
		"lava_cave":
			for vent: Vector2 in Layout.LAVA_VENTS:
				var center := _point(vent)
				draw_circle(center, Layout.VENT_RADIUS * _zoom, Color("#af4c2c"), true, -1, true)
				draw_arc(center, Layout.VENT_RADIUS * _zoom, 0.0, TAU, 16, WARNING, 1.0, true)
		"ruined_temple":
			for arch: Vector3 in Layout.TEMPLE_ARCHES:
				draw_line(_point(Vector2(Layout.TEMPLE_PIER_X[0], arch.z)), _point(Vector2(Layout.TEMPLE_PIER_X[1], arch.z)), STONE, 1.0, true)
		"dragon_lair":
			draw_arc(_point(Vector2.ZERO), Layout.LANDING_RADIUS * _zoom, 0.0, TAU, 32, Color("#d8bd8b"), 1.0, true)
	for prop: Dictionary in _cover:
		var rect := _rect(prop.box)
		if rect.size.x < 3.0:
			rect = rect.grow((3.0 - rect.size.x) * 0.5)
		draw_rect(rect, COVER)
		draw_rect(rect, WARNING if prop.breakable else STONE, false, 1.0)
	draw_rect(court, FRAME, false, 1.0)
	for side in [-1.0, 1.0]:
		var gate := _point(Vector2(side * _limit.x, 0.0))
		draw_line(gate - Vector2(0, 3), gate + Vector2(0, 3), Color("#ead5a2"), 2.0, true)

func _point(p: Vector2) -> Vector2:
	return SIZE * 0.5 + p * _zoom

func _rect(world: Rect2) -> Rect2:
	return Rect2(_point(world.position), world.size * _zoom)

static func _backplate() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(INK, 0.95)
	style.border_color = FRAME
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 3
	return style
