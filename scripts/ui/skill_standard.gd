extends Button
## A text choice with a fixed-size inset. The selection and keyboard focus
## are independent so browsing with a pad never commits a different reward.

var compact: bool
var body := VBoxContainer.new()
var _inset := MarginContainer.new()

func _init(small: bool) -> void:
	compact = small
	focus_mode = FOCUS_ALL
	toggle_mode = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	size_flags_horizontal = SIZE_EXPAND_FILL
	# A zoom would clip the border at the edge of the scroll view.
	set_meta("ui_hooked", true)
	pressed.connect(func(): Sfx.ui("tick"))
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		var selected: bool = state in ["pressed", "hover_pressed"]
		var hover: bool = state in ["hover", "hover_pressed"]
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("451d13ef") if selected else Color("140f0ce8")
		if hover:
			plate.bg_color = plate.bg_color.lightened(0.06)
		plate.border_color = UIStyle.GOLD_LIGHT if selected else (UIStyle.GOLD if hover else Color("755c3e"))
		plate.set_border_width_all(1)
		plate.border_width_top = 4 if selected else 1
		add_theme_stylebox_override(state, plate)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = UIStyle.GOLD_LIGHT
	focus.set_expand_margin_all(-5)
	add_theme_stylebox_override("focus", focus)
	add_child(_inset)
	_inset.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_inset.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	for edge in ["left", "right"]:
		_inset.add_theme_constant_override("margin_" + edge, 13 if small else 25)
	for edge in ["top", "bottom"]:
		_inset.add_theme_constant_override("margin_" + edge, 18 if small else 32)
	body.add_theme_constant_override("separation", 8 if small else 17)
	_inset.add_child(body)
	_inset.minimum_size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	custom_minimum_size.y = maxf(166 if compact else 338, _inset.get_combined_minimum_size().y)
