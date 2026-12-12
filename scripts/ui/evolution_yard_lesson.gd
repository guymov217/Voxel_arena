extends VBoxContainer
## A local demonstration by the yard's practice dummies. Its camera and diagram are the only effects.

const STEP_MS := 12000
const LESSON_MS := 3 * STEP_MS
const STEPS := [
	["Read the wind-up", "A raised weapon warns you. Move before the swing starts."],
	["Use cover", "Put solid cover between you and the danger."],
	["Read the injury", "A hurt leg shortens the step. A hurt arm weakens the swing."],
]

var _yard: Node
var _on_finish: Callable
var _previous_camera: Camera3D
var _camera: Camera3D
var _diagram := Control.new()
var _heading: Label
var _counter: Label
var _icon := TextureRect.new()
var _next: Button
var _tip: Label
var _started: int
var _step_start: int
var _step := -1
var _stopped := false

func _init(yard: Node, on_finish: Callable) -> void:
	_yard = yard
	_on_finish = on_finish

func _ready() -> void:
	_started = Time.get_ticks_msec()
	_step_start = _started
	add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	add_child(head)
	_icon.name = "LessonIcon"
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_icon)
	var title := StationKit.heading(Loc.t("Yard lesson"), 27)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_counter = UIStyle.label("", 20, UIStyle.GOLD)
	_counter.name = "LessonStep"
	_counter.autowrap_mode = TextServer.AUTOWRAP_OFF
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_counter)
	add_child(HSeparator.new())
	_heading = UIStyle.label("", 22, UIStyle.GOLD)
	_heading.add_theme_font_override("font", UIStyle.body("bold"))
	_tip = UIStyle.label("", 17)
	_tip.custom_minimum_size.y = 50.0
	add_child(_heading)
	add_child(_tip)
	_diagram.custom_minimum_size = Vector2(360.0, 150.0)
	_diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diagram.draw.connect(_draw_demo)
	add_child(_diagram)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	var skip := UIStyle.quiet(UIStyle.button("Skip lesson", _finish))
	skip.name = "SkipLesson"
	skip.add_theme_font_override("font", UIStyle.body("medium"))
	_next = UIStyle.button("Next", _advance, true)
	_next.name = "NextLesson"
	_next.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for b: Button in [skip, _next]:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(b)
	add_child(actions)
	skip.grab_focus()
	_show_step(0)
	_show_practice_area()

func _show_practice_area() -> void:
	if not is_instance_valid(_yard) or _yard.mode != "yard" or DisplayServer.get_name() == "headless":
		return
	_previous_camera = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	add_child(_camera)
	var target: Vector3 = Yard.DUMMIES[0].lerp(Yard.DUMMIES[1], 0.5) + Vector3.UP
	_camera.global_position = target + Vector3(7.5, 3.5, 5.5)
	# Frame the dummies on the right, outside the lesson card at the left edge.
	_camera.look_at(target + Vector3(-2.2, 0.0, 2.7))
	_camera.fov = 52.0
	_camera.make_current()

func _show_step(index: int) -> void:
	_step = index
	_counter.text = "%d / %d" % [index + 1, STEPS.size()]
	_icon.texture = UIStyle.glyph(["clock", "shield", "wound"][index], 28)
	_next.icon = UIStyle.glyph("check" if index + 1 == STEPS.size() else "arrow", 20)
	_next.text = Loc.t("Return to the yard" if index + 1 == STEPS.size() else "Next")
	_heading.text = Loc.t(STEPS[index][0])
	_tip.text = Loc.t(STEPS[index][1])

func _advance() -> void:
	if _step + 1 == STEPS.size():
		_finish()
		return
	_step_start = Time.get_ticks_msec()
	_show_step(_step + 1)

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _started >= LESSON_MS or not is_instance_valid(_yard) or _yard.mode != "yard":
		_finish()
		return
	if now - _step_start >= STEP_MS:
		_advance()
	_diagram.queue_redraw()

func _finish() -> void:
	if not _stopped:
		stop()
		_on_finish.call()

func stop() -> void:
	if _stopped:
		return
	_stopped = true
	set_process(false)
	if is_instance_valid(_camera) and _camera.is_current():
		if is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
			_previous_camera.make_current()
		else:
			_camera.clear_current()
	queue_free()

func _draw_demo() -> void:
	if _step < 0:
		return
	var width := _diagram.size.x
	var center := Vector2(width * 0.5, 99.0)
	var part := float(Time.get_ticks_msec() - _step_start) / STEP_MS
	var cycle := fmod(part * 3.0, 1.0)
	var brass := UIStyle.GOLD
	var red := Color("f47865")
	var pale := Color("e7d8b7")
	_diagram.draw_rect(Rect2(Vector2.ZERO, _diagram.size), Color("231a16"))
	_diagram.draw_line(Vector2(24, 104), Vector2(width - 24, 104), Color("655645"), 2.0, true)
	match _step:
		0:
			var lead := center + Vector2(-75, 0)
			var retreat := 52.0 * smoothstep(0.38, 0.68, cycle)
			_person(center + Vector2(51 + retreat, 0), pale)
			_person(lead, brass)
			var hand := lead + Vector2(18, -38)
			var angle := lerpf(-2.05, 0.18, smoothstep(0.57, 0.75, cycle))
			_diagram.draw_line(hand, hand + Vector2.from_angle(angle) * 39, brass, 6.0, true)
			if cycle < 0.57:
				_diagram.draw_arc(hand, 44, -2.27, -1.2, 14, pale, 2.0, true)
			else:
				_diagram.draw_arc(hand, 47, -1.8, 0.4, 20, red, 3.0, true)
		1:
			var barrier := center - Vector2(9, 57)
			var shelter := lerpf(97.0, 37.0, smoothstep(0.18, 0.45, cycle))
			_person(center + Vector2(shelter, 0), pale)
			_diagram.draw_rect(Rect2(barrier, Vector2(18, 63)), Color("776654"))
			for row in range(3):
				var seam := barrier + Vector2(0, row * 16 + 14)
				_diagram.draw_line(seam, seam + Vector2(18, 0), pale, 1.0)
			var start := center + Vector2(-132, -35)
			var end := start + Vector2(123 * smoothstep(0.44, 0.73, cycle), 0)
			if cycle >= 0.44:
				_diagram.draw_line(start, end, red, 3.0, true)
				_diagram.draw_polyline(PackedVector2Array([end + Vector2(-8, -6), end, end + Vector2(-8, 6)]), red, 3.0, true)
		2:
			var stride := sin(cycle * TAU)
			var healthy := center + Vector2(-75 + stride * 19.0, 0)
			var hurt := center + Vector2(64 + stride * 6.0, 0)
			_person(healthy, pale, 1.0 + stride * 0.55)
			_person(hurt, pale, 0.56 + stride * 0.2)
			_diagram.draw_arc(healthy + Vector2(17, -36), 27, -1.04, 0.7, 16, brass, 3.0, true)
			_diagram.draw_arc(hurt + Vector2(17, -36), 17, -0.54, 0.21, 10, brass, 3.0, true)
			_mark(hurt + Vector2(18, -31), red)
			_mark(hurt + Vector2(6, -12), red)
	for index in range(STEPS.size()):
		var meter := Rect2(Vector2(center.x - 66 + 46 * index, 127), Vector2(40, 4))
		_diagram.draw_rect(meter, Color("655645"))
		if index <= _step:
			meter.size.x *= 1.0 if index < _step else 1.0 - clampf(part, 0.0, 1.0)
			_diagram.draw_rect(meter, brass)

func _person(point: Vector2, color: Color, stride := 1.0) -> void:
	_diagram.draw_rect(Rect2(point + Vector2(-7, -57), Vector2(14, 13)), color)
	_diagram.draw_rect(Rect2(point + Vector2(-9, -41), Vector2(18, 23)), color)
	_diagram.draw_line(point + Vector2(-7, -36), point + Vector2(-17, -26), color, 5.0, true)
	_diagram.draw_line(point + Vector2(7, -36), point + Vector2(18, -32), color, 5.0, true)
	_diagram.draw_line(point + Vector2(-5, -19), point + Vector2(-13 * stride, 3), color, 6.0, true)
	_diagram.draw_line(point + Vector2(5, -19), point + Vector2(13 * stride, 3), color, 6.0, true)

func _mark(point: Vector2, color: Color) -> void:
	_diagram.draw_line(point - Vector2(4, 4), point + Vector2(4, 4), color, 3.0, true)
	_diagram.draw_line(point - Vector2(-4, 4), point + Vector2(-4, 4), color, 3.0, true)
