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

# Solo play and the room host commit their choice at different times. Always
# keep the same ordering and identifiers in both selectors.
static func campaign_rules(short := false) -> OptionButton:
	var rules := OptionButton.new()
	rules.name = "CampaignRules"
	rules.fit_to_longest_item = false
	rules.clip_text = true
	var px := 18 if short else 25
	rules.add_icon_item(UIStyle.glyph("boss", px), Loc.t("Evolution" if short else "Evolution · chapters, coordinated enemies and boss rewards"))
	rules.add_icon_item(UIStyle.glyph("scroll", px), Loc.t("Original rules"))
	return rules

# The hand card surrounds different item lists in Training and Arena.
class HandSlot extends HBoxContainer:
	var stage: PanelContainer
	var controls: VBoxContainer

	func _init(side: String, px: int) -> void:
		name = "HandSlot_" + side
		add_theme_constant_override("separation", 14)
		stage = StationKit.card(Color("#523f2d"), 1, 0, 3, Color("#120e0b"))
		stage.custom_minimum_size = Vector2(px, px)
		stage.size_flags_vertical = SIZE_SHRINK_CENTER
		add_child(stage)
		controls = VBoxContainer.new()
		controls.size_flags_horizontal = SIZE_EXPAND_FILL
		controls.add_theme_constant_override("separation", 8)
		add_child(controls)

# Replace the whole texture target when the choice changes. A pending render
# can no longer paint a previous pick over a new one. Share the cached image.
static func show_hand(frame: Control, item, side: String, px := 0) -> void:
	var design: Dictionary = item if item is Dictionary else (Data.preset(item) if Data.presets.has(item) else {})
	var stamp := design.hash()
	if frame.get_meta("stamp", -1) == stamp:
		return
	frame.set_meta("stamp", stamp)
	for child in frame.get_children():
		frame.remove_child(child)
		child.queue_free()
	var pic := TextureRect.new()
	pic.name = "Preview_" + side
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(px, px)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(pic)
	if not design.get("voxels", []).is_empty():
		Thumbs.weapon(pic, design, "loadout:%d" % stamp)
	else:
		pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		pic.texture = UIStyle.glyph("right_hand" if side == "main" else "empty", 42)
		pic.modulate.a = 0.33 if design.is_empty() else 0.9
