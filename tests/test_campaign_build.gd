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

func test_budget_armour_only_on_an_unarmoured_checkpoint_retry() -> void:
	var old_path := Save.path
	var j := Journey.new()
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	j.build = BuildPolicy
	j.coach = preload("res://tools/campaign_coach.gd")
	j.continuous = true
	j.begin({"id":"budget","players":1,"opening":150,"seed":5,"route":"ladder","policy":0,"budget_armour":true})
	var hands: Dictionary = Arms.buy(Arms.empty(), "gladius").arms
	j.menu.set_arms(Arms.buy(hands, "scutum").arms)
	j.stage = 5
	j.visits[5] = 2
	Save.set_value("checkpoint", 5)
	Save.set_value("stage", 5)
	j.menu.add_coins(95 - j.menu.coins())
	BuildPolicy._outfit(j)
	t.eq(j.menu.coins(), 95, "a checkpoint number without a saved walk-in is insufficient")
	CampaignRun.keep()
	for step in [{"enabled":false}, {"visit":1}, {"cash":89}, {"stage":4}, {"stage":6}, {"worn":["leatherCap"]}]:
		j.budget_armour = step.get("enabled", true)
		j.stage = step.get("stage", 5)
		j.visits[j.stage] = step.get("visit", 2)
		Save.set_value("checkpoint", 4 if j.stage == 4 else 5)
		var wallet := int(step.get("cash", 95))
		j.menu.add_coins(wallet - j.menu.coins())
		j.menu.set_worn_armor(step.get("worn", []))
		BuildPolicy._outfit(j)
		t.eq([j.menu.coins(), j.menu.worn_armor()], [wallet, step.get("worn", [])], "leave inventory intact for %s" % str(step))
	j.menu.set_worn_armor([])
	j.menu.add_coins(120 - j.menu.coins())
	BuildPolicy._outfit(j)
	t.eq([j.menu.coins(), j.menu.worn_armor()], [0, ["murmilloHelm"]], "the full helm still wins when affordable")
	j.menu.set_worn_armor([])
	j.menu.add_coins(95)
	j.visit(0, {"bout":5, "kind":"ladder"})
	var pair := ["skullPlate", "leatherJerkin"]
	t.eq(j.menu.worn_armor(), pair, "both pieces equipped before walking in")
	t.eq(j.purchases.map(func(r): return [r.item, r.paid, r.price]), [["murmilloHelm", false, 120], ["skullPlate", true, 45], ["leatherJerkin", true, 45]], "only actual smith orders")
	j.menu.add_coins(80)
	t.eq(CampaignRun.fall_back(), 5, "restore the walk-in that kept this purchase")
	j.visits[5] = 3
	j.visit(0, {"bout":5, "kind":"ladder"})
	t.eq([j.menu.coins(), j.menu.worn_armor()], [5, pair], "a retry never charges twice")
	j.menu.add_coins(93)
	BuildPolicy._outfit(j)
	t.eq([j.menu.coins(), j.menu.worn_armor()], [0, ["leatherJerkin", "murmilloHelm"]], "the smith credits the old plate when upgrading")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = old_path
	Save.reset()
	await get_tree().process_frame

func test_budget_armour_requires_its_own_continuous_solo_build() -> void:
	var old_path := Save.path
	var j := Journey.new()
	var spec := {"id":"budget","seed":5,"players":1,"opening":150,"policy":0,"route":"ladder",
		"budget":1,"seconds":10,"budget_armour":true}
	for mode in ["single", "host", "party", "fixed", "no_build", "hunter", "malformed"]:
		var attempt := spec.duplicate(true)
		j.continuous = mode != "single"
		j.build = null if mode == "no_build" else BuildPolicy
		j.hunter = preload("res://tools/campaign_hunter.gd") if mode == "hunter" else null
		if mode == "host":
			attempt.host = true
		if mode == "party":
			attempt.players = 2
		if mode == "fixed":
			attempt.fixed = 5
		if mode == "malformed":
			attempt.budget_armour = "true"
		var rejected := await j.play(attempt)
		t.eq([rejected.reason, rejected.bouts], ["error", 0], "reject %s before any fight" % mode)
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	var directory := ProjectSettings.globalize_path("user://test_budget_%d" % Time.get_ticks_usec())
	j._configure(spec)
	t.eq(j._open_progress(spec, directory), "", "open the budget pilot")
	spec.erase("budget_armour")
	j._configure(spec)
	t.check(not j._open_progress(spec, directory).is_empty(), "a control cannot resume budget state")
	spec.budget_armour = true
	spec.budget = 2
	j._configure(spec)
	t.eq(j._open_progress(spec, directory), "", "same policy can continue with additional attempts")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = old_path
	Save.reset()
	await get_tree().process_frame
