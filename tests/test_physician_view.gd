extends Node
## The same treatment ID drives the body marker, the quote and the purchase.
var t
const Menu := preload("res://scripts/ui/menu.gd")

func _frames(n := 5) -> void:
	for i in n:
		await get_tree().process_frame

func _view(menu: Control) -> PhysicianScreen:
	for item in menu.panel.find_children("*", "VBoxContainer", true, false):
		if item is PhysicianScreen:
			return item
	return null

func test_injuries_prices_pins_supplies_and_resize() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	viewport.disable_3d = true
	add_child(viewport)
	var menu := Menu.new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	await _frames()
	Save.set_value("coins", 250)
	Save.set_value("stage", 13)
	Save.set_value("body", Body.sanitize({"fractures": {"forearmR": 2, "ribs": 1},
		"scars": {"thighL": range(32)}, "fresh": {"thighL": range(32)}}))
	menu.show_screen("physician")
	await _frames()
	var ps := _view(menu)
	if not t.check(ps != null, "medical screen opened"):
		return
	var price := Body.treat_all_price(menu.body(), 13)
	var single := Body.set_price("forearmR", 2, 13) + Body.set_price("ribs", 1, 13) + Body.stitch_price(menu.body())
	t.eq(ps.separate_price, single, "individual quote is the sum of included procedures")
	t.eq(ps.full.price, price, "full care uses the campaign price")
	t.eq(ps.groups.size(), 3, "three conditions")
	for i in 100:
		if not ps.pins.is_empty():
			break
		await _frames(1)
	if t.check(ps.pins.has("wounds"), "model carries a wound pin"):
		t.eq(ps.pins.wounds.get_meta("part"), "thighL", "pin follows the damaged body part")
		ps.man_stage.stage.yaw += 0.99
		await _frames(3)
		var marker: Control = ps.pins.wounds
		var at := ps.man_stage.stage.cam.unproject_position(ps._anchor("thighL"))
		t.check(marker.get_rect().get_center().distance_to(at) < 3.0, "wound marker follows a camera turn")
		ps.pins.wounds.picked.emit()
		t.eq(ps.sel, "wounds", "marker opens the matching treatment")
		t.eq(menu.coins(), 250, "selecting is free")
		await _frames()
		t.check(ps.find_child("Treat_stitch_all", true, false) != null, "current treatment has a purchase button")
	var button := ps.find_child("Treat_heal_all", true, false) as Button
	button.pressed.emit()
	await _frames()
	t.eq(menu.coins(), 250 - price, "discounted charge exactly once")
	t.check(menu.body().fractures.is_empty() and menu.body().fresh.is_empty(), "ordinary treatment applied")
	ps = _view(menu)
	t.check(ps.stock.visible, "healthy visitors can shop immediately")
	ps._tab("injuries")
	t.check(ps.injuries.visible and not ps.stock.visible, "both tabs are accessible")
	Save.set_value("body", Body.sanitize({"fractures": {"pelvis": 1, "ribs": 2}, "missing": ["shinL"], "brain": 0.4}))
	Save.set_value("coins", 0)
	for size_ in [Vector2i(1067, 600), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(2000, 1125)]:
		viewport.size = size_
		menu.show_screen("physician")
		await _frames()
		ps = _view(menu)
		var rect := menu.panel.get_global_rect()
		t.check(menu.panel.get_viewport_rect().grow(1).encloses(rect), "panel fits %s at %s" % [size_, rect])
		var pay := ps.find_child("Treat_heal_all", true, false) as Button
		t.check(pay.disabled and rect.encloses(pay.get_global_rect()), "insufficient funds disables full care")
		t.eq(ps.separate_price, Body.set_price("pelvis", 1, 13) + Body.set_price("ribs", 2, 13), "price comparison excludes the peg and elixir")
		var fitting := ps.list_col.find_child("ModelPreview", true, false)
		if t.check(fitting != null, "the physician shows the fitted peg"):
			t.eq(fitting.get_meta("preview_key"), "pro:peg:shinL:0", "correct side and initial tier")
		ps._tab("supplies")
		await _frames()
		for buy in ps.stock.find_children("*", "Button", true, false):
			var id := String(buy.get_meta("key", "")).trim_prefix("supply:")
			var preview := buy.get_parent().get_parent().find_child("ModelPreview", true, false) as TextureRect
			if t.check(preview != null, "physician supplies model for " + id):
				t.eq(preview.get_meta("preview_key"), "item:" + id, "supply model matches purchase")
				t.check(menu.panel.get_global_rect().encloses(preview.get_global_rect()), "model fits at %s" % size_)
		t.check(menu.panel.get_viewport_rect().grow(1).encloses(menu.panel.get_global_rect()), "supplies fit %s" % size_)
	viewport.queue_free()
	await _frames(2)

func test_immediate_supply_tab_does_not_start_a_hidden_fitting() -> void:
	Save.reset()
	Save.set_value("body", Body.sanitize({"missing": ["forearmR"]}))
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await _frames()
	menu.show_screen("physician")
	var ps := _view(menu)
	ps._tab("supplies")
	await _frames()
	t.check(ps.man_stage.man == null and not ps.man_stage._busy, "no hidden build behind the supplies")
	ps._tab("injuries")
	await _frames(8)
	t.check(is_instance_valid(ps.man_stage.man) and not ps.pins.is_empty(), "returning to injuries builds the model and pins")
	menu.queue_free()
	await _frames(2)
