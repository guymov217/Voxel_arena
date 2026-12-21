extends Node
const Supplies = preload("res://tools/campaign_supplies.gd")
const Menu = preload("res://scripts/ui/menu.gd")
var t

func test_shop_only_replaces_spent_items_at_actual_prices() -> void:
	var menu := Menu.new()
	var receipts := []
	Save.write_coins(75, "reset")
	Supplies.shop(menu, 4, false, {"kind":"boss"}, receipts)
	t.eq(menu.coins(), 0, "50 pot + 15 bandage + 10 bread")
	t.eq(receipts.size(), 3, "one receipt per purchase")
	t.eq(menu.kit(), {"thunderPot":1, "bandage":1, "bread":1}, "actual saved inventory")
	Save.write_coins(75, "reset")
	Supplies.shop(menu, 5, false, {"kind":"crowd"}, receipts)
	t.eq(menu.coins(), 75, "no top-up while items remain")
	menu.set_kit({"bread":1, "bandage":1})
	Supplies.shop(menu, 5, false, {"kind":"ladder"}, receipts)
	t.eq(menu.coins(), 75, "skip explosives for ordinary bouts")
	Supplies.shop(menu, 5, false, {"kind":"crowd"}, receipts)
	t.eq(menu.coins(), 25, "replace only the pot")
	t.eq(receipts.back().category, "market", "market category")
	menu.set_kit({})
	Supplies.shop(menu, 8, false, {"kind":"boss"}, receipts)
	t.eq(menu.kit(), {"bandage":1, "bread":1}, "buy medical supplies when pot unaffordable")
	t.eq(menu.coins(), 0, "never overdraw")
	menu.free()

func test_pilot_selects_then_throws_a_real_pot_and_treats_bleeding() -> void:
	var match_ := Match.new()
	add_child(match_)
	match_.setup({"mode":"campaign", "stage":1, "headless":true, "inventory":{"bandage":1,"bread":1,"thunderPot":1}})
	match_.set_physics_process(false)
	var e: Dictionary = match_.me
	var enemy: Dictionary = match_.enemies()[0]
	var weapon = e.f.weapons.R
	match_.time = 1.0
	var select := Supplies.drive(e, match_, enemy, {"throw":true})
	t.eq(select.get("useItem"), Throwables.hotbar_of(e.inventory).find("thunderPot"), "live slot selected")
	t.check(not select.has("throw"), "a hotkey alone is no throw")
	match_.time += 0.2
	var retry := Supplies.drive(e, match_, enemy, {"throw":true})
	t.check(not retry.has("throw"), "a failed selection never throws the sword")
	match_.throwables.use_item(e, retry.useItem)
	var releases := 0
	for step in 160:
		match_.time += Match.TICK
		var inp := Supplies.drive(e, match_, enemy, {})
		if inp.get("throw", false):
			releases += 1
			t.check(step > 110 and e.f.held_item != null, "charge and hand confirmed")
		match_.social.before(e, inp, Match.TICK)
	t.eq(releases, 1, "one release")
	t.eq(e.inventory.thunderPot, 0, "game deducted one pot")
	t.check(match_.items.list.any(func(item): return item.type == "pot_thunder"), "physical projectile spawned")
	t.eq(e.f.weapons.R, weapon, "retains main weapon")
	e.f.throw_anim = null
	e.f.torso.bleed = 3.0
	e.f.blood = 50.0
	match_.time += 2.0
	t.check(Supplies.drive(e, match_, enemy, {"revive":true}).get("revive", false), "revive first")
	var bandage := Supplies.drive(e, match_, enemy, {})
	match_.throwables.use_item(e, bandage.useItem)
	t.eq(e.f.torso.bleed, 0.0, "bandage stops bleeding")
	t.check(not Supplies.drive(e, match_, enemy, {}).has("useItem"), "no double hotkey")
	match_.time += 1.0
	var bread := Supplies.drive(e, match_, enemy, {})
	match_.throwables.use_item(e, bread.useItem)
	t.eq(e.f.blood, 90.0, "bread uses the shifted slot")
	match_.queue_free()
	await get_tree().process_frame
