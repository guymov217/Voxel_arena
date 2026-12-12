extends Node
## Exercise Start training itself, including saved picks and the live arena's rules.
const Menu := preload("res://scripts/ui/menu.gd")
var t

class TrainingMenu extends Menu:
	func start(opts: Dictionary) -> void:
		opts.headless = true
		super.start(opts)

func _picker(panel: Control) -> OptionButton:
	for pick: OptionButton in panel.find_children("*", "OptionButton", true, false):
		if pick.item_count > 0 and pick.get_item_text(0) == Loc.t(ArenaMap.name_of(ArenaMap.COLOSSEUM)):
			return pick
	return null

func _launch(panel: Control) -> Button:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == Loc.t("Start training"):
			return button
	return null

func test_training_launches_each_arena_and_restores_the_previous_pick() -> void:
	var previous_nodes := get_tree().root.get_children()
	var menu := TrainingMenu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.set_value("training", {"arena": "ruined_temple"})
	var defaults := menu.training.duplicate(true)
	var arenas := ArenaMap.training_choices()
	var previous := 0
	# Return to the Colosseum last to catch stale terrain and hazards.
	for step in arenas.size():
		var index := (step + 1) % arenas.size()
		var id: String = arenas[index]
		# Reload into fresh defaults. The prior dictionary belongs to Save.
		menu.training = defaults.duplicate(true)
		menu._training_loaded = false
		menu.show_screen("training")
		await get_tree().process_frame
		var pick := _picker(menu.panel)
		var start := _launch(menu.panel)
		if not t.check(pick != null and start != null and not start.disabled, "%s has usable controls" % id):
			break
		t.eq(pick.selected, previous, "restores %s" % arenas[previous])
		var card := menu.panel.find_child("Arena_" + id, true, false) as Button
		if not t.check(card != null and card.is_visible_in_tree(), "%s has a visible card" % id):
			break
		var photo := card.get_node("Thumbnail") as TextureRect
		t.check(photo.texture != null, "%s thumbnail is imported" % id)
		card.pressed.emit()
		t.eq(pick.selected, index, "%s synced with the accessible list" % id)
		var idle := card.get_theme_stylebox("normal") as StyleBoxFlat
		var chosen := card.get_theme_stylebox("pressed") as StyleBoxFlat
		t.check(card.button_pressed and is_equal_approx(photo.modulate.a, 1.0), "%s selected at full brightness" % id)
		t.check(chosen.border_color != idle.border_color and chosen.border_width_top > 0, "%s distinguished by its border" % id)
		var old := menu.panel.find_child("Arena_" + arenas[previous], true, false) as Button
		t.check(not old.button_pressed and old.get_node("Thumbnail").modulate.a < 1.0, "previous selection cleared")
		start.pressed.emit()
		var m := menu.match_
		if not t.check(is_instance_valid(m), "%s starts a match" % id):
			break
		t.eq(Save.get_value("training", {}).get("arena"), id, "%s is saved" % id)
		t.eq(m.mode, "training", "%s starts regular training" % id)
		t.eq(m.arena.theme, id, "%s builds the displayed arena" % id)
		t.eq(m.enemies().size(), 1, "%s has one sparring partner" % id)
		t.eq(m.on_map(), id != ArenaMap.COLOSSEUM, "%s uses the correct spawn rules" % id)
		if id != ArenaMap.COLOSSEUM:
			t.eq(m.arena.time_of_day, ArenaMap.sky_of(id), "%s uses its own sky" % id)
		if ArenaMap.is_evolution(id):
			t.check(m._evolution_terrain != null and m._evolution_terrain.map_id == id, "%s active terrain" % id)
			t.check(m.hazard_specs.is_empty(), "%s has no legacy traps" % id)
		else:
			t.check(m._evolution_terrain == null, "%s has no leftover terrain" % id)
			t.eq(m.hazard_specs, ArenaMap.hazards_of(id), "%s uses its own traps" % id)
		menu._end_match()
		await get_tree().process_frame
		t.check(not is_instance_valid(m) and menu.world_root.get_child_count() == 0, "%s was released" % id)
		previous = index
	for node in get_tree().root.get_children():
		if node is FpsMeter and not previous_nodes.has(node):
			node.queue_free()
	menu.world_root.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func _select(pick: OptionButton, label: String) -> void:
	for i in pick.item_count:
		if pick.get_item_text(i) == Loc.t(label):
			pick.select(i)
			pick.item_selected.emit(i)
			return
	t.check(false, "Missing option %s" % label)

func test_equipment_and_rules_reach_the_fighter() -> void:
	var previous_nodes := get_tree().root.get_children()
	var menu := TrainingMenu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.set_value("training", {"bag": {}})
	menu.show_screen("training")
	await get_tree().process_frame
	var panel := menu.panel
	panel.find_child("TrainingEquipment", true, false).pressed.emit()
	await get_tree().process_frame
	_select(panel.find_child("Pick_my_main", true, false), Data.preset("mace").name)
	_select(panel.find_child("Pick_my_off", true, false), "Dagger")
	for button: Button in panel.find_child("Panel_equipment", true, false).find_children("*", "Button", true, false):
		if button.text == "+":
			button.pressed.emit()
			break
	panel.find_child("Close_equipment", true, false).pressed.emit()
	panel.find_child("TrainingOptions", true, false).pressed.emit()
	panel.find_child("Check_immortal", true, false).button_pressed = false
	panel.find_child("Close_options", true, false).pressed.emit()
	_launch(panel).pressed.emit()
	var m := menu.match_
	if t.check(is_instance_valid(m), "the configured training session begins"):
		t.eq(m.me.f.weapons.R.design.name, Data.preset("mace").name, "the selected main hand is equipped")
		t.eq(m.me.f.weapons.L.design.name, Data.preset("dagger").name, "the selected off hand is equipped")
		t.eq(m.me.inventory.get(Data.shop.throwables.keys()[0]), 1, "the chosen bag item was delivered")
		t.eq(m.training.immortal, false, "the selected rule applies to this bout")
		menu._end_match()
	for node in get_tree().root.get_children():
		if node is FpsMeter and not previous_nodes.has(node):
			node.queue_free()
	menu.world_root.queue_free()
	menu.queue_free()
	await get_tree().process_frame
