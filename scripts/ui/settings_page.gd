extends MarginContainer
## One scrollable sheet with a fixed route, navigation, contextual help and
## action footer. Pickers reuse the real OptionButton items and callbacks.
const Page = preload("res://scripts/ui/menu_page.gd")
const Art = preload("res://scripts/ui/settings_art.gd")
const Standard = preload("res://scripts/ui/arena_standard.gd")
const Workshop = preload("res://scripts/ui/workshop_panel.gd")
const IVORY := Color("fff0d4")
const LOOK := {
	"Language": ["Language", "Use the system language or choose your own."],
	"Gore": ["Gore", "Wound presentation"],
	"The Emperor's decrees": ["The Emperor's decrees", "Special rules in arena duels"],
	"Fighting stance": ["Fighting stance", "Resting pose while standing"],
	"Kill cam: the best kill replayed at the end of a fight (alone and online)": ["Kill cam", "Replay the best kill"],
	"Blurred, doubled view after a blow to the head (from the next fight)": ["Head impact blur", "Brief double vision after a head hit"],
	"Blows in sight: the camera sits a little further out over your shoulder while a foe is in reach (from the next fight)": ["Blows in sight", "Pull back near an opponent"],
	"Mouse sensitivity": ["Mouse sensitivity", "Adjust horizontal and vertical look"],
	"Left-handed (the right button swings the main weapon)": ["Left-handed", "Right button controls the main hand"],
	"Invert vertical look": ["Invert vertical look", "Reverse up and down"],
	"Graphics": ["Graphics", "Lighting and effects"],
	"Anti-aliasing": ["Anti-aliasing", "Smooth voxel edges"],
	"Characters": ["Characters", "Gladiators, giants and beasts"],
	"Enhanced creature details": ["Enhanced creature details", "Additional model details"],
	"Voxel shading: corners and creases between blocks in soft shadow": ["Voxel shading", "Soft shadows in corners and creases"],
	"Display": ["Display", "Window or full screen"],
	"Window": ["Window", "Only sizes that fit this monitor are shown."],
	"3D resolution": ["3D resolution", "Scale the 3D view independently of menus."],
	"VSync": ["VSync", "Match your display refresh rate."],
	"Frame rate cap": ["Frame rate cap", "Limit the number of frames per second."],
	"Text and menus": ["Text and menus", "Resize menus and the HUD"],
	"Sound": ["Sound", "Arena and gameplay effects"],
	"Music": ["Music", "Soundtrack volume"],
	"Mute": ["Mute", "Silence audio without moving the sliders."],
	"Danger captions": ["Danger captions", "Name incoming threats"],
	"Directional warnings": ["Directional warnings", "Point toward unseen hazards"],
	"Reduce flashes": ["Reduce flashes", "Soften bright visual cues"],
}

var compact := false
var surface := Control.new()
var cloth := Standard.new()
var banner_title := Label.new()
var tab_scroll := ScrollContainer.new()
var tabs := VBoxContainer.new()
var title := Label.new()
var body := HBoxContainer.new()
var column := VBoxContainer.new()
var foot := HBoxContainer.new()
var rows: VBoxContainer
var back: Callable
var primary: Button
var current: PanelContainer
var options: Dictionary = {}
var picker: Control
var origin: OptionButton
var message: Label
var help_text: Label
var _rule := ColorRect.new()
var _heading_font := UIStyle.serif(1, 720)
var _margin: int

func setup(parent: VBoxContainer, section: String, name_: String, close: Callable) -> void:
	back = close
	var vp := parent.get_viewport_rect().size
	compact = vp.x < 1270 or vp.y < 730
	_margin = 12 if compact else 20
	size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(self)
	name = "SettingsPage"
	add_child(surface)
	var stop := 0.83 if compact else 0.69
	UIStyle.gradient(surface, [Color("0f0b09f2"), Color("0f0b09f2"), Color("0f0b0973")], [0.0, stop, 0.96])
	UIStyle.gradient(surface, [Color("09060500"), Color("09060500"), Color("0906056e")], [0.0, 0.67, 1.0], true)
	cloth.name = "SettingsStandard"
	surface.add_child(cloth)
	cloth.draw.connect(Art.wreath.bind(cloth))
	_set_title(banner_title, section, UIStyle.serif(0, 840))
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cloth.add_child(banner_title)
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.follow_focus = true
	cloth.add_child(tab_scroll)
	tabs.size_flags_horizontal = SIZE_EXPAND_FILL
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 0)
	tab_scroll.add_child(tabs)
	_set_title(title, name_, _heading_font)
	surface.add_child(title)
	_rule.color = Color("c98a464f")
	surface.add_child(_rule)
	var gold := ColorRect.new()
	gold.color = Color("d99f54")
	gold.position = Vector2(0, -1)
	gold.size = Vector2(68 if compact else 92, 3)
	_rule.add_child(gold)
	surface.add_child(column)
	column.draw.connect(_draw_oak)
	column.add_theme_constant_override("separation", 8)
	# Keep rebind results inside the sheet, including errors and swaps.
	for c in parent.get_children():
		if c is Label:
			message = c
			c.reparent(column)
			c.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(body)
	foot.add_theme_constant_override("separation", 8)
	surface.add_child(foot)
	surface.resized.connect(_arrange)
	# Wrapped instructions can momentarily measure as a single narrow column
	# while the sheet is attached. Restore the viewport height after reflow.
	column.minimum_size_changed.connect(_arrange, CONNECT_DEFERRED)
	foot.minimum_size_changed.connect(_arrange, CONNECT_DEFERRED)
	_arrange()

# The list and the editor use the same oak. Keep the grain under the
# entire sheet so it stays still when navigating the entries.
func _draw_oak() -> void:
	var area := Rect2(Vector2(_margin * 0.5, 0), column.size - Vector2(_margin, 0))
	if not area.has_area():
		return
	column.draw_texture_rect(Workshop.oak(), area, false, Color(1, 1, 1, 0.77))
	column.draw_rect(area, Color("845934"), false, 1.0)
	for y in [area.position.y, area.end.y - 2]:
		column.draw_rect(Rect2(area.position.x, y, area.size.x, 2), Color("b3824b"))
		for x in [area.position.x, area.end.x - 12]:
			column.draw_rect(Rect2(x, y, 12, 2), Color("ffd189"))

static func _set_title(label: Label, caption: String, font: Font) -> void:
	label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	label.text = Loc.t(caption)
	label.clip_text = true
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_color", Color("ffe8b7"))
	label.add_theme_color_override("font_shadow_color", Color("210c07b0"))
	label.add_theme_constant_override("shadow_offset_y", 2)

## Keep native dimensions for text scaling. Short windows scroll the settings
## and categories independently while Back and the current action stay fixed.
func _arrange() -> void:
	var size_ := surface.size
	if size_.x < 1 or size_.y < 1:
		return
	var narrow := size_.x < 1320
	var left := roundf(size_.x * (0.032 if narrow else 0.045))
	var width := roundf(clampf(size_.x * 0.19, 236, 356))
	var top := roundf(minf(size_.y * 0.197, 195))
	var bottom := roundf(size_.y - (60 if size_.y < 730 else 85))
	cloth.position = Vector2(left, 0)
	cloth.size = Vector2(width, roundf(minf(795, size_.y * (0.84 if size_.y < 730 else 0.75))))
	cloth.queue_redraw()
	Art.fit(banner_title, banner_title.text, width * 0.78, 36 if compact else 42)
	banner_title.position = Vector2(0, roundf(cloth.size.y * 0.111))
	banner_title.size = Vector2(width, roundf(cloth.size.y * 0.134))
	tab_scroll.position = Vector2(roundf(width * 0.1), roundf(cloth.size.y * 0.296))
	tab_scroll.size = Vector2(width - 2 * tab_scroll.position.x, roundf(cloth.size.y * 0.535))
	var x := roundf(left + width + (26 if narrow else 64))
	var w := roundf(minf(870, size_.x * (0.92 if narrow else 0.716) - x))
	w = maxf(w, minf(625, size_.x - x - 24))
	Art.fit(title, title.text, w - 2 * _margin, 38 if compact else 55)
	title.position = Vector2(x + _margin, roundf(top * 0.23))
	title.size = Vector2(w - 2 * _margin, roundf(top * 0.61))
	_rule.position = Vector2(x + _margin, top - (12 if compact else 19))
	_rule.size = Vector2(w - 2 * _margin, 1)
	column.position = Vector2(x, top)
	column.size = Vector2(w, bottom - top)
	foot.position = Vector2(left + 12, bottom + (4 if compact else 0))
	foot.size = Vector2(x + _margin - foot.position.x - 20, 44 if compact else 48)
	if primary:
		primary.position = Vector2(x + _margin, foot.position.y)
		primary.size = Vector2(w - _margin, foot.size.y)

func list(name_: String) -> VBoxContainer:
	rows = Page.scroll(body, name_)
	rows.add_theme_constant_override("separation", 4 if compact else 8)
	return rows

func navigation(items: Array, active: String, action: Callable) -> VBoxContainer:
	for item in items:
		var key: String = item[0]
		var b := UIStyle.quiet(UIStyle.button(Loc.t(item[1]), action.bind(key)))
		b.set_meta("key", "tab:" + key)
		b.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.custom_minimum_size.y = 39 if compact else 55
		b.size_flags_vertical = SIZE_EXPAND_FILL
		StationKit.shrink(b, 20 if compact else 27, 4, 4)
		for state in ["normal", "pressed", "hover", "hover_pressed"]:
			var style := StationKit.plate(Color.TRANSPARENT, 0, 4, 0, Color("ebb35215") if state.begins_with("hover") else Color.TRANSPARENT)
			style.content_margin_left = 32 if compact else 44
			b.add_theme_stylebox_override(state, style)
		b.add_theme_color_override("font_color", Art.IVORY)
		b.add_theme_color_override("font_pressed_color", Color("ffe1a4"))
		b.draw.connect(Art.tab_marker.bind(b))
		b.resized.connect(_fit_tab.bind(b))
		b.toggled.connect(func(_chosen): b.queue_redraw())
		tabs.add_child(b)
	_select_tab(active)
	return tabs

func _fit_tab(b: Button) -> void:
	var width := b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x - 4
	if width > 0:
		# Let multi-word captions wrap. Keep long names such as
		# Barrierefreiheit together instead of stranding the last letter.
		var minimum := (16 if compact else 18) if b.text.contains(" ") else 14
		Art.fit(b, b.text, width, 20 if compact else 27, minimum)

func _select_tab(id: String) -> void:
	for b: Button in tabs.get_children():
		var on: bool = b.get_meta("key") == "tab:" + id
		b.set_pressed_no_signal(on)
		b.add_theme_font_override("font", _heading_font if on else UIStyle.body("medium"))
		_fit_tab(b)
		b.queue_redraw()

func _footer_button(caption: String, cb: Callable, key: String) -> Button:
	var b := UIStyle.quiet(UIStyle.button(caption, cb))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", UIStyle.body("medium"))
	StationKit.shrink(b, 18 if compact else 23, 0, 4)
	if key != "":
		Art.key_caption(b, key, compact)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.get_theme_stylebox(state).content_margin_left = 61 if key == "ESC" else 80
	return b

func footer(label_left: String, label_right: String, action: Callable, alternate := Callable()) -> Button:
	var secondary := _footer_button(label_left, alternate if alternate.is_valid() else back, "" if alternate.is_valid() else "ESC")
	secondary.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(secondary)
	primary = _footer_button(label_right, action, "ENTER")
	surface.add_child(primary)
	_arrange()
	return primary

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not surface.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back.call()
	elif event.is_action_pressed("ui_accept") and primary and get_viewport().gui_get_focus_owner() == null:
		get_viewport().set_input_as_handled()
		primary.pressed.emit()

func explain(heading: String, text: String) -> void:
	if not help_text:
		help_text = UIStyle.label("", 16 if compact else 20, Art.IVORY)
		if tabs.get_child_count() == 0:
			tabs.add_child(help_text)
		else:
			column.add_child(help_text)
	help_text.text = Loc.t(text)
	help_text.tooltip_text = Loc.t(heading)

func feedback_panel(page: VBoxContainer) -> VBoxContainer:
	var caption := Loc.t("HOW HARD THE BOUTS WERE")
	var b := UIStyle.quiet(UIStyle.button(caption.left(1) + caption.substr(1).to_lower(), func(): pass))
	b.name = "BoutFeedbackToggle"
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", UIStyle.body("medium"))
	StationKit.shrink(b, 17 if compact else 22, 2 * _margin, 6)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.get_theme_stylebox(state).content_margin_right = 2 * _margin + 26
	b.custom_minimum_size.y = 44 if compact else 52
	b.draw.connect(Art.feedback_marker.bind(b, _margin))
	page.add_child(b)
	var details := VBoxContainer.new()
	details.hide()
	page.add_child(details)
	b.toggled.connect(func(opened):
		details.visible = opened
		b.queue_redraw()
		if opened:
			page.get_parent().set_deferred("scroll_vertical", 999999))
	return details

func choose(default_option: String) -> void:
	if is_instance_valid(current):
		for item in current.get_child(0).get_children():
			if item is OptionButton:
				open_picker(options.find_key(item))
				return
			if item is CheckBox:
				item.button_pressed = not item.button_pressed
				item.grab_focus()
				return
	open_picker(default_option)

func _highlight(frame: PanelContainer) -> void:
	if current == frame:
		return
	if is_instance_valid(current):
		current.queue_redraw()
	current = frame
	current.queue_redraw()

func _row(heading: String, sub: String, detail: String, ctl: Control, native := false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 55 if compact else 73
	var style := StationKit.plate(Color.TRANSPARENT, 0, 4, 0, Color.TRANSPARENT)
	style.content_margin_left = _margin * 2
	style.content_margin_right = _margin * 2
	panel.add_theme_stylebox_override("panel", style)
	panel.draw.connect(func():
		if current == panel:
			Art.highlight(panel, _margin))
	panel.tooltip_text = Loc.t(detail)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10 if compact else 18)
	panel.add_child(line)
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 2)
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(words)
	var main := UIStyle.label(heading, 19 if compact else 27, IVORY)
	main.mouse_filter = MOUSE_FILTER_IGNORE
	main.add_theme_font_override("font", UIStyle.body("bold"))
	if native:
		main.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	words.add_child(main)
	if sub != "":
		var small := UIStyle.label(sub, 15 if compact else 20, Color("d4c2a9"))
		small.mouse_filter = MOUSE_FILTER_IGNORE
		words.add_child(small)
	ctl.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(ctl)
	var activate := _highlight.bind(panel)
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
	var spec: Array = LOOK.get(key, [key, ""])
	var detail: String = note if note != "" else (key if key != spec[0] else spec[1])
	var frame := _row(spec[0], spec[1], detail, ctl)
	var line := frame.get_child(0)
	ctl.set_meta("key", "option:" + key)
	ctl.accessibility_name = Loc.t(spec[0])
	ctl.accessibility_description = Loc.t(detail)
	if ctl is OptionButton:
		var pick := ctl as OptionButton
		options[key] = pick
		# Leave enough room for the arrow and a translated value. A longer
		# choice can take a second line without widening the scrolling list.
		pick.custom_minimum_size.x = 224 if compact else 240
		pick.fit_to_longest_item = false
		pick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pick.tooltip_text = pick.get_item_text(pick.selected) if pick.selected >= 0 else ""
		pick.item_selected.connect(func(i): pick.tooltip_text = pick.get_item_text(i))
		pick.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UIStyle.quiet(pick)
		StationKit.shrink(pick, 17 if compact else 24, 4, 6)
		pick.add_theme_font_override("font", UIStyle.body("medium"))
		for state in ["normal", "hover"]:
			var style := pick.get_theme_stylebox(state) as StyleBoxFlat
			style.border_width_bottom = 1
			style.border_color = Color("d5ab7854")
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
		toggle.tooltip_text = Loc.t(key)
		toggle.add_theme_icon_override("checked", Art.switch_texture(true))
		toggle.add_theme_icon_override("unchecked", Art.switch_texture(false))
		toggle.custom_minimum_size = Vector2(60, 38)
		toggle.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var status := _value("")
		line.add_child(status)
		line.move_child(status, toggle.get_index())
		var sync := func(on: bool):
			status.text = Loc.t("On" if on else "Off")
			status.add_theme_color_override("font_color", Color("f7c87e") if on else Color("b9a88f"))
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
	var spec: Array = LOOK.get(key, [key, ""])
	picker = VBoxContainer.new()
	picker.name = "ChoiceList"
	add_child(picker)
	surface.hide()
	var view: Control = get_script().new()
	view.setup(picker, title.text, spec[0], _close_picker)
	view.explain(spec[0], origin.accessibility_description)
	var entries: VBoxContainer = view.list("ChoiceScroll")
	var active := origin.selected
	var selected: Button
	for i in origin.item_count:
		var text := origin.get_item_text(i)
		var native := key == "Language"
		var value := Loc.t("Selected" if i == active else "Choose")
		if native and i > 0 and i != active:
			value = String(Loc.LANGS[i - 1][0]).replace("_", " · ").to_upper()
		var action := _apply.bind(i)
		var control := UIStyle.quiet(StationKit.button(value, action))
		control.add_theme_font_override("font", UIStyle.body("medium"))
		control.add_theme_font_size_override("font_size", 17 if compact else 22)
		control.disabled = origin.is_item_disabled(i)
		control.set_meta("choice", i)
		control.accessibility_name = text if native else Loc.t(text)
		var row: PanelContainer = view._row(text, "", origin.accessibility_description, control, native)
		if not control.disabled:
			_touch(row, control, action)
		entries.add_child(row)
		if i == active:
			selected = control
	var confirm: Button = view.footer("Back", "Done", _close_picker)
	if selected:
		selected.grab_focus()
	confirm.tooltip_text = Loc.t(spec[0])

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
	surface.show()
	origin.grab_focus()
	origin = null


## Rebinding jumps to groups in the same list. Sticky tabs also reflect
## keyboard focus when moving straight from one group to the next.
const KEY_GROUPS := [["Move", "Movement"], ["Fight", "Actions"], ["Other", "Other"], ["Pad", "Gamepad"]]
const PAD_GUIDE := [
	["Walk", "Left stick"], ["Look", "Right stick"],
	["Sword hand", "RT + R"], ["Shield hand", "LT + R"],
	["Jump", "A"], ["Kick", "B"], ["Grab", "X"], ["Throw", "Y"],
	["Shove", "LB"], ["Thrust", "RB"], ["Run", "L3"], ["Crouch", "R3"],
	["Use the kit", "D-pad"], ["Paused", "Start"], ["Taunt", "Back"],
	["Look round you", "Back + R"], ["Turn the blade", "Back + LB / RB"],
	["Swap hands", PlayerInput.PAD_LABELS.swap], ["Two-handed grip", PlayerInput.PAD_LABELS.grip]
]

func bindings_page(menu, parent: VBoxContainer) -> void:
	var leave := func():
		menu.binding_focus = ""
		menu.rebinding = ""
		menu.show_screen("options")
	setup(parent, "Settings", "Controls", leave)
	var cur: Dictionary = Data.controls.get("defaults", {}).duplicate()
	cur.merge(menu.bindings(), true)
	var anchors := {}
	navigation(KEY_GROUPS, "Move", func(id: String):
		_select_tab(id)
		if anchors.has(id):
			var target: Control = anchors[id]
			target.grab_focus()
			rows.get_parent().scroll_vertical = int(target.get_parent().get_parent().position.y))
	list("KeyScroll")
	var help := "Select a key, then press its replacement. Esc cancels. An occupied key swaps places with the old one."
	var instructions := UIStyle.label(help, 15 if compact else 18, UIStyle.MUTED)
	column.add_child(instructions)
	column.move_child(instructions, body.get_index())
	var show_group := func(group: String):
		_select_tab(group)
		if group == "Pad":
			instructions.text = Loc.t("Hold a trigger and move the right stick to control that hand.") + " " + Loc.t("Tap and release Back to taunt the crowd.")
		else:
			instructions.text = help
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
		var panel := _row(String(a.label), "", help, b)
		_touch(panel, b, action)
		b.focus_entered.connect(show_group.bind(group))
		rows.add_child(panel)
		# Rebinding labels may use taller fallback glyphs than the Latin
		# typeface. Measure with the actual theme once the key is in the tree.
		var px := b.get_theme_font_size("font_size")
		var glyphs := b.get_theme_font("font").get_string_size(b.tr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		b.custom_minimum_size.y = glyphs.y + b.get_theme_stylebox("normal").get_minimum_size().y
		if not anchors.has(group):
			anchors[group] = b
		if menu.binding_focus == id or pending:
			resume = b
	# Gamepad is a reference, not another set of keyboard bindings.
	var lefty := bool(Save.get_value("settings", {}).get("leftHanded", false))
	for pair in PAD_GUIDE:
		var binding: String = pair[1]
		if lefty and pair[0] in ["Sword hand", "Shield hand"]:
			binding = "LT + R" if pair[0] == "Sword hand" else "RT + R"
		var text := _value(binding)
		if binding not in ["Left stick", "Right stick", "D-pad"]:
			text.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		text.focus_mode = FOCUS_ALL
		text.focus_entered.connect(show_group.bind("Pad"))
		var hint: String = pair[0]
		if pair[0] in ["Sword hand", "Shield hand"]:
			hint = "Hold a trigger and move the right stick to control that hand."
		elif pair[0] == "Taunt":
			hint = "Tap and release Back to taunt the crowd."
		rows.add_child(_row(pair[0], "", hint, text))
		if not anchors.has("Pad"):
			anchors["Pad"] = text
	footer("Reset to defaults", "Done", leave, func():
		menu.binding_focus = ""
		menu.rebinding = ""
		menu._set_opt("bindings", {})
		menu.show_screen("controls", "Back to the defaults"))
	if resume:
		resume.grab_focus.call_deferred()
	elif PlayerInput.pad_prompts:
		anchors.Pad.grab_focus.call_deferred()
