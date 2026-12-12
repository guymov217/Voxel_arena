extends Node
## Drive the actual trading controls, including product previews and progression.
## Market rules have separate unit tests in test_market.gd.
var t
var menu: Control
var market: MarketScreen
var keys_were_on: bool

func _settle() -> void:
	for i in 6:
		await get_tree().process_frame

func _open(stage: int, coins: int) -> void:
	Save.set_value("coins", coins)
	Save.set_value("stage", stage)
	Save.set_value("kit", {})
	keys_were_on = StationKit.keys_on
	StationKit.keys_on = true
	menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	menu.show_screen("market")
	await _settle()
	for n in menu.panel.find_children("*", "VBoxContainer", true, false):
		if n is MarketScreen:
			market = n
			break
	t.check(is_instance_valid(market), "the market opened")

func _close() -> void:
	StationKit.keys_on = keys_were_on
	menu.queue_free()
	await _settle()

func _control(key: String) -> Control:
	for c in market.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and c.get_meta("key", "") == key:
			return c
	return null

func _press(key: String) -> void:
	var c := _control(key)
	if not t.check(c != null and not (c is BaseButton and c.disabled), "accessible " + key):
		return
	c.grab_focus()
	await _settle()
	t.check(c.has_focus(), "focus on " + key)
	var center := c.get_global_rect().get_center()
	t.check(c.get_viewport_rect().has_point(center), "on screen " + key)
	if key.begins_with("tile:"):
		t.check(market.shelf.get_global_rect().has_point(center), "scrolled to " + key)
	var ev := InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.pressed = true
	menu.get_viewport().push_input(ev, true)
	ev.pressed = false
	menu.get_viewport().push_input(ev, true)
	await _settle()

func test_preview_and_selection_for_every_ware_including_locks() -> void:
	await _open(1, 1000)
	var stage := market.stage
	var seen := {}
	var model_id := 0
	for tab in Market.TABS:
		await _press("tab:" + tab[0])
		t.eq(market.tab, tab[0], "tab changes")
		t.eq(market.sel, tab[2][0], "each tab starts with its first product")
		t.eq(market.shelf_rows.get_child_count(), tab[2].size(), "exact number of products")
		for id in tab[2]:
			await _press("tile:" + id)
			t.eq(market.sel, id, "the selected product drives the details")
			t.check(not seen.has(id), "one listing per product")
			seen[id] = true
			t.check(market.stage == stage and stage.model != null and stage.box.has_volume(), "one shared stage and a nonempty model for " + id)
			if stage.model != null:
				t.check(model_id != stage.model.get_instance_id(), "model follows selection for " + id)
				model_id = stage.model.get_instance_id()
			if Market.BASIC.has(id):
				t.check(market.buy_btn != null and not market.buy_btn.disabled, "available from the start " + id)
			else:
				t.check(_control("buy") == null, "no purchase control while locked " + id)
				var needed := Loc.t("After the boss of bout %d") % Market.comes_after(id)
				var locks := market.detail_card.find_children("*", "Button", true, false)
				t.check(locks.any(func(b): return b.disabled and b.text == needed), "exact unlock condition for " + id)
				market._buy()
	t.eq(seen.size(), Market.BASIC.size() + Market.AFTER_BOSS.size(), "all products previewed")
	t.eq(menu.coins(), 1000, "inspecting wares and attempting locked purchases is free")
	t.check(menu.kit().is_empty(), "nothing locked reaches the bag")
	await _close()

func test_quantity_quote_preserves_preview_and_scroll_then_fills_stack() -> void:
	await _open(1, 1000)
	await _press("tab:bow")
	await _press("tile:barbedArrow")
	var stage := market.stage
	var model := stage.model
	stage.spin = 0
	stage.yaw = 1.2
	stage.pitch = 0.38
	var scroll := market.shelf.scroll_vertical
	var price := int(Data.shop.throwables.barbedArrow.price)
	var cap := Throwables.stack_max("barbedArrow")
	for count in range(2, cap + 1):
		await _press("plus")
		t.eq(market.qty, count, "one step per press")
		t.eq(market.buy_btn.text, Loc.t("Buy · %d denarii") % (count * price), "total for selected quantity")
		t.check(stage.model == model and is_equal_approx(stage.yaw, 1.2) and is_equal_approx(stage.pitch, 0.38), "the quote retains model and camera")
		t.eq(market.shelf.scroll_vertical, scroll, "the shelf stays put")
	t.check((_control("plus") as Button).disabled, "quantity cannot exceed the stack limit")
	await _press("market:road")
	t.check(market.road_host.is_visible_in_tree() and not market.bag_host.is_visible_in_tree(), "road replaces the bag")
	var unlocks := []
	for slot in market.road_host.find_children("*", "PanelContainer", true, false):
		if not slot.tooltip_text.is_empty():
			unlocks.append(slot.tooltip_text)
	var expected := []
	for id in Market.AFTER_BOSS:
		expected.append(Loc.t(Data.shop.throwables[id].name) + " · " + Loc.t("after bout %d") % Market.comes_after(id))
	t.eq(unlocks, expected, "road shows each unlock and its correct boss in order")
	await _press("buy")
	t.eq(int(menu.kit().get("barbedArrow", 0)), cap, "full stack delivered")
	t.eq(menu.coins(), 1000 - cap * price, "charged the displayed amount once")
	t.check(market.bag_host.is_visible_in_tree() and not market.road_host.is_visible_in_tree(), "return to the bag after buying")
	t.check(market.buy_btn.disabled and _control("plus") == null, "no further purchase at capacity")
	t.eq(market.qty, 1, "reset after purchase")
	t.check(stage.model == model, "purchasing also keeps the preview")
	await _close()

func test_affordability_and_the_hand_of_jupiter() -> void:
	Save.set_value("market_open", Market.AFTER_BOSS.size())
	var price := Market.price("telekinesis", int(Data.shop.throwables.telekinesis.price), 41)
	await _open(41, price)
	await _press("plus")
	await _press("tab:snare")
	t.eq(market.qty, 1, "switching tabs resets the quantity")
	await _press("tile:telekinesis")
	t.check(_control("plus") == null and _control("minus") == null, "one rechargeable item only")
	t.eq(market.buy_btn.text, Loc.t("Buy · %d denarii") % price, "stage-adjusted quote")
	for label in market.detail_card.find_children("*", "Label", true, false):
		t.check(label.text != Loc.t("Its price follows the purses: nine tenths of the best a bout has paid by now."), "no obsolete price explanation")
	await _press("buy")
	t.eq(menu.coins(), 0, "exact quoted price deducted")
	t.eq(int(menu.kit().get("telekinesis", 0)), 1, "item bought")
	await _press("tile:smoke")
	t.check(market.buy_btn.disabled, "insufficient funds disable the next purchase")
	await _close()
