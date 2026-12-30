extends Node

## Exercise the editor via the real viewport input path, including the
## SubViewportContainer, button hit testing, keyboard focus and ray casts.
var t
const Forge = preload("res://scripts/ui/forge.gd")

func _open(d: Dictionary):
	var host := Control.new()
	host.size = Vector2(1600, 900)
	add_child(host)
	var f := Forge.new()
	host.add_child(f)
	f.workshop = true
	f.free_build = true
	f.open(d, 0, func(_d, _c): pass)
	f._show_mode("voxels")
	return f

func _settle() -> void:
	for i in 5:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

func _point(pos: Vector2, delta := Vector2.ZERO, mask := 0) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	motion.relative = delta
	motion.button_mask = mask
	get_viewport().push_input(motion, true)

func _button(pos: Vector2, button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = pos
	e.global_position = pos
	e.pressed = pressed
	e.button_mask = (1 << (int(button) - 1)) if pressed else 0
	get_viewport().push_input(e, true)

func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_point(pos)
	_button(pos, button, true)
	_button(pos, button, false)

func _key(code: Key, ctrl := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	key.ctrl_pressed = ctrl
	get_viewport().push_input(key, true)
	key.pressed = false
	get_viewport().push_input(key, true)

func _check_centre(f, tag: String) -> void:
	var actions: Array = f.layout.tools.get_child(1).get_children()
	actions.append_array([f.layout.focus_button, f.layout.frame_button, f.undo_button, f.redo_button])
	for b in f.tool_bar.find_children("*", "Button", true, false):
		if b.has_meta("move"):
			actions.append(b)
	for button in actions:
		t.check(button.icon == null and not button.text.is_empty(), tag + " named action " + button.name)
	var area: Rect2 = f.layout.workspace
	var center: Vector2 = f.cam.unproject_position(f.focus)
	t.check(area.get_center().distance_to(center) < 2, tag + " centred on clear canvas " + str(center) + " in " + str(area))
	var clear := true
	for p in f.cells:
		var at: Vector2 = f.cam.unproject_position(Vector3(p) * Data.weapon_voxel)
		clear = clear and area.has_point(at)
	t.check(clear, tag + " the entire model clears the controls")
	for c in [f.layout.left, f.layout.readout, f.layout.tools, f.layout.materials, f.layout.navigation]:
		if c.is_visible_in_tree():
			t.check(not c.get_global_rect().intersects(area), tag + " centre stays clear of " + str(c.name))

func test_twist_text_matches_the_comparison_panel() -> void:
	var f = _open(Data.preset("gladius"))
	for base in ["axe", "bow"]:
		f.rng.seed = 104
		f._pick_base("w:" + base)
		for ware in f.mode_box.get_node("Wares").get_children():
			t.check(ware.icon == null and not ware.text.is_empty(), base + " named base")
		f._toggle_twists()
		var before: Dictionary = f._trial([], f.rng.seed)
		var figures: Dictionary = Forge.bars_of(before).now
		var cards: Control = f.mode_box.get_child(0)
		var changes := 0
		for i in f.dealt.size():
			var b: Button = cards.get_child(i)
			var after: Dictionary = Forge.bars_of(f._trial([f.dealt[i]], f.rng.seed)).now
			var details: Label = b.get_child(0)
			for row in ForgeLib.bar_rows(before).slice(0, 3):
				var delta := roundi(Forge.pin_delta(after[row[0]], figures[row[0]]))
				if delta != 0:
					var expected := "%s %+d%%" % [Loc.t(row[1]), delta]
					t.check(details.text.contains(expected) and b.tooltip_text.contains(expected), base + " twist shows " + expected)
					changes += 1
			if base == "bow":
				t.eq(details.text, Loc.t(ForgeLib.MODIFIERS[f.dealt[i]].blurb), "elemental arrows explain their effect")
		if base == "bow":
			t.eq(changes, 0, "elemental arrows must not invent changes to the bars")
		else:
			t.check(changes > 0, base + " previews at least one change")
	f.get_parent().free()

func test_armour_palette_and_actions_at_large_scale() -> void:
	var host := Control.new()
	host.size = Vector2(1066, 600)
	add_child(host)
	var bench := ArmourForge.new()
	host.add_child(bench)
	bench.open(Armory.design_piece("torso", "iron", 0.0, 1.0, false, false, ""), "torso", func(_d): pass)
	await _settle()
	for angle in [0.0, PI, PI / 2]:
		bench.orbit = Vector2(angle, 0.0)
		bench._place_camera()
		t.eq(bench._front_tag.visible, angle == 0.0, "front label only from the front")
		t.eq(bench._back_tag.visible, angle == PI, "back label only from the back")
	var actions: Control = bench.find_child("BenchActions", true, false)
	t.check(host.get_global_rect().encloses(actions.get_global_rect()) and actions.size.y > 28, "armour actions remain reachable")
	t.check(host.get_global_rect().encloses(bench.vp.get_parent().get_global_rect()), "armour model fits the largest UI")
	for b in bench.find_children("*", "Button", true, false):
		if b is CheckBox:
			t.check(b.size.y < 64, "palette cannot stretch mirror controls")
		elif b.has_meta("paint"):
			t.check(host.get_global_rect().encloses(b.get_global_rect()), "paint swatch available")
	host.free()

func test_selection_workspace_does_not_cover_the_model() -> void:
	var d: Dictionary = Data.preset("gladius").duplicate(true)
	# A long design in depth projects across the screen at a quarter turn.
	for cell in d.voxels:
		var y = cell[1]
		cell[1] = cell[2]
		cell[2] = y
	var f = _open(d)
	f.orbit = Vector2(PI / 2, 0.16)
	f._frame()
	f.tool = "select"
	f._sel_all()
	for sz in [Vector2(1600, 900), Vector2(1280, 720), Vector2(1066, 600)]:
		f.get_parent().size = sz
		for focused in [false, true]:
			f.layout.set_focus_view(focused)
			await _settle()
			var tag := "%s focus %s" % [sz, focused]
			var ctx: Control = f.tool_bar.get_child(0).get_child(1)
			t.check(f.get_rect().encloses(ctx.get_global_rect()), tag + " transform row inside viewport")
			t.check(not ctx.get_global_rect().intersects(f.layout.workspace), tag + " transform row above model")
			t.check(f.layout.workspace.size.y >= sz.y * 0.46, tag + " editing surface retains height")
			_check_centre(f, tag)
	f.get_parent().free()

func test_pointer_editing_and_shortcuts() -> void:
	var f = _open(Data.preset("gladius"))
	f.get_parent().size = Vector2(1066, 600)
	await _settle()
	for full in [false, true]:
		if full:
			_click(f.layout.focus_button.get_global_rect().get_center())
			await _settle()
			t.check(f.layout.focused and not f.layout.readout.is_visible_in_tree(), "collapse the panels by pointer")
		var before: Dictionary = f.cells.duplicate(true)
		var point: Vector2 = f.layout.workspace.get_center()
		for cell in f.cells:
			var pos: Vector2 = f.cam.unproject_position(Vector3(cell) * Data.weapon_voxel)
			if f._aim(pos).get("hit") != null and pos.distance_to(f.layout.workspace.get_center()) < 50:
				point = pos
				break
		_click(point)
		await _settle()
		t.check(f.cells.size() > before.size(), "left button builds directly on the model")
		_key(KEY_Z, true)
		await _settle()
		t.eq(f.cells.size(), before.size(), "one keyboard undo restores the shape")
		var orbit: Vector2 = f.orbit
		_button(point, MOUSE_BUTTON_MIDDLE, true)
		_point(point + Vector2(20, 6), Vector2(20, 6), MOUSE_BUTTON_MASK_MIDDLE)
		_button(point + Vector2(20, 6), MOUSE_BUTTON_MIDDLE, false)
		t.check(f.orbit != orbit and not f.dragging, "middle drag rotates and releases")
		var distance: float = f.dist
		_click(point, MOUSE_BUTTON_WHEEL_UP)
		t.check(f.dist < distance, "wheel zooms in")
		_key(KEY_F)
		t.check(is_equal_approx(f.dist, f.fit_dist), "F frames again")
		t.eq(f.cells.size(), before.size(), "camera motion does not edit cells")
	_key(KEY_ESCAPE)
	t.check(not f.layout.focused and f.layout.left.visible, "Esc restores panels")
	f.name_edit.grab_focus()
	_key(KEY_X)
	t.eq(f.tool, "build", "typing never switches tools")
	f.name_edit.release_focus()
	f.hide()
	_key(KEY_X)
	t.eq(f.tool, "build", "a hidden anvil ignores shortcuts")
	f.get_parent().free()

func test_save_rename_and_confirmed_delete() -> void:
	var f = _open(Data.preset("gladius"))
	f.get_parent().size = Vector2(1066, 600)
	await _settle()
	f.layout.bottom.get_node("ForgeSave").pressed.emit()
	await _settle()
	var dialog = f.prompt
	t.check(f.get_global_rect().encloses(dialog.get_node("Frame/Card").get_global_rect()), "compact save dialog fits the canvas")
	_key(KEY_X)
	t.eq(f.tool, "build", "dialog suppresses editor shortcuts")
	dialog.field.text = "   "
	dialog.field.text_changed.emit(dialog.field.text)
	t.check(dialog.accept.disabled, "blank name is rejected before saving")
	dialog.field.text = "Aurora"
	dialog.field.text_changed.emit(dialog.field.text)
	dialog.accept.pressed.emit()
	await _settle()
	t.check(f.prompt == null and f.gallery().size() == 1 and f.gallery()[0].name == "Aurora", "save closes and stores the named design")
	f._show_mode("gallery")
	f.library.duplicate_selected()
	f.library.grid.get_child(0).get_node("Pin").pressed.emit()
	f.library._rename()
	await _settle()
	dialog = f.prompt
	dialog.field.text = "aurora"
	dialog.field.text_changed.emit(dialog.field.text)
	t.check(dialog.accept.disabled, "duplicate rejected ignoring case")
	t.check(dialog.find_child("CurrentModel", true, false).has_node("ModelPreview"), "rename shows its target")
	dialog.field.text = "Dawn"
	dialog.field.text_changed.emit(dialog.field.text)
	dialog.accept.pressed.emit()
	await _settle()
	t.check(f.gallery()[0].name == "Dawn" and f.pinned.get("name") == "Dawn", "renaming updates the active pin")
	f.library._delete()
	await _settle()
	dialog = f.prompt
	t.check(f.get_global_rect().encloses(dialog.get_node("Frame/Card").get_global_rect()), "compact delete dialog fits")
	var doomed: TextureRect = dialog.find_child("CurrentModel", true, false).get_node("ModelPreview")
	t.eq(doomed.get_meta("preview_key"), "weapon:" + str(f.library.selected_design().hash()), "delete shows the selected template")
	_key(KEY_ESCAPE)
	await _settle()
	t.check(f.prompt == null and f.gallery().size() == 2, "escape cancels the deletion in place")
	f.library._delete()
	f.prompt.accept.pressed.emit()
	t.check(f.gallery().size() == 1 and f.gallery()[0].name == "Aurora" and f.pinned.is_empty(), "only the confirmed copy was removed")
	f.get_parent().free()

func test_opponents_and_last_trial_fit_above_the_estimate() -> void:
	var f = _open(Data.preset("gladius"))
	f.get_parent().size = Vector2(1066, 600)
	f.show_try_result({"hits": 3, "best": 42.0, "limbs": 1, "kills": 0}, "A gladiator")
	await _settle()
	var picker: OptionButton = f.layout.details.get_child(-1).get_child(0)
	var named := true
	for i in picker.item_count:
		named = named and picker.get_popup().get_item_icon(i) == null and not picker.get_item_text(i).is_empty()
	t.check(picker.item_count > 0 and named, "all available opponents use text labels")
	t.check(f.try_result.is_visible_in_tree() and f.try_result.text.contains("42"), "latest result is immediately available")
	t.check(f.layout.info.get_global_rect().grow(1).encloses(f.try_result.get_global_rect()), "compact screen keeps the entire result visible")
	f.get_parent().free()

func test_quick_start_after_hand_edit_keeps_list_and_actions_above_footer() -> void:
	for dim in [Vector2(1600, 900), Vector2(1280, 720), Vector2(1067, 600)]:
		var host := Control.new()
		host.size = dim
		add_child(host)
		var f := Forge.new()
		host.add_child(f)
		f.free_build = true
		f.open(Data.preset("executionerAxe"), 0, func(_d, _c): pass)
		f._show_mode("voxels")
		await _settle()
		var box: BoxMesh = f.vox_mi.multimesh.mesh
		t.check(is_equal_approx(box.size.x, Data.weapon_voxel * 0.96), "separate cells while building")
		f._show_mode("cards")
		await _settle()
		t.check(is_equal_approx(box.size.x, Data.weapon_voxel), "continuous preview")
		var panel: Rect2 = f.layout.left.get_global_rect()
		t.check(panel.end.y <= f.layout.rule.global_position.y, str(dim, " bases clear the footer ", panel))
		t.check(panel.encloses(f.layout.scroll.get_global_rect()), "list inside the standard")
		t.check(f.layout.scroll.size.y > 80, "enough space to choose a weapon")
		t.check(panel.encloses(f.layout.twists.get_global_rect()), "twists reachable")
		host.free()

func test_actual_bases_and_pinned_model_fit_in_both_list_sizes() -> void:
	var old_pin := Forge.pinned
	var f = _open(Data.preset("axe"))
	f._show_mode("cards")
	f._pin(Data.preset("axe"))
	for dim in [Vector2(1600, 900), Vector2(1067, 600)]:
		f.get_parent().size = dim
		for expanded in [false, true]:
			f.layout.expanded = expanded
			f.layout.refresh()
			await _settle()
			var wares: VBoxContainer = f.mode_box.get_node("Wares")
			for row: Button in wares.get_children():
				if row == wares.get_child(-1):
					t.check(not row.has_node("ModelPreview"), "random base has no fixed design")
					continue
				var preview := row.get_node_or_null("ModelPreview") as TextureRect
				if not t.check(preview != null, "stock model " + row.text):
					continue
				t.check(row.get_global_rect().grow(1).encloses(preview.get_global_rect()), "stock model fits " + row.text)
				t.check(row.get_theme_stylebox("normal").content_margin_left > preview.get_rect().end.x, "picture clears the name " + row.text)
				t.eq(preview.mouse_filter, Control.MOUSE_FILTER_IGNORE, "click through to choose base")
			t.eq(wares.get_child(0).get_node("ModelPreview").get_meta("preview_key"), "weapon:" + str(Data.preset("gladius").hash()), "first row is the actual stock Gladius")
			t.check(f.bars.get_global_rect().encloses(f.pin_preview.get_global_rect()), "comparison thumbnail fits the chart")
			t.eq(f.pin_preview.get_meta("preview_key"), "weapon:" + str(Forge.pinned.design.hash()), "comparison uses pinned snapshot")
	f._unpin()
	t.check(not f.bars.has_node("ModelPreview"), "unpin removes the comparison picture")
	f.get_parent().free()
	Forge.pinned = old_pin

func test_overwrite_preview_tracks_matching_name_and_preserves_current_model() -> void:
	var f = _open(Data.preset("gladius"))
	var designs := [Data.preset("axe"), Data.preset("mace")]
	Save.set_value("forge_gallery", designs)
	f.get_parent().size = Vector2(1067, 600)
	f._ask_save()
	var dialog = f.prompt
	var live: TextureRect = dialog.find_child("CurrentModel", true, false).get_node("ModelPreview")
	t.eq(live.get_meta("preview_key"), "weapon:" + str(f._design_now().hash()), "preview the actual working model")
	for d in designs:
		dialog.field.text = d.name.to_upper()
		dialog.field.text_changed.emit(dialog.field.text)
		await _settle()
		var old: TextureRect = dialog.overwrite.get_node("ModelPreview")
		t.eq(old.get_meta("preview_key"), "weapon:" + str(d.hash()), "replace the matching design only")
		t.check(old.is_visible_in_tree() and not old.get_global_rect().intersects(live.get_global_rect()), "saved and current models side by side")
		t.check(f.get_global_rect().encloses(dialog.get_node("Frame/Card").get_global_rect()), "compact comparison fits")
	dialog.field.text = "A new design"
	dialog.field.text_changed.emit(dialog.field.text)
	t.check(not dialog.overwrite.visible and not dialog.overwrite.has_node("ModelPreview"), "new name clears stale preview")
	dialog.canceled.emit()
	f.get_parent().free()

func test_workshop_navigation_and_handling_by_pointer() -> void:
	var f = _open(Data.preset("longsword"))
	for sz in [Vector2(1600, 900), Vector2(1066, 600)]:
		f.get_parent().size = sz
		await _settle()
		for index in [0, 2, 1]:
			var tab: Button = f.mode_row.get_child(index)
			_click(tab.get_global_rect().get_center())
			await _settle()
			t.eq(f.mode, tab.get_meta("mode"), "banner tab opens its own workspace")
		var ui = f.layout
		t.check(ui.standard.get_global_rect().encloses(ui.tools.get_global_rect()), "all six tools stay on the standard")
		t.check(ui.tools.get_child(1).columns == 1, "one tool per row")
		t.check(ui.scroll.global_position.x >= ui.workspace.end.x, "handling leaves the middle free")
		for i in [0, 1]:
			var hand: Button = f.mode_box.get_child(1).get_child(i)
			t.check(ui.scroll.get_global_rect().grow(1).encloses(hand.get_global_rect()), "handling is visible without scrolling")
			_click(hand.get_global_rect().get_center())
			await _settle()
			t.eq(f.design.twoHanded, i == 1, "pointer changes handling")
		_click(ui.tools.get_child(1).get_child(3).get_global_rect().get_center())
		await _settle()
		t.check(f.tool == "hand" and f.mode_box.has_node("HandSlot"), "move hand reveals the second grip")
		_click(ui.tools.get_child(1).get_child(0).get_global_rect().get_center())
		await _settle()
		_click(ui.chips.get_node("bronze").get_global_rect().get_center())
		await _settle()
		t.check(f.tool == "build" and f.mat == "bronze", "the central palette selects the active material")
	f.get_parent().free()
