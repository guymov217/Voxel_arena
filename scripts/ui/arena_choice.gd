extends PanelContainer
## A local Duel decision uses the existing binding and the live match
## countdown. The prompt is display-only; no keys or timers are consumed.

var seconds: Label
var cost: Label
var resume: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := StationKit.plate(UIStyle.BRONZE_DARK, 0, 22, 1, Color("14110ff8"))
	panel.border_width_top = 2
	panel.border_width_bottom = 1
	add_theme_stylebox_override("panel", panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 15)
	add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)
	for i in 2:
		if i == 1:
			row.add_child(VSeparator.new())
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 9)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var key := UIStyle.label("Y" if i == 0 else "", 23, UIStyle.GOLD_LIGHT)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.autowrap_mode = TextServer.AUTOWRAP_OFF
		key.custom_minimum_size.x = 46
		key.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		key.add_theme_font_override("font", UIStyle.body("bold"))
		key.add_theme_stylebox_override("normal", StationKit.plate(UIStyle.BRONZE_DARK, 1, 6, 3, Color("302319")))
		info.add_child(key)
		var title := StationKit.heading("Yield" if i == 0 else "Fight on", 25)
		var desc := UIStyle.label("End the duel." if i == 0 else "", 22)
		for label in [title, desc]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			info.add_child(label)
		if i == 1:
			cost = desc
			resume = key
	col.add_child(HSeparator.new())
	seconds = UIStyle.label("", 22, UIStyle.GOLD_LIGHT)
	seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(seconds)

func present(duel: Dictionary, key: String) -> void:
	resume.text = key
	cost.text = Loc.t("Stay wounded. Double the stake to %d denarii.") % (2 * int(duel.stake))
	tick(duel.pause)
	visible = true

func tick(remaining: float) -> void:
	var count := ceili(remaining)
	if count <= 0:
		hide()
	elif count != int(seconds.get_meta("seconds", -1)):
		seconds.set_meta("seconds", count)
		seconds.text = Loc.t("Yielding in %d s") % count
