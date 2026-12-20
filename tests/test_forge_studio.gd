extends Node
## Exercise the same control instances used for pointer and keyboard input.
var t
const Forge = preload("res://scripts/ui/forge.gd")

func _open():
	var f := Forge.new()
	add_child(f)
	f.workshop = true
	f.free_build = true
	f.open(Data.preset("gladius"), 0, func(_d, _price): pass)
	return f

func _settle() -> void:
	for i in 4:
		await get_tree().process_frame

func test_quick_start_and_tool_palette() -> void:
	var f = _open()
	await _settle()
	var ui = f.layout
	var list: VBoxContainer = f.mode_box.get_node("Wares")
	var first: float = list.get_child(0).size.y
	ui.all_bases.pressed.emit()
	await _settle()
	t.check(ui.expanded and list.get_child(0).size.y < first, "All bases opens a denser list")
	ui.shape.pressed.emit()
	await _settle()
	t.check(f.mode == "voxels" and ui.tools.is_visible_in_tree(), "Shape by hand opens the studio")
	var grid: GridContainer = ui.tools.get_child(1)
	t.eq(grid.get_child_count(), 6, "five tools and More")
	for i in 5:
		var key := InputEventKey.new()
		key.keycode = [KEY_B, KEY_X, KEY_L, KEY_H, KEY_V][i]
		t.check(f._shortcut(key) and f.tool == Forge.TOOLS[i][0], "key and active tool match")
		var b: Button = ui.tools.get_child(1).get_child(i)
		t.check(b.button_pressed and b.get_child(0).text == OS.get_keycode_string(key.keycode), "palette and shortcut badge match")
	t.check(ui.more is MenuButton and ui.more.get_popup().item_count == 5, "More retains clear and random")
	f._sel_all()
	await _settle()
	var context: Control = f.tool_bar.get_child(0).get_child(1)
	t.check(not context.get_global_rect().intersects(ui.tools.get_global_rect()), "selection controls clear the tools")
	t.check(not context.get_global_rect().intersects(ui.readout.get_global_rect()), "selection controls clear the preview")
	f.free()

func test_palette_and_material_selection_fit_both_sizes() -> void:
	var f = _open()
	f.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var ui = f.layout
	f._show_mode("voxels")
	for sz in [Vector2(1600, 900), Vector2(1066, 600)]:
		f.size = sz
		await _settle()
		var panel: Rect2 = ui.materials.get_global_rect()
		t.check(f.get_global_rect().encloses(panel), "material shelf inside screen")
		t.check(not panel.intersects(ui.left.get_global_rect()) and not panel.intersects(ui.readout.get_global_rect()), "material shelf stays between columns")
		t.check(not ui.mirror_row.get_global_rect().intersects(ui.left.get_global_rect()), "mirror below independently scrolling tools")
		t.eq(ui.chips.get_child_count(), Forge.MATS.size(), "one quick chip per material")
		for chip in ui.chips.get_children():
			t.check(panel.encloses(chip.get_global_rect()) and chip.size.x > 14 and chip.icon != null, "fully visible chip " + chip.name)
	for key in Forge.MATS:
		var chip: Button = ui.chips.get_node(key)
		chip.pressed.emit()
		t.check(chip.button_pressed and f.mat == key, "material selected " + key)
		t.check(ui.chosen.text.contains(key.to_upper()), "material caption follows selection " + key)
	f._show_mode("cards")
	t.check(not ui.materials.visible and not f.tool_bar.visible, "return to Quick start clears editor controls")
	f.free()

func test_paid_clear_has_no_plus_shortcut() -> void:
	var f = _open()
	f.free_build = false
	f._show_mode("voxels")
	var key := InputEventKey.new()
	key.keycode = KEY_PLUS
	var count: int = f.cells.size()
	t.check(f._shortcut(key) and count == f.cells.size(), "plus opens More without invoking paid Clear")
	f.layout.more.get_popup().hide()
	f.free()

func test_lesson_leaves_model_visible() -> void:
	var f = _open()
	f.set_anchors_preset(Control.PRESET_TOP_LEFT)
	f.size = Vector2(1066, 600)
	f._show_mode("voxels")
	f.tool = "select"
	f._sel_all()
	f.start_lesson()
	await _settle()
	t.check(f.layout.materials.is_visible_in_tree(), "the only material picker stays available in lessons")
	t.check(not f.layout.materials.get_global_rect().intersects(f.lesson_card.get_global_rect()), "lesson clears the material shelf")
	var context: Control = f.tool_bar.get_child(0).get_child(1)
	var upper: float = context.get_global_rect().end.y - f.global_position.y
	var lower: float = f.lesson_card.position.y
	var clear := true
	for cell in f.cells:
		var projected: Vector2 = f.cam.unproject_position(Vector3(cell) * Data.weapon_voxel)
		clear = clear and projected.y >= upper and projected.y <= lower
	t.check(clear, "model between the selection tools and the lesson card")
	var scale_with_lesson: float = f.camera_scale
	f._end_lesson()
	t.check(f.camera_scale < scale_with_lesson and f.layout.materials.visible, "leaving the lesson restores the model view and palette")
	f.free()
