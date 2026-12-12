extends Node
## The equipment drawers link to two pages that rebuild when a piece is worn or removed.
var t

func _press(menu, text: String) -> void:
	for b: Button in menu.panel.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and (b.text == text or b.name == text):
			t.check(not b.disabled and b.get_viewport_rect().encloses(b.get_global_rect()),
				"%s reachable on %s at %s" % [text, menu.screen, b.get_global_rect()])
			b.pressed.emit()
			for i in 5:
				await get_tree().process_frame
			return
	t.check(false, "missing %s on %s" % [text, menu.screen])

func test_training_equipment_subpages_after_redraw() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	viewport.disable_3d = true
	add_child(viewport)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	await get_tree().process_frame
	menu.show_screen("training")
	for i in 5:
		await get_tree().process_frame
	await _press(menu, "TrainingEquipment")
	await _press(menu, "Armour (free in training)")
	await _press(menu, "Wear")
	t.eq(menu.training.armor.size(), 1, "wear one piece")
	await _press(menu, "Take it all off")
	menu.training.armor = Armory.sanitize(["helmet", "leatherJerkin", "vambraces", "pauldrons", "cuisses", "greaves"])
	menu.show_screen("training_armour")
	for i in 5:
		await get_tree().process_frame
	await _press(menu, "Take it all off")
	t.check(menu.training.armor.is_empty(), "remove the entire set")
	await _press(menu, "Back")
	Save.data.forge_gallery = ["gladius", "axe", "mace", "trident"].map(func(id): return Data.preset(id).duplicate(true))
	await _press(menu, "TrainingEquipment")
	await _press(menu, "Weapons from My designs")
	var buttons := 0
	for b: Button in menu.panel.find_children("*", "Button", true, false):
		if b.text == "Main hand" or b.text == "Off hand":
			buttons += 1
			var scroll := b.get_parent()
			while scroll != null and not scroll is ScrollContainer:
				scroll = scroll.get_parent()
			var bounds := (scroll as Control).get_global_rect()
			var box := b.get_global_rect()
			t.check(box.position.x >= bounds.position.x and box.end.x <= bounds.end.x, "both hand buttons fit each design")
	t.eq(buttons, 8, "four designs for either hand")
	await _press(menu, "Off hand")
	t.check(menu.training_opts().loadout_override.off is Dictionary, "a custom design in the off hand")
