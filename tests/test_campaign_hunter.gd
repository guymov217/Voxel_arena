extends Node
const Journey := preload("res://tools/campaign_journey.gd")
const Hunter := preload("res://tools/campaign_hunter.gd")
var t

func test_forge_receipts_and_ranged_training() -> void:
	var old_path := Save.path
	var j := Journey.new()
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	j.hunter = Hunter
	j.begin({"id":"hunter", "players":1, "opening":150, "seed":5, "route":"ladder", "policy":0})
	j.menu.add_coins(60 - j.menu.coins())
	t.check("poisonArrows" in ForgeLib.deal_ware_twists("bow", RandomNumberGenerator.new()), "legal twist")
	j._shop()
	var a := j.menu.arms()
	t.eq([a.main.shoots, a.main.gem, j.menu.coins()], ["arrow", "poison", 60 - Arms.design_price(a.main)], "a paid bow fits the reset purse")
	t.eq(j.purchases.front().price, Arms.design_price(a.main), "same price as the smith")
	j.stage = 12
	j.menu.add_coins(3000 - j.menu.coins())
	j.purchases.clear()
	j._shop()
	var spent := 0
	for order in j.purchases:
		if order.get("paid"):
			spent += int(order.price)
	t.eq(j.menu.coins(), 3000 - spent, "actual purchases reconcile")
	t.eq(j.menu.kit(), {"bandage":2,"bread":1,"frostArrow":1,"bodkinArrow":1}, "limited supplies")
	t.check(j.menu.worn_armor().has("murmilloHelm") and j.menu.worn_armor().has("scaleMail"), "protective upgrades")
	for id in Training.ORDER:
		var lv := Training.level(j.menu.training_stats(), id)
		t.check(lv > 0 and lv <= Training.cap(id, j.stage), "lessons within their cap")
	var cash := j.menu.coins()
	j._shop()
	t.eq(j.menu.coins(), cash, "no duplicate equipment or restock")
	j.menu.set_body({"missing":["forearmR"]})
	Hunter.equip(j)
	t.eq(Arms.family(j.menu.arms().off), "blade", "one usable arm switches to melee")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = old_path
	Save.reset()
	await get_tree().process_frame

func _range() -> Match:
	var m := Match.new()
	add_child(m)
	var bow := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	m.setup({"mode":"campaign", "stage":2, "headless":true, "seed":5,
		"inventory":{"bandage":1, "bread":1, "frostArrow":1},
		"loadout":{"main":bow, "off":""}, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	return m

func test_draw_and_release_consume_the_paid_arrow_then_return_to_the_bow() -> void:
	var m := _range()
	var e: Dictionary = m.me
	var target: Dictionary = m.enemies().front()
	var releases := []
	var bounded := true
	var aimed := true
	# Freeze the actors. Only the normal input sequence and the game's bow
	# handler advance. No synthetic projectile or hit enters the scene.
	for step in 630:
		m.time += Match.TICK
		var inp := Hunter.drive(e, m, target, {"throw":true, "kick":true})
		bounded = bounded and absf(wrapf(inp.look.yaw - e.f.yaw, -PI, PI)) <= 11.0 * Match.TICK + 1e-6
		e.f.yaw = inp.look.yaw
		e.input = inp
		if inp.has("useItem"):
			m.throwables.use_item(e, inp.useItem)
		var before := m.items.list.size()
		m.throwables.update_shooters(Match.TICK)
		if m.items.list.size() > before:
			releases.append([m.items.list.back().type, step])
			aimed = aimed and inp.has("aimAt") and inp.has("aimFrom") and not inp.get("throw", false)
	t.eq(releases.size(), 2, "two normal releases")
	if releases.size() == 2:
		t.eq([releases[0][0], releases[1][0]], ["pot_arrow_ice","pot_arrow_poison"], "paid frost then built-in poison")
		t.check(releases[1][1] - releases[0][1] >= 280, "waits for nocking and draw")
	t.check(aimed and bounded and e.inventory.frostArrow == 0, "bounded player aim, real ammunition")
	m.free()

func test_medical_hotkeys_and_existing_orders() -> void:
	var m := _range()
	var e: Dictionary = m.me
	var target: Dictionary = m.enemies().front()
	m.time = 1.0
	e.f.torso.bleed = 2.0
	e.f.blood = 45.0
	var revive := {"revive":true}
	t.eq(Hunter.drive(e, m, target, revive), revive, "a rescue is not interrupted")
	for id in ["bandage","bread"]:
		var inp := Hunter.drive(e, m, target, {})
		t.eq(inp.get("useItem"), Throwables.hotbar_of(e.inventory).find(id), "live hotbar slot")
		m.throwables.use_item(e, inp.useItem)
		m.time += 1.0
	t.eq([e.f.blood, e.f.torso.bleed], [85.0, 0.0], "treatment through standard handlers")
	m.mode = "duel"
	t.eq(Hunter.drive(e, m, target, {"kick":true}), {"kick":true}, "no competitive drive")
	m.free()

func test_adaptive_seat_pays_for_bow_after_checkpoint_failures() -> void:
	var path := Save.path
	var j := Journey.new()
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	j.begin({"id":"change", "players":2, "opening":150, "seed":5, "route":"ladder", "policy":0})
	j.adapt_from = 23
	j.serial = 22
	j.alternate = Hunter
	j.stage = 17
	j.visits[17] = 4
	j._adapt()
	t.eq(j.archers, 0, "no early change")
	j.serial = 23
	j._adapt()
	t.check(not j._hunter_for(0) and j._hunter_for(1) == Hunter, "one seat switches after three failures")
	j.activate(1)
	var a: Dictionary = Arms.buy(Arms.empty(), "gladius").arms
	a = Arms.buy(a, "scutum").arms
	j.menu.set_arms(a)
	var start := j.menu.coins()
	t.check(Hunter._weapon(j), "the switch is affordable")
	t.eq(j.purchases.size(), 2, "one shield sale and one net order")
	t.eq(j.menu.coins(), start + Arms.sale_price(a.off) + Arms.sale_price(a.main) - Arms.design_price(j.menu.arms().main), "exchange reconciles")
	t.check(j.menu.arms().off == null and Arms.family(j.menu.arms().main) == "bow", "two hands available")
	j.stage = 21
	j.visits[21] = 1
	j._adapt()
	t.eq(j.archers, 1, "keep the purchase after moving on")
	j.visits[21] = 6
	j._adapt()
	t.eq(j.archers, 2, "second seat after five failures")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = path
	Save.reset()
	await get_tree().process_frame
