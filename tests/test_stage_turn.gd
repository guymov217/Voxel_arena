extends Node
## The man in the fitting (the armour shop, the armour bench, the physician's) is only turned (the owner: "turning the player in the shop's armour fitting works badly: when he zooms in, the
## zoom goes into the body, and it can't really be controlled"; "better that it can only be turned, and that's it"): the wheel does not bring him nearer, a drag up or down does not tilt the
## view, and he does not turn by himself; a drag sideways turns him. A weapon on the smith's stand is shown as before (the wheel, the tilt, the slow turn).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _wheel(s: Stage3D, up: bool, n: int) -> void:
	for i in n:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		s._on_input(e)

func _drag(s: Stage3D, rel: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	s._on_input(press)
	var mv := InputEventMouseMotion.new()
	mv.relative = rel
	s._on_input(mv)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	s._on_input(up)

func _stage(opts: Dictionary) -> Stage3D:
	var s := Stage3D.new()
	add_child(s)
	s.size = Vector2(420, 320)
	var thing := MeshInstance3D.new()
	thing.mesh = BoxMesh.new()
	s.show_model(thing, opts)
	return s

func test_the_man_in_the_fitting_is_only_turned() -> void:
	var s := _stage({"box": ArmourStage.MAN_BOX, "centre": false, "orbit": true, "stand": "plinth", "yaw": 0.0, "pitch": 0.08, "spin": 0.0, "turn_only": true})
	await _steps(3)
	var z0 := s.zoom
	var p0 := s.pitch
	var y0 := s.yaw
	_wheel(s, true, 12)
	_wheel(s, false, 3)
	t.check(s.zoom == z0, "the wheel does not bring him nearer (zoom %.2f)" % s.zoom)
	_drag(s, Vector2(60, 45))
	t.check(s.yaw > y0 + 0.5, "a drag sideways turns him (%.2f rad)" % (s.yaw - y0))
	t.check(is_equal_approx(s.pitch, p0), "a drag up or down does not tilt the view (%.3f)" % s.pitch)
	var y1 := s.yaw
	await _steps(150)
	t.check(is_equal_approx(s.yaw, y1), "let go, he stands as he was turned (%.3f rad since)" % (s.yaw - y1))
	s.queue_free()

func test_the_fitting_views_are_turn_only() -> void:
	var a := ArmourStage.make("")
	t.check(a.stage.spin == 0.0 and a.spin == 0.0, "the fitting's man does not turn by himself")
	add_child(a.frame)
	add_child(a)
	a.dress([])
	var waited := 0
	while a.stage.model == null and waited < 600:
		await get_tree().process_frame
		waited += 1
	t.check(a.stage.model != null and a.stage.turn_only, "dressed, his view is turned only (made %s, turn only %s)" % [str(a.stage.model != null), str(a.stage.turn_only)])
	a.queue_free()
	a.frame.queue_free()
	await _steps(2)

func test_a_weapon_on_the_stand_is_shown_as_before() -> void:
	var s := _stage({"spin": 0.45})
	await _steps(3)
	var z0 := s.zoom
	var p0 := s.pitch
	_wheel(s, true, 4)
	t.check(s.zoom < z0, "the wheel brings a weapon nearer (%.2f)" % s.zoom)
	_drag(s, Vector2(10, 40))
	t.check(s.pitch > p0, "a drag down tilts the view onto it")
	s.queue_free()
	await _steps(2)
