extends RefCounted
## Secondary screens keep navigation outside the scrolling content. The
## control that owns the focus must stay visible when using a pad or Tab.

static func scroll(parent: Control, title := "") -> VBoxContainer:
	var viewport := ScrollContainer.new()
	if title != "":
		viewport.name = title
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewport.follow_focus = true
	parent.add_child(viewport)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	viewport.add_child(content)
	return content

static func heading(parent: Control, text: String, mark: String, size := 36) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var icon := TextureRect.new()
	icon.texture = UIStyle.glyph(mark, size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var title := StationKit.heading(text, size)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	return row

static func link(caption: String, action: Callable, mark := "back") -> Button:
	var b := UIStyle.quiet(UIStyle.button(caption, action))
	b.icon = UIStyle.glyph(mark, 21)
	b.add_theme_font_override("font", UIStyle.body("medium"))
	b.add_theme_font_size_override("font_size", 19)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

static func section(parent: Control, heading_text: String, mark: String) -> VBoxContainer:
	var frame := StationKit.card(Color("715536"), 1, 18, 4, Color("181410de"))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	frame.add_child(col)
	heading(col, heading_text, mark, 22)
	col.add_child(HSeparator.new())
	return col

static func mark_tab(b: Button, active: bool, mark := "") -> void:
	UIStyle.quiet(b)
	b.toggle_mode = true
	b.button_pressed = active
	b.add_theme_font_override("font", UIStyle.body("bold" if active else "medium"))
	b.add_theme_font_size_override("font_size", 20)
	if mark != "":
		b.icon = UIStyle.glyph(mark)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT

static func progress(parent: Control, value: float, count: float, color := UIStyle.GOLD) -> void:
	var bar := ProgressBar.new()
	bar.max_value = maxf(1.0, count)
	bar.value = value
	bar.custom_minimum_size.y = 7
	bar.show_percentage = false
	for state in ["background", "fill"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("3d3329") if state == "background" else color
		st.set_corner_radius_all(2)
		bar.add_theme_stylebox_override(state, st)
	parent.add_child(bar)
