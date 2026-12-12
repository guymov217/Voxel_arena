extends Node
## Go through each entry point. Only ownership and the return destination
## should change, never the tools or input available in the workspace.
const Menu = preload("res://scripts/ui/menu.gd")
var t

func _settle() -> void:
	for i in 6:
		await get_tree().process_frame

func _menu() -> Menu:
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.disable_3d = true
	add_child(vp)
	var m := Menu.new()
	m.backdrop_off = true
	vp.add_child(m)
	return m

func _escape(vp: Viewport) -> void:
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.pressed = true
	vp.push_input(k, true)
	k.pressed = false
	vp.push_input(k, true)

func test_six_entries_one_editor() -> void:
	var m := _menu()
	Save.data.arms = {"main": Data.preset("gladius").duplicate(true), "off": null, "rack": [], "wear": {"R": [], "L": []}}
	await _settle()
	var exits := {"main":"main", "smith":"yard", "scratch":"yard", "training":"training", "arena":"endless", "contest":"ff_contest"}
	var normal_tools := []
	for route in exits:
		m.show_screen(exits[route])
		var funds := m.coins()
		match route:
			"main": m._workshop_forge()
			"smith": m.open_forge("R")
			"scratch": m._scratch_forge()
			"training": m._training_forge("L")
			"arena": m._endless_forge("R")
			"contest":
				m.ff = {"phase":"weapons", "kit":{"main":"", "off":"", "armor":[]}, "times":ForgeFight.DEFAULT, "ready":false}
				m._ff_forge("main")
		await _settle()
		var f := m.active_editor as Menu.ForgeEditor
		if not t.check(f != null and not m.panel.visible, route + " only the editor is visible"):
			continue
		t.eq(f.free_build, route not in ["smith", "scratch"], route + " payment policy")
		var modes := []
		for tab in f.mode_row.get_children():
			modes.append(tab.get_meta("mode"))
			if modes.back() == "voxels":
				tab.pressed.emit()
		await _settle()
		t.eq(f.mode, "voxels", route + " enters Shape by hand")
		if normal_tools.is_empty():
			normal_tools = modes
		t.eq(modes, normal_tools, route + " same editor tabs")
		var standard: Rect2 = f.layout.workspace
		f.layout.focus_button.pressed.emit()
		await _settle()
		t.check(f.layout.focused and f.layout.workspace.size.x > standard.size.x, route + " wider workspace")
		t.check(f.layout.tools.is_visible_in_tree() and f.layout.materials.is_visible_in_tree(), route + " tools still accessible")
		_escape(m.get_viewport())
		await _settle()
		t.check(is_instance_valid(f) and not f.layout.focused and not m.panel.visible, route + " first Escape restores panels")
		_escape(m.get_viewport())
		await _settle()
		t.check(not is_instance_valid(m.active_editor) and m.panel.is_visible_in_tree(), route + " restores a single menu")
		t.eq(m.screen, exits[route], route + " return destination")
		t.eq(m.coins(), funds, route + " no charge for cancelling")
		if route == "training":
			t.check(m.panel.find_child("Panel_equipment", true, false).is_visible_in_tree(), "returns to the equipment drawer")
	m.get_parent().queue_free()
	await _settle()

func test_nested_drawers_restore_bag_and_selection() -> void:
	var m := _menu()
	m.show_screen("training")
	m.panel.find_child("TrainingEquipment", true, false).pressed.emit()
	await _settle()
	var pick := m.training.duplicate(true)
	for page in ["training_designs", "training_armour"]:
		var bag: ScrollContainer = m.panel.find_child("TrainingScreen", true, false).bag.get_child(1)
		bag.scroll_vertical = 122
		var at := bag.scroll_vertical
		t.check(at > 0, "scrolled down the bag")
		m.show_screen(page)
		await _settle()
		_escape(m.get_viewport())
		await _settle()
		if not t.check(m.screen == "training", "back from " + page):
			break
		var home = m.panel.find_child("TrainingScreen", true, false)
		t.check(home.gear_page.is_visible_in_tree(), "equipment still open")
		t.eq(home.bag.get_child(1).scroll_vertical, at, "scroll restored after " + page)
		t.eq(m.training, pick, "both hands and bag unchanged")
	m.get_parent().queue_free()
	await _settle()

func test_smith_sale_escape_and_focus() -> void:
	var m := _menu()
	Save.data.arms = {"main": Data.preset("gladius").duplicate(true), "off": null, "rack": [], "wear": {"R": [], "L": []}}
	m.show_screen("yard")
	await _settle()
	var before := m.arms().duplicate(true)
	var cash := m.coins()
	m._sell_confirm("R")
	await _settle()
	var focus := m.get_viewport().gui_get_focus_owner() as Button
	t.check(focus != null and focus.text == "Keep it", "safe default")
	_escape(m.get_viewport())
	await _settle()
	t.check(m.screen == "yard" and not is_instance_valid(m.sale_dialog), "Esc dismisses just the sale")
	t.eq(m.arms(), before, "keeps current item")
	t.eq(m.coins(), cash, "keeps balance")
	m.get_parent().queue_free()
	await _settle()

func test_road_open_on_first_frame_and_from_stock() -> void:
	var m := _menu()
	Save.data.stage = 13
	m.match_ = Match.new()
	m.match_.mode = "yard"
	m.world_root.add_child(m.match_)
	m.match_.process_mode = Node.PROCESS_MODE_DISABLED
	for early in [false, true]:
		m.show_screen("market")
		if not early:
			await _settle()
		var road: Button = m.panel.find_child("TraderRoad", true, false)
		if early:
			# Reproduce the transient GL layout captured when a single column
			# inherited its pre-wrap height while the outer margins fit.
			m.menu_column.size.y = 2632
		for i in 2:
			road.pressed.emit()
			await _settle()
			var rect := m.panel.get_global_rect()
			t.check(m.get_viewport_rect().encloses(rect), "market remains in viewport %s %s %s %s" % [early, rect, m.size, m.menu_side.size])
			t.check(rect.encloses(road.get_global_rect()), "road and bag switch stays inside panel")
		m.show_screen("market")
		await _settle()
		for item in m.panel.find_children("*", "VBoxContainer", true, false):
			if item is MarketScreen:
				item._pick("greekFire")
				break
		await _settle()
		t.check(m.get_viewport_rect().encloses(m.panel.get_global_rect()), "locked ware stays in the market")
	m.get_parent().queue_free()
	await _settle()

func test_forced_transition_drops_unpaid_draft_and_stops_trial() -> void:
	var m := _menu()
	Save.data.arms = {"main": Data.preset("gladius").duplicate(true), "off": null, "rack": [], "wear": {"R": [], "L": []}}
	m.show_screen("yard")
	var before := m.arms().duplicate(true)
	var funds := m.coins()
	m.open_forge("R")
	await _settle()
	m._interrupt_editor()
	m.show_screen("mp")
	await _settle()
	t.check(not is_instance_valid(m.active_editor) and m.panel.visible, "room transitions close the bench")
	t.eq(m.arms(), before, "unpaid edits are discarded")
	t.eq(m.coins(), funds, "transition did not submit the order")
	m.ff = {"phase":"weapons", "kit":{"main":Data.preset("gladius").duplicate(true), "off":"", "armor":[]}, "times":ForgeFight.DEFAULT, "ready":false}
	m._ff_forge("main")
	await _settle()
	var f := m.active_editor
	m.try_from_forge(f, m.ff.kit.main, "gladiator", false)
	await _settle()
	t.check(m.forge_trying == f and m.try_layer != null, "trial active")
	m._ff_phase("fight")
	await _settle()
	t.check(m.try_layer == null and m.forge_trying == null and m.match_ == null, "timer ends the trial and clears its overlay")
	t.check(not is_instance_valid(m.active_editor) and m.panel.is_visible_in_tree() and m.screen == "ff_contest", "timer returns to contest")
	m.get_parent().queue_free()
	await _settle()
