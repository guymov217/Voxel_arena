extends RefCounted
## The saved templates are separate from the working design and its undo stack.
## The forge retains this controller across tabs. Only the gallery owns its extra controls.

const Art = preload("res://scripts/ui/workshop_ui.gd")
var f
var entries: Array
var index := 0
var category := ""
var active := false
var grid: GridContainer
var filter: OptionButton
var label: Label
var buy: Button
var added := []
var hidden := []
var old_heading := ""
var trial_styles := {}

func build(bench: Control) -> void:
	f = bench
	entries = f.gallery()
	if entries.is_empty():
		category = ""
		f.mode_box.add_child(UIStyle.label("Nothing saved yet", 19, UIStyle.MUTED))
		return
	index = clampi(index, 0, entries.size() - 1)
	grid = GridContainer.new()
	grid.name = "LibraryGrid"
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	f.mode_box.add_child(grid)
	grid.resized.connect(_columns)
	var types := [""]
	var counts := {"": entries.size()}
	for i in entries.size():
		var family := Arms.family(entries[i])
		counts[family] = int(counts.get(family, 0)) + 1
		if not types.has(family):
			types.append(family)
		_card(entries[i], i, family)
	if category not in types:
		category = ""
	filter = OptionButton.new()
	filter.name = "LibraryFilter"
	filter.fit_to_longest_item = false
	filter.clip_text = true
	filter.custom_minimum_size.x = 124
	filter.add_theme_font_size_override("font_size", 18)
	var symbols := []
	for family in types:
		filter.add_item(Loc.t("All types" if family == "" else String(family).capitalize()) + ("   ·   %d" % counts[family] if family != "" else ""))
		symbols.append(Art.family(family))
	Art.popup(filter.get_popup(), symbols)
	filter.custom_minimum_size.x = 150 if f.size.x >= 1310 else 115
	filter.select(types.find(category))
	filter.item_selected.connect(func(i): set_filter(types[i]))
	_attach(f.layout.left.get_node("Heading"), filter)
	_columns()

func _attach(parent: Node, child: Control, at := -1) -> void:
	parent.add_child(child)
	if at >= 0:
		parent.move_child(child, at)
	added.append(child)

func _columns() -> void:
	if is_instance_valid(grid):
		grid.columns = 2 if grid.size.x >= 355 or f.layout.left.size.x >= 390 else 1

func _card(d: Dictionary, i: int, family: String) -> void:
	var card := Button.new()
	card.name = "Design%d" % i
	card.set_meta("family", family)
	card.tooltip_text = str(d.get("name", "?"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 181
	card.pressed.connect(select.bind(i))
	grid.add_child(card)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	var picture := TextureRect.new()
	picture.name = "Thumbnail"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(picture)
	Thumbs.weapon(picture, d, "gallery:%d" % d.hash())
	var title := _text(card.tooltip_text, 18, UIStyle.TEXT)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.add_theme_font_override("font", UIStyle.serif(0))
	col.add_child(title)
	var stats := ForgeLib.compute_stats(d)
	col.add_child(_text((Loc.t("%d voxels") % d.voxels.size()) + " · %.2f kg" % stats.mass, 17, UIStyle.MUTED))
	var pin := UIStyle.quiet(UIStyle.button("Pin", func():
		if _pinned(d):
			f._unpin()
		else:
			f._pin(d)
		_marks()))
	pin.name = "Pin"
	pin.icon = UIStyle.glyph("pin", 17)
	pin.add_theme_font_override("font", UIStyle.body("medium"))
	pin.add_theme_font_size_override("font_size", 15)
	pin.tooltip_text = "Pin this design: the bars show how the weapon on the anvil compares with it"
	card.add_child(pin)
	pin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 3)

func _text(value: String, px: int, color: Color) -> Label:
	var text := UIStyle.label(value, px, color)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.clip_text = true
	return text

func _pinned(d: Dictionary) -> bool:
	var base: Dictionary = f.pinned.get("design", {})
	return not base.is_empty() and base.get("name") == d.get("name") and base.get("voxels") == d.get("voxels")

func _marks() -> void:
	for card in grid.get_children():
		var selected: bool = card.get_index() == index
		var pin: Button = card.get_node("Pin")
		var pinned := _pinned(entries[card.get_index()])
		pin.text = "Unpin" if pinned else "Pin"
		pin.tooltip_text = f.UNPIN_TIP if pinned else "Pin this design: the bars show how the weapon on the anvil compares with it"
		pin.icon = UIStyle.glyph("check" if pinned else "pin", 17)
		pin.add_theme_color_override("font_color", UIStyle.GOLD if pinned else UIStyle.MUTED)
		for state in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("46321fdb") if selected else Color("150f0cbf")
			box.border_color = UIStyle.GOLD_LIGHT if selected or state != "normal" else Color("6d5639")
			box.set_border_width_all(2 if selected else 1)
			card.add_theme_stylebox_override(state, box)

func _action(id: String, text: String, callback: Callable, n: int) -> Button:
	var b := UIStyle.quiet(UIStyle.button(text, callback))
	b.name = id
	var symbol: String = {"LibraryRename":"rename", "LibraryDuplicate":"copy", "LibraryDelete":"trash", "LibraryBuy":"cart"}[id]
	b.icon = Art.icon(symbol, 17 if f.size.x < 1310 else 22)
	b.add_theme_font_override("font", UIStyle.body("medium"))
	_attach(f.layout.bottom, b, n)
	return b

func enter() -> void:
	if entries.is_empty():
		return
	active = true
	var layout = f.layout
	layout.show_details(false)
	layout.section.text += "  ·  %d" % entries.size()
	old_heading = layout.anvil.text
	layout.anvil.text = Loc.t("PREVIEW")
	_hide(f.name_edit)
	label = UIStyle.label("", 38, UIStyle.TEXT)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_override("font", UIStyle.serif(0))
	_attach(layout.right, label, f.name_edit.get_index())
	for child in layout.bottom.get_children():
		if child is Label or child == layout.amount or child.name == "ForgeSave" or (child == layout.submit and not f.workshop):
			_hide(child)
	# Only the explicit Load commits the selection. Keep Try secondary here.
	if f.workshop:
		for state in ["normal", "hover", "pressed"]:
			var style: StyleBoxFlat = layout.submit.get_theme_stylebox(state)
			trial_styles[state] = style
			var quiet := style.duplicate() as StyleBoxFlat
			quiet.bg_color = Color("382a1d8c") if state != "normal" else Color("00000000")
			quiet.set_border_width_all(0)
			quiet.shadow_size = 0
			layout.submit.add_theme_stylebox_override(state, quiet)
	var save := UIStyle.quiet(UIStyle.button("Save current design", _save))
	save.icon = UIStyle.glyph("save", 22)
	save.name = "LibrarySave"
	save.alignment = HORIZONTAL_ALIGNMENT_LEFT
	save.add_theme_font_override("font", UIStyle.body("medium"))
	save.add_theme_font_size_override("font_size", 20)
	save.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save.size.x = layout.left.size.x
	_attach(layout.left, save)
	var hint := UIStyle.label("Select a design to compare it before loading.", 18, UIStyle.MUTED)
	hint.size.x = layout.left.size.x
	_attach(layout.left, hint)
	_action("LibraryRename", "Rename", _rename, 0)
	var copy := _action("LibraryDuplicate", "Duplicate", duplicate_selected, 1)
	copy.disabled = entries.size() >= f.GALLERY_MAX
	copy.tooltip_text = "My designs is full." if copy.disabled else ""
	var remove := _action("LibraryDelete", "Delete…", _delete, 2)
	remove.add_theme_color_override("font_color", Color("f29685"))
	if f.scratch:
		buy = _action("LibraryBuy", "Buy", _purchase, layout.bottom.get_child_count())
	var load_button := UIStyle.button("Load", func(): f._load_design(selected_design()), true)
	load_button.name = "LibraryLoad"
	load_button.icon = UIStyle.glyph("arrow", 24)
	load_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	load_button.custom_minimum_size = Vector2(168 if f.size.x < 1310 else 240, 52 if f.size.y < 755 else 64)
	_attach(layout.bottom, load_button)
	f.pin_button.pressed.connect(_marks)
	set_filter(category)
	layout.reflow()

func _hide(control: Control) -> void:
	if control.visible:
		hidden.append(control)
		control.hide()

func leave() -> void:
	if not active:
		return
	active = false
	for state in trial_styles:
		f.layout.submit.add_theme_stylebox_override(state, trial_styles[state])
	trial_styles.clear()
	f.pin_button.pressed.disconnect(_marks)
	f.layout.anvil.text = old_heading
	for control in hidden:
		control.show()
	hidden.clear()
	for control in added:
		control.get_parent().remove_child(control)
		control.queue_free()
	added.clear()
	f.framed = false
	f._rebuild()

func set_filter(value: String) -> void:
	category = value
	var first := -1
	for card in grid.get_children():
		card.visible = category.is_empty() or card.get_meta("family") == category
		if first < 0 and card.visible:
			first = card.get_index()
	if first >= 0:
		select(index if grid.get_child(index).visible else first)
	f.layout.scroll.scroll_vertical = 0

func has_selection() -> bool:
	return active and index >= 0 and index < entries.size()

func selected_design() -> Dictionary:
	return entries[index].duplicate(true) if has_selection() else {}

func select(i: int) -> void:
	if not active or i < 0 or i >= entries.size():
		return
	index = i
	var d := selected_design()
	label.text = str(d.get("name", "?"))
	var width: float = maxf(240, f.layout.right.size.x)
	var required := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	label.add_theme_font_size_override("font_size", clampi(int(38 * width / maxf(1, required)), 22, 38))
	if f.scratch:
		var price := Arms.design_price(d)
		buy.text = Loc.t("Buy · %d") % price
		buy.disabled = price > f.purse
	# Render with the forge's own material, camera, price and stats calculation.
	# Keep the editable dictionaries and selected cells untouched throughout.
	var draft: Dictionary = f.design
	var cells: Dictionary = f.cells
	var selection: Dictionary = f.sel
	f.design = d
	f.cells = {}
	f.sel = {}
	f._load_cells(d)
	f.framed = false
	f._rebuild()
	f._update_texts()
	f.taper_t = -1.0
	f.texts_due = false
	f.design = draft
	f.cells = cells
	f.sel = selection
	_marks()

func _save() -> void:
	f._ask_save()

func _purchase() -> void:
	var d := selected_design()
	if not d.is_empty() and Arms.design_price(d) <= f.purse:
		f._load_design(d)
		f._take()

func _taken(title: String, except := -1) -> bool:
	for i in entries.size():
		if i != except and str(entries[i].get("name", "")).to_lower() == title.to_lower():
			return true
	return false

func duplicate_selected() -> void:
	if not has_selection() or entries.size() >= f.GALLERY_MAX:
		return
	var d := selected_design()
	var stem := str(d.get("name", "?")).left(29)
	var n := 2
	while _taken(stem + " " + str(n)):
		n += 1
	d.name = stem + " " + str(n)
	entries.push_front(d)
	index = 0
	_store()

func rename_selected(value: String) -> bool:
	var title := value.strip_edges().left(32)
	if not has_selection() or title.is_empty() or _taken(title, index):
		return false
	var d := selected_design()
	var pinned := _pinned(d)
	d.name = title
	if pinned:
		f._pin(d)
	entries[index] = d
	_store()
	return true

func _store() -> void:
	Save.set_value("forge_gallery", entries.duplicate(true))
	f._show_mode("gallery")

func _rename() -> void:
	if f.prompt or not has_selection():
		return
	var target := selected_design()
	var dialog := preload("res://scripts/ui/forge_prompt.gd").new()
	dialog.open(f, "rename", target, index)
	dialog.confirmed.connect(func():
		if has_selection() and entries[index] == target:
			rename_selected(dialog.field.text))

func _delete() -> void:
	if f.prompt or not has_selection():
		return
	var target := selected_design()
	var dialog := preload("res://scripts/ui/forge_prompt.gd").new()
	dialog.open(f, "trash", target, index)
	dialog.confirmed.connect(func():
		if has_selection() and entries[index] == target:
			if _pinned(target):
				f._unpin()
			entries.remove_at(index)
			_store())
