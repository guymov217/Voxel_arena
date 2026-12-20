extends Node
## Move hand used to leave a dummy second grip only two blocks away, even on a long staff.

const Forge := preload("res://scripts/ui/forge.gd")
var t

func test_a_centered_hand_on_five_blocks_in_any_axis() -> void:
	for axis: Vector3i in [Vector3i.UP, Vector3i.RIGHT, Vector3i.BACK]:
		var d := ForgeLib.empty_design()
		for i in range(-2, 3):
			var p := axis * i
			d.voxels.append([p.x, p.y, p.z, "wood", "grip"])
		d.grips = {"main": [0, 0, 0], "off": [0, -2, 0]}
		t.check(ForgeLib.fit_two_hands(d), "five blocks fit both fists along %s" % axis)
		t.check(not d.twoHanded, "the editor controls the toggle")
		d.twoHanded = true
		var g = ForgeLib.two_hand_points(d)
		t.check(g != null, "combat accepts the fitted grips")
		if g != null:
			for hand in [g.main, g.off]:
				t.check(d.voxels.any(func(v): return Vector3(v[0], v[1], v[2]) == hand), "each hand sits on a shaft block")

func test_a_wooden_shaft_built_with_crush_above_the_starter_hold() -> void:
	var d := ForgeLib.empty_design()
	ForgeLib.set_voxel(d, 0, 0, 0, "wood", "grip")
	ForgeLib.box(d, 0, 0, 1, 8, 0, 0, "wood", "blunt")
	t.check(ForgeLib.fit_two_hands(d), "the wooden shaft can be held")
	d.twoHanded = true
	t.check(ForgeLib.two_hand_points(d) != null, "the starter Hold block alone did not limit the grip")

func test_a_blade_is_not_an_extension_of_a_short_handle() -> void:
	var d := ForgeLib.empty_design()
	ForgeLib.box(d, 0, 0, 0, 2, 0, 0, "wood", "grip")
	ForgeLib.box(d, 0, 0, 3, 60, 0, 0, "steel", "edge")
	t.check(not ForgeLib.fit_two_hands(d), "no second hand on a long sharp blade")

func _button(f: Control, label: String) -> Button:
	for b: Button in f.find_children("*", "Button", true, false):
		if b.text == label and b.is_visible_in_tree():
			return b
	return null

func _press(f: Control, label: String) -> void:
	var b := _button(f, label)
	t.check(b != null and not b.disabled, "%s is available" % label)
	if b == null or b.disabled:
		return
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	b.pressed.emit()

func _check_handling(f, two: bool) -> void:
	t.eq(f.design.get("twoHanded", false), two, "handling on the design")
	for label in ["One hand", "Two hands"]:
		var b := _button(f, label)
		var expected := two if label == "Two hands" else not two
		t.check(b != null and b.button_pressed == expected, "%s reflects the design" % label)

func test_four_blocks_leave_one_hand_selected() -> void:
	var d := ForgeLib.empty_design()
	ForgeLib.box(d, 0, 0, 0, 3, 0, 0, "wood", "grip")
	var f := Forge.new()
	add_child(f)
	f.open(d, 9999, func(_d, _cost): pass)
	f._show_mode("voxels")
	var before := f._design_now()
	_press(f, "Two hands")
	_check_handling(f, false)
	t.eq(f._design_now(), before, "a failed toggle leaves the design intact")
	t.check(f.undo_stack.is_empty(), "a rejected change adds no undo step")
	f.queue_free()
	await get_tree().process_frame

func test_moved_hand_on_45_block_staff_from_anvil_to_arena() -> void:
	var taken := []
	var f := Forge.new()
	add_child(f)
	f.scratch = true
	var blank := ForgeLib.empty_design()
	ForgeLib.set_voxel(blank, 0, 0, 0, "wood", "grip")
	f.open(blank, 999999, func(d, _cost): taken.append(d))
	f._blank()
	_press(f, "Line")
	f._apply({"place": Vector3i(0, 1, 0)})
	f._apply({"place": Vector3i(0, 44, 0)})
	t.eq(f.cells.size(), 45, "the full staff is on the anvil")
	_press(f, "Move hand")
	f._apply({"hit": Vector3i(0, 13, 0)})
	f.stroke = {}
	var one := f._design_now()
	_press(f, "Two hands")
	_check_handling(f, true)
	var two := f._design_now()
	var g = ForgeLib.two_hand_points(two)
	t.check(g != null and g.main == Vector3(0, 13, 0), "the chosen main hand stays at block 13")
	_press(f, "Undo")
	_check_handling(f, false)
	t.eq(f._design_now(), one, "undo restores the one-hand grip")
	_press(f, "Redo")
	_check_handling(f, true)
	t.eq(f._design_now(), two, "redo restores both grips")
	t.check(f.mode_box.is_ancestor_of(_button(f, "Other hand")), "hand choice beside Handling")
	f.layout.set_focus_view(true)
	t.check(f.tool_bar.is_ancestor_of(_button(f, "Other hand")), "hand choice available in Focus view")
	f.layout.set_focus_view(false)
	_press(f, "Other hand")
	f._apply({"hit": Vector3i(0, 3, 0)})
	f.stroke = {}
	_press(f, "One hand")
	_press(f, "Two hands")
	_check_handling(f, true)
	var pair := {"main": [0, 13, 0], "off": [0, 3, 0]}
	t.eq(f.design.get("grips"), pair, "switching back preserves the manual off hand")
	_press(f, "Pay and take it")
	f.queue_free()
	await get_tree().process_frame
	var cleaned = Net.clean_design(taken[0]) if taken.size() == 1 else null
	t.check(cleaned != null and cleaned.get("twoHanded", false), "the host accepts the two-handed design")
	if cleaned == null:
		return
	t.eq(cleaned.get("grips"), pair, "both positions survive network validation")
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "loadout": {"main": cleaned, "off": ""}})
	var fighter: Fighter = m.me.f
	var w: Weapon = fighter.weapons.R
	t.check(fighter.two_handed and fighter.weapon_joints.L != null, "the fighter takes it in both hands")
	t.check(w != null and w.grip_main.is_equal_approx(Vector3.UP * 13 * w.vs) and w.grip_off.is_equal_approx(Vector3.UP * 3 * w.vs), "the game uses the exact grips shown in the forge")
	m.queue_free()
	await get_tree().process_frame
