extends RefCounted
## One travelling impulse shared by near and far spectators. No per-seat
## queries, simulation, new draw calls or changes to the favour economy.
enum { NONE, SALUTE, DANCE, BOW, IMPACT, DUCK, HUSH }
const DURATION := 2.45
const PAIR_TIME := 0.55
# Leave time for the delayed rows to finish before a new ordinary impact.
const CHEER_REST := 1.66
const FINISH_REST := 2.12
var event := Vector4.ZERO
var _source := -1
var _rest := 0.0
var _matched := false
var _flag := Color.TRANSPARENT
var _finishing := false
var _sides := Vector2.ZERO
var _sent_sides := Vector2.ZERO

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
	_finishing = false
	_sides = Vector2.ZERO
	return true

## Each end follows its own fighters, even in a free-for-all. A team that
## didn't land a hit never gets credit for it. The ordinary crowd reacts to
## both sides. Larger values mark a finishing blow for a longer response.
func impact(point: Vector3, victim_team: int, knockout := false, attacker_team := -1) -> bool:
	if not point.is_finite():
		return false
	var sides := Vector2.ZERO
	for side in 2:
		if side == victim_team:
			sides[side] = -1.0
		elif side == attacker_team:
			sides[side] = 1.0
	# A follow-up finish extends the rising wave instead of dropping every
	# hand for a frame. Don't interrupt the entry hush or a fighter's salute.
	if knockout and event.w == IMPACT and not _finishing:
		if _sides == sides and event.z < 0.80:
			_finishing = true
			_sides *= 2.0
			_rest = FINISH_REST - event.z
			return true
		_rest = 0.0
	if not start(IMPACT, point):
		return false
	_finishing = knockout
	_sides = sides * (2.0 if knockout else 1.0)
	if sides != Vector2.ZERO:
		_rest = FINISH_REST if knockout else CHEER_REST
	return true

func advance(dt: float, near: ShaderMaterial, far: ShaderMaterial) -> float:
	_rest = maxf(0.0, _rest - dt)
	if event.w == NONE:
		return 1.0
	event.z += dt
	if event.z >= DURATION:
		event = Vector4.ZERO
		_sides = Vector2.ZERO
	if _sent_sides != _sides:
		if near:
			near.set_shader_parameter("support", _sides)
		if far:
			far.set_shader_parameter("support", _sides)
		_sent_sides = _sides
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
