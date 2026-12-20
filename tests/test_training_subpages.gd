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

func test_saved_designs_use_exact_models_in_cards_and_gear() -> void:
	var first := Data.preset("axe").duplicate(true)
	var second := first.duplicate(true)
	second.voxels[0][3] = "gold"
	Save.set_value("forge_gallery", [first, second])
	Save.set_value("training_weapon", second)
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	add_child(viewport)
	var menu := preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	await get_tree().process_frame
	menu.training.my_main = "built"
	menu.training.my_off = "none"
	for dim in [Vector2i(1600, 900), Vector2i(1067, 600)]:
		viewport.size = dim
		menu.show_screen("training_designs")
		for i in 6:
			await get_tree().process_frame
		var scroll := menu.panel.find_child("TrainingDesigns", true, false) as ScrollContainer
		var previews := scroll.find_children("ModelPreview", "TextureRect", true, false)
		t.eq(previews.size(), 2, "two distinct saved models even with the same name")
		for i in previews.size():
			var preview: TextureRect = previews[i]
			t.eq(preview.get_meta("preview_key"), "weapon:" + str([first, second][i].hash()), "uses the saved voxels")
			t.eq(preview.mouse_filter, Control.MOUSE_FILTER_IGNORE, "preview permits normal scrolling")
			t.check(preview.get_global_rect().end.x <= scroll.get_global_rect().end.x, "saved preview fits on rail")
		var main := menu.panel.find_child("Equipped_main", true, false)
		var off := menu.panel.find_child("Equipped_off", true, false)
		var equipped := main.get_node_or_null("ModelPreview")
		t.check(equipped != null and equipped.get_meta("preview_key") == "weapon:" + str(second.hash()), "gear uses the selected design")
		t.check(not off.has_node("ModelPreview"), "empty slot has no dummy weapon")
	viewport.free()

func test_resizing_open_training_pages_keeps_controls_and_selection() -> void:
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(2048, 1080)
	add_child(viewport)
	var menu := preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	Save.data.forge_gallery = ["gladius", "axe", "mace", "spear"].map(func(id): return Data.preset(id).duplicate(true))
	Save.data.forge_gallery[0].name = "Amber Fang of the Evening Storm"
	Save.data.training_weapon = Save.data.forge_gallery[0]
	menu.training.my_main = "built"
	menu.training.armor = Armory.sanitize(["helmet", "leatherJerkin", "vambraces", "pauldrons", "cuisses", "greaves"])
	menu.training.bag = {}
	for item in Data.shop.throwables.keys().slice(-Throwables.BAG_KINDS):
		menu.training.bag[item] = 1
	for id in ["training", "training_designs", "training_armour"]:
		menu.show_screen(id)
		for i in 5:
			await get_tree().process_frame
		var page := menu.panel.get_child(0)
		var filter := page.find_child("TrainingDesignFilter", true, false) as OptionButton
		if id == "training_designs" and t.check(filter != null, "multi-family filter exists"):
			filter.select(1)
			filter.item_selected.emit(1)
		var rack = page.find_child("TrainingArmour", true, false)
		if rack:
			rack._preview("steelLorica")
		for dim in [Vector2i(1066, 600), Vector2i(1280, 720), Vector2i(2048, 1080)]:
			viewport.size = dim
			for i in 5:
				await get_tree().process_frame
			var canvas := menu.panel.get_viewport_rect().grow(1)
			t.check(canvas.encloses(menu.panel.get_global_rect()), "%s fits after resize to %s" % [id, dim])
			if not t.check(menu.panel.get_child(0) == page, "resize keeps the same page"):
				break
			for button: Button in page.find_children("*", "Button", true, false):
				if not button.is_visible_in_tree():
					continue
				var box := button.get_global_rect()
				var parent := button.get_parent()
				while parent != page and not parent is ScrollContainer:
					parent = parent.get_parent()
				if parent is ScrollContainer:
					var clip: Rect2 = parent.get_global_rect().grow(1)
					t.check(box.position.x >= clip.position.x and box.end.x <= clip.end.x, "%s fits the list at %s" % [button.text, dim])
				else:
					t.check(canvas.encloses(box), "%s remains visible at %s" % [button.text, dim])
			if filter:
				t.eq(filter.selected, 1, "the active weapon family survives a resize")
			if rack:
				t.eq(rack.preview_item, "steelLorica", "the fitting keeps its preview")
				t.eq(rack.worn, menu.training.armor, "previewing a swap does not change the kit")
				for grid: GridContainer in rack.shelves.find_children("*", "GridContainer", true, false):
					t.eq(grid.columns, 1 if dim.x <= 1280 else 2, "comparison text has room at %s" % dim)
			if id == "training":
				await _press(menu, "TrainingOptions")
				for toggle: CheckBox in page.find_children("*", "CheckBox", true, false):
					t.check(toggle.get_global_rect().size.y >= 24, "checkbox easy to target at %s" % dim)
				await _press(menu, "Close_options")
				await _press(menu, "TrainingEquipment")
				var bag: ScrollContainer = page.find_child("TrainingScreen", true, false).bag.get_child(1)
				var last: Button = bag.find_children("*", "Button", true, false)[-2]
				t.check(last.text == "−" and not last.disabled, "last stack can be removed")
				last.grab_focus()
				for i in 3:
					await get_tree().process_frame
				t.check(bag.get_global_rect().grow(1).encloses(last.get_global_rect()), "keyboard reaches end of full bag at %s" % dim)
				await _press(menu, "Close_equipment")
	viewport.free()
