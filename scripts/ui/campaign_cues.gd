extends Control
## One warning at a time, from the boss gauge, marked terrain or forest sounds.
## Direction cues sit at the edge only while the threat is out of view.
const Terrain := preload("res://scripts/game/evolution_terrain.gd")
const NOTICE_MARGIN := 4.0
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
var terrain_caption := ""
var terrain_direction := Vector2.ZERO
var _forest: Terrain
var _growl_until := -1.0
var _growl_side := Vector2.ZERO
const GROWL_HOLD := 0.9
const PHASE_HOLD := 1.35

func _init(match_, font: Font) -> void:
	m = match_
	face = font
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _enter_tree() -> void:
	var area: Terrain = m._evolution_terrain
	if area != null and area.map_id == "twilight_forest":
		_forest = area
		_forest.forest_growl.connect(_heard_growl)

func _exit_tree() -> void:
	if _forest != null:
		_forest.forest_growl.disconnect(_heard_growl)
		_forest = null
	_growl_until = -1.0

func _process(dt: float) -> void:
	terrain_caption = ""
	terrain_direction = Vector2.ZERO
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
	if m.over or show_intro or current != null or phase_time > 0.0:
		_growl_until = -1.0
	else:
		_terrain_warning()
	visible = show_intro or phase_time > 0.0 or is_instance_valid(current) or terrain_caption != "" or terrain_direction != Vector2.ZERO
	if visible:
		queue_redraw()

func _listener() -> Fighter:
	if not is_instance_valid(m) or not is_instance_valid(m.presentation) or m.over or m.presentation.waiting:
		return null
	if not m.evolution or m.mode != "campaign" or not m.presentation.visuals_on or m.hold or m.coming > 0 or m.me == null:
		return null
	if get_tree().paused or (is_instance_valid(m.killcam) and m.killcam.playing) or (not m.headless and not get_window().has_focus()):
		return null
	var f: Fighter = m.me.f
	if not is_instance_valid(f) or not is_instance_valid(f.torso) or Terrain._court_protected(f):
		return null
	return f

func _heard_growl(at: Vector3) -> void:
	var f := _listener()
	# A host can be warning a different player. Use the same 12 m hearing
	# radius and keep only a rough side at the instant of the sound.
	if f == null or f.torso.global_position.distance_squared_to(at) > 144.0:
		return
	_growl_until = m.time + GROWL_HOLD
	_growl_side = Vector2.ZERO
	if is_instance_valid(m.cam) and not m.cam.is_position_in_frustum(at):
		var a: Vector3 = m.cam.to_local(at)
		if a.z > absf(a.x):
			_growl_side = Vector2.DOWN
		elif absf(a.x) > 0.2 * absf(a.z):
			_growl_side = Vector2.RIGHT if a.x > 0.0 else Vector2.LEFT

func _terrain_warning() -> void:
	var area: Terrain = m._evolution_terrain
	if area == null:
		return
	var pending: bool = area.left > 0.0 and area.event.get("phase") == "warn"
	if not pending and m.time >= _growl_until:
		return
	var f := _listener()
	if f == null:
		if not get_tree().paused:
			_growl_until = -1.0
		return
	if pending:
		_marked_warning(area, f)
	if m.time < _growl_until and area == _forest:
		var st: Dictionary = Save.get_value("settings", {})
		if st.get("danger_captions", true):
			terrain_caption = Loc.t("Growl")
		if st.get("direction_cues", true):
			terrain_direction = _growl_side

func _marked_warning(area: Terrain, f: Fighter) -> void:
	var event := area.event
	var fall: bool = event.kind == "fall" and area.map_id in ["twilight_forest", "ruined_temple"]
	if not fall and not (event.kind == "lava" and area.map_id == "lava_cave"):
		return   # Cracking ice just improves grip.
	var at: Vector2 = event.at
	var end: Vector2 = event.to if fall else at
	var radius := clampf(float(event.width), 0.4, 1.3) if fall else Terrain.VENT_RADIUS
	var here := Vector2(f.torso.global_position.x, f.torso.global_position.z)
	var near := Geometry2D.get_closest_point_to_segment(here, at, end) if fall else at
	if near.distance_squared_to(here) > (radius + NOTICE_MARGIN) ** 2:
		return
	_growl_until = -1.0
	var st: Dictionary = Save.get_value("settings", {})
	if st.get("danger_captions", true):
		if fall:
			var material := Loc.t("Wood") if area.map_id == "twilight_forest" else Loc.t("Stone")
			terrain_caption = Loc.t("Crush") + " · " + material
		else:
			terrain_caption = Loc.t("Vent")
	if st.get("direction_cues", true) and is_instance_valid(m.cam):
		# A path can cross the screen with both ends outside it. Only point
		# away when the entire marked strip or ring clears a frustum plane.
		var start := Vector3(at.x, 0.08, at.y)
		var finish := Vector3(end.x, 0.08, end.y)
		for plane: Plane in m.cam.get_frustum():
			var extent := radius * Vector2(plane.normal.x, plane.normal.z).length()
			if minf(plane.distance_to(start), plane.distance_to(finish)) > extent:
				terrain_direction = _direction(m.cam.to_local(Vector3(near.x, 0.08, near.y)))
				break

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
		if terrain_caption != "":
			_panel(terrain_caption, size.y * 0.72, AMBER, 20)
		if terrain_direction != Vector2.ZERO:
			_arrow(terrain_direction)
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
	_arrow(_direction(a))

static func _direction(a: Vector3) -> Vector2:
	var aim := Vector2(a.x, -a.y if a.z <= 0.0 else a.z)
	return aim.normalized() if aim.length_squared() > 0.0001 else Vector2.DOWN

func _arrow(aim: Vector2) -> void:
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
