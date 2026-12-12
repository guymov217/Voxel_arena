extends Node

var t

func test_every_menu_mark_renders_and_is_distinct() -> void:
	var shapes := {}
	for id in UIStyle.GLYPHS:
		var icon := UIStyle.glyph(id, 28)
		if not t.check(icon and icon.get_width() == 28 and icon.get_height() == 28, "rasterize " + id):
			continue
		t.check(UIStyle.glyph(id, 28) == icon, "reuses cached art for " + id)
		var source: String = UIStyle.GLYPHS[id]
		t.check(not shapes.has(source), "unique path for " + id)
		shapes[source] = id

func test_ctrl_shortcuts_do_not_lower_or_strafe_the_forge_camera() -> void:
	var node := Control.new()
	add_child(node)
	var k := InputEventKey.new()
	for code in [KEY_Z, KEY_Y, KEY_A]:
		k.keycode = KEY_CTRL
		k.pressed = true
		FlyCam.observe(node, k)
		t.check(FlyCam._shortcut_pending(node, 0.02, true), "camera waits for the command")
		k.keycode = code
		k.ctrl_pressed = true
		FlyCam.observe(node, k)
		k.pressed = false
		FlyCam.observe(node, k)
		for i in 20:
			t.check(FlyCam._shortcut_pending(node, 0.02, true), "no drift until Ctrl is released")
		k.keycode = KEY_CTRL
		k.ctrl_pressed = false
		FlyCam.observe(node, k)
		t.check(not FlyCam._shortcut_pending(node, 0.01, false), "release restores movement")
	k.keycode = KEY_CTRL
	k.pressed = true
	FlyCam.observe(node, k)
	for i in 10:
		FlyCam._shortcut_pending(node, 0.02, true)
	t.check(not FlyCam._shortcut_pending(node, 0.02, true), "holding Ctrl alone still moves")
	k.keycode = KEY_Z
	k.ctrl_pressed = true
	FlyCam.observe(node, k)
	t.check(not FlyCam._shortcut_pending(node, 0.01, false), "missed release on focus loss is recovered")
	node.free()
