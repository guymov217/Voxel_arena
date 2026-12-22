extends Node
## Check the real Control hierarchy at the normal and largest interface sizes.
## Physical output size is independent of the logical canvas used for input.
var t
const Forge := preload("res://scripts/ui/forge.gd")

func _open(dimensions: Vector2, shop := false):
	var host := Control.new()
	host.size = dimensions
	add_child(host)
	var forge := Forge.new()
	host.add_child(forge)
	forge.workshop = not shop
	forge.free_build = not shop
	forge.scratch = shop
	forge.open(Data.preset("gladius").duplicate(true), 9000, func(_d, _c): pass)
	return forge

func _settle() -> void:
	for i in 4:
		await get_tree().process_frame

func _check(f, tag: String) -> void:
	await _settle()
	var screen: Rect2 = f.get_global_rect().grow(1.0)
	var panels := [f.layout.title, f.mode_row, f.layout.back, f.layout.left, f.layout.readout, f.layout.bottom]
	if f.tool_bar.visible:
		panels.append(f.tool_bar)
	if f.lesson_card:
		panels.append(f.lesson_card)
	for i in panels.size():
		var c: Control = panels[i]
		t.check(screen.encloses(c.get_global_rect()), "%s %s fits the canvas %s in %s" % [tag, c.name, c.get_global_rect(), screen])
		for j in i:
			var other: Control = panels[j]
			t.check(not c.get_global_rect().grow(-1).intersects(other.get_global_rect()), "%s %s and %s stay separate" % [tag, c.name, other.name])
	t.check(f.side_box.size.x <= f.layout.scroll.size.x + 1.0, "%s tools fit without horizontal scrolling" % tag)
	t.check(f.layout.right.size.x <= f.layout.info.size.x + 1.0, "%s stats fit without horizontal scrolling" % tag)
	t.check(f.layout.submit.is_visible_in_tree() and f.layout.submit.size.y > 30, "%s primary action is accessible" % tag)
	t.eq(f.view_box.size, f.size, "%s full-size view and editing surface" % tag)
	if not f.free_build:
		var badge: Control = f.price_badge.get_parent()
		t.check(badge.is_visible_in_tree() and f.layout.readout.get_global_rect().grow(1).encloses(badge.get_global_rect()),
				"%s keeps the charge visible even when the panel scrolls" % tag)
	if f.tool_bar.visible:
		var first_y: float = f.tool_bar.get_rect().end.y
		var last_y: float = f.layout.rule.position.y
		var in_view := true
		for cell in f.cells:
			var px: Vector2 = f.cam.unproject_position(Vector3(cell) * Data.weapon_voxel)
			in_view = in_view and px.y >= first_y and px.y <= last_y
		t.check(in_view, "%s stock model clears both toolbar and footer" % tag)

func test_real_forge_transitions_across_design_and_workbench() -> void:
	var pin := Forge.pinned
	Forge.pinned = {}
	var f = _open(Vector2(1600, 900))
	await _check(f, "quick")
	t.check(f.mode_box.has_node("Wares") and not f.layout.twists.disabled, "a stock design accepts twists")
	var wares: Node = f.mode_box.get_node("Wares")
	t.eq(wares.get_child_count(), Arms.bases().size() + 1, "all original bases plus a random design")
	t.check(wares.get_child(0).button_pressed and f.base_key.is_empty(), "stock preview does not skip the lesson's first step")
	var initial: Dictionary = f.cells.duplicate(true)
	f.layout.twists.pressed.emit()
	t.check(f._twists_open and not f.dealt.is_empty(), "twists opened directly from the stock preview")
	t.eq(f.cells, initial, "viewing twists does not change the model")
	await _check(f, "twists")
	f._toggle_twists()
	await _settle()
	var last: Control = f.mode_box.get_node("Wares").get_child(-1)
	f.layout.scroll.ensure_control_visible(last)
	await _settle()
	t.check(f.layout.scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()), "last available base scrolls into view")
	f._pin_toggle()
	f._pick_base("w:axe")
	t.check(f.pin_button.text == "Unpin" and Forge.pinned.name == "Gladius", "base change preserves pinned design")
	f._show_mode("voxels")
	f.tool = "select"
	f._sel_all()
	await _check(f, "selection")
	f._toggle_details()
	t.check(f.try_result.get_parent().visible and not f.bars.is_visible_in_tree(), "details replace the bars in their own space")
	f._show_mode("gallery")
	await _check(f, "gallery")
	f.get_parent().free()
	Forge.pinned = pin

func test_largest_scale_keeps_shop_and_tools_available_in_translation() -> void:
	var was := Loc.code()
	for lang in ["en", "de", "ru", "ja"]:
		Loc.apply(lang)
		var f = _open(Vector2(1066, 600), true)
		await _check(f, lang + " shop")
		f._show_mode("voxels")
		f.tool = "select"
		f._sel_all()
		await _check(f, lang + " select")
		f._toggle_details()
		await _check(f, lang + " options")
		f._toggle_details()
		f.start_lesson()
		await _check(f, lang + " lesson")
		f.get_parent().free()
	Loc.apply(was)

func test_party_venom_description_fits_the_small_forge() -> void:
	var was := Loc.code()
	for lang in ["en", "de", "fr", "ru", "ja"]:
		Loc.apply(lang)
		var f = _open(Vector2(1066, 600), true)
		f._pick_base("w:bow")
		if not f._twists_open:
			f._toggle_twists()
		await _settle()
		var index: int = f.dealt.find("poisonArrows")
		t.check(index >= 0, lang + " venom twist offered")
		if index >= 0:
			var b: Button = f.mode_box.get_child(0).get_child(index)
			var summary: Label = b.get_child(0)
			var text := Loc.t(ForgeLib.MODIFIERS.poisonArrows.blurb)
			t.eq(summary.text, text, lang + " dose limit shown directly on the card")
			t.eq(b.tooltip_text, text, lang + " matching tooltip")
			t.check(b.get_global_rect().grow(1).encloses(summary.get_global_rect()), lang + " description fits")
			t.check(summary.position.y >= b.get_theme_font("font").get_height(b.get_theme_font_size("font_size")), lang + " clear of title")
		f.get_parent().free()
	Loc.apply(was)
