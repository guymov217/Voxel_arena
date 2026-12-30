extends Node
## Step the portrait at a fixed rate, independent of the test machine's frame rate.
const Menu = preload("res://scripts/ui/menu.gd")
const STEP := PI / 4.0
var t

func _settle(menu: Menu) -> void:
	for i in 60:
		menu._advance_hero_turn(1.0 / 60.0)

func _facing(hero: Fighter) -> Vector3:
	hero.draw_now()
	return (hero.head.draw_turn * hero.head.global_transform).basis.z

func _press(menu: Menu, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	menu._input(e)

func test_turning_the_gladiator_and_leaving_mid_drag() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1440, 810)
	vp.disable_3d = true
	add_child(vp)
	var menu := Menu.new()
	menu.backdrop_off = true
	vp.add_child(menu)
	menu.show_screen("gladiator")
	for i in 3:
		await get_tree().process_frame
	var stage := Match.new()
	vp.add_child(stage)
	menu.backdrop = stage
	menu._dress_hero()
	var start := _facing(stage.hero)
	var body := stage.hero.torso.global_transform
	menu._turn_hero(STEP)
	menu._advance_hero_turn(1.0 / 60.0)
	t.check(menu.hero_turn > 0.0 and menu.hero_turn < STEP, "the first frame starts a turn without jumping")
	_settle(menu)
	t.check(absf(menu.hero_turn - STEP) < 0.001, "one button turns exactly 45 degrees")
	t.check(stage.hero.torso.global_transform.is_equal_approx(body), "turning the drawing leaves the rigid bodies still")
	var turned := start.rotated(Vector3.UP, STEP)
	t.check(_facing(stage.hero).distance_to(turned) < 0.001, "the visible head follows the turn")
	menu.portrait_group = 1
	menu._dress_hero()
	t.check(_facing(stage.hero).distance_to(turned) < 0.001, "redressing neither loses nor doubles the turn")
	for i in 4:
		menu._turn_hero(STEP)
		_settle(menu)
	t.check(_facing(stage.hero).distance_to(start.rotated(Vector3.UP, 5 * STEP)) < 0.001, "turns stay aligned across 180 degrees")

	var outside := Vector2(1200, 400)
	var motion := InputEventMouseMotion.new()
	motion.position = outside
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.relative = Vector2(25, 0)
	_press(menu, menu.panel.get_global_rect().get_center(), true)
	menu._input(motion)
	_settle(menu)
	t.check(absf(angle_difference(menu.hero_turn, 5 * STEP)) < 0.001, "a drag started over the controls is ignored")
	_press(menu, outside, true)
	for i in 3:
		menu._input(motion)
	_press(menu, outside, false)
	menu._input(motion)
	_settle(menu)
	t.check(absf(angle_difference(menu.hero_turn, 5 * STEP + 75 * 0.012)) < 0.001, "drag samples add up and stop at release")
	menu._turn_hero(-STEP)
	menu._advance_hero_turn(1.0 / 60.0)
	var partial := menu.hero_turn
	_press(menu, outside, true)
	motion.relative.x = 1.0
	menu._input(motion)
	_settle(menu)
	t.check(absf(angle_difference(menu.hero_turn, partial + 0.012)) < 0.001, "a drag takes over from a button at the visible angle")
	menu._input(motion)
	menu.backdrop = null
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	menu._input(esc)
	t.eq(menu.screen, "main", "Esc exits even during a drag")
	menu.show_screen("gladiator")
	menu._input(motion)
	_settle(menu)
	t.check(not menu._drag_turn and is_zero_approx(menu.hero_turn), "no drag or pending turn survives re-entry")
	vp.queue_free()
	await get_tree().process_frame

func test_frozen_portrait_rotates_every_frame_without_reversing() -> void:
	var stage := Match.new()
	add_child(stage)
	stage.set_process(false)
	stage.set_physics_process(false)
	var old := Fighter.process_in_headless
	Fighter.process_in_headless = true
	var hero := stage.add_hero(Vector3(3, 0, -9), 0.3, {"armor": ["cape", "hair_crop"]}, Color.RED, null, true)
	stage._freeze_hero(true)
	# In headless mode some meshes are skipped. Track a node drawn with
	# each mesh so this test checks the final interpolated pose too.
	var markers := {}
	for p: VoxelPart in hero.parts:
		var marker := Node3D.new()
		marker.top_level = true
		p.add_child(marker)
		p.draw_with.append(marker)
		markers[p] = marker
	for i in 5:
		await get_tree().process_frame
	var pivot := hero.torso.global_position
	var pose := {}
	for p: VoxelPart in hero.parts:
		pose[p] = markers[p].global_position
	var peak := 0.0
	for i in 48:
		var angle := minf(i * 0.18, TAU)
		stage.set_hero_turn(angle)
		await get_tree().process_frame
		var r := Basis(Vector3.UP, angle)
		for p: VoxelPart in hero.parts:
			var expected: Vector3 = pivot + r * (pose[p] - pivot)
			var actual: Vector3 = markers[p].global_position
			peak = maxf(peak, actual.distance_to(expected))
	Fighter.process_in_headless = old
	t.check(peak < 0.0001, "the entire pose turns and holds together (max drift %.6f m)" % peak)
	stage.queue_free()
	await get_tree().process_frame

func test_title_gladius_stays_inside_frame_during_idle_and_camera_sway() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.disable_3d = true
	add_child(vp)
	var menu := Menu.new()
	menu.backdrop_off = true
	vp.add_child(menu)
	var stage := Match.new()
	vp.add_child(stage)
	menu.backdrop = stage
	menu._dress_hero()
	var man := stage.hero
	var w: Weapon = man.weapons.R
	var tip := w.tip_world()
	for size in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(2520, 1080)]:
		vp.size = size
		var frame := menu._hero_cam()
		var closest := 1.0
		for i in 340:
			man._seat_drawing(false, 0.1)
			var time := i * 0.1
			var eye: Vector3 = frame.pos + Vector3(sin(time * 0.23) * 0.12, sin(time * 0.31) * 0.05, 0)
			var view := Transform3D(Basis.IDENTITY, eye).looking_at(frame.look).affine_inverse()
			var pt: Vector3 = view * (w.draw_turn * tip + w.draw_shift)
			var half_height := -pt.z * tan(deg_to_rad(frame.fov) / 2.0)
			var margin := 0.5 - maxf(pt.y, pt.x / Vector2(size).aspect()) / (2.0 * half_height)
			closest = minf(closest, margin)
		t.check(closest > 0.02, "the blade tip keeps a margin on %s (%s)" % [size, closest])
	vp.queue_free()
