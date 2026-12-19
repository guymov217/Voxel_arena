extends Node
## The smith and a man with a prosthetic (user, with a blade arm on the left forearm: "it looks as if one can buy for the OFF HAND";
## "A MASTER'S WORK does nothing when I have the money"; "why two buttons to buy the same thing? one button for each thing"):
## the hand the prosthetic takes is not a hand to fill, nothing bought goes into it, and the smith's work is one card, pressed once
## and paid once.

var t

func _menu(body: Dictionary, coins: int) -> Control:
	Save.set_value("body", Body.sanitize(body))
	Save.set_value("coins", coins)
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	return menu

func _screen(menu: Control) -> SmithScreen:
	for n in menu.find_children("*", "VBoxContainer", true, false):
		if n is SmithScreen:
			return n
	return null

func test_nothing_is_bought_into_a_hand_with_a_prosthetic() -> void:
	var hands := Arms.hands_of(Body.sanitize({"missing": ["forearmL"], "prosthetics": {"forearmL": "blade"}}))
	t.eq([hands.R, hands.L], [true, false], "the blade arm's hand holds nothing")
	var a := Arms.empty()
	a.main = Data.preset("axe")
	var dagger := Arms.buy(a, "dagger", "", "L", hands)
	t.check(not dagger.has("choose") and dagger.get("side", "") == "R" and dagger.arms.off == null, "bought for the off hand, it goes in the hand he has (traded for the axe), not the blade arm's")
	var shield := Arms.buy(a, "scutum", "", "", hands)
	t.check(shield.get("side", "") == "R" and shield.arms.off == null, "a shield too")
	t.check(Arms.buy(a, "dagger", "", "", {"R": false, "L": false}).has("error"), "with no hand at all, nothing")
	t.eq(Arms.buy(a, "dagger", "", "L").get("side", ""), "L", "a man with both hands still buys for the off hand")

func test_the_smith_shows_no_off_hand_beside_a_blade_arm_and_one_card_pays_once() -> void:
	var body0 = Save.get_value("body", {})
	var coins0 = Save.get_value("coins", null)
	var menu := _menu({"missing": ["forearmL"], "prosthetics": {"forearmL": "blade"}, "pro_up": {"forearmL": 1}}, 500)
	await get_tree().process_frame
	menu.smith_tab = "weapons"
	menu.smith_group = "arms"
	menu.smith_sel = {"kind": "pro", "part": "forearmL"}
	menu.show_screen("yard")
	for i in 4:
		await get_tree().process_frame
	var sm := _screen(menu)
	t.check(sm != null, "the smith's screen")
	var rows: Array = sm._arm_rows()
	t.check(rows.any(func(r): return r.kind == "arm" and r.side == "R") and not rows.any(func(r): return r.kind == "arm" and r.side == "L"), "the main hand, and no off hand to fill (%s)" % str(rows))
	t.check(rows.any(func(r): return r.kind == "pro" and r.part == "forearmL"), "the blade arm in its place")
	var buttons: Array = menu.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and String(b.text).contains("master"))
	t.eq(buttons.size(), 0, "no second button for the master's work")
	var card: Control = null
	for c in menu.find_children("*", "PanelContainer", true, false):
		if c.has_meta("job") and String(c.get_meta("job")) == "A master's work":
			card = c
	t.check(card != null and bool(card.get_meta("ok")), "the master's work is offered, and he can pay for it")
	if card:
		var price := Body.pro_step_price("blade", 1)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		card.gui_input.emit(click)
		card.gui_input.emit(click)
		var guard := 0
		while is_instance_valid(sm) and sm.busy and guard < 600:
			await get_tree().process_frame
			guard += 1
		for i in 4:
			await get_tree().process_frame
		t.eq(Body.pro_level(menu.body(), "forearmL"), 2, "one press: a master's work")
		t.eq(menu.coins(), 500 - price, "paid once (%d)" % price)
	menu._end_match()
	menu.queue_free()
	Save.set_value("body", body0 if body0 is Dictionary else {})
	Save.set_value("coins", coins0 if coins0 != null else 0)
	await get_tree().process_frame
