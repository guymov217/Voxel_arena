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
	t.eq([a.main.shoots, a.main.get("gem",""), j.menu.coins()], ["arrow", "", 4], "plain bow fits reset purse")
	t.eq(j.purchases.front().get("fallback"), "poisonArrows", "the receipt flags the cheaper fallback")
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

func _range(stage := 2) -> Match:
	var m := Match.new()
	add_child(m)
	var bow := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	m.setup({"mode":"campaign", "stage":stage, "headless":true, "seed":5,
		"inventory":{"bandage":1, "bread":1, "frostArrow":1},
		"loadout":{"main":bow, "off":""}, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	return m

func test_fixed_aim_pilot_samples_head_and_torso_together() -> void:
	var m := _range()
	var e: Dictionary = m.me
	var target: Dictionary = m.enemies().front()
	e.hunter_sample_head = true
	Hunter.drive(e, m, target, {})
	var start: Vector3 = e.hunter_head_offset
	target.f.head.global_position += Vector3.UP * 0.25
	m.time = 0.1
	Hunter.drive(e, m, target, {})
	t.eq(e.hunter_head_offset, start, "head stays at the last observation")
	m.time = 0.13
	Hunter.drive(e, m, target, {})
	t.check(e.hunter_head_offset.is_equal_approx(start + Vector3.UP * 0.25), "new observation")
	e.hunter_foe = -1
	target.f.head.global_position -= Vector3.UP * 0.25
	Hunter.drive(e, m, target, {})
	t.check(e.hunter_head_offset.is_equal_approx(start), "no cached aim across targets")
	m.free()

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
	t.eq(j.menu.arms().main.get("gem"), "poison", "adaptive seat can afford venom")
	t.eq(j.menu.coins(), start + Arms.sale_price(a.off) + Arms.sale_price(a.main) - Arms.design_price(j.menu.arms().main), "exchange reconciles")
	t.check(j.menu.arms().off == null and Arms.family(j.menu.arms().main) == "bow", "two hands available")
	j.stage = 21
	j.visits[21] = 1
	j._adapt()
	t.eq(j.archers, 1, "keep the purchase after moving on")
	j.visits[21] = 6
	j._adapt()
	t.eq(j.archers, 2, "second seat after five failures")
	j.activate(0)
	j.purchases.clear()
	j.menu.add_coins(60 - j.menu.coins())
	t.check(Hunter._weapon(j), "adaptive pilot can use fallback")
	t.eq([j.purchases.back().item, j.purchases.back().get("fallback"), j.menu.coins()], ["bow", "poisonArrows", 4], "fallback charged once")
	j.menu.set_arms(Arms.buy(Arms.empty(), "roundShield").arms)
	j.purchases.clear()
	t.check(not Hunter._weapon(j), "not even a plain bow is affordable")
	t.check(j.menu.arms().off != null and j.purchases.is_empty() and j.menu.coins() == 4, "failed order keeps shield and money")
	j.menu.set_arms(Arms.empty())
	j.menu.add_coins(150 - j.menu.coins())
	j.plain_bow = true
	t.check(Hunter._weapon(j), "plain control")
	t.check(not j.purchases.back().has("fallback") and j.menu.coins() == 94, "control always buys plain at list price")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = path
	Save.reset()
	await get_tree().process_frame

func test_reposition_has_to_turn_before_sprinting_and_stop_before_drawing() -> void:
	var m := _range()
	var e: Dictionary = m.me
	e.hunter_space = true
	e.hunter_ready = 1.0
	var foe: Fighter = m.enemies().front().f
	var origin: Vector3 = e.f.torso.global_position
	foe.torso.global_position = origin + Vector3(0,0,4)
	e.f.yaw = 0.0
	var sprinted := false
	for frame in range(30):
		m.time = 0.2 + frame * Match.TICK
		var input := {"look":{"yaw":e.f.yaw}}
		if Hunter._run_clear(e, m, m._world_of(e), origin, input):
			t.check(absf(wrapf(input.look.yaw - e.f.yaw, -PI, PI)) <= 11.0 * Match.TICK + 0.00001, "turn within player bounds")
			e.f.yaw = input.look.yaw
			if input.sprint:
				t.check(input.mz > 0.3, "sprint only in a forward direction")
				sprinted = true
	t.check(sprinted, "can sprint away after a release")
	m.time = 0.9
	t.check(not Hunter._run_clear(e, m, m._world_of(e), origin, {}), "reacquire the mark before the next draw")
	m.free()

func test_area_archer_uses_the_market_stack_and_keeps_a_safe_distance() -> void:
	var m := _range()
	var e: Dictionary = m.me
	var foe: Fighter = m.enemies().front().f
	e.hunter_volley = true
	e.inventory = {"blastArrow":Throwables.stack_max("blastArrow")}
	foe.torso.global_position = e.f.torso.global_position + Vector3(0,0,9)
	t.eq(Hunter._hotkey(e, 1.0, foe, true), 0, "select a paid area arrow at a distance")
	foe.torso.global_position = e.f.torso.global_position + Vector3(0,0,3)
	t.eq(Hunter._hotkey(e, 2.0, foe, true), -1, "avoid close-range blast")
	e.f.arrow_pick = "blastArrow"
	e.hunter_hold = 2.8
	m.time = 3.0
	var cancel := Hunter.drive(e, m, m.enemies().front(), {})
	t.check(cancel.get("power",false) and cancel.get("useItem",-1) == 0, "deselect before releasing at close range")
	m.free()

func test_archer_can_draw_during_retreat_and_reacquire_before_release() -> void:
	var m := _range(58)
	var e: Dictionary = m.me
	var target: Dictionary = m.enemies().front()
	var foe: Fighter = target.f
	foe.torso.global_position = e.f.torso.global_position + Vector3(0,0,5)
	e.hunter_kite = true
	e.hunter_volley = true
	e.inventory = {"blastArrow":1, "frostArrow":1}
	var ran := false
	var released := false
	for frame in 220:
		m.time = 1.0 + frame * Match.TICK
		var inp := Hunter.drive(e, m, target, {})
		e.f.yaw = inp.look.yaw
		if inp.get("sprint", false) and inp.power and inp.mz > 0.3:
			ran = true
		if inp.has("aimAt"):
			released = not inp.power and absf(wrapf(e.f.yaw, -PI, PI)) < 0.1 and not inp.has("useItem")
			break
	t.check(ran and released, "turn and draw while sprinting, face the foe before releasing")
	t.eq(Hunter._hotkey(e, m.time + 1.0, foe, true), -1, "keep the bow's standard projectile")
	m.free()

func test_refit_needs_own_money_and_cannot_charge_again() -> void:
	var old_path := Save.path
	var j := Journey.new()
	j.menu.backdrop_off = true
	add_child(j.menu)
	await get_tree().process_frame
	j.begin({"id":"later", "players":1, "opening":150, "seed":5, "route":"ladder", "policy":0})
	j.menu.add_coins(60 - j.menu.coins())
	Hunter._weapon(j)
	j.refit_from = 65
	j.serial = 64
	j.menu.add_coins(500 - j.menu.coins())
	Hunter._weapon(j)
	t.eq(j.menu.coins(), 500, "do not change previously played orders")
	j.serial = 65
	var swap := Arms.buy_design(j.menu.arms(), ForgeLib.build_from_ware("bow", ["poisonArrows"]), "", -1, "R")
	j.menu.add_coins(swap.cost + 49 - j.menu.coins())
	Hunter._weapon(j)
	t.eq(Arms.arrow_effect(j.menu.arms().main), "", "plain bow retained if care would be at risk")
	j.menu.add_coins(1)
	Hunter._weapon(j)
	Hunter._weapon(j)
	t.eq(j.menu.coins(), 50, "one paid exchange at the smith")
	t.eq(j.purchases.back().item, "bow.refit", "separate receipt")
	t.eq(Arms.arrow_effect(j.menu.arms().main), "poison", "bow now fitted")
	j.menu.queue_free()
	j.free()
	Save.box_end()
	Save.path = old_path
	Save.reset()

func test_lineup_delay_samples_only_past_positions_per_archer() -> void:
	var first := {"hunter_mark_delay":2}
	var second := {"hunter_mark_delay":2}
	var normal := {}
	for tick in 8:
		var sample := Vector3(float(tick),1.0,2.0)
		var past := Vector3(float(maxi(0,tick - 2)),1.0,2.0)
		t.eq(Hunter.delayed_mark(first, sample), past, "mark from two physics ticks ago")
		t.eq(Hunter.delayed_mark(second, -sample), -past, "independent sight history")
		t.eq(Hunter.delayed_mark(normal, sample), sample, "normal pilot keeps its mark")
	t.check(first.hunter_history.size() == 2 and not normal.has("hunter_history"), "bounded and opt-in")
