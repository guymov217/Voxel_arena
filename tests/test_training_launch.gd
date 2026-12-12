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
		pick.select(index)
		pick.item_selected.emit(index)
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
