extends Control
## The road belongs to the run. The offer currently being inspected can
## change the central illustration but never the route or the standard.
const MARKS := "res://art/courts/waymarks.png"
const COMPLETED := Color("98291a")
const AHEAD := Color("726e64")
const PAPER := Color("f9e4b8")
const INK := Color("4b2b19")
const GOLD := Color("ffdc83")
const TILE := Vector2(144, 132)
# The bends run between the hills on journey.png. Each group gives the
# outgoing control point, incoming control point and end of a cubic.
const START := Vector2(510, 193)
const BENDS := [
	[Vector2(544, 206), Vector2(563, 165), Vector2(608, 165)],
	[Vector2(668, 165), Vector2(696, 212), Vector2(752, 212)],
	[Vector2(880, 212), Vector2(742, 319), Vector2(674, 319)],
	[Vector2(614, 319), Vector2(613, 359), Vector2(548, 359)],
	[Vector2(463, 359), Vector2(563, 465), Vector2(642, 465)],
	[Vector2(710, 465), Vector2(717, 438), Vector2(775, 438)],
	[Vector2(826, 438), Vector2(831, 471), Vector2(906, 471)],
	[Vector2(944, 471), Vector2(996, 456), Vector2(1026, 456)],
	[Vector2(1073, 456), Vector2(1117, 471), Vector2(1154, 471)],
	[Vector2(1214, 471), Vector2(1224, 434), Vector2(1280, 434)],
	[Vector2(1346, 434), Vector2(1357, 463), Vector2(1417, 463)],
	[Vector2(1480, 463), Vector2(1606, 370), Vector2(1504, 370)],
	[Vector2(1447, 370), Vector2(1442, 324), Vector2(1380, 324)],
	[Vector2(1329, 324), Vector2(1320, 279), Vector2(1270, 279)],
	[Vector2(1125, 279), Vector2(1330, 148), Vector2(1360, 168)],
	[Vector2(1395, 178), Vector2(1424, 150), Vector2(1488, 150)]
]
# The stamps are milestones, never a forecast of the next arena or boss.
const HOUSES := [0, 1, 2, 3, 0, 6, 2, 4, 0, 5, 1, 3, 2, 6, 4, 7]

# Art-directed positions on the tight bends of the full-length route.
# Measured from each pin to the middle of the banner's top edge.
const BANNER_OFFSETS := {
	9: Vector2(0, -84), 10: Vector2(0, 12), 11: Vector2(0, 12),
	17: Vector2(-7, 12), 18: Vector2(0, 12), 19: Vector2(0, -83),
	45: Vector2(0, -68), 46: Vector2(0, 12), 47: Vector2(6, 12),
	55: Vector2(0, 24), 56: Vector2(0, 16), 57: Vector2(0, 12)
}

var stage: int
var current_stop: Vector2:
	get: return stops[stage - 1]
var stops := PackedVector2Array()
var bosses := PackedInt32Array()
var _ink: Texture2D
static var _road: Curve2D
static var _distances := PackedFloat32Array()

# Cache the shape only. A reset, a new lap or a different host must never
# inherit any colour, completed stages or markers from a previous visit.
static func _make_road() -> void:
	_road = Curve2D.new()
	_road.bake_interval = 3.0
	_road.add_point(START)
	_distances.append(0.0)
	for bend in BENDS:
		var i := _road.point_count - 1
		var start := _road.get_baked_length()
		_road.set_point_out(i, bend[0] - _road.get_point_position(i))
		_road.add_point(bend[2], bend[1] - bend[2])
		var finish := _road.get_baked_length()
		# The first bend starts on the first stop. Later bends share an
		# endpoint with the preceding one.
		var steps := 3 if i == 0 else 4
		for k in range(1, steps + 1):
			_distances.append(lerpf(start, finish, float(k) / steps))

func configure(current: int, total: int) -> void:
	name = "CampaignRoute"
	mouse_filter = MOUSE_FILTER_IGNORE
	if _road == null:
		_make_road()
	_ink = Arena.load_texture(MARKS)
	stage = clampi(current, 1, total)
	stops.clear()
	bosses.clear()
	for n in range(1, total + 1):
		stops.append(_road.sample_baked(_distance(n, total)))
		if GateChoice.boss_bout(n):
			bosses.append(n)
	queue_redraw()

static func _distance(n: int, total: int) -> float:
	# The demo traverses the same parchment with just its own eight stops.
	if total != _distances.size():
		return _road.get_baked_length() * (n - 1) / maxi(1, total - 1)
	return _distances[n - 1]

func _draw() -> void:
	if stops.is_empty():
		return
	var road := _road.get_baked_points()
	draw_polyline(road, Color("f9e5bbdc"), 10, true)
	var here := _distance(stage, stops.size())
	var right := _road.get_baked_length()
	var x := 0.0
	while x < right:
		var a := _road.sample_baked(x)
		var b := _road.sample_baked(minf(x + 5.5, right))
		draw_line(a, b, COMPLETED if x < here else AHEAD, 3.6, true)
		x += 10.5
	for i in bosses.size():
		var n := bosses[i]
		var kind: int = HOUSES[i % HOUSES.size()] if n < stops.size() else 7
		var tile := Rect2(Vector2(kind, int(n < stage)) * TILE, TILE)
		draw_texture_rect_region(_ink, Rect2(stops[n - 1] - Vector2(36, 61), TILE / 2), tile)
	for i in stops.size():
		var p := stops[i]
		var won := i + 1 < stage
		var boss := bosses.has(i + 1)
		var radius := 9.0 if boss else 5.0
		draw_circle(p, radius + 1.8, PAPER, true, -1, true)
		draw_circle(p, radius, COMPLETED if won else AHEAD, true, -1, true)
		if not won or boss:
			draw_circle(p, radius - 2.1, GOLD if won else PAPER, true, -1, true)
		if boss:
			draw_circle(p, 4.3, COMPLETED if won else AHEAD, true, -1, true)
	_standard(current_stop)

func banner_rect() -> Rect2:
	var offset := Vector2(0, -110 if bosses.has(stage) else -103)
	if stops.size() == _distances.size():
		offset = BANNER_OFFSETS.get(stage, offset)
	return Rect2(current_stop + offset - Vector2(30, 0), Vector2(60, 55))

func _standard(p: Vector2) -> void:
	var banner := banner_rect()
	var anchor := banner.get_center()
	draw_line(p, anchor, INK, 5.0, true)
	draw_line(p, anchor, GOLD, 2.0, true)
	draw_texture_rect_region(_ink, banner, Rect2(Vector2(0, TILE.y * 2), TILE))
	draw_circle(p, 15, INK, true, -1, true)
	draw_circle(p, 13, GOLD, true, -1, true)
	draw_circle(p, 10, COMPLETED, true, -1, true)
	draw_circle(p, 4, GOLD, true, -1, true)
