extends MarginContainer
## One scrollable sheet with a fixed route, navigation, contextual help and
## action footer. Pickers reuse the real OptionButton items and callbacks.
const Page = preload("res://scripts/ui/menu_page.gd")
const EDGE := Color("84653f")
const IVORY := Color("fff0d4")
const LOOK := {
	"Language": ["language", "Language", "Use the system language or choose your own."],
	"Gore": ["heart", "Gore", "Wound presentation"],
	"The Emperor's decrees": ["arena", "The Emperor's decrees", "Special rules in arena duels"],
	"Fighting stance": ["hero", "Fighting stance", "Resting pose while standing"],
	"Kill cam: the best kill replayed at the end of a fight (alone and online)": ["camera", "Kill cam", "Replay the best kill"],
	"Blurred, doubled view after a blow to the head (from the next fight)": ["eye", "Head impact blur", "Brief double vision after a head hit"],
	"Blows in sight: the camera sits a little further out over your shoulder while a foe is in reach (from the next fight)": ["camera", "Blows in sight", "Pull back near an opponent"],
	"Mouse sensitivity": ["speed", "Mouse sensitivity", "Adjust horizontal and vertical look"],
	"Left-handed (the right button swings the main weapon)": ["move", "Left-handed", "Right button controls the main hand"],
	"Invert vertical look": ["eye", "Invert vertical look", "Reverse up and down"],
	"Graphics": ["brightness", "Graphics", "Lighting and effects"],
	"Anti-aliasing": ["sliders", "Anti-aliasing", "Smooth voxel edges"],
	"Characters": ["hero", "Characters", "Gladiators, giants and beasts"],
	"Enhanced creature details": ["eye", "Enhanced creature details", "Additional model details"],
	"Voxel shading: corners and creases between blocks in soft shadow": ["brightness", "Voxel shading", "Soft shadows in corners and creases"],
	"Display": ["display", "Display", "Window or full screen"],
	"Window": ["display", "Window", "Only sizes that fit this monitor are shown."],
	"3D resolution": ["arena", "3D resolution", "Scale the 3D view independently of menus."],
	"VSync": ["display", "VSync", "Match your display refresh rate."],
	"Frame rate cap": ["speed", "Frame rate cap", "Limit the number of frames per second."],
	"Text and menus": ["book", "Text and menus", "Resize menus and the HUD"],
	"Sound": ["audio", "Sound", "Arena and gameplay effects"],
	"Music": ["music", "Music", "Soundtrack volume"],
	"Mute": ["audio", "Mute", "Silence audio without moving the sliders."],
	"Danger captions": ["captions", "Danger captions", "Name incoming threats"],
	"Directional warnings": ["arrow", "Directional warnings", "Point toward unseen hazards"],
	"Reduce flashes": ["flash", "Reduce flashes", "Soften bright visual cues"],
}

var compact := false
var column := VBoxContainer.new()
var title: Label
var crumb: Label
var tabs := HBoxContainer.new()
var body := HBoxContainer.new()
var guide := VBoxContainer.new()
var hint_title: Label
var hint: Label
var foot := HBoxContainer.new()
var rows: VBoxContainer
var back: Callable
var current: PanelContainer
var options: Dictionary = {}
var picker: Control
var origin: OptionButton
var message: Label


func setup(parent: VBoxContainer, section: String, name_: String, glyph: String, close: Callable) -> void:
	back = close
	var vp := parent.get_viewport_rect().size
	compact = vp.x < 1270 or vp.y < 730
	size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(self)
	name = "SettingsPage"
	# Shade the live arena behind the list and the reading area.
	var shade := UIStyle.gradient(self, [Color("0c090784"), Color("0c090753"), Color("0c0907dd"), Color("0c0907f8")], [0.0, 0.4, 0.79, 1.0], true)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var inset := MarginContainer.new()
	add_child(inset)
	inset.add_theme_constant_override("margin_left", roundi(vp.x * 0.052))
	inset.add_theme_constant_override("margin_right", roundi(vp.x * 0.052))
	inset.add_theme_constant_override("margin_top", roundi(vp.y * (0.036 if compact else 0.055)))
	inset.add_theme_constant_override("margin_bottom", roundi(vp.y * 0.045))
	inset.add_child(column)
	column.add_theme_constant_override("separation", 6 if compact else 12)
	var path := HBoxContainer.new()
	path.add_theme_constant_override("separation", 11)
	column.add_child(path)
	path.add_child(_glyph(glyph, 21 if compact else 30))
	crumb = UIStyle.label(Loc.t(section).to_upper(), 15 if compact else 20, UIStyle.GOLD)
	crumb.autowrap_mode = TextServer.AUTOWRAP_OFF
	crumb.add_theme_font_override("font", UIStyle.body("bold"))
	crumb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	path.add_child(crumb)
	title = UIStyle.label(name_, 32 if compact else 50, UIStyle.GOLD_LIGHT)
	title.add_theme_font_override("font", UIStyle.serif(1, 600))
	column.add_child(title)
	column.add_child(_line(146 if compact else 230))
	column.add_child(tabs)
	body.add_theme_constant_override("separation", roundi(vp.x * 0.043))
	body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(body)
	var guide_scroll := ScrollContainer.new()
	guide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	guide_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	guide_scroll.size_flags_stretch_ratio = 0.68
	guide_scroll.follow_focus = true
	body.add_child(guide_scroll)
	guide.size_flags_horizontal = SIZE_EXPAND_FILL
	guide.size_flags_vertical = SIZE_EXPAND_FILL
	guide.add_theme_constant_override("separation", 9 if compact else 13)
	guide_scroll.add_child(guide)
	guide.add_child(StationKit.spacer(true))
	guide.add_child(_line(80 if compact else 108))
	hint_title = UIStyle.label("", 24 if compact else 34, UIStyle.GOLD_LIGHT)
	hint_title.add_theme_font_override("font", UIStyle.serif(0, 600))
	guide.add_child(hint_title)
	hint = UIStyle.label("", 17 if compact else 23, IVORY)
	hint.add_theme_font_override("font", UIStyle.body("medium"))
	guide.add_child(hint)
	guide.add_child(StationKit.spacer(true))
	guide.get_child(0).size_flags_stretch_ratio = 5.0
	column.add_child(HSeparator.new())
	foot.add_theme_constant_override("separation", 12)
	column.add_child(foot)
	# Messages from key capture stay in the controls sheet, not above it.
	for c in parent.get_children():
		if c is Label:
			message = c
			c.reparent(column)
			column.move_child(c, body.get_index())
			c.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)

func list(name_: String) -> VBoxContainer:
	rows = Page.scroll(body, name_)
	body.move_child(rows.get_parent(), 0)
	rows.add_theme_constant_override("separation", 4)
	return rows

func navigation(items: Array, active: String, action: Callable) -> HFlowContainer:
	var nav := StationKit.shop_tabs(items, active, action, compact)
	nav.size_flags_horizontal = SIZE_EXPAND_FILL
	tabs.add_child(nav)
	return nav

func footer(label_left: String, label_right: String, action: Callable, mark := "arrow", alternate := Callable()) -> Button:
	var secondary := Page.link(label_left, alternate if alternate.is_valid() else back, "refresh" if alternate.is_valid() else "back")
	foot.add_child(secondary)
	foot.add_child(StationKit.spacer())
	var primary := StationKit.button(label_right, action, true)
	primary.icon = UIStyle.glyph(mark, 20 if compact else 26)
	primary.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	primary.add_theme_constant_override("h_separation", 18)
	StationKit.shrink(primary, 16 if compact else 21, 20 if compact else 29, 9 if compact else 14)
	primary.custom_minimum_size = Vector2(235, 44) if compact else Vector2(328, 63)
	foot.add_child(primary)
	return primary

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if picker:
		_close_picker()
	elif back.is_valid():
		back.call()

func _line(width: int) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = UIStyle.GOLD
	bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	bar.custom_minimum_size = Vector2(width, 2)
	return bar

func _glyph(id: String, px: int) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = UIStyle.glyph(id, px)
	if pic.texture == null:
		pic.texture = UIStyle.glyph("settings", px)
	pic.size_flags_vertical = SIZE_SHRINK_CENTER
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	return pic

func _style(selected: bool) -> StyleBoxFlat:
	var sb := StationKit.plate(UIStyle.GOLD if selected else EDGE, 0, 0, 2,
		Color("57361ee8") if selected else Color("1d150dc9"))
	sb.border_width_left = 5 if selected else 0
	sb.border_width_bottom = 1
	sb.content_margin_left = 14 if compact else 23
	sb.content_margin_right = 14 if compact else 22
	sb.content_margin_top = 7 if compact else 11
	sb.content_margin_bottom = sb.content_margin_top
	return sb

func _highlight(frame: PanelContainer, heading: String, text: String) -> void:
	if current == frame:
		return
	if is_instance_valid(current):
		current.add_theme_stylebox_override("panel", _style(false))
	frame.add_theme_stylebox_override("panel", _style(true))
	current = frame
	explain(heading, text)

func explain(heading: String, text: String) -> void:
	guide.get_parent().scroll_vertical = 0
	hint_title.text = Loc.t(heading)
	hint.text = Loc.t(text)

func _row(icon: String, heading: String, sub: String, detail: String, ctl: Control, native := false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 61 if compact else 89
	panel.add_theme_stylebox_override("panel", _style(false))
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 11 if compact else 20)
	panel.add_child(line)
	line.add_child(_glyph(icon, 25 if compact else 34))
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 2)
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(words)
	var main := UIStyle.label(heading, 19 if compact else 26, IVORY)
	main.mouse_filter = MOUSE_FILTER_IGNORE
	main.add_theme_font_override("font", UIStyle.body("bold"))
	if native:
		main.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	words.add_child(main)
	if sub != "":
		var small := UIStyle.label(sub, 15 if compact else 20, UIStyle.MUTED)
		small.mouse_filter = MOUSE_FILTER_IGNORE
		words.add_child(small)
	ctl.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(ctl)
	var activate := _highlight.bind(panel, heading, detail if detail != "" else sub)
	panel.mouse_entered.connect(activate)
	ctl.focus_entered.connect(activate)
	if not current:
		activate.call()
	return panel

func _touch(panel: PanelContainer, ctl: Control, trigger: Callable) -> void:
	panel.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	panel.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			panel.accept_event()
			ctl.grab_focus()
			trigger.call())

func _value(text: String) -> Label:
	var l := UIStyle.label(text, 17 if compact else 23, UIStyle.GOLD_LIGHT)
	l.add_theme_font_override("font", UIStyle.body("bold"))
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

func setting(key: String, ctl: Control, note := "") -> PanelContainer:
	var spec: Array = LOOK.get(key, ["settings", key, ""])
	var detail: String = note if note != "" else (key if key != spec[1] else spec[2])
	var frame := _row(spec[0], spec[1], spec[2], detail, ctl)
	var line := frame.get_child(0)
	ctl.set_meta("key", "option:" + key)
	ctl.accessibility_name = Loc.t(spec[1])
	ctl.accessibility_description = Loc.t(detail)
	if ctl is OptionButton:
		var pick := ctl as OptionButton
		options[key] = pick
		pick.custom_minimum_size.x = clampf(get_viewport_rect().size.x * 0.176, 156.0, 290.0)
		pick.fit_to_longest_item = false
		pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pick.tooltip_text = pick.get_item_text(pick.selected) if pick.selected >= 0 else ""
		pick.item_selected.connect(func(i): pick.tooltip_text = pick.get_item_text(i))
		pick.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UIStyle.quiet(pick)
		pick.add_theme_font_size_override("font_size", 17 if compact else 22)
		pick.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
		var show_choices := open_picker.bind(key)
		_touch(frame, ctl, show_choices)
		# Intercept the opening gesture, leaving the native item model intact.
		pick.gui_input.connect(func(e: InputEvent):
			if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or e.is_action_pressed("ui_accept"):
				pick.accept_event()
				show_choices.call())
	elif ctl is CheckBox:
		var toggle := ctl as CheckBox
		toggle.text = ""
		toggle.tooltip_text = key
		toggle.custom_minimum_size = Vector2(37, 37)
		toggle.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var status := _value("")
		line.add_child(status)
		line.move_child(status, toggle.get_index())
		var sync := func(on: bool):
			status.text = Loc.t("On" if on else "Off")
			status.modulate = Color.WHITE if on else UIStyle.MUTED
		sync.call(toggle.button_pressed)
		toggle.toggled.connect(sync)
		_touch(frame, ctl, func(): toggle.button_pressed = not toggle.button_pressed)
	elif ctl is HSlider:
		var slider := ctl as HSlider
		slider.custom_minimum_size = Vector2(118 if compact else 180, 30)
		var amount := _value("")
		amount.custom_minimum_size.x = 48 if compact else 65
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(amount)
		var sync := func(x: float): amount.text = "%.2f" % x if key == "Mouse sensitivity" else "%d%%" % roundi(x * 100)
		sync.call(slider.value)
		slider.value_changed.connect(sync)
		for state in ["slider", "grabber_area", "grabber_area_highlight"]:
			var bar := StationKit.plate(Color.TRANSPARENT, 0, 0, 2, Color("60472d") if state == "slider" else UIStyle.GOLD)
			bar.content_margin_top = 4
			bar.content_margin_bottom = 4
			slider.add_theme_stylebox_override(state, bar)
	return frame

func open_picker(key: String) -> void:
	if picker or not options.has(key):
		return
	origin = options[key]
	var spec: Array = LOOK.get(key, ["settings", key, ""])
	picker = VBoxContainer.new()
	picker.name = "ChoiceList"
	add_child(picker)
	column.get_parent().hide()
	var view: Control = get_script().new()
	view.setup(picker, Loc.t("Settings") + "   /   " + Loc.t(title.text), spec[1], spec[0], _close_picker)
	var entries: VBoxContainer = view.list("ChoiceScroll")
	var active := origin.selected
	var selected: Button
	for i in origin.item_count:
		var text := origin.get_item_text(i)
		var native := key == "Language"
		var value := Loc.t("Selected") if i == active else ""
		if native and i > 0:
			value = String(Loc.LANGS[i - 1][0]).replace("_", " · ").to_upper()
		var action := _apply.bind(i)
		var control := UIStyle.quiet(StationKit.button(value, action))
		control.icon = UIStyle.glyph("check" if i == active else "chev", 21 if compact else 26)
		control.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		control.add_theme_font_override("font", UIStyle.body("medium"))
		control.add_theme_font_size_override("font_size", 17 if compact else 22)
		control.disabled = origin.is_item_disabled(i)
		control.set_meta("choice", i)
		control.accessibility_name = text if native else Loc.t(text)
		var row: PanelContainer = view._row(spec[0], text, "", origin.accessibility_description, control, native)
		if not control.disabled:
			_touch(row, control, action)
		entries.add_child(row)
		if i == active:
			selected = control
	var confirm: Button = view.footer("Back", "Done", _close_picker, "check")
	if selected:
		selected.grab_focus()
	confirm.tooltip_text = Loc.t(spec[1])

func _apply(index: int) -> void:
	var receiver := origin
	_close_picker()
	if index != receiver.selected:
		receiver.select(index)
		receiver.item_selected.emit(index)

func _close_picker() -> void:
	if not picker:
		return
	remove_child(picker)
	picker.queue_free()
	picker = null
	column.get_parent().show()
	origin.grab_focus()
	origin = null


## Rebinding jumps to groups in the same list. Sticky tabs also reflect
## keyboard focus when moving straight from one group to the next.
const KEY_GROUPS := [["Move", "Movement"], ["Fight", "Actions"], ["Other", "Other"], ["Pad", "Gamepad"]]
const PAD_GUIDE := [
	["Walk", "Left stick"], ["Look", "Right stick"],
	["Sword hand", "RT + R"], ["Shield hand", "LT + R"],
	["Jump", "A"], ["Kick", "B"], ["Grab", "X"], ["Throw", "Y"],
	["Shove", "LB"], ["Thrust", "RB"], ["Use the kit", "D-pad"]
]

func bindings_page(menu, parent: VBoxContainer) -> void:
	var leave := func():
		menu.binding_focus = ""
		menu.rebinding = ""
		menu.show_screen("options")
	setup(parent, "Settings", "Controls", "keys", leave)
	var cur: Dictionary = Data.controls.get("defaults", {}).duplicate()
	cur.merge(menu.bindings(), true)
	var anchors := {}
	var nav := navigation(KEY_GROUPS, "Move", func(id: String):
		if anchors.has(id):
			var target: Control = anchors[id]
			target.grab_focus()
			rows.get_parent().scroll_vertical = int(target.get_parent().get_parent().position.y))
	var active := nav.get_child(0).get_theme_stylebox("normal") as StyleBoxFlat
	var idle := nav.get_child(1).get_theme_stylebox("normal") as StyleBoxFlat
	var select := func(id: String):
		for tab: Button in nav.get_children():
			var on: bool = tab.get_meta("key") == "tab:" + id
			tab.add_theme_stylebox_override("normal", active if on else idle)
			tab.add_theme_font_override("font", UIStyle.body("bold" if on else "medium"))
			tab.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if on else UIStyle.MUTED)
	list("KeyScroll")
	var help := "Select a key, then press its replacement. Esc cancels. An occupied key swaps places with the old one."
	var resume: Control
	for a in Data.controls.get("actions", []):
		var id: String = a.id
		if not cur.has(id):
			continue
		var group: String = a.group
		var action := func():
			menu.binding_focus = id
			menu.rebinding = id
			menu.show_screen("controls")
		var pending: bool = menu.rebinding == id
		var b := StationKit.button("Press a key…" if pending else PlayerInput.label_of(String(cur[id])), action, pending)
		b.set_meta("key", "binding:" + id)
		b.accessibility_name = Loc.t(String(a.label))
		b.custom_minimum_size.x = 112 if compact else 154
		StationKit.shrink(b, 16 if compact else 20, 10, 7 if compact else 11)
		var mark: String = {"Move":"move", "Fight":"gladius", "Other":"keys"}.get(group, "keys")
		var panel := _row(mark, String(a.label), "", help, b)
		_touch(panel, b, action)
		b.focus_entered.connect(select.bind(group))
		rows.add_child(panel)
		if not anchors.has(group):
			anchors[group] = b
		if menu.binding_focus == id or pending:
			resume = b
	# Gamepad is a reference, not another set of keyboard bindings.
	for pair in PAD_GUIDE:
		var text := _value(pair[1])
		text.focus_mode = FOCUS_ALL
		text.focus_entered.connect(select.bind("Pad"))
		rows.add_child(_row("gamepad", pair[0], "", "Hold a trigger and move the right stick to control that hand.", text))
		if not anchors.has("Pad"):
			anchors["Pad"] = text
	footer("Reset to defaults", "Done", leave, "check", func():
		menu.binding_focus = ""
		menu.rebinding = ""
		menu._set_opt("bindings", {})
		menu.show_screen("controls", "Back to the defaults"))
	if resume:
		resume.grab_focus.call_deferred()
