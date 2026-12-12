extends Control
## A top-down view of the selected court beside the prize on the gate card.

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
	_limit = ArenaMap.half_of(id)
	_zoom = minf((SIZE.x - 16.0) / (2.0 * _limit.x), (SIZE.y - 12.0) / (2.0 * _limit.y))
	_cover = _temple_cover() if id == "temple" else Layout.preview_cover(id)
	_ground = Color("#aa9c86") if id == "temple" else (Layout.MAPS[id].ground as Color).lerp(Color("#b8ac8c"), 0.38)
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
		"temple":
			var gold := Color("#eed092")
			for side in [-1.0, 1.0]:
				draw_line(_point(Vector2(side * Wrath.ARM_FROM, 0.0)), _point(Vector2(side * minf(_limit.x, Wrath.ARM_TO), 0.0)), gold, 1.0, true)
				draw_line(_point(Vector2(0.0, side * Wrath.ARM_FROM)), _point(Vector2(0.0, side * minf(_limit.y, Wrath.ARM_TO))), gold, 1.0, true)
			draw_arc(_point(Vector2.ZERO), Wrath.RING_R * _zoom, 0.0, TAU, 24, gold, 1.0, true)
			for p: Vector3 in ArenaMap.pits_of("temple"):
				var at := _point(Vector2(p.x, p.z))
				draw_circle(at, 0.87 * _zoom, Color("#aa542d"), true, -1, true)
				draw_arc(at, 0.87 * _zoom, 0.0, TAU, 12, WARNING, 1.0, true)
		"dragon_lair":
			draw_arc(_point(Vector2.ZERO), Layout.LANDING_RADIUS * _zoom, 0.0, TAU, 32, Color("#d8bd8b"), 1.0, true)
	for prop: Dictionary in _cover:
		if prop.get("soft", false):
			continue
		var rect := _rect(prop.box)
		if rect.size.x < 3.0:
			rect = rect.grow((3.0 - rect.size.x) * 0.5)
		if _map == "temple":
			rect = rect.intersection(court)
			if not rect.has_area():
				continue
		if _map == "twilight_forest":
			var center := rect.get_center()
			draw_circle(center, 3.0, Color("233d31"), true, -1, true)
			draw_arc(center, 3.0, 0.0, TAU, 12, WARNING if prop.breakable else Color("97b08a"), 1.0, true)
			if prop.breakable:
				draw_line(center - Vector2(2, 0), center + Vector2(2, 0), WARNING, 1.5)
		else:
			draw_rect(rect, COVER)
			draw_rect(rect, WARNING if prop.breakable else STONE, false, 1.0)
	draw_rect(court, FRAME, false, 1.0)
	for side in [-1.0, 1.0]:
		var gate := _point(Vector2(side * _limit.x, 0.0))
		draw_line(gate - Vector2(0, 3), gate + Vector2(0, 3), Color("#ead5a2"), 2.0, true)

## The original court's footprints, following ArenaMap._temple's order. This only builds
## rectangles in memory. The gameplay layout parity is checked against the actual arena.
static func _temple_cover() -> Array:
	var half := ArenaMap.half_of("temple")
	var cover := [_temple_box(Vector2(0, half.y + 2.6), Vector2(10.9, 2.6)), _temple_box(Vector2.ZERO, Vector2(2.5, 1.3))]
	for p: Vector3 in ArenaMap.pits_of("temple"):
		var pit := _temple_box(Vector2(p.x, p.z), Vector2(0.9, 0.9))
		pit.soft = true
		cover.append(pit)
	for p: Vector2 in [Vector2(-1.55, 2.9), Vector2(1.55, 2.9), Vector2(-2.45, -2.9), Vector2(2.45, -2.9),
			Vector2(-8.4, -6.8), Vector2(8.4, -6.8), Vector2(-8.4, 6.8), Vector2(8.4, 6.8)]:
		cover.append(_temple_box(p, Vector2(1.55, 0.3), true))
	for p: Vector2 in [Vector2(-3.6, -7.9), Vector2(3.6, -7.9), Vector2(-3.6, 7.9), Vector2(3.6, 7.9)]:
		cover.append(_temple_box(p, Vector2(0.5, 0.5), true))
	for side in [-1.0, 1.0]:
		cover.append(_temple_box(Vector2(side * 12.2, 8.3), Vector2(2.9, 2.4)))
	for side in [-1.0, 1.0]:
		cover.append(_temple_box(Vector2(side * 12.7, -8.8), Vector2(0.62, 0.62), true, atan2(-side * 12.7, 8.8)))
	cover.append(_temple_box(Vector2(-6.0, 5.7), Vector2(0.92, 0.5), true))
	cover.append(_temple_box(Vector2(6.4, -5.4), Vector2(0.92, 0.5), true, PI))
	cover.append(_temple_box(Vector2(-10.0, -3.3), Vector2(2.35, 0.6), true))
	cover.append(_temple_box(Vector2(10.2, 3.6), Vector2(2.35, 0.6), true, 0.35))
	for p: Vector2 in [Vector2(-14.3, 6.2), Vector2(14.3, -6.0), Vector2(-5.6, -10.5), Vector2(5.8, 10.3)]:
		cover.append(_temple_box(p, Vector2(0.45, 0.25), true, 0.0 if absf(p.x) < 14.0 else PI * 0.5))
	for p: Vector3 in [Vector3(-13.6, -9.6, 0.5), Vector3(13.6, 9.2, 3.4), Vector3(-13.8, 9.6, 1.9)]:
		cover.append(_temple_box(Vector2(p.x, p.y), Vector2(0.7, 0.55), true, p.z))
	for p: Vector2 in ArenaMap.TEMPLE_BRAZIERS:
		cover.append(_temple_box(p, Vector2.ONE * ArenaMap.BRAZIER_FOOT))
	for row: Array in ArenaMap.TEMPLE_RUBBLE:
		var sizes: Vector3 = ArenaMap.RUBBLE_SIZE[row[2]]
		cover.append(_temple_box(Vector2(row[0], row[1]), Vector2(sizes.x, sizes.z), false, row[3]))
	return cover

static func _temple_box(at: Vector2, half: Vector2, breakable := false, yaw := 0.0) -> Dictionary:
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	var bounds := Vector2(half.x * c + half.y * s, half.x * s + half.y * c)
	return {"box": Rect2(at - bounds, bounds * 2.0), "breakable": breakable}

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
