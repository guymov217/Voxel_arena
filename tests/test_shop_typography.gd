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

## A shop draws its own focus treatment over the menu theme. Even at the
## edge of a scrolling shelf, the complete ring must stay inside the card.
func test_stall_focus_stays_inside_each_control() -> void:
	var prev := StationKit.keys_on
	StationKit.keys_on = true
	var box := VBoxContainer.new()
	add_child(box)
	var button := StationKit.button("Buy", func(): pass, true)
	var card := StationKit.card()
	card.custom_minimum_size = Vector2(210, 48)
	StationKit.pickable(card, func(): pass, "sample")
	box.add_child(button)
	box.add_child(card)
	await get_tree().process_frame
	for control: Control in [button, card]:
		var before := control.get_global_rect()
		control.grab_focus()
		await get_tree().process_frame
		var edge := control.get_theme_stylebox("focus" if control == button else "panel") as StyleBoxFlat
		t.check(control.has_focus() and edge != null, "keyboard focus is visible")
		if edge:
			t.check(edge.border_width_top >= 2 and edge.shadow_size == 0, "high-contrast focus without overlap")
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				t.check(edge.get_expand_margin(side) <= 0, "ring stays inside the control")
		t.eq(control.get_global_rect(), before, "no movement when focus changes")
	StationKit.keys_on = prev
	box.free()

func test_long_names_fit_the_bag_and_weapon_cards() -> void:
	Save.reset()
	var custom := Data.preset("gladius").duplicate(true)
	custom.name = "W".repeat(32)
	Save.set_value("arms", {"main": custom, "off": Data.preset("dagger"), "rack": [custom], "wear": {}})
	Save.set_value("kit", {"oliveOil": 1, "mystery": 1, "chickens": 1, "darts": 1, "bigNet": 1,
		"telekinesis": 1, "poisonArrow": 1, "blastArrow": 1, "bodkinArrow": 1})
	var vp := SubViewport.new()
	vp.disable_3d = true
	add_child(vp)
	var menu := preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	vp.add_child(menu)
	var yard := Match.new()
	yard.mode = "yard"
	add_child(yard)
	menu.match_ = yard
	for setup in [["market", Vector2i(1348, 772)], ["market", Vector2i(1066, 600)], ["yard", Vector2i(1066, 600)]]:
		var page: String = setup[0]
		vp.size = setup[1]
		await get_tree().process_frame
		menu.show_screen(page)
		for frame in 10:
			await get_tree().process_frame
		if page == "market":
			var shelf := menu.panel.find_child("Wares", true, false) as ScrollContainer
			t.check(shelf.get_child(0).size.y <= shelf.size.y, "the last row is visible above the bag at %s (%s of %s)" % [vp.size, shelf.get_child(0).size.y, shelf.size.y])
		var tested := 0
		for label: Label in menu.panel.find_children("*", "Label", true, false):
			if not label.is_visible_in_tree() or (label.text != custom.name and label.name != "ItemName"):
				continue
			tested += 1
			t.check(label.get_visible_line_count() >= label.get_line_count() and not label.clip_text, "complete name: " + label.text)
			if label.text == custom.name:
				t.check(label.get_line_count() > 1, "long weapon name wraps")
			t.check(label.get_parent().get_global_rect().grow(1).encloses(label.get_global_rect()), "label fits its card")
		t.check(tested >= (9 if page == "market" else 2), "the full bag, equipped weapon and rack were checked")
		t.check(menu.panel.get_viewport_rect().grow(1).encloses(menu.panel.get_global_rect()), "shop remains on screen")
	menu.match_ = null
	yard.free()
	vp.free()
