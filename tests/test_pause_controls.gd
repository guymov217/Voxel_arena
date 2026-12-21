extends Node
## Use the actual Viewport event route. A direct call to Menu would pass even
## if its pause sheet could not receive any events while the tree was paused.
const Menu = preload("res://scripts/ui/menu.gd")
var t

func _joy(button: JoyButton, down := true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = down
	return event

func _escape() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	return e

func _tap(e: InputEvent) -> void:
	get_viewport().push_input(e, true)
	e.pressed = false
	get_viewport().push_input(e, true)

func test_pause_returns_control_once_offline_and_in_a_room() -> void:
	var was_keys := StationKit.keys_on
	var was_pad := PlayerInput.pad_prompts
	var mouse := Input.mouse_mode
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.visible = false
	var m := Match.new()
	m.mode = "training"
	menu.add_child(m)
	m.set_physics_process(false)
	m.set_process(false)
	menu.match_ = m
	var pin := PlayerInput.new()
	m.input = pin
	m.add_child(pin)
	var transport := Net.transport
	for online in [false, true]:
		Net.transport = "test" if online else ""
		t.eq(Net.active(), online, "test transport")
		_tap(_joy(JOY_BUTTON_B))
		t.check(menu.pause_layer == null, "B is a kick, never opens pause")
		for i in 20:
			pin._edges.jump = true
			pin.throw_charge = 0.8
			_tap(_escape() if i % 2 == 0 else _joy(JOY_BUTTON_START))
			await get_tree().process_frame
			t.check(menu.pause_layer != null and not pin.enabled, "pause takes local input %d" % i)
			t.check(get_tree().paused != online, "only the offline clock stops %d" % i)
			t.check(menu.pause_layer != null and menu.pause_layer.is_ancestor_of(get_viewport().gui_get_focus_owner()), "focus belongs to the sheet")
			Input.action_press("va_jump")
			Input.action_press("va_kick")
			Input.action_press("va_throw")
			var neutral := pin.sample(0.1)
			t.check(not PlayerInput.has_one_shot(neutral) and not neutral.has("charging") and not pin.held("throw"), "neutral when paused")
			_tap([_escape(), _joy(JOY_BUTTON_START), _joy(JOY_BUTTON_B), _joy(JOY_BUTTON_A)][i % 4])
			if menu.pause_layer != null:
				t.check(false, "resume failed %d" % i)
				menu._toggle_pause()
			await get_tree().process_frame
			t.check(pin.enabled and not get_tree().paused and menu.pause_layer == null, "one press resumed %d" % i)
			var inp := pin.sample(0.1)
			t.check(not PlayerInput.has_one_shot(inp) and not inp.has("charging") and not inp.kickHold and not inp.power, "no input carried out of pause")
	Net.transport = transport
	menu.match_ = null
	menu.queue_free()
	StationKit.keys_on = was_keys
	PlayerInput.pad_prompts = was_pad
	Input.mouse_mode = mouse
	await get_tree().process_frame

func test_pad_modifiers_are_exclusive_and_survive_network_packing() -> void:
	var was_pad := PlayerInput.pad_prompts
	var pin := PlayerInput.new()
	add_child(pin)
	var step := 1.0 / 60.0
	pin._input(_joy(JOY_BUTTON_BACK))
	t.check(not pin.sample(step).taunt, "taunt is deferred")
	pin._input(_joy(JOY_BUTTON_BACK, false))
	t.check(pin.sample(step).taunt and not pin.sample(step).taunt, "one tap, one taunt")
	for button in [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		pin._input(_joy(JOY_BUTTON_BACK))
		var before := pin.twist
		pin._input(_joy(button))
		var gesture := pin.sample(step)
		var remote := PlayerInput.unpack(PlayerInput.pack(gesture))
		t.check(not remote.grab and not remote.shove and not remote.taunt and not remote.throw and remote.thrust == 0.0 and not gesture.has("charging"), "base action consumed")
		t.eq(remote.grip, button == JOY_BUTTON_Y, "only Back+Y toggles grip")
		t.eq(remote.swap, button == JOY_BUTTON_X, "only Back+X swaps")
		if button == JOY_BUTTON_LEFT_SHOULDER:
			t.check(remote.twist < before, "left shoulder turns blade back")
		if button == JOY_BUTTON_RIGHT_SHOULDER:
			t.check(remote.twist > before, "right shoulder turns blade forward")
		pin._input(_joy(JOY_BUTTON_BACK, false))
		var next := pin.sample(step)
		t.check(not PlayerInput.has_one_shot(next) and not next.has("charging"), "release modifier first with no stray action")
		pin._input(_joy(button, false))
		t.check(not PlayerInput.has_one_shot(pin.sample(step)), "release base with no stray action")
	pin._input(_joy(JOY_BUTTON_BACK))
	pin._right_stick(0, Vector2.RIGHT, 0.25)
	pin._input(_joy(JOY_BUTTON_BACK, false))
	t.check(pin.free_look.length() > 0.35 and pin.look_yaw == 0 and not pin.sample(step).taunt, "free look leaves the fighter still")
	pin._input(_joy(JOY_BUTTON_X))
	pin._input(_joy(JOY_BUTTON_X, false))
	t.check(pin.sample(step).grab, "X alone still grabs")
	pin._input(_joy(JOY_BUTTON_Y))
	t.check(pin.sample(step).has("charging"), "Y alone still aims")
	pin._input(_joy(JOY_BUTTON_Y, false))
	t.check(pin.sample(step).get("throw", false), "release Y to throw")
	pin._input(_joy(JOY_BUTTON_Y))
	pin.sample(step)
	PlayerInput.release_held()
	t.check(not PlayerInput.has_one_shot(pin.sample(step)), "Steam overlay clears a held throw without firing")
	pin.queue_free()
	PlayerInput.pad_prompts = was_pad

func test_prompts_follow_deliberate_input_and_rebinding() -> void:
	var was_pad := PlayerInput.pad_prompts
	var pin := PlayerInput.new()
	add_child(pin)
	pin.setup_actions({"grip": "KeyK"})
	pin._input(_escape())
	pin._pad_rest[0] = {JOY_AXIS_RIGHT_X: 0.24}
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_RIGHT_X
	motion.axis_value = 0.27
	pin._input(motion)
	t.eq(pin.action_label("grip"), "K", "axis noise leaves rebound key visible")
	motion.axis_value = -0.85
	pin._input(motion)
	t.eq(pin.action_label("grip"), "Back + Y", "deliberate movement switches hints")
	pin.left_handed = true
	t.check(pin.tutorial_prompt("swing").contains("LT") and pin.tutorial_prompt("guard").contains("RT"), "left-handed pad tutorial")
	pin._input(_escape())
	t.check(pin.tutorial_prompt("swing") == "" and pin.action_label("grip") == "K", "keyboard again")
	pin.setup_actions({})
	pin.queue_free()
	PlayerInput.pad_prompts = was_pad

func test_cold_pad_focus_and_guide_follow_the_last_input() -> void:
	var was_keys := StationKit.keys_on
	var was_pad := PlayerInput.pad_prompts
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	for i in 4:
		await get_tree().process_frame
	get_viewport().gui_release_focus()
	StationKit.keys_on = false
	PlayerInput.pad_prompts = false
	_tap(_joy(JOY_BUTTON_DPAD_DOWN))
	var target := get_viewport().gui_get_focus_owner()
	t.check(target != null and menu.panel.is_ancestor_of(target), "a pad can start navigating without a mouse")
	menu.show_screen("controls")
	for i in 6:
		await get_tree().process_frame
	var scroll := menu.panel.find_child("KeyScroll", true, false) as ScrollContainer
	var focused := get_viewport().gui_get_focus_owner()
	t.check(scroll and focused and scroll.is_ancestor_of(focused) and scroll.scroll_vertical > 0, "controls open on the active pad guide")
	if scroll:
		var labels := scroll.find_children("*", "Label", true, false).map(func(l): return l.text)
		for binding in ["Back + X", "Back + Y", "Back + LB / RB", "Back + R", "Start"]:
			t.check(binding in labels, binding + " is listed")
	menu.queue_free()
	StationKit.keys_on = was_keys
	PlayerInput.pad_prompts = was_pad
	await get_tree().process_frame

func test_resume_without_a_pad_keeps_first_press_and_focus_loss_cancels_holds() -> void:
	var was_pad := PlayerInput.pad_prompts
	var pin := PlayerInput.new()
	add_child(pin)
	pin.enabled = false
	pin.enabled = true
	if pin._active_pad() < 0:
		t.check(not pin._wait_triggers and not pin._pad_items_held.values().has(true), "keyboard resume leaves the first pad action available")
	pin._wait_triggers = true
	pin._pad_items_held[0] = true
	pin._guard_held_pad(-1)
	t.check(not pin._wait_triggers and pin._pad_items_held.is_empty(), "an unplugged pad leaves no stale D-pad or trigger guards")
	pin._input(_joy(JOY_BUTTON_Y))
	pin._input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
	pin._input(_joy(JOY_BUTTON_BACK))
	var active := pin.sample(0.1)
	t.check(active.has("charging") and active.thrust > 0.0, "throw and thrust active before focus loss")
	pin.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var after := pin.sample(0.1)
	t.check(not after.has("charging") and not after.get("throw", false) and after.thrust == 0.0, "lost releases do not fire or hold an attack")
	pin._input(_joy(JOY_BUTTON_X))
	pin._input(_joy(JOY_BUTTON_BACK, false))
	after = pin.sample(0.1)
	t.check(after.grab and not after.swap and not after.taunt, "a lost Back release leaves no modifier or delayed taunt")
	pin.queue_free()
	PlayerInput.pad_prompts = was_pad
