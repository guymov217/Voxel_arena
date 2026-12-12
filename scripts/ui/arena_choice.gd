extends PanelContainer
## A local Duel decision uses the existing binding and the live match
## countdown. The prompt is display-only; no keys or timers are consumed.

var seconds: Label
var cost: Label
var resume: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StationKit.plate(UIStyle.BRONZE_DARK, 1, 20, 6, Color("14110ff8")))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	for i in 2:
		var plate := StationKit.card(UIStyle.BRONZE_DARK, 1, 18)
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(plate)
		var info := VBoxContainer.new()
		plate.add_child(info)
		var title := StationKit.heading("", 26)
		var desc := UIStyle.label("", 23)
		for label in [title, desc]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			info.add_child(label)
		if i == 0:
			title.text = "Y   ·   " + Loc.t("Yield")
			desc.text = Loc.t("End the duel.")
		else:
			cost = desc
			resume = title
	seconds = UIStyle.label("", 22, UIStyle.GOLD_LIGHT)
	seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(seconds)

func present(duel: Dictionary, key: String) -> void:
	resume.text = key + "   ·   " + Loc.t("Fight on")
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
