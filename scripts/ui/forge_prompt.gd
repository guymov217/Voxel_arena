extends ColorRect
## One in-game dialog for saving, renaming and deleting a template. Keeping it
## inside the viewport gives it the same interface scale and input as the anvil.
signal confirmed
signal canceled

var field: LineEdit
var accept: Button
var cancel: Button
var hint: Label
var count: Label
var body: VBoxContainer
var compact := false
var original: String
var entries: Array
var action: String
var selected: int
var bench
var total: Label
var overwrite: VBoxContainer
var overwrite_index := -1

func open(f, kind: String, d: Dictionary, i := -1) -> void:
	bench = f
	entries = f.gallery()
	selected = i
	original = str(d.get("name", "")).left(32)
	action = kind
	name = {"save":"LibrarySaveDialog", "rename":"LibraryNameDialog", "trash":"LibraryDeleteDialog"}[kind]
	color = Color("050303b5")
	f.prompt = self
	f.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	compact = f.size.y < 755
	var margin := 26 if compact else 44
	var center := CenterContainer.new()
	center.name = "Frame"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	card.name = "Card"
	card.custom_minimum_size.x = minf(f.size.x - 64.0, 790.0 if compact else 940.0)
	var plate := StationKit.plate(Color("c19458"), 1, 6, 4, Color("150f0bfc"))
	card.add_theme_stylebox_override("panel", plate)
	center.add_child(card)
	var inset := PanelContainer.new()
	var line := StationKit.plate(Color("8c6e49"), 1, margin, 2, Color("140f0bf9"))
	line.content_margin_top = 18 if compact else 29
	line.content_margin_bottom = line.content_margin_top
	inset.add_theme_stylebox_override("panel", line)
	card.add_child(inset)
	UIStyle.gradient(inset, [Color("804a2438"), Color.TRANSPARENT], [0, 1])
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 10 if compact else 15)
	inset.add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	body.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 10 if compact else 15)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(titles)
	var trail := _label((Loc.t("The forge") + "    /    " + Loc.t("My designs")).to_upper(), 15 if compact else 19, UIStyle.GOLD)
	trail.add_theme_font_override("font", UIStyle.body("bold"))
	titles.add_child(trail)
	var heading := _label({"save":"Save design", "rename":"Rename design", "trash":"Delete design"}[kind], 33 if compact else 46, UIStyle.GOLD_LIGHT)
	heading.add_theme_font_override("font", UIStyle.serif(0))
	titles.add_child(heading)
	var rule := ColorRect.new()
	rule.color = UIStyle.GOLD
	rule.custom_minimum_size = Vector2(188, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	titles.add_child(rule)
	if action == "save":
		overwrite = _model_column(header, Loc.t("Saved template"))
		overwrite.name = "SavedModel"
		overwrite.hide()
	var preview := _model_column(header, Loc.t("ON THE ANVIL") if action == "save" else "")
	preview.name = "CurrentModel"
	Thumbs.preview_weapon(preview, d, 78 if compact else 112)
	hint = _label("", 17 if compact else 22, UIStyle.TEXT)
	hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	body.add_child(hint)
	if kind != "trash":
		field = LineEdit.new()
		field.name = "TemplateName"
		field.text = original
		field.max_length = 32
		field.placeholder_text = Loc.t("Name it")
		field.accessibility_name = Loc.t("New name")
		field.add_theme_font_size_override("font_size", 20 if compact else 26)
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.text_changed.connect(_validate)
		field.text_submitted.connect(func(_text): _submit())
		var input_row := _row(true)
		input_row.add_child(field)
		count = _label("", 16 if compact else 20, UIStyle.MUTED)
		count.size_flags_horizontal = Control.SIZE_SHRINK_END
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		input_row.add_child(count)
	else:
		hint.text = Loc.t("Delete “%s” from My designs?") % original
		_entry("Saved template", original, true)
	if kind == "rename":
		_entry("Current name", original)
	else:
		var family := Arms.family(d)
		_entry("Family", Loc.t(family.capitalize()) + "    ·    " + Loc.t("%d voxels") % d.voxels.size())
	total = _entry("Remaining templates" if kind == "trash" else "My designs", "%d / %d" % [entries.size() - int(kind == "trash"), f.GALLERY_MAX])
	body.add_child(HSeparator.new())
	var buttons := HBoxContainer.new()
	body.add_child(buttons)
	cancel = UIStyle.quiet(UIStyle.button("Cancel", func(): canceled.emit()))
	cancel.focus_mode = Control.FOCUS_ALL
	buttons.add_child(cancel)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	accept = UIStyle.button({"rename":"Rename", "trash":"Delete", "save":"Save design"}[kind], _submit, true)
	accept.custom_minimum_size = Vector2(212 if compact else 276, 48 if compact else 62)
	accept.add_theme_constant_override("h_separation", 17)
	accept.focus_mode = Control.FOCUS_ALL
	buttons.add_child(accept)
	for button in [accept, cancel]:
		button.add_theme_font_size_override("font_size", 17 if compact else 23)
	var order: Array = [field, cancel, accept] if field else [cancel, accept]
	for j in order.size():
		var target: Control = order[(j + 1) % order.size()]
		var control: Control = order[j]
		control.focus_next = control.get_path_to(target)
		target.focus_previous = target.get_path_to(control)
		control.focus_neighbor_right = control.focus_next
		target.focus_neighbor_left = target.focus_previous
	confirmed.connect(_close)
	canceled.connect(_close)
	if field:
		_validate(field.text)
		field.grab_focus()
		field.select_all()
	else:
		cancel.grab_focus()

func _model_column(header: HBoxContainer, caption: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 126 if compact else 168
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(col)
	if not caption.is_empty():
		var label := _label(caption.to_upper(), 14 if compact else 17, UIStyle.GOLD)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(label)
	return col

func _label(words: String, px: int, tint: Color) -> Label:
	var l := UIStyle.label(words, px, tint)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _row(active: bool) -> HBoxContainer:
	var block := PanelContainer.new()
	var border: Color = UIStyle.GOLD if active else Color("503f30")
	var bg := Color("472e1b") if active else Color("231b147f")
	var plate := StationKit.plate(border, 1, 10 if compact else 15, 3, bg)
	plate.border_width_left = 5 if active else 1
	block.add_theme_stylebox_override("panel", plate)
	body.add_child(block)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12 if compact else 20)
	block.add_child(row)
	return row

func _entry(caption: String, value: String, active := false) -> Label:
	var row := _row(active)
	var title := _label(caption, 17 if compact else 23, UIStyle.TEXT)
	row.add_child(title)
	var result := _label(value, 17 if compact else 22, UIStyle.GOLD_LIGHT)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	result.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(result)
	return result

func _validate(value: String) -> void:
	var text := value.strip_edges()
	var match_index := -1
	for i in entries.size():
		if str(entries[i].get("name", "")).to_lower() == text.to_lower():
			match_index = i
			break
	var reason := ""
	if text.is_empty():
		reason = "Name it"
	elif action == "rename" and match_index != -1 and match_index != selected:
		reason = "Name already in use"
	elif action == "save" and match_index < 0 and entries.size() >= bench.GALLERY_MAX:
		reason = "My designs is full."
	accept.disabled = not reason.is_empty()
	count.text = "%d / 32" % value.length()
	hint.text = Loc.t(reason if accept.disabled else ("Saving with the same name updates that design." if action == "save" else "New name"))
	hint.add_theme_color_override("font_color", Color("f49c82") if accept.disabled else UIStyle.TEXT)
	if action == "save":
		# When a name already exists, show the model that would be replaced
		# beside the current shape. Typing a different name cancels this.
		if match_index != overwrite_index:
			overwrite_index = match_index
			var old := overwrite.get_node_or_null("ModelPreview")
			if old:
				overwrite.remove_child(old)
				old.queue_free()
			overwrite.visible = match_index >= 0
			if overwrite.visible:
				Thumbs.preview_weapon(overwrite, entries[match_index], 78 if compact else 112)
		total.text = "%d / %d" % [entries.size() + int(match_index < 0 and not accept.disabled), bench.GALLERY_MAX]

func _submit() -> void:
	if visible and not accept.disabled:
		confirmed.emit()

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		canceled.emit()

func _close() -> void:
	if not visible:
		return
	hide()
	bench.prompt = null
	queue_free()
