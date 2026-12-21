extends Node
const Journey = preload("res://tools/campaign_journey.gd")
const BuildPolicy = preload("res://tools/campaign_build.gd")
var t

func test_shopping_uses_saved_money_and_actual_trade_ins() -> void:
	var old_path := Save.path
	var j := Journey.new()
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	j.build = BuildPolicy
	j.coach = preload("res://tools/campaign_coach.gd")
	j.supplies = preload("res://tools/campaign_supplies.gd")
	j.begin({"id":"build", "players":1, "opening":150, "seed":5, "route":"ladder", "policy":0})
	j.menu.add_coins(60 - j.menu.coins())
	j._shop()
	t.eq(j.menu.arms().main.name, Data.preset("dagger").name, "a new fighter with 60 can buy a dagger")
	t.eq(j.menu.coins(), 60 - Arms.buy(Arms.empty(), "dagger").cost, "no charge for an unaffordable sword")
	var sword := Arms.buy(j.menu.arms(), "gladius", "", "R")
	j.menu.add_coins(sword.cost - j.menu.coins())
	j._shop()
	t.eq([j.menu.coins(),j.menu.arms().main.name], [0, Data.preset("gladius").name], "trade in the dagger once")
	j.stage = 5
	j.menu.add_coins(3000)
	j.purchases.clear()
	j._shop()
	var net := 0
	for row in j.purchases:
		if row.get("paid"):
			net += int(row.price)
	t.eq(j.menu.coins(), 3000 - net, "all purchases are charged and recorded")
	t.eq(j.menu.worn_armor(), BuildPolicy.ARMOUR, "no conflicting armour")
	t.eq(Arms.family(j.menu.arms().main), "spear", "point fighter buys reach")
	t.eq(j.menu.arms().off.kind, "shield", "point fighter keeps the shield")
	for id in Training.ORDER:
		t.eq(Training.level(j.menu.training_stats(),id),Training.cap(id,j.stage),"respect the stage cap")
	var cash := j.menu.coins()
	j._shop()
	t.eq(j.menu.coins(), cash, "no duplicate sales, honing or training")
	j.menu.set_body({"missing":["forearmR"]})
	BuildPolicy.equip(j)
	t.eq(Arms.family(j.menu.arms().off), "spear", "move to intact hand without forcing two weapons")
	t.eq(j.menu.coins(), cash, "no charge for an unusable shield")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = old_path
	Save.reset()
	await get_tree().process_frame

func test_recovery_pays_the_live_offer_and_reclaims_shelved_gear() -> void:
	var old_path := Save.path
	var j := Journey.new()
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	j.begin({"id":"restore", "players":1, "opening":150, "seed":5, "route":"ladder", "policy":0})
	j.stage = 11
	var arms: Dictionary = Arms.buy(Arms.empty(), "spear").arms
	arms = Arms.buy(arms, "scutum").arms
	j.menu.set_body({"missing":["upperArmR","forearmR","upperArmL","forearmL"]})
	j.menu.set_arms(Arms.fit_hands(arms, j.menu.body()).arms)
	var price := Body.elixir_price(j.stage)
	j.menu.add_coins(price - j.menu.coins() - 1)
	t.check(not BuildPolicy.restore(j), "one short must not restore anything")
	t.eq(j.menu.coins(), price - 1, "a refusal leaves cash alone")
	j.menu.add_coins(1)
	t.check(BuildPolicy.restore(j), "pay the exact physician price")
	t.eq(j.menu.coins(), 0, "no free medicine and no repurchase")
	t.eq(j.menu.body().missing, [], "the offer restores both arms")
	t.eq(j.menu.arms(), arms, "shelved equipment is reclaimed through the smith")
	t.check(BuildPolicy.restore(j), "already healthy requires no visit")
	t.eq(j.purchases.size(), 4, "one refusal, one payment and two rack actions")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = old_path
	Save.reset()
	await get_tree().process_frame
