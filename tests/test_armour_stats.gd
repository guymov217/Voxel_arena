extends Node
## Stock thumbnails use actual equipped geometry. Actual wear and custom
## pieces stay on the fitting, with their mass and coverage in the labels.
const Stats = preload("res://scripts/ui/armour_stats.gd")
var t

func frames(n := 5) -> void:
	for i in n:
		await get_tree().process_frame

func test_compact_fit() -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	add_child(vp)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	vp.add_child(menu)
	await frames()
	var previous := Loc.code()
	for locale in Loc.LANGS:
		var language: String = locale[0]
		Loc.apply(language)
		var sizes := [Vector2i(1067, 600)]
		if language in ["en", "de", "ru"]:
			sizes.append_array([Vector2i(1280, 720), Vector2i(1600, 900)])
		for sz in sizes:
			vp.size = sz
			menu.training.armor = Armory.sanitize(["helmet","leatherJerkin","vambraces","greaves"])
			menu.show_screen("training_armour")
			await frames()
			var page = menu.panel.find_child("TrainingArmour",true,false)
			var bounds: Rect2 = menu.panel.get_global_rect()
			var area := Rect2(Vector2.ZERO,Vector2(sz)).grow(1)
			t.check(area.encloses(bounds), "%s %s panel fits %s" % [language, sz, bounds])
			if not page:
				t.check(false,"Armour screen not found")
				return
			t.check(area.encloses(page.clear_all.get_global_rect()),"clear visible")
			t.eq(page.actions.size(), Armory.SHOP.size(), "every item available")
			_check_tabs(page)
			t.check(area.encloses(page.turn_hint.get_global_rect()), "rotation hint fits the canvas")
			t.check(not page.turn_hint.get_global_rect().intersects(page.man_stage.frame.get_global_rect()), "rotation hint clears the footwear")
			for id in page.actions:
				var line: Label = page.actions[id].get_node("Protection")
				var reduction := (1.0 - Fighter.armour_pass("blunt", Armory.protection(id), 0.0, 1)) * 100.0
				var expected := (Loc.t("%.2f kg") % Armory.kg(id)) + "  ·  " + Loc.t("Blunt") + (" −%.1f%%" % reduction)
				t.eq(line.text, expected, "row shows the mass and actual blunt protection of " + id)
				t.check(_ink_width(line) <= line.size.x + 1, "full protection fits " + id)
			t.eq(page.shelves.find_children("ModelPreview", "TextureRect", true, false).size(), Armory.SHOP.size(), "every stock card has a fitted photo")
			t.eq(page.pieces.find_children("ModelPreview", "TextureRect", true, false).size(), menu.training.armor.size(), "worn rows show their models")
			_plain_controls(page)
			_fitted(page.man_stage, menu.training.armor)
			for region in ["Head","Body","Arms","Legs"]:
				page._jump(region)
				await frames(1)
				var action: Button = page.first_by_region[region]
				var pos := action.get_global_rect().get_center()
				t.check(area.has_point(pos) and page.rack.get_global_rect().has_point(pos), "%s %s %s scroll works %s" % [language,sz,region,pos])
			page.actions["leatherCap"].pressed.emit()
			await frames()
			t.check(menu.training.armor.has("leatherCap") and not menu.training.armor.has("helmet"), "compatible swap")
			_check_tabs(page)
			_fitted(page.man_stage, menu.training.armor)
			page.clear_all.pressed.emit()
			await frames(2)
			t.eq(menu.training.armor, [], "removed")
			_check_tabs(page)
	Loc.apply(previous)
	vp.queue_free()
	await frames(2)

func _ink_width(control: Control) -> float:
	return control.get_theme_font("font").get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x

func _check_tabs(page) -> void:
	for button: Button in page.slots.get_children():
		var region := String(button.get_meta("key")).trim_prefix("slot:")
		var n := 0
		for id in page.worn:
			if page.menu._armour_region(id) == region:
				n += 1
		t.eq(button.text, Loc.t(region) + (" · %d" % n if n else ""), "worn count in " + region)
		t.check(_ink_width(button) <= button.size.x - 7, "tab fits " + region)

func test_saved_armour_controls_do_not_overlap() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1067, 600)
	vp.disable_3d = true
	add_child(vp)
	var design := Armory.design_piece("head", "steel", 0.4, 1.0, false, true, "Winter training headpiece")
	var prior = Data.armor.get(Armory.design_id(design))
	var id: String = Armory.register([design])[0]
	Save.set_value("armor_designs", Armory.defs_of([id]))
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	vp.add_child(menu)
	menu.training.armor = [id, "greaves", "cuisses"]
	menu.show_screen("training_armour")
	await frames()
	var page = menu.panel.find_child("TrainingArmour", true, false)
	_check_tabs(page)
	var wear: Button = page.actions[id]
	var row := wear.get_parent()
	var remove := row.get_child(-1) as Button
	if t.check(remove and remove.text == "Delete the design", "separate action for deleting a saved design"):
		t.check(not wear.get_global_rect().intersects(remove.get_global_rect()), "take off and delete have separate targets")
		t.check(not row.get_node("Protection").get_global_rect().intersects(remove.get_global_rect()), "custom stats clear the delete action")
		remove.pressed.emit()
		await frames()
		t.check(not page.actions.has(id) and not page.worn.has(id), "deleted piece removed from both lists")
		_check_tabs(page)
	vp.queue_free()
	await frames(2)
	if prior == null:
		Data.armor.erase(id)
	else:
		Data.armor[id] = prior

func _plain_controls(root: Control) -> void:
	for button: Button in root.find_children("*", "Button", true, false):
		t.check(button.icon == null, "text action: " + button.text)
	for image: TextureRect in root.find_children("*", "TextureRect", true, false):
		# Godot adds two internal scroll indicators per ScrollContainer.
		# Only check the controls that belong to this menu.
		if not image.get_parent().get_children().has(image):
			continue
		# The stage's soft pool of light sits behind the live fighter.
		if image.texture is GradientTexture2D:
			continue
		t.check(image.texture is AtlasTexture and str(image.get_meta("preview_key", "")).begins_with("armour:"), "only fitted piece photos")
		t.check(image.mouse_filter == Control.MOUSE_FILTER_IGNORE, "preview never covers a click")

func _fitted(stage: ArmourStage, expected: Array, wear: Dictionary = {}) -> void:
	if not t.check(is_instance_valid(stage.man), "the 3D fighter is ready"):
		return
	var fitted := {}
	for part in stage.man.parts:
		for item in part.get_meta("armor", []):
			if Armory.sold(item.id) or Armory.custom(item.id):
				fitted[item.id] = true
	t.check(fitted.size() == expected.size() and expected.all(func(id): return fitted.has(id)), "the 3D fighter wears exactly " + str(expected))
	t.check(is_equal_approx(stage.man.armor_weight(), Stats.armour_kg(expected, wear)), "displayed and worn mass agree")
	t.eq(stage.man.armor_wear(), Armory.clean_wear(wear, expected), "preview shows actual missing plates")

func test_item_stats_follow_combat_and_wear() -> void:
	for spec in Armory.SHOP:
		var id: String = spec[0]
		var h := Armory.protection(id)
		var actual := (1.0 - Fighter.armour_pass("blunt", h, 0.0, 1)) * 100.0
		t.check(is_equal_approx(100.0 * Stats.blocked(id), actual), "blunt reduction matches the combat calculation: " + id)
		t.check(Stats.protection(id).contains("%.1f" % actual), "single plate, blunt impact: " + id)
		var details := Stats.details(id)
		t.check(details.contains(Loc.t(String(Data.armor[id].mat).capitalize())), "material: " + id)
		t.check(details.contains(Loc.t("%.2f kg") % Armory.kg(id)), "mass: " + id)
	var wear := {"helmet": {"head": range(13)}}
	var worn := ["helmet", "lorica"]
	var n := Armory.plates_lost("helmet", wear)
	var expected: float = Armory.kg("lorica") + Armory.kg("helmet") * float(n[1] - 13) / n[1]
	t.check(is_equal_approx(Stats.armour_kg(worn, wear), expected), "only intact plates weigh anything")
	var next: Array = Armory.buy(worn, "steelLorica").worn
	t.check(Stats.replacement(worn, "steelLorica", wear).contains(Loc.t(Data.armor.lorica.name)), "comparison names the displaced piece")
	var hand := Stats.hand_kg({"main": "gladius", "off": "roundShield"})
	var actual: float = expected + hand - Armory.kg("lorica") + Armory.kg("steelLorica")
	var summary := Stats.compare(worn, next, 1.12, wear, hand)
	t.check(summary.contains("%.1f" % actual), "replacement subtracts displaced item, includes held gear")
	var pace := float(Armory.burden(actual, 1.12).pace)
	t.check(summary.contains("%.1f" % (100.0 * pace)), "pace uses character strength")
	t.check(Stats.compare(worn, worn, 1.12, wear, hand, "helmet").contains("%.1f" % (Stats.armour_kg(worn) + hand)), "repairs restore missing weight")

func test_weight_of_hands_matches_fighter() -> void:
	var d: Dictionary = Data.preset("gladius").duplicate(true)
	d.massScale = 0.65
	var w := Weapon.new()
	w.setup(d)
	add_child(w)
	w.remove_voxels([1, 3, 5])
	var mass := Stats.hand_kg({"main": d, "worn": {"R": [1, 3, 5]}})
	t.check(is_equal_approx(mass, w.mass), "damaged scaled design has its actual mass")
	w.free()

func test_endless_kit_does_not_modify_training() -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = Vector2i(1067, 600)
	add_child(vp)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	vp.add_child(menu)
	await frames()
	menu.training.armor = ["helmet"]
	menu._endless_kit().armor = ["lorica"]
	menu.show_screen("endless_armour")
	await frames()
	var rack = menu.panel.find_child("TrainingArmour", true, false)
	rack._preview("steelLorica")
	var expected := Stats.compare(["lorica"], ["steelLorica"], menu.felt_strength(), {}, rack.hands)
	t.eq(rack.effect.text, expected, "show both totals before the swap")
	rack.actions.steelLorica.pressed.emit()
	await frames()
	t.eq(menu._endless_kit().armor, ["steelLorica"], "arena kit uses free fitting")
	t.eq(menu.training.armor, ["helmet"], "training untouched")
	rack.clear_all.pressed.emit()
	await frames()
	t.eq(menu._endless_kit().armor, [], "clear the arena kit only")
	rack._back()
	await frames()
	t.eq(menu.screen, "endless", "back to the selected game mode")
	vp.queue_free()
	await frames(2)

func test_bench_previews_the_replacement_and_updates_from_keys() -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = Vector2i(1067, 600)
	add_child(vp)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	vp.add_child(menu)
	await frames()
	var match_ := Match.new()
	match_.mode = "yard"
	vp.add_child(match_)
	menu.match_ = match_
	Save.set_value("armor_worn", ["helmet", "lorica"])
	Save.set_value("armor_wear", {"helmet": {"head": [0, 2, 3]}})
	Save.set_value("coins", 1500)
	menu.smith_tab = "bench"
	menu.show_screen("yard")
	await frames()
	var bench: ArmourBench
	for view in menu.panel.find_children("*", "HBoxContainer", true, false):
		if view is ArmourBench:
			bench = view
	if t.check(bench != null, "the smith has the armour bench"):
		_plain_controls(bench)
		_fitted(bench.stage, bench.stage.ids, bench.wear)
		var prior := bench.stage.ids.duplicate()
		t.check(prior.has("helmet") and not prior.has("lorica"), "only the clashing piece leaves the preview")
		var slider: HSlider = bench.controls.find_children("*", "HSlider", true, false).front()
		slider.value = 0.55
		await frames()
		t.check(is_equal_approx(menu.bench.y0, 0.55), "a non-drag edit commits")
		t.check(prior != bench.stage.ids, "the new coverage updates the preview")
		var quote := Armory.buy(bench.worn, Armory.design_id(bench._def()))
		t.eq(bench.stage.ids, quote.worn, "the fitted set matches the smith's quote")
		_fitted(bench.stage, quote.worn, bench.wear)
		var expected := Stats.compare(bench.worn, quote.worn, menu.felt_strength(), bench.wear, bench.hands)
		var found := false
		for l: Label in bench.impact.find_children("*", "Label", true, false):
			if l.text == expected:
				found = true
		t.check(found, "the total reflects the fitted set")
		t.eq(menu.worn_armor(), ["helmet", "lorica"], "a preview has no cost or inventory effect")
	menu.smith_tab = "armour"
	menu.show_screen("yard")
	await frames()
	var shop: ArmourShop
	for view in menu.panel.find_children("*", "HBoxContainer", true, false):
		if view is ArmourShop:
			shop = view
			break
	if t.check(shop != null, "the shop has a rack"):
		_plain_controls(shop)
		shop._filter("Body")
		var tile: Control = shop.tiles.steelLorica
		var photo := tile.find_child("ModelPreview", true, false)
		t.check(photo != null and str(photo.get_meta("preview_key", "")).ends_with(":steelLorica"), "shop row shows the actual offered piece")
		tile.grab_focus()
		shop._pick("steelLorica")
		await frames()
		t.check(tile.has_focus() and shop.tiles.steelLorica == tile, "the focused tile survives comparison")
		t.eq(shop._preview(), ["helmet", "steelLorica"], "shop and bench both remove clashing pieces")
		_fitted(shop.stage, shop._preview(), shop.wear)
		var title: Label = tile.find_child("PieceName", true, false)
		var price: Label = tile.find_child("PriceOrCondition", true, false)
		t.check(title.text == Loc.t(Data.armor.steelLorica.name) and title.get_theme_font_size("font_size") > price.get_theme_font_size("font_size"), "the item name leads the card")
		shop._filter("worn")
		t.check(shop.tiles.helmet.find_child("ModelPreview", true, false) == null, "damaged stock appears on the live fitting only")
		await frames()
		_fitted(shop.stage, shop.worn, shop.wear)
		t.eq(shop.tiles.size(), 2, "the worn tab shows only owned pieces")
		t.check(shop.tiles.has("helmet") and shop.tiles.has("lorica"), "the preview was not purchased")
	menu.match_ = null
	vp.queue_free()
	await frames(2)


func test_stock_photos_follow_the_fitted_body_and_reject_wrong_state() -> void:
	var old_style := Physique.forced
	var old_look = Save.data.get("look")
	var host := HBoxContainer.new()
	add_child(host)
	var sheets := {}
	var first_us := 0
	var warm_us := 0
	for body in FineBody.BUILDS + ["strong"]:
		Physique.forced = "strong" if body == "strong" else "human"
		Save.data.look = {"build": maxi(0, FineBody.BUILDS.find(body))}
		var regions := {}
		for row in Armory.SHOP:
			var id: String = row[0]
			var before := Time.get_ticks_usec()
			var photo := Stats.preview(host, id, 42)
			var elapsed := Time.get_ticks_usec() - before
			if regions.is_empty():
				first_us += elapsed
			else:
				warm_us += elapsed
			if not t.check(photo != null and photo.texture is AtlasTexture, "stock photo " + id):
				continue
			var tile := photo.texture as AtlasTexture
			t.eq(photo.get_meta("preview_key"), "armour:" + body + ":" + id, "body and id")
			t.check(not regions.has(tile.region) and Rect2(Vector2.ZERO, tile.atlas.get_size()).encloses(tile.region), "separate tile within its sheet")
			regions[tile.region] = true
			if sheets.has(body):
				t.eq(tile.atlas, sheets[body], "rows share one sheet")
			sheets[body] = tile.atlas
		t.eq(regions.size(), Armory.SHOP.size(), "one photo per piece")
	print("Armour catalogue ", host.get_child_count(), " slots, ", sheets.size(), " textures, first rows ", first_us, " us, remaining rows ", warm_us, " us")
	t.eq(sheets.size(), FineBody.BUILDS.size() + 1, "all physique variants")
	t.check(Stats.preview(host, "custom_unknown", 40) == null, "custom design cannot borrow a stock photo")
	t.check(Stats.preview(host, "helmet", 40, {"helmet":{"head":[1]}}) == null, "damaged helmet never shown as intact")
	t.check(host.find_children("*", "SubViewport", true, false).is_empty(), "no per-piece live viewport")
	Physique.forced = old_style
	if old_look != null:
		Save.data.look = old_look
	else:
		Save.data.erase("look")
	host.free()
