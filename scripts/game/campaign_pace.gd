extends RefCounted
## Per-bout clock, owned by the host. The selected ladder id sets the wave pattern.
## The position in the journey sets the chapter, maps and optional purse.
const CHAPTERS := [
	"First Blood", "School of Gladiators", "The Beast Hunt", "The Iron Legion",
	"Age of Giants", "The Gods' Curse", "Games of Death", "The Road to Freedom"
]
const REACTIVE := [29, 38, 42, 46, 50, 54, 58, 62]
const STAGGERED := [43, 47, 51, 55, 59, 63]
# Solo melee pairs: earliest response to a wound, then spacing between entrants.
# A clear can still accelerate either entrance, with at least 2s between fighters.
const SOLO_PRESSURE := {
	38: {"first": 12.0, "gap": 0.0},
	46: {"first": 8.0, "gap": 4.0},
	58: {"first": 10.0, "gap": 5.0},
}
# Duos have time to meet the third fighter before the late wave.
# They do not use the solo limit on concurrent opponents.
const DUO_PRESSURE := {
	38: {"first": 12.0, "gap": 0.0},
	58: {"first": 10.0, "gap": 5.0},
}
const RADIUS := 3.5
const WINDOW := 20.0
const TARGET := 12.0
const EPS := 0.00001
const RING_LABEL := "Hold the centre"
const WAVE_LABEL := "Reinforcements at the gate"

var pattern := ""
var deadline := 0.0
var alerted := false
var entered := 0
var _wound_floor := 5.0
var _called := false
var _limit_front := false
var _timed_cue := false
var _pair_gap := 0.0
var _pair_inbound := false
var _clear_floor := 0.0
var ring := false
var elapsed := 0.0
var held := 0.0
var court_fault := false
var in_zone := false
var marker: MeshInstance3D
var eligible := {}

static func chapter(stage: int) -> String:
	var n := (clampi(stage, 1, 64) - 1) / 8
	return "%s  ·  %s" % [["I", "II", "III", "IV", "V", "VI", "VII", "VIII"][n], Loc.t(CHAPTERS[n])]

static func can_offer(stage: int, offer: Dictionary) -> bool:
	return stage in [49, 53] and offer.get("kind") == "ladder" and offer.get("arena", ArenaMap.COLOSSEUM) == ArenaMap.COLOSSEUM and not Edition.demo()

static func wave_hint(bout: int) -> String:
	if bout in REACTIVE:
		return Loc.t("Wounded foes call for help")
	if bout in STAGGERED and Ladder.bout(bout).get("late", []).size() > 1:
		return Loc.t("Reinforcements arrive in sequence")
	return Loc.t("A second wave")

func begin(bout: int, start: float, regular_seats := 0) -> void:
	entered = 0
	alerted = false
	_called = false
	_pair_inbound = false
	_clear_floor = 0.0
	var pair := {}
	if regular_seats == 1:
		pair = SOLO_PRESSURE.get(bout, {})
	elif regular_seats == 2:
		pair = DUO_PRESSURE.get(bout, {})
	_timed_cue = not pair.is_empty()
	_limit_front = regular_seats == 1 and _timed_cue
	_pair_gap = pair.get("gap", 0.0)
	_wound_floor = start + float(pair.first) if not pair.is_empty() else 5.0
	pattern = "reactive" if bout in REACTIVE else ("staggered" if bout in STAGGERED else "classic")
	deadline = start + (15.0 if pattern == "reactive" else (12.0 if pattern == "staggered" else Ladder.LATE_AFTER))

func listens_for_hurt() -> bool:
	return pattern == "reactive" and entered == 0 and not alerted and not _called

## An early clear always gets a warning first. Never postpone an already announced entry.
func due(now: float, cleared: bool, hurt: bool, building := false, active := 0) -> bool:
	if pattern == "classic":
		return cleared or now + EPS >= deadline
	if _pair_inbound:
		# On screen the host may queue the first entrant for several frames.
		# Give the player the full gap once that fighter actually joins.
		if building:
			return false
		_pair_inbound = false
		_next_entry(now)
	if cleared and (entered == 0 or _pair_gap > 0.0):
		deadline = minf(deadline, maxf(_clear_floor, now + 1.0))
	elif hurt and listens_for_hurt():
		_called = true
		deadline = minf(deadline, maxf(_wound_floor, now + 1.0))
		if not _timed_cue:
			alerted = true
	# Never announce a third close fighter over two still fighting. A place
	# opens on defeat, surrender or incapacity. Once the horn has sounded
	# honour it even if someone gets to their feet during the last second.
	if _limit_front and not alerted and active >= 2:
		deadline = maxf(deadline, now + 1.0)
		return false
	if now + EPS >= deadline - 1.0:
		alerted = true
	return now + EPS >= deadline

func _next_entry(now: float) -> void:
	_clear_floor = now + 2.0
	deadline = now + maxf(2.0, _pair_gap)

func take(now: float, count: int, staged := false) -> int:
	var n := mini(count, 1) if pattern == "staggered" or _pair_gap > 0.0 else count
	entered += n
	alerted = false
	_pair_inbound = staged and _pair_gap > 0.0 and count > n
	_next_entry(now)
	return n

func in_ring(e) -> bool:
	if not eligible.has(e.id) or e.f.state in ["down", "rising"] or e.f.torso == null:
		return false
	var p: Vector3 = e.f.torso.global_position
	return p.x * p.x + p.z * p.z <= RADIUS * RADIUS

func advance(dt: float, inside: bool) -> void:
	if not ring or elapsed >= WINDOW:
		return
	in_zone = inside
	var step := clampf(dt, 0.0, WINDOW - elapsed)
	elapsed += step
	if inside:
		held += step
	if elapsed + EPS >= WINDOW:
		elapsed = WINDOW
		if is_instance_valid(marker):
			marker.hide()

func bonus(base: int) -> int:
	if not ring or elapsed <= EPS or (not court_fault and held + EPS < elapsed * TARGET / WINDOW):
		return 0
	return roundi(base * 0.15)

func caption(for_wire := false) -> String:
	if ring and elapsed < WINDOW:
		var tag := "✓" if held + EPS >= TARGET else ("◆" if in_zone else "◇")
		var label := RING_LABEL if for_wire else Loc.t(RING_LABEL)
		return "%s %s   %.1f / 12 s   ·   %d s" % [tag, label, floorf(held * 10.0 + EPS) / 10.0, ceili(WINDOW - elapsed)]
	if alerted:
		return WAVE_LABEL if for_wire else Loc.t(WAVE_LABEL)
	return ""

## Keep fstat readable by older guests. Only translate the two known prefixes.
## The host owns the clock and marker. Other text (including legacy lines) passes through.
static func guest_caption(line: String) -> String:
	if line == WAVE_LABEL or line.begins_with(WAVE_LABEL + " · "):
		return Loc.t(WAVE_LABEL) + line.substr(WAVE_LABEL.length())
	var tag := line.left(2)
	if tag in ["◆ ", "◇ ", "✓ "] and line.begins_with(tag + RING_LABEL + "   "):
		return tag + Loc.t(RING_LABEL) + line.substr(2 + RING_LABEL.length())
	return line

## A single non-colliding mesh. Its radius matches the horizontal torso test.
func draw_ring(arena: Node3D) -> void:
	var geo := SurfaceTool.new()
	geo.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := TAU * float(i) / 48.0
		var b := a + TAU / 68.0
		var l := Vector3(cos(a), 0, sin(a))
		var r := Vector3(cos(b), 0, sin(b))
		var w := 0.095 if i % 4 == 0 else 0.046
		for v in [l*(RADIUS-w), l*(RADIUS+w), r*(RADIUS+w), l*(RADIUS-w), r*(RADIUS+w), r*(RADIUS-w)]:
			geo.add_vertex(v)
	# A painted pennant points at the centre from the players' side.
	for v in [Vector2(-0.24, 0.35), Vector2(-0.24, -0.35), Vector2(-0.17, -0.35),
			Vector2(-0.24, 0.35), Vector2(-0.17, -0.35), Vector2(-0.17, 0.35),
			Vector2(-0.17, -0.35), Vector2(0.35, -0.18), Vector2(-0.17, 0.02)]:
		geo.add_vertex(Vector3(v.x, 0, v.y + RADIUS - 0.55))
	marker = MeshInstance3D.new()
	marker.mesh = geo.commit()
	marker.position.y = 0.048
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color("ffe983")
	marker.material_override = mat
	arena.add_child(marker)


## A brief physical warning over the entry actually used by the next wave.
## Drawn locally on host and guests, with no hit shapes or persistent state.
static func wave_flag(arena: Node3D, at: Vector3) -> void:
	var flag := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(1.75, 0.85)
	plane.subdivide_width = 12
	plane.subdivide_depth = 5
	flag.mesh = plane
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://shaders/flag.gdshader")
	cloth.set_shader_parameter("color_a", Color("c13924"))
	cloth.set_shader_parameter("color_b", Color("ffe491"))
	cloth.set_shader_parameter("stripes", 3.0)
	cloth.set_shader_parameter("cells", Vector2(24, 12))
	cloth.set_shader_parameter("wave", 0.26)
	flag.material_override = cloth
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flag.position = Vector3(at.x, 2.55, at.z)
	flag.rotation.y = atan2(-at.x, -at.z)
	arena.add_child(flag)
	var rise := flag.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	rise.tween_property(flag, "position:y", 3.85, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.tween_interval(0.58)
	rise.tween_property(flag, "scale:y", 0.02, 0.18)
	rise.tween_callback(flag.queue_free)
