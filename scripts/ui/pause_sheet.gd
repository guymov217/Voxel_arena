extends PanelContainer
## Local play stops. Online players remain in the room while the sheet
## is open, so the live warning and return action stay outside the scroll.
const Page = preload("res://scripts/ui/menu_page.gd")
var compact: bool
var column := VBoxContainer.new()
var actions: VBoxContainer
var resume: Button

func setup(menu, layer: CanvasLayer) -> void:
	var dim := ColorRect.new()
	dim.color = Color("0907059c")
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.theme = UIStyle.theme()
	layer.add_child(center)
	center.add_child(self)
	var vp := get_viewport_rect().size
	compact = vp.y < 720 or vp.x < 1280
	var sb := StationKit.plate(UIStyle.BRONZE, 1, 21 if compact else 35, 4, Color("120e0af2"))
	sb.border_width_top = 3
	sb.shadow_size = 20
	sb.shadow_color = Color("00000066")
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size.x = minf(vp.x * 0.87, 690 if compact else 802)
	add_child(column)
	column.add_theme_constant_override("separation", 8 if compact else 14)
	var online := Net.active()
	var crumb := UIStyle.label(_context(menu).to_upper(), 15 if compact else 19, UIStyle.GOLD)
	crumb.add_theme_font_override("font", UIStyle.body("bold"))
	column.add_child(crumb)
	Page.heading(column, "Multiplayer" if online else "Paused", 30 if compact else 43)
	var info := _hint(menu)
	if info != "":
		column.add_child(UIStyle.label(info, 16 if compact else 21, UIStyle.GOLD_LIGHT if online else UIStyle.TEXT))
	column.add_child(HSeparator.new())
	actions = Page.scroll(column, "PauseActions")
	actions.add_theme_constant_override("separation", 4 if compact else 6)
	column.add_child(HSeparator.new())
	resume = StationKit.button("Back to the yard" if menu.in_yard() else "Back to the fight", menu._toggle_pause, true)
	resume.add_theme_constant_override("h_separation", 14)
	StationKit.shrink(resume, 17 if compact else 23, 18, 8 if compact else 14)
	resume.custom_minimum_size.y = 43 if compact else 65
	column.add_child(resume)
	resume.grab_focus()

func _context(menu) -> String:
	if Net.active():
		return Loc.t("Host" if Net.is_host() else "Guest") + "    /    " + Loc.t("Yard" if menu.in_yard() else "Live game")
	if menu.forge_trying != null:
		return Loc.t("The smith")
	if menu.match_ == null:
		return Loc.t("The arena")
	if menu.match_.story_practice:
		return Loc.t("Practice")
	match menu.match_.mode:
		"training": return Loc.t("Tutorial" if menu.match_.tut else "Training")
		"yard": return Loc.t("Yard")
		"campaign": return Loc.t("Campaign") + "    /    " + Loc.t("Bout %d") % menu.match_.stage
		"endless": return Loc.t("Endless arena")
	return Loc.t("The arena")

func _hint(menu) -> String:
	if Net.active():
		return "The game continues online."
	if menu.match_ and menu.match_.story_practice:
		return "Leave to return to your campaign."
	if menu.match_ and menu.match_.mode == "training" and menu.match_.tut == null:
		return "Leave to change the opponent, equipment or arena."
	if menu.match_ and menu.match_.mode == "endless":
		return "Leaving ends this attempt."
	return ""

func action(mark: String, caption: String, callback: Callable) -> Button:
	var b := StationKit.button(caption, callback)
	actions.add_child(b)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 14 if compact else 23)
	b.add_theme_font_override("font", UIStyle.body("medium"))
	StationKit.shrink(b, 18 if compact else 24, 18, 6 if compact else 11)
	b.custom_minimum_size.y = 43 if compact else 61
	var plate := StationKit.plate(UIStyle.BRONZE_DARK, 0, 0, 2, Color("2e231abb"))
	plate.content_margin_left = 19
	plate.content_margin_right = 19
	plate.content_margin_top = 5
	plate.content_margin_bottom = 5
	b.add_theme_stylebox_override("normal", plate)
	if mark == "exit":
		b.add_theme_color_override("font_color", Color("e7b699"))
	var n := actions.get_child_count()
	var height := 224 if compact else 312
	if column.get_child_count() > 6:
		height += 29 if compact else 42
	custom_minimum_size.y = minf(get_viewport_rect().size.y - 40, height + n * (48 if compact else 68))
	return b

func warn(button: Button) -> void:
	button.text = "Click again: start over from bout 1 (all progress lost)"
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, StationKit.plate(UIStyle.GOLD, 1, 9, 3, UIStyle.RED))

func _unhandled_input(event: InputEvent) -> void:
	# This sheet inherits PROCESS_MODE_ALWAYS, including when Menu is frozen.
	# Popups, focused controls and rebinding get first refusal.
	var start_button: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	if is_visible_in_tree() and not event.is_echo() and (event.is_action_pressed("ui_cancel") or start_button):
		PlayerInput.note_device(event)
		get_viewport().set_input_as_handled()
		resume.pressed.emit()
