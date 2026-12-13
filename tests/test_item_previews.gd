extends Node
## Item identity survives layout changes, save names and rapid selections.
const Menu := preload("res://scripts/ui/menu.gd")
const Loadout := preload("res://scripts/ui/arena_loadout.gd")
var t

func _settle() -> void:
	for i in 8:
		await get_tree().process_frame

func _menu(dim: Vector2i) -> Menu:
	var view := SubViewport.new()
	view.size = dim
	view.disable_3d = true
	add_child(view)
	var menu := Menu.new()
	menu.backdrop_off = true
	view.add_child(menu)
	return menu

func _keys(parent: Node) -> Array:
	var keys := []
	for picture in parent.find_children("*", "TextureRect", true, false):
		if picture.has_meta("preview_key"):
			keys.append(picture.get_meta("preview_key"))
	return keys

func test_all_wares_are_real_models_and_target_reuse_ignores_stale_requests() -> void:
	var row := HBoxContainer.new()
	for id in Data.shop.throwables:
		var kind = Thumbs.item_type(id)
		# Bandages are held supplies. They have Items.visual geometry
		# without an entry in the projectile physics table.
		if not t.check(kind != null and (Items.TYPES.has(kind) or (id == "bandage" and kind == "bandage")), "game asset for " + id):
			continue
		var model := Items.visual(kind)
		t.check(model.get_child_count() > 0, "nonempty model for " + id)
		model.free()
		var pic := Thumbs.preview_item(row, id, 36)
		t.eq(pic.get_meta("preview_key"), "item:" + id, "identity before entering tree")
		t.eq(pic.mouse_filter, Control.MOUSE_FILTER_IGNORE, "no click capture")
	t.eq(Thumbs.item_type("thunderPot"), "pot_thunder", "actual Thunder Pot")
	t.check(Thumbs.preview_item(row, "bad_id", 40) == null, "unknown items have no substitute")
	t.check(Thumbs.preview_weapon(row, {}, 40) == null, "an empty hand has no substitute")
	var changing := TextureRect.new()
	row.add_child(changing)
	Thumbs.item(changing, "bread")
	Thumbs.item(changing, "thunderPot")
	t.eq(changing.tree_entered.get_connections().size(), 1, "only the latest job survives before entering the scene")
	add_child(row)
	t.check(not Thumbs._current(changing, "item:bread"), "late bread render rejected")
	t.check(Thumbs._current(changing, "item:thunderPot"), "latest item requested")
	row.remove_child(changing)
	t.check(not Thumbs._current(changing, "item:thunderPot"), "skip closed pages")
	changing.free()
	row.free()

func test_training_and_arena_match_both_hands_and_entire_bag() -> void:
	var custom := Data.preset("axe").duplicate(true)
	custom.name = "Gladius"
	custom.voxels[0][3] = "gold"
	Save.set_value("training_weapon", custom)
	Save.set_value("training", {"my_main":"built", "my_off":"roundShield"})
	Save.set_value("endless_weapon", custom)
	Save.set_value("endless_kit", {"main":"built", "off":"roundShield", "bag":{"thunderPot":2}})
	var hands := ["weapon:" + str(custom.hash()), "weapon:" + str(Data.preset("roundShield").hash())]
	for dim in [Vector2i(1067, 600), Vector2i(1600, 900)]:
		var m := _menu(dim)
		await _settle()
		m.show_screen("training")
		await _settle()
		var summary := m.panel.find_child("TrainingHands", true, false)
		t.eq(_keys(summary), hands, "summary uses saved voxels instead of the matching preset name")
		m.panel.find_child("TrainingEquipment", true, false).pressed.emit()
		await _settle()
		for training in [true, false]:
			if not training:
				m.show_screen("endless")
				await _settle()
			var root: Node = m.panel.find_child("Panel_equipment", true, false) if training else m.panel
			for key in ["main", "off"]:
				var pic: TextureRect = root.find_child("Preview_" + key, true, false)
				t.eq(pic.get_meta("preview_key"), hands[0 if key == "main" else 1], "larger slot follows actual loadout")
			var entries := root.find_children("BagCount", "Label", true, false)
			t.eq(entries.size(), Data.shop.throwables.size(), "all bag entries available")
			var seen := []
			for count in entries:
				var line: Control = count.get_parent()
				var photo := line.get_node("ModelPreview") as TextureRect
				seen.append(photo.get_meta("preview_key"))
				t.check(photo.size.x >= 30 and photo.size.y >= 30, "usable picture")
				t.check(line.get_global_rect().grow(1).encloses(line.get_child(-1).get_global_rect()), "quantity control fits beside model")
			t.eq(seen, Data.shop.throwables.keys().map(func(id): return "item:" + id), "each row matches its item")
			var pick: OptionButton = root.find_child("Pick_my_main" if training else "ArenaMain", true, false)
			var popup := pick.get_popup()
			popup.about_to_popup.emit()
			t.eq(popup.item_count, pick.item_count, "list keeps choices")
			var holder := pick.get_node("ChoiceModels")
			t.check(holder.get_child_count() > 6 and hands[0] in _keys(holder), "saved shape also in the open list")
			popup.popup_hide.emit()
			t.check(holder.get_child_count() == 0 and pick.icon == null, "no duplicate on the closed button")
		m.fight_pick = "bo3"
		m.show_screen("fight_setup")
		await _settle()
		t.eq(_keys(m.panel.find_child("ArenaHands", true, false)), hands, "arena summary uses the actual kit")
		m.get_parent().queue_free()
		await _settle()

func test_reward_and_sale_previews_identify_the_affected_items() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	for reward in [Endless.card("blade", "gladius"), Endless.card("pot", "thunderPot"), Endless.card("mend")]:
		Loadout.reward(row, reward, row.get_child_count(), func(): pass)
	t.eq(_keys(row), ["weapon:" + str(Data.preset("gladius").hash()), "item:thunderPot"], "specific rewards have models, services have no invented object")
	row.free()
	var m := _menu(Vector2i(1067, 600))
	await _settle()
	Save.set_value("arms", {"main":Data.preset("gladius"), "off":Data.preset("roundShield"), "wear":{"R":[2, 3], "L":[]}, "rack":[]})
	m.show_screen("yard")
	await _settle()
	var sword := "weapon:" + str(SmithScreen.hand_design(m.arms(), "R").hash())
	m._sell_confirm("R")
	t.eq(_keys(m.sale_dialog), [sword], "confirm the actual worn item")
	m._close_sale()
	m._sell_choice("Axe", func(_side): return {"cost":1}, ["R", "L"], Callable(), Data.preset("axe"))
	await _settle()
	t.eq(_keys(m.sale_dialog), ["weapon:" + str(Data.preset("axe").hash()), sword, "weapon:" + str(SmithScreen.hand_design(m.arms(), "L").hash())], "purchase and both trade-in options")
	for b in m.sale_dialog.find_children("*", "Button", true, false):
		t.check(m.get_viewport_rect().encloses(b.get_global_rect()), "trade-in remains accessible")
	m._close_sale()
	m.get_parent().queue_free()
	await _settle()
