extends RefCounted
## Responsive controls around the live smithy. The lists, options and notes
## can scroll independently of the controls that take a design or go back.

const IVORY := Color("fff2d7")
const HAIR := Color("e0b57160")
const SYMBOLS := {"axe": "axe", "executionerAxe": "axe", "mace": "mace", "warhammer": "mace",
		"hammer": "mace", "trident": "trident", "spear": "trident", "javelin": "trident",
		"falx": "falx", "bow": "falx", "roundShield": "shield", "scutum": "shield", "silly": "forge"}
var f
var title: Label
var back: HBoxContainer
var left: VBoxContainer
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
var gold: GradientTexture2D

func build(bench: Control) -> void:
	f = bench
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	UIStyle.gradient(bench, [Color("0d0b0bf2"), Color("100c0bc9"), Color("100c0b00"),
			Color("100c0b00"), Color("0e0b0adb"), Color("100c0bf7")], [0, 0.20, 0.40, 0.60, 0.80, 1])
	UIStyle.gradient(bench, [Color("0c080989"), Color("0c080900"), Color("0c080900"), Color("0b0909f0")],
			[0, 0.23, 0.75, 1], true)
	_header()
	_left_panel()
	_stats()
	_footer()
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

static func _link(text: String, action: Callable, symbol := "") -> Button:
	var b := UIStyle.quiet(UIStyle.button(text, action))
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_constant_override("outline_size", 0)
	if symbol != "":
		b.icon = UIStyle.glyph(symbol, 24)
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
	title.add_theme_font_override("font", UIStyle.serif(0))
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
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
	f.mode_row = HBoxContainer.new()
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
	var heading := HBoxContainer.new()
	heading.name = "Heading"
	heading.add_theme_constant_override("separation", 14)
	left.add_child(heading)
	var dash := ColorRect.new()
	dash.custom_minimum_size = Vector2(30, 2)
	dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dash.color = Color(UIStyle.GOLD, 0.68)
	heading.add_child(dash)
	section = _heading("PICK A BASE")
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(section)
	scroll = _scroll(left)
	scroll.resized.connect(_size_wares)
	f.side_box = _column(scroll, 10)
	f.side_box.theme = f._compact_theme()
	f.mode_box = _column(f.side_box, 8)
	var fresh: Button = f._from_nothing_button()
	if fresh:
		fresh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fresh.custom_minimum_size.y = 42
		f.side_box.add_child(fresh)
	twists = _link("Choose twists", f._toggle_twists, "settings")
	twists.alignment = HORIZONTAL_ALIGNMENT_LEFT
	twists.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(twists)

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
	f.bars.tooltip_text = "Speed: how fast it swings and comes back. Damage: how hard a blow lands on bare skin. Reach: how far it hits from the hand. Vs armour: how hard it still lands through an iron plate (an edge skids off unless the blade is heavy; a point finds the joins; a heavy head carries through). The dot on the weapon is its balance point."
	chart = MarginContainer.new()
	chart.add_child(f.bars)
	right.add_child(chart)
	gold = GradientTexture2D.new()
	gold.width = 256
	gold.height = 2
	gold.fill_to = Vector2.RIGHT
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("9e6b3a"), Color("fbcc80")])
	gold.gradient = gradient
	f.pin_button = _link("Pin it", f._pin_toggle, "pin")
	f.pin_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	f.pin_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	right.add_child(f.pin_button)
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
	if f.workshop:
		details.add_child(badge)
	estimate = UIStyle.label("", 17, UIStyle.MUTED)
	details.add_child(estimate)
	f.says = UIStyle.label("", 18, UIStyle.TEXT)
	f.verdict = UIStyle.label("", 17, UIStyle.MUTED)
	details.add_child(f.says)
	details.add_child(f.verdict)
	f.try_result = UIStyle.label(f.try_text, 17, UIStyle.GOLD)
	f.try_result.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	f.try_result.visible = f.try_text != ""
	details.add_child(f.try_result)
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
	bottom.add_child(_link("Save design", f._save_design, "save"))
	var jewel := UIStyle.label("◆", 12, UIStyle.GOLD)
	jewel.autowrap_mode = TextServer.AUTOWRAP_OFF
	bottom.add_child(jewel)
	amount = UIStyle.label("", 21, UIStyle.MUTED)
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	bottom.add_child(amount)
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(space)
	bottom.add_child(_link("Swing it", func(): f.swing_t = 0.0))
	about = _link("Details", f._toggle_details, "settings")
	about.toggle_mode = true
	about.tooltip_text = "What stands in front of the weapon"
	bottom.add_child(about)
	var trial: VBoxContainer = f._try_row()
	var run := trial.get_child(-1) as Button
	trial.remove_child(run)
	details.add_child(trial)
	if f.workshop:
		submit = run
	else:
		bottom.add_child(UIStyle.quiet(run))
		run.add_theme_font_override("font", UIStyle.body("medium"))
		submit = UIStyle.button("Take it" if f.free_build else "Pay and take it", f._take, true)
	submit.icon = UIStyle.glyph("arrow", 27)
	submit.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	submit.add_theme_constant_override("h_separation", 16)
	bottom.add_child(submit)

func show_details(show: bool) -> void:
	details.visible = show
	about.button_pressed = show
	chart.visible = not show
	f.pin_button.visible = not show
	info.scroll_vertical = 0
	f._show_marks()

func refresh() -> void:
	left.get_node("Heading").visible = f.mode != "voxels"
	twists.visible = f.mode == "cards"
	if f.mode == "gallery":
		section.text = Loc.t("MY DESIGNS")
	elif f._twists_open:
		section.text = "%s   %d / %d" % [Loc.t("Choose twists").to_upper(), f.picks.size(), ForgeLib.MAX_PICKS]
	else:
		section.text = Loc.t("PICK A BASE")
	twists.text = Loc.t("PICK A BASE") if f._twists_open else Loc.t("Choose twists")
	twists.icon = UIStyle.glyph("back" if f._twists_open else "settings", 26)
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
	var width: float = f.size.x - 2.0 * (left.position.x + left.size.x + 16)
	f.cost_label.size = Vector2(maxf(140, width), 0)
	var above: float = f.lesson_card.position.y if f.lesson_card else rule.position.y
	f.cost_label.position = Vector2((f.size.x - f.cost_label.size.x) * 0.5, above - f.cost_label.size.y - 12)

## Wrapped labels report their final height after the card gets its width.
## A page or language change can make their minimum height shrink again.
func place_lesson() -> void:
	var card: PanelContainer = f.lesson_card
	if card:
		var room: float = f.size.x - 2.0 * (left.position.x + left.size.x + 10)
		card.size = Vector2(minf(556, room), 0)
		card.position = Vector2((f.size.x - card.size.x) * 0.5, rule.position.y - card.size.y - 12)
		_feedback()

func _size_wares() -> void:
	var list := f.mode_box.get_node_or_null("Wares") as VBoxContainer
	if list:
		for row in list.get_children():
			row.custom_minimum_size.y = maxf(42, floorf(scroll.size.y / 5))
			row.add_theme_font_size_override("font_size", clampi(int(scroll.size.x / 14.0), 17, 25))

func reflow() -> void:
	if not is_instance_valid(f.tool_bar):
		return
	var sz: Vector2 = f.size
	var small := sz.y < 755 or sz.x < 1310
	var margin := roundf(sz.x * (0.032 if small else 0.048))
	var head := roundf(sz.y * (0.026 if small else 0.049))
	var font_size := clampi(int(sz.y * 0.072), 36, 64)
	title.add_theme_font_size_override("font_size", font_size)
	title.position = Vector2(margin, head)
	title.reset_size()
	back.reset_size()
	back.position = Vector2(sz.x - margin - back.size.x, head + 12)
	f.mode_row.add_theme_constant_override("separation", 16 if small else 24)
	for tab in f.mode_row.get_children():
		tab.add_theme_font_size_override("font_size", 17 if small else 21)
	f.mode_row.reset_size()
	f.mode_row.position = Vector2(margin, head + title.size.y + (5 if small else 21))
	var top: float = f.mode_row.position.y + f.mode_row.size.y + (14 if small else 30)
	# Prefer the header's empty space. A long translation can put the tools
	# on their own line, without covering the title, tabs, or either panel.
	if f.tool_bar.visible and f.tool_bar.get_child_count() > 0:
		var needed := 0.0
		for row in f.tool_bar.get_child(0).get_children():
			var length := 0.0
			for b in row.get_children():
				length += b.get_combined_minimum_size().x + 5
			needed = maxf(needed, length + 14)
		var available: float = back.position.x - margin - maxf(title.size.x, f.mode_row.size.x) - 32
		var wide := needed > available
		var w := minf(needed, sz.x - 2 * margin)
		f.tool_bar.size = Vector2(w, 0)
		if wide:
			f.tool_bar.position = Vector2((sz.x - w) * 0.5, top)
			top += f.tool_bar.size.y + 10
		else:
			f.tool_bar.position = Vector2(back.position.x - w - 12, head)
	var fs := 17 if small else 22
	submit.custom_minimum_size = Vector2(0 if small else 325, 52 if small else 64)
	for px in range(fs, 12, -1):
		bottom.add_theme_constant_override("separation", clampi(12 + (px - 17) * 2, 4, 23))
		for button in bottom.get_children():
			if button is Button:
				button.add_theme_font_size_override("font_size", px)
				button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		amount.add_theme_font_size_override("font_size", px)
		if bottom.get_combined_minimum_size().x <= sz.x - margin * 2.0:
			break
	var bottom_h := submit.custom_minimum_size.y
	bottom.size = Vector2(sz.x - margin * 2.0, bottom_h)
	bottom.position = Vector2(margin, sz.y - bottom.size.y - head)
	rule.position = Vector2(margin, bottom.position.y - (14 if small else 22))
	rule.size = Vector2(sz.x - margin * 2, 1)
	var width := maxf(276, roundf(sz.x * (0.26 if small else 0.217)))
	if f.mode == "voxels" and not small:
		width = maxf(width, 364)
	var library: bool = f.mode == "cards" and not small
	var end := rule.position.y - (72 if library else 12)
	var left_top := top + (18 if library else 0)
	left.add_theme_constant_override("separation", 20 if library else 12)
	left.position = Vector2(margin, left_top)
	left.size = Vector2(width, end - left_top)
	readout.position = Vector2(sz.x - margin - width, top)
	readout.size = Vector2(width + 6, rule.position.y - top - 12)
	var pinned: bool = not f.pinned.is_empty()
	anvil.visible = readout.size.y >= 350
	_size_name()
	var room := readout.size.y - (154 if small else 185)
	var height := clampf(room, 213, 330) + (24 if pinned else 0)
	if not anvil.visible:
		height = clampf(readout.size.y - 94, 180 if pinned else 167, height)
	chart.custom_minimum_size.y = height
	f.pin_button.add_theme_font_size_override("font_size", fs)
	twists.add_theme_font_size_override("font_size", fs)
	_size_wares()
	place_lesson()
	var view_top: float = f.tool_bar.get_rect().end.y + 6 if f.tool_bar.visible else 0
	f._view_limits(view_top, rule.position.y - 8)
	_feedback()

func add_twist(cards: VBoxContainer, b: Button, arrows: String, selected: bool) -> void:
	var effects := []
	for i in 3:
		effects.append("%s %s" % [Loc.t(["Speed", "Damage", "Reach"][i]), arrows[i]])
	b.tooltip_text = Loc.t(b.tooltip_text) + "\n" + "    ".join(effects)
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
		st.content_margin_right = 92
		st.border_color = HAIR
		st.border_width_bottom = 1
		st.bg_color = Color("bb833335") if selected or state == "hover" else Color.TRANSPARENT
		b.add_theme_stylebox_override(state, st)
	cards.add_child(b)
	var hints := HBoxContainer.new()
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	hints.offset_left = -80
	hints.add_theme_constant_override("separation", 5)
	b.add_child(hints)
	for glyph in ("✓" if selected else arrows):
		var tint := UIStyle.MUTED
		if glyph == "✓":
			tint = UIStyle.GOLD
		elif glyph != "·":
			tint = f.UP_C if glyph == "▲" else f.DOWN_C
		var icon := UIStyle.label(glyph, 15, tint)
		icon.add_theme_font_override("font", ThemeDB.fallback_font)
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hints.add_child(icon)

func add_ware(list: VBoxContainer, b: Button, key: String, selected: bool) -> void:
	b.toggle_mode = true
	b.button_pressed = selected
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = UIStyle.glyph(SYMBOLS.get(key, "gladius"), 28)
	b.add_theme_constant_override("h_separation", 16)
	b.add_theme_font_override("font", UIStyle.serif(0, 600))
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_pressed_color", UIStyle.GOLD_LIGHT)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var st := StyleBoxFlat.new()
		st.content_margin_left = 20
		st.content_margin_right = 39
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
		var mark := TextureRect.new()
		mark.texture = UIStyle.glyph("check", 25)
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		mark.position.x -= 18
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(mark)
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
		text = "%s %d%%" % ["▲" if value > 0 else "▼", roundi(absf(value))]
		col = f.UP_C if value > 0 else f.DOWN_C
	var width := UIStyle.body("medium").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	caption(target, text, right_edge - width, y, width, px, Color(col, fade))
	return right_edge - width - 11
