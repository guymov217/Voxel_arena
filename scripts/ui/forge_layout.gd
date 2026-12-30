extends RefCounted
## Responsive controls around the live smithy. The lists, options and notes
## can scroll independently of the controls that take a design or go back.

const IVORY := Color("fff2d7")
const HAIR := Color("e0b57160")
var f
var standard: TextureRect
var title: Label
var inset := 0.0
var back: HBoxContainer
var left: VBoxContainer
var _library_size := Vector2.ZERO
var section: Label
var scroll: ScrollContainer
var twists: Button
var readout: VBoxContainer
var info: ScrollContainer
var right: VBoxContainer
var anvil: Label
var chart: MarginContainer
var details: VBoxContainer
var about: Button
var estimate: Label
var amount: Label
var rule: ColorRect
var bottom: HBoxContainer
var submit: Button
var tools: VBoxContainer
var history_row: HBoxContainer
var mirror_row: HBoxContainer
var more: Button
var materials: PanelContainer
var chips: HBoxContainer
var chosen: Label
var sample: Label
var blank: Button
var all_bases: Button
var counter: Label
var note: Label
var shape: Button
var tip: Label
var comparison: HBoxContainer
var expanded := false
var focused := false
var focus_button: Button
var frame_button: Button
var navigation: HBoxContainer
var controls_hint: Label
var workspace := Rect2()
var shade: TextureRect

func build(bench: Control) -> void:
	f = bench
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	shade = UIStyle.gradient(bench, [Color("100803db"), Color("10080366"), Color("10080300"),
			Color("10080300"), Color("100803eb"), Color("100803fa")], [0, 0.18, 0.32, 0.63, 0.79, 1])
	UIStyle.gradient(bench, [Color("100806ed"), Color("10080670"), Color("10080600"), Color("10080600"), Color("100806ec"), Color("100806ff")],
			[0, 0.08, 0.18, 0.64, 0.84, 1], true)
	standard = preload("res://scripts/ui/arena_standard.gd").new()
	standard.name = "ForgeStandard"
	standard.mouse_filter = Control.MOUSE_FILTER_STOP
	bench.add_child(standard)
	standard.draw.connect(_embroidery)
	_header()
	navigation = HBoxContainer.new()
	navigation.name = "ForgeViewControls"
	navigation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	navigation.add_theme_constant_override("separation", 22)
	f.add_child(navigation)
	focus_button = _link("Focus view", func(): set_focus_view(not focused))
	focus_button.name = "FocusView"
	focus_button.focus_mode = Control.FOCUS_NONE
	navigation.add_child(focus_button)
	frame_button = _link("F", f._frame)
	frame_button.name = "FrameModel"
	frame_button.tooltip_text = Loc.t("Frame model") + "  [F]"
	frame_button.accessibility_name = Loc.t("Frame model")
	frame_button.focus_mode = Control.FOCUS_NONE
	navigation.add_child(frame_button)
	navigation.move_child(frame_button, 0)
	controls_hint = UIStyle.label("Middle drag to rotate   ·   Shift to pan   ·   Wheel to zoom", 17, UIStyle.MUTED)
	controls_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_hint.minimum_size_changed.connect(reflow)
	f.add_child(controls_hint)
	_left_panel()
	_stats()
	_footer()
	_materials()
	# Short-lived acknowledgements and validation messages stay visible even
	# when the two columns are scrolled. An empty label has no background.
	f.cost_label = UIStyle.label("", 17, UIStyle.GOLD_LIGHT)
	f.cost_label.name = "Feedback"
	f.cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f.cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.cost_label.add_theme_color_override("font_outline_color", Color("100905"))
	f.cost_label.add_theme_constant_override("outline_size", 5)
	f.add_child(f.cost_label)
	f.cost_label.minimum_size_changed.connect(_feedback)

static func style_popup(menu: PopupMenu) -> void:
	menu.add_theme_constant_override("v_separation", 13)
	menu.add_theme_constant_override("h_separation", 13)
	menu.add_theme_font_override("font", UIStyle.body("medium"))
	menu.add_theme_font_size_override("font_size", 19)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("18110c")
	plate.border_color = Color("a37b49")
	plate.set_border_width_all(1)
	plate.set_content_margin_all(13)
	menu.add_theme_stylebox_override("panel", plate)

static func _link(text: String, action: Callable) -> Button:
	var b := UIStyle.quiet(UIStyle.button(text, action))
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_constant_override("outline_size", 0)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var st := b.get_theme_stylebox(state) as StyleBoxFlat
		st.content_margin_left = 2
		st.content_margin_right = 2
		st.content_margin_top = 6
		st.content_margin_bottom = 6
		st.bg_color = Color.TRANSPARENT
	return b

func _header() -> void:
	title = UIStyle.label("The forge", 62, UIStyle.GOLD_LIGHT)
	title.add_theme_font_override("font", UIStyle.serif(-1, 860))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color("64210d"))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	f.add_child(title)
	back = HBoxContainer.new()
	back.add_theme_constant_override("separation", 13)
	f.add_child(back)
	var leave := func(): f.done.call(null, 0)
	var key := UIStyle.button("ESC", leave)
	key.focus_mode = Control.FOCUS_NONE
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.add_theme_font_override("font", UIStyle.body("bold"))
	key.add_theme_font_size_override("font_size", 17)
	var border := StyleBoxFlat.new()
	border.bg_color = Color("1c16117a")
	border.border_color = Color(UIStyle.GOLD, 0.56)
	border.set_border_width_all(1)
	border.set_corner_radius_all(3)
	border.content_margin_left = 10
	border.content_margin_right = 10
	border.content_margin_top = 5
	border.content_margin_bottom = 5
	for state in ["normal", "hover", "pressed"]:
		key.add_theme_stylebox_override(state, border)
	back.add_child(key)
	var b := _link("Back", leave)
	if not f.workshop:
		b.tooltip_text = "Leave it as it was"
		key.tooltip_text = b.tooltip_text
	back.add_child(b)
	f.mode_row = VBoxContainer.new()
	f.mode_row.name = "ForgeTabs"
	f.add_child(f.mode_row)
	for m in [["cards", "Quick start", "Pick a base weapon and up to two twists: done in two clicks."],
			["voxels", "Shape by hand", "Add, paint and take off single blocks on the anvil."],
			["gallery", "My designs", "Weapons you saved as templates: load one onto the anvil."]]:
		var mode: String = m[0]
		var tab := _link(m[1], func():
			f._twists_open = false
			f._show_mode(mode))
		tab.toggle_mode = true
		tab.tooltip_text = m[2]
		tab.set_meta("mode", mode)
		f.mode_row.add_child(tab)
	if Armory.plate_bench_open and f.get_parent() and f.get_parent().has_method("armour_from_forge"):
		var armour := _link("Armour", func(): f.get_parent().armour_from_forge(f))
		armour.tooltip_text = "Make a piece of armour, plate by plate: where it goes, what it is made of"
		armour.set_meta("mode", "armour")
		f.mode_row.add_child(armour)
	for tab: Button in f.mode_row.get_children():
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_color_override("font_pressed_color", UIStyle.GOLD_LIGHT)
		for state in ["normal", "pressed", "hover", "hover_pressed"]:
			var style := tab.get_theme_stylebox(state)
			style.content_margin_top = 2
			style.content_margin_bottom = 2
			style.content_margin_left = 22
			style.border_width_bottom = 0

## Thin dividers, a small woven laurel and a pointer on the selected row.
func _embroidery() -> void:
	var origin: Vector2 = f.mode_row.position - standard.position
	var width: float = f.mode_row.size.x
	var line := Color("efb56e70")
	var gap := 16 if f.mode == "voxels" and standard.size.y > 690 else 8
	standard.draw_rect(Rect2(origin.x, origin.y - gap, width, 1), line)
	standard.draw_rect(Rect2(origin.x, origin.y + f.mode_row.size.y + gap, width, 1), line)
	for tab: Button in f.mode_row.get_children():
		if tab.button_pressed:
			var y := origin.y + tab.get_rect().get_center().y
			for i in 4:
				standard.draw_rect(Rect2(origin.x + i * 3, y - 8 + i * 2, 3, 16 - i * 4), UIStyle.GOLD_LIGHT)
	if f.mode != "voxels":
		return
	if is_instance_valid(mirror_row) and mirror_row.visible:
		var y: float = mirror_row.global_position.y - standard.global_position.y - 8
		standard.draw_rect(Rect2(origin.x, y, width, 1), line)
	var center := Vector2(standard.size.x * 0.5, title.position.y - 10)
	standard.draw_set_transform(center, 0, Vector2.ONE * clampf(standard.size.y / 1100, 0.45, 1.0))
	for side in [-1, 1]:
		for i in 7:
			var x: int = side * (i + 1) * 6
			var y := -int(pow(i * 0.62, 2))
			standard.draw_rect(Rect2(x, y, 4, 3), Color("bb763a"))
			standard.draw_rect(Rect2(x + side * 3, y - 2, 4, 3), UIStyle.GOLD)
			if i % 2:
				standard.draw_rect(Rect2(x - side * 2, y - 7, 4, 6), UIStyle.GOLD)
				standard.draw_rect(Rect2(x + side * 5, y + 2, 6, 4), UIStyle.GOLD)
	standard.draw_rect(Rect2(-3, -14, 8, 8), UIStyle.GOLD)
	standard.draw_set_transform(Vector2.ZERO)


static func _scroll(parent: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.follow_focus = true
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.add_theme_constant_override("horizontal_scrollbar_separation", 4)
	var bar := s.get_v_scroll_bar()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(UIStyle.GOLD, 0.45)
	st.content_margin_left = 2
	st.content_margin_right = 2
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, st)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(UIStyle.GOLD, 0.07)
	track.content_margin_left = 2
	track.content_margin_right = 2
	bar.add_theme_stylebox_override("scroll", track)
	parent.add_child(s)
	return s

static func _column(parent: Control, gap := 6) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	return box

static func _heading(text: String) -> Label:
	var l := UIStyle.label(text, 18, UIStyle.GOLD)
	var face := FontVariation.new()
	face.base_font = UIStyle.body("bold")
	face.spacing_glyph = 2
	l.add_theme_font_override("font", face)
	return l

func _left_panel() -> void:
	left = _column(f, 12)
	left.name = "ForgeLibrary"
	left.minimum_size_changed.connect(_fit_library)
	var row := heading("CHOOSE A BASE")
	row.name = "Heading"
	left.add_child(row)
	section = row.get_child(-1)
	scroll = _scroll(left)
	scroll.resized.connect(_size_wares)
	f.side_box = _column(scroll, 10)
	f.side_box.theme = f._compact_theme()
	f.mode_box = _column(f.side_box, 8)
	var fresh: Array = f._from_nothing()
	if not fresh.is_empty():
		blank = UIStyle.button(fresh[0], fresh[1])
		blank.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blank.custom_minimum_size.y = 42
		f.side_box.add_child(blank)
	all_bases = _link("All bases", func():
		expanded = not expanded
		refresh()
		scroll.scroll_vertical = 0)
	all_bases.alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.add_child(all_bases)
	var line := HSeparator.new()
	line.name = "Divider"
	left.add_child(line)
	twists = _link("Choose twists", f._toggle_twists)
	twists.alignment = HORIZONTAL_ALIGNMENT_LEFT
	twists.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var options := HBoxContainer.new()
	options.name = "TwistRow"
	twists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_child(twists)
	counter = UIStyle.label("", 22, IVORY)
	counter.autowrap_mode = TextServer.AUTOWRAP_OFF
	options.add_child(counter)
	left.add_child(options)
	note = UIStyle.label("Preview up to two changes at once.", 20, UIStyle.MUTED)
	left.add_child(note)

func _stats() -> void:
	readout = _column(f)
	info = _scroll(readout)
	info.name = "ForgeStats"
	right = _column(info, 6)
	anvil = _heading("ON THE ANVIL")
	right.add_child(anvil)
	f.name_edit = LineEdit.new()
	f.name_edit.placeholder_text = "Name it"
	f.name_edit.tooltip_text = "Name it"
	f.name_edit.max_length = 32
	f.name_edit.text = str(f.design.get("name", ""))
	f.name_edit.add_theme_font_override("font", UIStyle.serif(0))
	f.name_edit.add_theme_color_override("font_color", IVORY)
	f.name_edit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var underline := StyleBoxFlat.new()
	underline.bg_color = Color.TRANSPARENT
	underline.border_width_bottom = 1
	underline.border_color = UIStyle.GOLD
	f.name_edit.add_theme_stylebox_override("focus", underline)
	f.name_edit.text_changed.connect(func(_s): _size_name())
	f.name_edit.text_submitted.connect(func(_s): f.name_edit.release_focus())
	f.name_edit.resized.connect(_size_name)
	right.add_child(f.name_edit)
	f.bars = Control.new()
	f.bars.custom_minimum_size.y = 122
	f.bars.draw.connect(f._draw_bars)
	f.bars.resized.connect(f._fit_pin_preview)
	f.bars.tooltip_text = "Speed: how fast it swings and comes back. Damage: how hard a blow lands on bare skin. Reach: how far it hits from the hand. Vs armour: how hard it still lands through an iron plate (an edge skids off unless the blade is heavy; a point finds the joins; a heavy head carries through). The dot on the weapon is its balance point."
	chart = MarginContainer.new()
	chart.add_child(f.bars)
	right.add_child(chart)
	f.pin_button = _link("Pin it", f._pin_toggle)
	f.pin_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	f.pin_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	comparison = HBoxContainer.new()
	comparison.add_theme_constant_override("separation", 10)
	about = _link("Details", f._toggle_details)
	about.toggle_mode = true
	about.tooltip_text = "What stands in front of the weapon"
	comparison.add_child(about)
	f.pin_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.pin_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	comparison.add_child(f.pin_button)
	right.add_child(comparison)
	var badge := MarginContainer.new()
	badge.name = "PriceBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.price_badge = UIStyle.label("", 18, UIStyle.GOLD)
	f.price_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(f.price_badge)
	if not f.workshop:
		# The smith's charge must remain in view even as the stats scroll.
		readout.add_child(badge)
	details = _column(right, 13)
	details.hide()
	# When returning from a trial, make the tally visible without scrolling
	# through the smith's estimate or the dummy's prediction.
	f.try_result = UIStyle.label(f.try_text, 18, UIStyle.GOLD_LIGHT)
	f.try_result.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	f.try_result.visible = f.try_text != ""
	var result_card := StationKit.plate(Color("b98b49"), 1, 11, 3, Color("362413d0"))
	result_card.border_width_left = 4
	f.try_result.add_theme_stylebox_override("normal", result_card)
	details.add_child(f.try_result)
	if f.workshop:
		details.add_child(badge)
	estimate = UIStyle.label("", 17, UIStyle.MUTED)
	details.add_child(estimate)
	f.says = UIStyle.label("", 18, UIStyle.TEXT)
	f.verdict = UIStyle.label("", 17, UIStyle.MUTED)
	details.add_child(f.says)
	details.add_child(f.verdict)
	var swing := _link("Swing it", func(): f.swing_t = 0.0)
	swing.name = "ForgeSwing"
	details.add_child(swing)
	details.add_child(HSeparator.new())
	details.add_child(_heading("Try it in the arena"))

func _footer() -> void:
	rule = ColorRect.new()
	rule.color = HAIR
	f.add_child(rule)
	bottom = HBoxContainer.new()
	bottom.name = "ForgeActions"
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	f.add_child(bottom)
	var save := UIStyle.button("Save design", f._ask_save, true) if f.workshop else _link("Save design", f._ask_save)
	save.name = "ForgeSave"
	bottom.add_child(save)
	amount = UIStyle.label("", 21, UIStyle.MUTED)
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	bottom.add_child(amount)
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(space)
	shape = _link("Shape by hand", func(): f._show_mode("voxels"))
	bottom.add_child(shape)
	tip = UIStyle.label("", 22, IVORY)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(tip)
	var trial: VBoxContainer = f._try_row()
	var run := trial.get_child(-1) as Button
	trial.remove_child(run)
	run.name = "ForgeTry"
	details.add_child(trial)
	bottom.add_child(UIStyle.quiet(run))
	run.add_theme_font_override("font", UIStyle.body("medium"))
	if f.workshop:
		submit = run
		bottom.move_child(save, -1)
	else:
		submit = UIStyle.button("Take it" if f.free_build else "Pay and take it", f._take, true)
		bottom.add_child(submit)

func show_details(show: bool) -> void:
	details.visible = show
	about.button_pressed = show
	chart.visible = not show
	f.pin_button.visible = not show
	info.scroll_vertical = 0
	f._show_marks()

func set_focus_view(show: bool) -> void:
	if f.mode != "voxels" or f.lesson_card:
		return
	focused = show
	if f.name_edit.has_focus():
		f.name_edit.release_focus()
	f.cost_label.text = ""
	if f.tool == "hand":
		f._toolbar_ui()
	else:
		reflow()

func refresh() -> void:
	if f.mode != "voxels" or f.lesson_card:
		focused = false
	var quick: bool = f.mode == "cards" and not f._twists_open
	left.get_node("Heading").visible = f.mode != "voxels"
	left.get_node("TwistRow").visible = f.mode == "cards"
	left.get_node("Divider").visible = quick
	if blank:
		blank.visible = f.mode != "voxels"
	all_bases.visible = quick
	all_bases.text = Loc.t("Back") if expanded else Loc.t("All bases")
	counter.visible = quick
	counter.text = "%d / %d" % [f.picks.size(), ForgeLib.MAX_PICKS]
	note.visible = quick and not expanded
	materials.visible = f.mode == "voxels"
	shape.visible = f.mode == "cards" and f.workshop
	tip.visible = f.mode == "voxels" and f.workshop
	if materials.visible:
		_material_name(f.mat)
		for b in chips.get_children():
			b.button_pressed = b.name == f.mat
			var soft: bool = f.job in ["edge", "point"] and float(Data.material(b.name).get("hardness", 0.5)) < f.KEEN
			b.modulate.a = 0.55 if soft and not b.button_pressed else 1.0
			b.tooltip_text = f.material_text(b.name) + ("  " + Loc.t("(soft: a poor edge)") if soft else "")
	if f.mode == "gallery":
		section.text = Loc.t("MY DESIGNS")
	elif f._twists_open:
		section.text = "%s   %d / %d" % [Loc.t("Choose twists").to_upper(), f.picks.size(), ForgeLib.MAX_PICKS]
	else:
		section.text = Loc.t("CHOOSE A BASE")
	twists.text = Loc.t("PICK A BASE") if f._twists_open else Loc.t("Choose twists")
	reflow()

func update(d: Dictionary) -> void:
	amount.text = Loc.t("%d voxels") % f.cells.size()
	estimate.text = f.price_text(d) if f.free_build and not f.workshop else ""
	estimate.visible = estimate.text != ""
	_size_name()

func _size_name() -> void:
	var font: Font = f.name_edit.get_theme_font("font")
	var full := clampi(int(f.name_edit.size.x * 0.125), 28, 43)
	if not anvil.visible:
		full = mini(full, 25)
	var width := font.get_string_size(f.name_edit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, full).x
	var px := clampi(int(full * (f.name_edit.size.x - 5) / maxf(1.0, width)), 17, full)
	if f.name_edit.get_theme_font_size("font_size") != px:
		f.name_edit.add_theme_font_size_override("font_size", px)

func _feedback() -> void:
	var width: float = f.size.x - 2.0 * inset
	f.cost_label.size = Vector2(maxf(140, width), 0)
	var above: float = f.lesson_card.position.y if f.lesson_card else _view_bottom()
	f.cost_label.position = Vector2((f.size.x - f.cost_label.size.x) * 0.5, above - f.cost_label.size.y - 12)

## Wrapped labels report their final height after the card gets its width.
## A page or language change can make their minimum height shrink again.
func place_lesson() -> void:
	var card: PanelContainer = f.lesson_card
	if card:
		var room: float = f.size.x - 2.0 * inset
		card.size = Vector2(minf(556, room), 0)
		card.position = Vector2((f.size.x - card.size.x) * 0.5, _view_bottom() - card.size.y - 12)
		_feedback()

# When returning from Shape by hand the newly visible note can measure
# itself at a single letter per line. Once wrapping settles, restore the
# available space. Only the list scrolls, with its actions above the footer.
func _fit_library() -> void:
	if _library_size != Vector2.ZERO and left.size != _library_size:
		left.size = _library_size

func _size_wares() -> void:
	var list := f.mode_box.get_node_or_null("Wares") as VBoxContainer
	if list:
		var height := 45.0 if expanded else maxf(56, floorf(scroll.size.y / 5))
		var px := clampf(height - 4.0, 36, 70)
		for row: Button in list.get_children():
			row.custom_minimum_size.y = height
			row.add_theme_font_size_override("font_size", clampi(int(scroll.size.x / 14.0), 17, 25))
			var picture := row.get_node_or_null("ModelPreview") as TextureRect
			if picture:
				picture.size = Vector2(px, px)
				picture.position = Vector2(8, (row.size.y - px) * 0.5)
				for state in ["normal", "hover", "pressed", "hover_pressed"]:
					var box := row.get_theme_stylebox(state) as StyleBoxFlat
					if box.content_margin_left != px + 16:
						box.content_margin_left = px + 16

func _arrange_standard(sz: Vector2, editing: bool, small: bool) -> float:
	var x := roundf(sz.x * (0.016 if small else 0.024))
	var span := maxf(257, roundf(sz.x * 0.214)) if editing else maxf(394, roundf(sz.x * 0.31))
	standard.position = Vector2(x, 0)
	standard.size = Vector2(span, rule.position.y + (0 if editing else 26))
	var padding := roundf(span * (0.134 if editing else 0.086))
	var inner := span - 2.0 * padding
	var fs := clampi(roundi(sz.y * (0.049 if editing else 0.043)), 26, 48)
	title.add_theme_font_size_override("font_size", fs)
	while title.get_minimum_size().x > span * 0.86 and fs > 16:
		fs -= 1
		title.add_theme_font_size_override("font_size", fs)
	title.size = Vector2(span, 0)
	title.position = Vector2(x, roundf(sz.y * (0.07 if editing else 0.012)))
	var tight: bool = not editing or f.mode_row.get_child_count() > 3
	f.mode_row.add_theme_constant_override("separation", 1 if tight else 6 if small else 11)
	for tab: Button in f.mode_row.get_children():
		var active: bool = tab.get_meta("mode") == f.mode
		var px := clampi(roundi(sz.y * (0.023 if tight else 0.027)), 16, 27)
		tab.add_theme_font_override("font", UIStyle.serif(0, 720) if active else UIStyle.body("medium"))
		tab.add_theme_font_size_override("font_size", px)
		while tab.get_minimum_size().x > inner and px > 12:
			px -= 1
			tab.add_theme_font_size_override("font_size", px)
	f.mode_row.size = Vector2(inner, 0)
	f.mode_row.position = Vector2(x + padding, title.get_rect().end.y + (12 if small or not editing else 33))
	standard.queue_redraw()
	return f.mode_row.get_rect().end.y + (18 if small or not editing else 46)

func _arrange_footer(sz: Vector2, margin: float, small: bool) -> void:
	var fs := 17 if small else 22
	tip.add_theme_font_size_override("font_size", fs)
	var primary: Button = bottom.get_node("ForgeSave") if f.workshop else submit
	primary.custom_minimum_size = Vector2(0 if small else 248, 48 if small else 60)
	submit.custom_minimum_size.y = primary.custom_minimum_size.y
	for px in range(fs, 12, -1):
		bottom.add_theme_constant_override("separation", clampi(12 + (px - 17) * 2, 4, 23))
		for button in bottom.get_children():
			if button is Button:
				button.add_theme_font_size_override("font_size", px)
				button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		amount.add_theme_font_size_override("font_size", px)
		if bottom.get_combined_minimum_size().x <= sz.x - margin * 2.0:
			break
	bottom.size = Vector2(sz.x - margin * 2.0, submit.custom_minimum_size.y)
	bottom.position = Vector2(margin, sz.y - bottom.size.y - roundf(sz.y * 0.022))
	rule.position = Vector2(margin, bottom.position.y - (6 if small else 10))
	rule.size = Vector2(sz.x - margin * 2, 1)
	rule.visible = not focused and f.mode != "voxels"
	if focused:
		rule.position.y = sz.y - 6

func reflow() -> void:
	if not is_instance_valid(f.tool_bar):
		return
	var sz: Vector2 = f.size
	var small := sz.y < 755 or sz.x < 1310
	var margin := roundf(sz.x * (0.032 if small else 0.045))
	var head := roundf(sz.y * (0.024 if small else 0.039))
	var editing: bool = f.mode == "voxels"
	if not editing or f.lesson_card:
		focused = false
	for panel in [standard, title, f.mode_row, left, bottom, back, info]:
		panel.visible = not focused
	readout.visible = not focused or (not f.workshop and not f.free_build)
	shade.modulate.a = 0.45 if focused else 1.0
	navigation.visible = editing
	focus_button.visible = not f.lesson_card
	controls_hint.visible = focused
	back.reset_size()
	back.position = Vector2(sz.x - margin - back.size.x, head)
	_arrange_footer(sz, margin, small)
	var top := _arrange_standard(sz, editing, small)
	var width := maxf(276, roundf(sz.x * 0.218))
	var edge := standard.get_rect().end.x
	inset = maxf(edge, width + margin) + 8
	var view_top := 0.0
	if editing and is_instance_valid(tools) and f.tool_bar.get_child_count():
		view_top = _arrange_tools(sz, margin, top, edge, small)
		if focused:
			inset = margin + tools.size.x + 16
		_palette_rect(sz, margin, width, small)
		if focused:
			controls_hint.add_theme_font_size_override("font_size", 14 if small else 18)
			controls_hint.size = Vector2(materials.size.x, 0)
			controls_hint.position = Vector2(materials.position.x, materials.position.y - controls_hint.size.y - 6)
	var fs := 17 if small else 21
	section.add_theme_font_size_override("font_size", 16 if small else 18)
	left.add_theme_constant_override("separation", 5 if small else 9)
	f.mode_box.add_theme_constant_override("separation", 2 if small and editing else 8)
	note.add_theme_font_size_override("font_size", 16 if small else 19)
	for control in [all_bases, counter, about, f.pin_button, twists]:
		control.add_theme_font_size_override("font_size", fs)
	# The edit controls share the right rail with the stats. Both scroll
	# independently so controls stay usable while comparing two designs.
	var readout_top := maxf(roundf(sz.y * (0.116 if small else 0.16)), view_top)
	var rail := sz.x - margin - width
	var end := rule.position.y - 6
	var stats_end := end
	if editing:
		var split := roundf(sz.y * (0.62 if small else 0.645))
		if f.try_result.visible and details.visible:
			split = maxf(split, readout_top + 278)
		split = minf(split, end - 126)
		for row in f.mode_box.get_children():
			if row is HFlowContainer:
				var gap := 8 if small else 24
				var available := width - 12
				for button: Button in row.get_children():
					button.add_theme_font_size_override("font_size", fs if small else 22)
					available -= button.get_minimum_size().x
				row.add_theme_constant_override("h_separation", clampi(int(available / maxf(1.0, row.get_child_count() - 1)), 6, gap))
		left.position = Vector2(rail, split + 6)
		_library_size = Vector2(width, end - left.position.y)
		stats_end = split - 9
	else:
		left.position = Vector2(f.mode_row.position.x, top)
		_library_size = Vector2(f.mode_row.size.x, floorf(standard.size.y * 0.873) - top)
	_fit_library()
	readout.position = Vector2(rail, readout_top)
	readout.size = Vector2(width, 0 if focused else stats_end - readout_top)
	if focused:
		readout.position.y = sz.y - readout.size.y - 24
	anvil.visible = readout.size.y >= 345
	_size_name()
	var room := readout.size.y - (94 if not anvil.visible else 144)
	if not f.workshop:
		room -= 46 if not f.free_build else 24
	chart.custom_minimum_size.y = clampf(room, 176 if f.pinned.is_empty() else 215, 315 if f.pinned.is_empty() else 388)
	_size_wares()
	place_lesson()
	var view_end := _view_bottom()
	if f.lesson_card:
		view_top = maxf(view_top, head + 20)
		view_end = f.lesson_card.position.y
	if focused:
		view_end = controls_hint.position.y
	workspace = Rect2(inset, view_top, sz.x - inset * 2, maxf(1.0, view_end - view_top - 8))
	f._view_limits(view_top, workspace.end.y, workspace.size.x)
	_feedback()

func add_twist(cards: VBoxContainer, b: Button, effects: Array, selected: bool) -> void:
	# A modifier such as elemental arrows changes a property without
	# changing any of the figures. Keep its description available by touch.
	b.tooltip_text = Loc.t(b.tooltip_text)
	var description := b.tooltip_text
	if not effects.is_empty():
		description = "    ".join(effects)
		b.tooltip_text += "\n" + description
	b.toggle_mode = true
	b.button_pressed = selected
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 42
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_constant_override("outline_size", 0)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var st := StyleBoxFlat.new()
		st.set_content_margin_all(9)
		st.content_margin_bottom = 29
		st.border_color = UIStyle.GOLD if selected else HAIR
		st.border_width_left = 3 if selected else 0
		st.border_width_bottom = 1
		st.bg_color = Color("bb833335") if selected or state == "hover" else Color.TRANSPARENT
		b.add_theme_stylebox_override(state, st)
	cards.add_child(b)
	var summary := UIStyle.label(description, 15, UIStyle.MUTED)
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.add_child(summary)
	summary.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	summary.offset_left = 10
	summary.offset_right = -8
	summary.offset_top = -25
	summary.offset_bottom = -4
	summary.minimum_size_changed.connect(func():
		var h := maxf(21, summary.get_combined_minimum_size().y)
		summary.offset_top = -4 - h
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.get_theme_stylebox(state).content_margin_bottom = h + 8)

func add_ware(list: VBoxContainer, b: Button, selected: bool, design := {}) -> void:
	b.toggle_mode = true
	b.button_pressed = selected
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", UIStyle.serif(0, 600))
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_pressed_color", UIStyle.GOLD_LIGHT)
	var picture := Thumbs.preview_weapon(b, design, 36)
	if picture:
		picture.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var st := StyleBoxFlat.new()
		st.content_margin_left = 60 if picture else 20
		st.content_margin_right = 10
		st.content_margin_top = 6
		st.content_margin_bottom = 6
		st.bg_color = Color("bb833310") if state == "hover" else Color.TRANSPARENT
		st.border_color = HAIR
		st.border_width_top = 1
		b.add_theme_stylebox_override(state, st)
	if selected:
		UIStyle.gradient(b, [Color("bb83334a"), Color("bb833307")], [0, 1]).show_behind_parent = true
		var edge := ColorRect.new()
		edge.color = UIStyle.GOLD
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		edge.offset_right = 3
		b.add_child(edge)
	list.add_child(b)

func caption(target: Control, text: String, x: float, y: float, width: float, px: int, color: Color) -> void:
	var font := UIStyle.body("medium")
	while px > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	target.draw_string(font, Vector2(x, y + font.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, width + 1, px, color)

func delta(target: Control, right_edge: float, y: float, value: float, px: int, fade: float) -> float:
	var text := "="
	var col := UIStyle.MUTED
	if absf(value) >= 1:
		text = "%+d%%" % roundi(value)
		col = f.UP_C if value > 0 else f.DOWN_C
	var width := UIStyle.body("medium").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	caption(target, text, right_edge - width, y, width, px, Color(col, fade))
	return right_edge - width - 11

static func heading(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var dash := ColorRect.new()
	dash.custom_minimum_size = Vector2(30, 2)
	dash.visible = text == "CHOOSE A BASE"
	dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dash.color = Color(UIStyle.GOLD, 0.68)
	row.add_child(dash)
	var caption_ := _heading(text)
	caption_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption_)
	return row

static func choice(b: Button, boxed := false) -> void:
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_pressed_color", UIStyle.GOLD_LIGHT)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var st := StyleBoxFlat.new()
		var selected: bool = state in ["pressed", "hover_pressed"]
		st.bg_color = Color("dfa04b30") if state == "hover" or (boxed and selected) else Color.TRANSPARENT
		st.border_color = UIStyle.GOLD
		st.border_width_bottom = 2 if selected and not boxed else 0
		st.border_width_left = 3 if selected and boxed else 0
		st.content_margin_left = 20 if boxed else 3
		st.content_margin_right = 42 if boxed else 4
		st.content_margin_top = 1 if boxed else 4
		st.content_margin_bottom = 1 if boxed else 4
		b.add_theme_stylebox_override(state, st)

func palette(main: Control) -> GridContainer:
	tools = _column(main, 10)
	tools.name = "ForgeTools"
	tools.add_child(heading("TOOLS"))
	var grid := GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 5)
	tools.add_child(grid)
	return grid

func add_tool(grid: GridContainer, b: Button, key: String) -> void:
	choice(b, true)
	b.accessibility_name = Loc.t(b.text)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cap := UIStyle.label(key, 16, IVORY)
	cap.add_theme_font_override("font", UIStyle.body("bold"))
	var line := StyleBoxFlat.new()
	line.bg_color = Color("120f0cbb")
	line.border_color = Color(UIStyle.GOLD, 0.5)
	line.set_border_width_all(1)
	line.set_corner_radius_all(0)
	cap.add_theme_stylebox_override("normal", line)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cap)
	cap.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	cap.offset_left = -38
	cap.offset_right = -10
	cap.offset_top = -12
	cap.offset_bottom = 12
	grid.add_child(b)
	if key == "+":
		more = b
		cap.visible = b is MenuButton

func history(main: Control, mirror: OptionButton) -> void:
	history_row = HBoxContainer.new()
	history_row.add_theme_constant_override("separation", 24)
	main.add_child(history_row)
	f.undo_button = _link("Undo", f._undo)
	f.redo_button = _link("Redo", f._redo)
	f.undo_button.tooltip_text = "Take back the last change  [Ctrl+Z]"
	f.redo_button.tooltip_text = "Put back what was taken back  [Ctrl+Y]"
	history_row.add_child(f.undo_button)
	history_row.add_child(f.redo_button)
	mirror_row = HBoxContainer.new()
	main.add_child(mirror_row)
	var label := UIStyle.label("Mirror", 21, IVORY)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_override("font", UIStyle.body("medium"))
	mirror_row.add_child(label)
	mirror.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mirror.fit_to_longest_item = false
	mirror.clip_text = true
	mirror.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mirror.add_theme_font_override("font", UIStyle.body("medium"))
	mirror.add_theme_constant_override("outline_size", 0)
	mirror.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	var pad := StyleBoxEmpty.new()
	pad.content_margin_right = 8
	mirror.add_theme_stylebox_override("normal", pad)
	mirror_row.add_child(mirror)
	var captions := {"build": "Click a face to add a block", "erase": "Erase", "select": "Select", "hand": "Move hand", "line": "Line: click where it starts"}
	tip.text = Loc.t(captions[f.tool])
	tip.tooltip_text = f.TOOL_HINT[f.tool]
	tools.minimum_size_changed.connect(reflow)

func _arrange_tools(sz: Vector2, margin: float, top: float, edge: float, small: bool) -> float:
	var root: Vector2 = f.global_position
	var fs := 16 if small else 21
	for control in [f.undo_button, f.redo_button]:
		control.add_theme_font_size_override("font_size", fs)
	history_row.reset_size()
	f.tool_bar.size = history_row.size
	var top_y: float = back.position.y
	var x_history: float = sz.x - margin - history_row.size.x if focused else edge + (20 if small else 48)
	f.tool_bar.position = Vector2(x_history, top_y)
	focus_button.text = Loc.t("Show panels" if focused else "Focus view")
	focus_button.add_theme_font_size_override("font_size", fs)
	frame_button.add_theme_font_size_override("font_size", fs)
	frame_button.text = "F" if small and not focused else Loc.t("Frame model") + "  ·  F"
	navigation.add_theme_constant_override("separation", 14 if small else 48)
	navigation.reset_size()
	var nav_x: float = margin if focused else back.position.x - navigation.size.x - (23 if small else 74)
	if not focused and nav_x < f.tool_bar.get_rect().end.x + 8:
		frame_button.text = "F"
		navigation.reset_size()
		nav_x = back.position.x - navigation.size.x - 14
	navigation.position = Vector2(nav_x, top_y)
	var grid := tools.get_child(1) as GridContainer
	tools.get_child(0).visible = not focused
	tools.add_theme_constant_override("separation", 5 if small else 12)
	grid.add_theme_constant_override("v_separation", 2 if small else 5)
	var width: float = f.mode_row.size.x if not focused else (175 if small else 210)
	var x: float = f.mode_row.position.x if not focused else margin
	var label: Label = mirror_row.get_child(0)
	var mirror: OptionButton = mirror_row.get_child(1)
	var font := mirror.get_theme_font("font")
	# Size for the widest choice so toggling either mirror never clips the label.
	for px in range(fs, 11, -1):
		var need := font.get_string_size(Loc.t(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 43
		var longest := 0.0
		for entry in f.MIRRORS:
			longest = maxf(longest, font.get_string_size(Loc.t(entry[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		if need + longest <= width or px == 12:
			mirror.add_theme_font_size_override("font_size", px)
			label.add_theme_font_size_override("font_size", px)
			break
	var mirror_y := floorf(standard.size.y * 0.835)
	var height := clampf(floorf((mirror_y - top - (42 if small else 80)) / 6), 26, 44)
	for b: Button in grid.get_children():
		b.custom_minimum_size.y = height
		var px := clampi(int(height * 0.60), 15, 24)
		var face := b.get_theme_font("font")
		while px > 12 and face.get_string_size(Loc.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 64:
			px -= 1
		b.add_theme_font_size_override("font_size", px)
	tools.size = Vector2(width, 0)
	tools.global_position = root + Vector2(x, roundf((sz.y - tools.size.y) * 0.5) if focused else top)
	mirror_row.visible = not focused and f.tool in ["build", "line", "erase"]
	mirror_row.size = Vector2(width, 0)
	mirror_row.global_position = root + Vector2(x, maxf(mirror_y, top + tools.size.y + 5))
	var rows: Control = f.tool_bar.get_child(0)
	var limit: float = f.tool_bar.get_rect().end.y + 10
	if rows.get_child_count() > 1:
		var context: Control = rows.get_child(1)
		var start: float = margin + 90 if focused else edge + 12
		var y: float = limit
		var available: float = sz.x - margin - start - (90 if focused else 0)
		for cmd in context.get_children():
			if cmd is Button:
				cmd.add_theme_font_size_override("font_size", 14 if small else 17)
		context.size = Vector2(available, 0)
		context.global_position = root + Vector2(start, y)
		limit = y + context.size.y + 8
		if not context.minimum_size_changed.is_connected(reflow):
			context.minimum_size_changed.connect(reflow)
	return limit

func _view_bottom() -> float:
	return materials.position.y if f.mode == "voxels" and materials.visible else rule.position.y

const MATERIALS := {"steel":"d2dee9","iron":"878784","bronze":"c48a4c","gold":"efbd4c","lead":"5a5961",
	"wood":"845230","bone":"e1d2ac","stone":"a89582","ruby":"cb2e26","sapphire":"345aca","emerald":"38a675"}

func _material_name(key: String) -> void:
	chosen.text = "%s   ·   %s" % [Loc.t("Material").to_upper(), Loc.t(key.capitalize()).to_upper()]

func _materials() -> void:
	materials = PanelContainer.new()
	materials.name = "ForgeMaterials"
	var st := StyleBoxFlat.new()
	st.bg_color = Color("130f0c25")
	st.set_content_margin_all(10)
	materials.add_theme_stylebox_override("panel", st)
	f.add_child(materials)
	var v := _column(materials, 6)
	var row := HBoxContainer.new()
	v.add_child(row)
	chosen = _heading("")
	chosen.autowrap_mode = TextServer.AUTOWRAP_OFF
	chosen.clip_text = true
	chosen.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	chosen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(chosen)
	sample = UIStyle.label("Q   " + Loc.t("Pick from model"), 21, UIStyle.MUTED)
	sample.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(sample)
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = HAIR
	v.add_child(line)
	chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	v.add_child(chips)
	for entry in MATERIALS:
		var key: String = entry
		var b := UIStyle.button("", func():
			f.mat = key
			f._show_mode("voxels"))
		b.name = key
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.accessibility_name = Loc.t(key.capitalize())
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.mouse_entered.connect(_material_name.bind(key))
		b.mouse_exited.connect(func(): _material_name(f.mat))
		b.focus_entered.connect(_material_name.bind(key))
		b.focus_exited.connect(func(): _material_name(f.mat))
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var cell := StyleBoxFlat.new()
			cell.bg_color = Color.TRANSPARENT
			cell.set_border_width_all(2)
			cell.border_color = Color.TRANSPARENT if state == "normal" else HAIR if state == "hover" else UIStyle.GOLD
			b.add_theme_stylebox_override(state, cell)
		chips.add_child(b)
	materials.minimum_size_changed.connect(reflow)

func _palette_rect(sz: Vector2, margin: float, right_w: float, small: bool) -> void:
	var w := minf(sz.x - 2.0 * inset, 650)
	var x := roundf((sz.x - w) * 0.5)
	if focused:
		w = minf(650.0, sz.x * 0.54)
		if not f.workshop and not f.free_build:
			w = minf(w, sz.x - 2.0 * (margin + right_w + 12))
		x = roundf((sz.x - w) * 0.5)
	var side := clampi(floori((w - 80) / 11) - 10, 14, 36)
	chips.add_theme_constant_override("separation", 2 if small else 6)
	for b in chips.get_children():
		if b.icon == null or b.icon.get_width() != side:
			b.icon = f._swatch(Color(MATERIALS[String(b.name)]), side)
		b.custom_minimum_size.y = side + 12
	sample.add_theme_font_size_override("font_size", 15 if small else 21)
	chosen.add_theme_font_size_override("font_size", 15 if small else 18)
	materials.size = Vector2(w, 0)
	materials.position = Vector2(x, rule.position.y - materials.size.y + 6)
