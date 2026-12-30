extends RefCounted
## One travelling impulse shared by near and far spectators. No per-seat
## queries, simulation, new draw calls or changes to the favour economy.
enum { NONE, SALUTE, DANCE, BOW, IMPACT, DUCK, HUSH }
const DURATION := 2.45
const PAIR_TIME := 0.55
var event := Vector4.ZERO
var _source := -1
var _rest := 0.0
var _matched := false
var _flag := Color.TRANSPARENT

func start(kind: int, point: Vector3, source := -1) -> bool:
	if kind <= NONE or kind > HUSH or not point.is_finite():
		return false
	var gesture := kind <= BOW
	var old := int(event.w)
	# Two different fighters taking the same bow start a second, wider wave.
	var pair := gesture and old == kind and source != _source and event.z <= PAIR_TIME and not _matched
	if _rest > 0.0 and not pair:
		if not gesture or (old > NONE and old <= BOW):
			return false
	if pair:
		event.x = 0.0
		event.y = 0.0
	else:
		event = Vector4(point.x, point.z, 0.0, float(kind))
		_source = source
		_rest = 3.4 if gesture else (2.2 if kind == HUSH else 0.94)
	_matched = pair
	return true

func advance(dt: float, near: ShaderMaterial, far: ShaderMaterial) -> float:
	_rest = maxf(0.0, _rest - dt)
	if event.w == NONE:
		return 1.0
	event.z += dt
	if event.z >= DURATION:
		event = Vector4.ZERO
	if near:
		near.set_shader_parameter("response", event)
	if far:
		far.set_shader_parameter("response", event)
	if event.w == HUSH:
		return lerpf(0.12, 1.0, smoothstep(0.65, 1.7, event.z))
	return 1.0

func flag(col: Color, near: ShaderMaterial, far: ShaderMaterial) -> void:
	if col == _flag:
		return
	_flag = col
	if near:
		near.set_shader_parameter("favourite", col)
	if far:
		far.set_shader_parameter("favourite", col)
