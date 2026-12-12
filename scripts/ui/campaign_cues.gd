extends Control
## Captions use the same replicated warning that fills the boss gauge.
## Direction cues sit at the edge only while the attacker is out of view.
const GOLD := Color(0.98, 0.85, 0.58)
const AMBER := Color(1.0, 0.68, 0.32)
const INK := Color(0.08, 0.046, 0.033, 0.9)
var m
var face: Font
var current
var show_intro := false
var phase_actor
var phase_time := 0.0
var phase_seen := {}
const PHASE_HOLD := 1.35

func _init(match_, font: Font) -> void:
	m = match_
	face = font
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if not is_instance_valid(m) or not is_instance_valid(m.presentation):
		visible = false
		return
	show_intro = m.presentation.waiting
	phase_time = maxf(0.0, phase_time - dt)
	if m.over or not is_instance_valid(phase_actor) or not phase_actor.alive or phase_actor.petrified:
		phase_time = 0.0
	current = null
	if not m.over and not show_intro:
		for e in m.entities:
			var f = e.f
			if not is_instance_valid(f) or not f.alive or f.petrified or f.boss_phase <= 0:
				continue
			# A persistent shape and name also convey the phase change when the
			# enemy plate follows a different foe, or flashes and sound are off.
			if m.presentation.visuals_on and f.boss_phase > int(phase_seen.get(e.id, 1)):
				phase_actor = f
				phase_time = PHASE_HOLD
				phase_seen[e.id] = f.boss_phase
			if f.boss_warn_t > 0.0 and f.boss_warn_len > 0.0:
				if current == null or f.boss_warn_t < current.boss_warn_t:
					current = f
	visible = show_intro or phase_time > 0.0 or is_instance_valid(current)
	if visible:
		queue_redraw()

static func caption(kind: String) -> String:
	match kind:
		"charge", "gore", "pounce": return Loc.t("Charge")
		"slap", "slash", "swipe", "chop", "sweepL", "sweepR", "low": return Loc.t("Swing")
		"thrust": return Loc.t("Thrust")
		"bite": return Loc.t("Bite")
		"gaze": return Loc.t("Gaze")
		"dive": return Loc.t("Dive")
		"grab": return Loc.t("Grab")
		"shove": return Loc.t("Shield")
		"gust": return Loc.t("Wind")
		"breath": return Loc.t("BREATH")
		"sting", "volley", "venom": return Loc.t("Venom")
		"throw", "boulder": return Loc.t("Throw")
	return Loc.t("Heavy")

func _panel(text: String, y: float, color: Color, sz: int) -> void:
	var width := minf(size.x - 72.0, face.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, sz).x + 52.0)
	var box := Rect2((size.x - width) * 0.5, y, width, sz + 21.0)
	draw_rect(box, INK)
	draw_line(box.position, box.position + Vector2(width, 0), color, 2.0)
	draw_string(face, box.position + Vector2(0, face.get_ascent(sz) + 7), text, HORIZONTAL_ALIGNMENT_CENTER, width, sz, color)

func _draw() -> void:
	if not is_instance_valid(m) or not is_instance_valid(m.presentation):
		return
	if show_intro:
		var stage = m.presentation
		var f = stage.actor()
		var left := str(maxi(1, ceili(stage.remaining)))
		var y := minf(size.y * 0.81, size.y - 127.0)
		if not stage.skipped and is_instance_valid(f):
			_panel(f.display_name, y, GOLD, 33)
			left += "    " + Loc.t("%s  skip") % Loc.t("Space / A")
		_panel(left, y + 60.0, Color.WHITE, 21)
		return
	if phase_time > 0.0 and is_instance_valid(phase_actor):
		_phase_banner()
	if not is_instance_valid(current):
		return
	var st: Dictionary = Save.get_value("settings", {})
	if st.get("danger_captions", true):
		_panel(caption(current.boss_warn_kind), size.y * 0.72, AMBER, 20)
	if not st.get("direction_cues", true) or not is_instance_valid(m.cam):
		return
	var p: Vector3 = current.torso.global_position
	var a: Vector3 = m.cam.to_local(p)
	if a.z < 0.0 and get_viewport().get_visible_rect().has_point(m.cam.unproject_position(p)):
		return
	var aim := Vector2(a.x, -a.y if a.z <= 0.0 else a.z)
	aim = aim.normalized() if aim.length_squared() > 0.0001 else Vector2.DOWN
	var inset := size * 0.5 - Vector2(46, 96)
	var center := size * 0.5 + aim * minf(inset.x / maxf(absf(aim.x), 0.001), inset.y / maxf(absf(aim.y), 0.001))
	var edge := aim.orthogonal() * 11.0
	draw_circle(center, 22, INK)
	draw_colored_polygon(PackedVector2Array([center + 15 * aim, center - 9 * aim + edge, center - 9 * aim - edge]), AMBER)

func _phase_banner() -> void:
	var phase := int(phase_actor.boss_phase)
	var tint := GOLD if phase < 3 else Color(1.0, 0.55, 0.32)
	var y := maxf(100.0, size.y * 0.23)
	var text := String(phase_actor.display_name) + Loc.t(" · phase %d") % phase
	_panel(text, y, tint, 19)
	# The diamonds match the fixed enemy plate. Keep all three in view
	# instead of relying on a sudden change of colour to carry the cue.
	var origin := Vector2(size.x * 0.5, y + 49)
	draw_rect(Rect2(origin - Vector2(39, 10), Vector2(78, 21)), INK)
	for i in 3:
		var c := origin + Vector2(21.0 * (i - 1), 0)
		var r := 6.0 if i + 1 == phase else 4.0
		var diamond := PackedVector2Array([c - Vector2(r, 0), c - Vector2(0, r), c + Vector2(r, 0), c + Vector2(0, r)])
		if i < phase:
			draw_colored_polygon(diamond, tint)
		else:
			diamond.append(diamond[0])
			draw_polyline(diamond, GOLD, 1.25, true)
