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

func test_the_job_card_previews_when_reached_and_pays_once_when_pressed() -> void:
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
		for i in 3:
			await get_tree().process_frame
		t.eq(sm.service, "whetstone", "reached by the keys, it previews")
		t.eq([menu.coins(), menu.arms().main.sharpness], [250, 0.8], "and nothing is paid")
		var cost := Arms.upgrade_price("whetstone", menu.arms().main)
		var note := sm.footer.find_child("ProjectedBalance", true, false) as Label
		t.check(note != null and note.text.contains(str(250 - cost)), "projected purse")
		t.eq(sm.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and String(b.text).contains("Hone")).size(), 0, "one button for it: the card, no second one")
		var ev := InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.pressed = true
		job.gui_input.emit(ev)
		job.gui_input.emit(ev)
		for i in 400:
			if not is_instance_valid(sm) or not sm.busy:
				break
			await get_tree().process_frame
		t.eq(menu.coins(), 250 - cost, "pressed twice, paid once")
		t.eq(menu.arms().wear.R, range(10, 22), "honing did not repair the blade")
		t.check(is_equal_approx(menu.arms().main.sharpness, 0.9), "one upgrade")
	Save.set_value("coins", 0)
	menu.show_screen("yard")
	sm = _screen(menu)
	var jobs: Array = sm.find_children("*", "PanelContainer", true, false).filter(func(n): return n.has_meta("job"))
	t.check(not jobs.is_empty() and jobs.all(func(n): return not bool(n.get_meta("ok")) or String(n.get_meta("job")) == ""), "no money, nothing to press")
	sm._pick({"kind": "arm", "side": "L"})
	t.check(sm.service != "whetstone", "selection did not carry over to the shield")
	menu.queue_free()
	await get_tree().process_frame

func test_hand_picture_uses_damage_and_repair_without_editing_the_owned_design() -> void:
	var arms := _arms()
	var original := arms.duplicate(true)
	var now := SmithScreen.hand_design(arms, "R")
	var cells: Array = original.main.voxels
	t.eq(now.voxels, cells.slice(0, 10) + cells.slice(22), "only missing cells are excluded")
	t.eq(SmithScreen.hand_design(arms, "L"), original.off, "the other hand is unchanged")
	var repaired: Dictionary = SmithScreen.service_quote(arms, "R", "repair").arms
	t.eq(SmithScreen.hand_design(repaired, "R"), original.main, "repair preview restores every cell")
	t.eq(arms, original, "preview leaves the owned design intact")
	arms.off = null
	t.eq(SmithScreen.hand_design(arms, "L"), {}, "no model for an empty hand")

func _check_models(sm: SmithScreen, expected: Dictionary) -> void:
	var seen := []
	for card in sm.list_host.find_children("*", "PanelContainer", true, false):
		var key: String = card.get_meta("key", "")
		if not expected.has(key):
			continue
		seen.append(key)
		var picture := card.find_child("ModelPreview", true, false) as TextureRect
		if not t.check(picture != null, key + " has a picture"):
			continue
		t.eq(picture.get_meta("preview_key", ""), expected[key], key + " uses its own model")
		t.eq(picture.mouse_filter, Control.MOUSE_FILTER_IGNORE, key + " stays clickable")
		t.check(picture.size.x >= 40 and card.get_global_rect().grow(1).encloses(picture.get_global_rect()), key + " picture fits")
		if sm.compact and sm.catalogue_scroll:
			var shelf := sm.catalogue_scroll.get_global_rect().grow(1)
			if shelf.intersects(picture.get_global_rect()):
				t.check(shelf.encloses(picture.get_global_rect()), key + " thumbnail is fully visible when opening a tab")
		for label in card.find_children("*", "Label", true, false):
			t.check(label.size.x >= 64 and not picture.get_global_rect().intersects(label.get_global_rect()), key + " still has room for the label")
	t.eq(seen.size(), expected.size(), "all expected items on " + sm.group)
	t.eq(sm.list_host.find_children("ModelPreview", "TextureRect", true, false).size(), expected.size(), "no duplicate pictures")

func test_smith_cards_show_actual_models_at_two_sizes() -> void:
	var arms := _arms()
	arms.rack = [Data.preset("axe")]
	Save.set_value("arms", arms)
	Save.set_value("stage", 13)
	Save.set_value("body", Body.sanitize({"missing": ["shinR"], "prosthetics": {"shinR": "peg"}, "pro_up": {"shinR": 1}}))
	var custom: Dictionary = arms.main.duplicate(true)
	custom.voxels[0][3] = "gold"
	Save.set_value("forge_gallery", [arms.main, custom])
	var vp := SubViewport.new()
	vp.disable_3d = true
	add_child(vp)
	var menu := preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	vp.add_child(menu)
	for extent in [Vector2i(1067, 600), Vector2i(1600, 900)]:
		vp.size = extent
		menu.smith_group = "arms"
		menu.show_screen("yard")
		var sm := _screen(menu)
		var catalogue := {
			"arms": {"row:arm:R": "weapon:%d" % SmithScreen.hand_design(arms, "R").hash(),
				"row:arm:L": "weapon:%d" % arms.off.hash(), "row:rack:0": "weapon:%d" % arms.rack[0].hash(),
				"row:pro:shinR": "pro:peg:shinR:1"},
			"designs": {"tile:design:0": "weapon:%d" % arms.main.hash(), "tile:design:1": "weapon:%d" % custom.hash()},
			"sale": {}, "works": {}}
		for base in Arms.bases():
			catalogue.sale["tile:base:" + base.key] = "weapon:%d" % Data.preset(base.key).hash()
		var works := Arms.oddities(menu.run_seed(), 13)
		for i in works.size():
			catalogue.works["tile:odd:%d" % i] = "weapon:%d" % works[i].hash()
		for group in catalogue:
			sm._switch_group(group)
			for i in 8:
				await get_tree().process_frame
			_check_models(sm, catalogue[group])
			if group == "sale":
				var shelf := sm.catalogue_scroll
				var key: String = "tile:base:" + Arms.bases()[5].key
				var tile: Control
				for card in shelf.find_children("*", "PanelContainer", true, false):
					if card.get_meta("key", "") == key:
						tile = card
				tile.grab_focus()
				sm.catalogue_scroll.scroll_vertical = 120
				var offset := sm.catalogue_scroll.scroll_vertical
				t.check(offset > 0, "catalogue is scrollable")
				sm._pick({"kind": "base", "key": Arms.bases()[5].key})
				for i in 8:
					await get_tree().process_frame
				t.eq(sm.catalogue_scroll.scroll_vertical, offset, "picking a model keeps the same shelf visible")
				t.check(sm.catalogue_scroll == shelf and is_instance_valid(tile) and tile.has_focus() and tile.has_meta("start"), "highlight changes on the existing focused tile")
	vp.queue_free()
	await get_tree().process_frame
