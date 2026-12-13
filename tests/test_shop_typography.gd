extends Node
## Both training and the market expose the same numbered bag with real item names.
var t

func test_full_bag_keys_names_quantities_and_width() -> void:
	var kit := {}
	for id in Data.shop.throwables.keys().slice(0, Throwables.BAG_KINDS):
		kit[id] = mini(3, Throwables.stack_max(id))
	var order := Throwables.hotbar_of(kit)
	for width in [385, 750]:
		var strip := StationKit.bag_strip(kit, 35 if width < 400 else 54, width < 400)
		strip.size = Vector2(width, 100)
		add_child(strip)
		for frame in 5:
			await get_tree().process_frame
		t.eq(strip.get_meta("order"), order, "same order as the fight")
		t.eq(strip.find_children("*", "TextureRect", true, false).size(), order.size(), "one model per occupied slot")
		t.check(strip.size.x <= width + 1, "the bag fits its column")
		var slots: Array = strip.get_meta("slots")
		t.eq(slots.size(), Throwables.BAG_KINDS, "all keys visible")
		for i in slots.size():
			var slot: Control = slots[i]
			var title := Loc.t(String(Data.shop.throwables[order[i]].name))
			t.check(strip.get_global_rect().grow(1).encloses(slot.get_global_rect()), "inside the bag")
			t.eq(slot.get_node("Hotkey").text, str(i + 1), "key")
			t.eq(slot.get_node("ItemName").text, title, "name")
			t.eq(slot.get_node("Quantity").text, "×%d" % kit[order[i]], "count")
			var model := slot.get_node_or_null("ModelPreview") as TextureRect
			if t.check(model != null, "slot has an item model"):
				t.eq(model.get_meta("preview_key"), "item:" + order[i], "model corresponds to the hotkey")
				t.check(slot.get_global_rect().encloses(model.get_global_rect()), "model does not overflow")
			t.check(slot.get_node("ItemName").size.x >= 40 and slot.accessibility_name.contains(title), "legible with the full name available")
			for j in i:
				t.check(not slot.get_global_rect().intersects(slots[j].get_global_rect()), "separate slots")
		strip.queue_free()
		await get_tree().process_frame

func test_empty_bag_has_no_placeholder_slots() -> void:
	var strip := StationKit.bag_strip({})
	t.eq(strip.get_meta("slots"), [], "no empty tiles")
	t.eq(strip.get_meta("order"), [], "no assigned hotkeys")
	strip.free()

func test_full_bag_inside_equipment_and_market() -> void:
	Save.reset()
	var kit := {}
	for id in Data.shop.throwables.keys().slice(0, Throwables.BAG_KINDS):
		kit[id] = 1
	Save.set_value("kit", kit)
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	add_child(viewport)
	var menu := preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	var yard := Match.new()
	yard.mode = "yard"
	add_child(yard)
	for extent in [Vector2i(1067, 600), Vector2i(1600, 900)]:
		viewport.size = extent
		await get_tree().process_frame
		for page in ["training", "market"]:
			menu.match_ = yard if page == "market" else null
			menu.training.bag = kit.duplicate()
			menu.show_screen(page)
			if page == "training":
				menu.panel.find_child("TrainingEquipment", true, false).pressed.emit()
			for frame in 8:
				await get_tree().process_frame
			var strip := menu.panel.find_child("BagContents", true, false) as Control
			var area := Rect2(Vector2.ZERO, Vector2(extent))
			var bounds: Control = menu.panel.find_child("Panel_equipment", true, false) as Control if page == "training" else menu.panel
			t.check(area.grow(1).encloses(bounds.get_global_rect()), "%s fits %s" % [page, extent])
			t.check(strip.is_visible_in_tree() and bounds.get_global_rect().encloses(strip.get_global_rect()), "bag inside %s" % page)
			t.eq(strip.get_meta("order"), Throwables.hotbar_of(kit), "full bag in %s" % page)
	menu.match_ = null
	yard.queue_free()
	viewport.queue_free()
	await get_tree().process_frame
