extends Node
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
	for language in ["en", "de", "ru"]:
		Loc.apply(language)
		for sz in [Vector2i(1067,600),Vector2i(1280,720),Vector2i(1600,900)]:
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
			for region in ["Head","Body","Arms","Legs"]:
				page._jump(region)
				await frames(1)
				var action: Button = page.first_by_region[region]
				var pos := action.get_global_rect().get_center()
				t.check(area.has_point(pos) and page.rack.get_global_rect().has_point(pos), "%s %s %s scroll works %s" % [language,sz,region,pos])
			page.actions["leatherCap"].pressed.emit()
			await frames()
			t.check(menu.training.armor.has("leatherCap") and not menu.training.armor.has("helmet"), "compatible swap")
			page.clear_all.pressed.emit()
			await frames(2)
			t.eq(menu.training.armor, [], "removed")
	Loc.apply("en")
	vp.queue_free()
	await frames(2)

const Stats = preload("res://scripts/ui/armour_stats.gd")

func test_item_stats_follow_combat_and_wear() -> void:
	var art := {}
	for spec in Armory.SHOP:
		var id: String = spec[0]
		var h := Armory.protection(id)
		var actual := (1.0 - Fighter.armour_pass("blunt", h, 0.0, 1)) * 100.0
		t.check(Stats.protection(id).contains("%.1f" % actual), "single plate, blunt impact: " + id)
		var icon := Stats.icon(id)
		t.check(icon.texture != null and icon.texture == Stats.Art.texture(id), "reused item art: " + id)
		var source: String = Stats.Art.CUTS.get(id, Stats.Art.TRIM.get(id, ""))
		if id == "manicaL":
			source = "mirrored " + Stats.Art.CUTS.manica
		t.check(not source.is_empty() and not art.has(source), "distinct item silhouette: " + id)
		art[source] = true
		icon.free()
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
	Save.set_value("coins", 1500)
	menu.smith_tab = "bench"
	menu.show_screen("yard")
	await frames()
	var bench: ArmourBench
	for view in menu.panel.find_children("*", "HBoxContainer", true, false):
		if view is ArmourBench:
			bench = view
	if t.check(bench != null, "the smith has the armour bench"):
		var prior := bench.stage.ids.duplicate()
		t.check(prior.has("helmet") and not prior.has("lorica"), "only the clashing piece leaves the preview")
		var slider: HSlider = bench.controls.find_children("*", "HSlider", true, false).front()
		slider.value = 0.55
		await frames()
		t.check(is_equal_approx(menu.bench.y0, 0.55), "a non-drag edit commits")
		t.check(prior != bench.stage.ids, "the new coverage updates the preview")
		var quote := Armory.buy(bench.worn, Armory.design_id(bench._def()))
		t.eq(bench.stage.ids, quote.worn, "the fitted set matches the smith's quote")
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
		shop._filter("Body")
		var tile: Control = shop.tiles.steelLorica
		tile.grab_focus()
		shop._pick("steelLorica")
		await frames()
		t.check(tile.has_focus() and shop.tiles.steelLorica == tile, "the focused tile survives comparison")
		t.eq(shop._preview(), ["helmet", "steelLorica"], "shop and bench both remove clashing pieces")
		shop._filter("worn")
		await frames()
		t.eq(shop.tiles.size(), 2, "the worn tab shows only owned pieces")
		t.check(shop.tiles.has("helmet") and shop.tiles.has("lorica"), "the preview was not purchased")
	menu.match_ = null
	vp.queue_free()
	await frames(2)
