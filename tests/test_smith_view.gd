extends Node
## Smith services should quote the same transformation the player receives.
var t

func _arms() -> Dictionary:
	return {"main": Data.preset("gladius").duplicate(true), "off": Data.preset("roundShield").duplicate(true),
		"rack": [], "wear": {"R": range(10, 22), "L": []}}

func test_quotes_are_non_destructive_and_use_the_actual_design() -> void:
	var a := _arms()
	var initial := a.duplicate(true)
	var repair := SmithScreen.service_quote(a, "R", "repair")
	t.eq(repair.cost, Arms.repair_cost(a, "R"), "same cost as Arms")
	t.eq([repair.before, repair.after], [roundi(100 * Arms.condition(a, "R")), 100], "current and repaired condition")
	t.eq(repair.arms.wear.R, [], "no missing cells after repair")
	var sharp := SmithScreen.service_quote(a, "R", "whetstone")
	t.eq([sharp.before, sharp.after], [80, 90], "the actual sharpness gain")
	t.eq(sharp.arms.wear.R, a.wear.R, "honing leaves wear intact")
	var steel := SmithScreen.service_quote(a, "R", "temper")
	t.check(steel.after > steel.before, "only the converted cells count")
	t.eq(steel.arms, Arms.upgrade(initial.duplicate(true), "R", "temper").arms, "same steel design")
	t.eq(a, initial, "previewing never modifies the player's design")
	t.check(SmithScreen.service_quote(a, "L", "whetstone").why != "", "no edge on a shield")
	a.main.sharpness = 0.96
	t.eq(SmithScreen.service_quote(a, "R", "whetstone").after, 100, "gain capped at 100%")

func _screen(menu: Control) -> SmithScreen:
	for n in menu.panel.find_children("*", "VBoxContainer", true, false):
		if n is SmithScreen:
			return n
	return null

func test_keyboard_selection_previews_only_and_double_confirmation_pays_once() -> void:
	Save.set_value("coins", 250)
	Save.set_value("arms", _arms())
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	menu.show_screen("yard")
	for i in 6:
		await get_tree().process_frame
	var sm := _screen(menu)
	t.eq(sm.service, "repair", "first available service")
	var job: Control = null
	for n in sm.find_children("*", "PanelContainer", true, false):
		if n.get_meta("job", "") == "Hone the edge":
			job = n
	t.check(job != null and job.focus_mode == Control.FOCUS_ALL, "job accepts keyboard and pad")
	if job != null:
		job.grab_focus()
		var ev := InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.pressed = true
		job.gui_input.emit(ev)
		for i in 5:
			await get_tree().process_frame
		t.eq(sm.service, "whetstone", "Enter previews")
		t.eq([menu.coins(), menu.arms().main.sharpness], [250, 0.8], "no automatic payment")
		var cost := Arms.upgrade_price("whetstone", menu.arms().main)
		var note := sm.footer.find_child("ProjectedBalance", true, false) as Label
		t.check(note != null and note.text.contains(str(250 - cost)), "projected purse")
		sm.commit.pressed.emit()
		sm.commit.pressed.emit()
		for i in 400:
			if not is_instance_valid(sm) or not sm.busy:
				break
			await get_tree().process_frame
		t.eq(menu.coins(), 250 - cost, "one payment")
		t.eq(menu.arms().wear.R, range(10, 22), "honing did not repair the blade")
		t.check(is_equal_approx(menu.arms().main.sharpness, 0.9), "one upgrade")
	Save.set_value("coins", 0)
	menu.show_screen("yard")
	sm = _screen(menu)
	t.check(sm.commit.disabled, "no money, no charge")
	sm._pick({"kind": "arm", "side": "L"})
	t.check(sm.service != "whetstone", "selection did not carry over to the shield")
	menu.queue_free()
	await get_tree().process_frame
