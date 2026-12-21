extends Node

const Journal := preload("res://scripts/game/campaign_journal.gd")
const LOG := "user://journal_test.jsonl"
var t
var previous: Journal

func _start() -> void:
	previous = Save.journal
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG))
	Save.journal = Journal.new(LOG)

func _done() -> void:
	Save.journal = previous
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG))

func _rows() -> Array:
	var rows := []
	if FileAccess.file_exists(LOG):
		for line in FileAccess.get_file_as_string(LOG).split("\n", false):
			rows.append(JSON.parse_string(line))
	return rows

func test_observed_purchases_are_actual_cash_movements_not_estimated_costs() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	Save.set_value("name", "AnonymousTestSentinel")
	Save.set_value("coins", 300)
	Save.set_value("body", {"fractures": {"shinR": 3}})
	_start()
	menu._journal_start({"mode":"yard"}, "local")
	menu.add_coins(-150, "armour", "steelLorica", 50)
	menu.add_coins(10, "forge", "reshape")
	menu.add_coins(-50, "market", "thunderPot")
	Save.set_value("kit", {"thunderPot": 1})
	menu._journal_start({"mode": "campaign", "bout": 12, "stage": 16, "arena": "marsh", "name": "AnonymousTestSentinel"}, "local")
	var rs := _rows()
	if t.check(rs.size() == 6, "there is one row per actual action"):
		t.eq(int(rs[0].balance), 300, "a broken shin isn't a purchase")
		t.eq(int(rs[0].quote.care), Body.set_price("shinR", 3, 1), "quote is separately labelled")
		t.eq(int(rs[1].charge), 200, "full armour price")
		t.eq(int(rs[1].credit), 50, "trade-in recorded once")
		t.eq(int(rs[1].after), 150, "only the net charge affects cash")
		t.eq(int(rs[2].credit), 10, "removed material is a credit")
		t.eq(int(rs[2].income), 0, "credits aren't pay")
		t.eq(int(rs[3].after), 110, "paid for the pot")
		t.eq(int(rs[4].stock.thunderPot), 1, "actual persisted stock")
		t.eq(int(rs[5].balance), menu.coins(), "gate snapshot agrees")
		t.eq(int(rs[5].stage), 16, "stage")
		t.eq(int(rs[5].bout), 12, "boss identity independent of stage")
		t.check(not FileAccess.get_file_as_string(LOG).contains("AnonymousTestSentinel"), "no personal name")
	menu.free()
	_done()

func test_result_is_logged_only_at_commit_and_checkpoint_is_not_income() -> void:
	Save.set_value("coins", 150)
	CampaignRun.begin("legionary")
	Save.set_value("checkpoint", 5)
	Save.set_value("stage", 5)
	CampaignRun.keep()
	_start()
	Save.begin_result()
	Save.write_coins(100, "training", "vis")
	Save.write_coins(122, "missions")
	t.eq(_rows().size(), 0, "no journal writes during a pending result")
	t.check(Save.commit_result(), "write completed")
	t.eq(_rows().size(), 2, "both committed events recorded")
	CampaignRun.fall_back()
	var rs := _rows()
	var cp: Dictionary = rs.filter(func(x): return x.get("category") == "restore").front()
	t.eq(int(cp.restore), 28, "restoring the same checkpoint's purse")
	t.eq(int(cp.income), 0, "not another reward")
	t.eq(int(cp.after), int(Save.get_value("coins")), "agrees with profile")
	_done()

func test_guest_receipt_excludes_unearned_ring_and_never_records_arena() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	_start()
	Save.box_begin({"coins": 60}, "coop", 123)
	Save.journal.boundary(Save, "yard_gate", {}, Vector2i(49, 1), 3, "guest")
	menu.add_coins(100, "purse_late", "", 0, {"stage": 48, "report": {"purse": {"base": 90, "rounds": 10, "ring": 14, "favourite": "AnonymousTestSentinel"}}})
	Save.box_end()
	Save.box_begin({"coins": Save.UNLIMITED}, "arena")
	menu.add_coins(-20)
	Save.set_value("kit", {"thunderPot": 2})
	Save.box_end()
	var rs := _rows()
	if t.check(rs.size() == 2, "campaign only"):
		t.eq(int(rs[1].income), 100, "personal payout")
		t.eq(int(rs[1].before), 60, "guest's own wallet")
		t.eq(int(rs[1].stage), 48, "late payout preserves original stage")
		t.eq(int(rs[1].parts.ring), 0, "no unearned centre bonus")
		t.eq(int(rs[1].party_size), 3, "three participants")
		t.eq(int(rs[1].run), 123, "guest's own run")
		t.check(not str(rs).contains("AnonymousTestSentinel"), "no name in payout")
	menu.free()
	_done()

func test_rejected_write_drops_pending_income() -> void:
	_start()
	Save.journal.cash(Save, 180, "missions", "", 0, {})
	Save.journal.flush(ERR_FILE_CANT_WRITE)
	Save.write_coins(120, "care")
	var rs := _rows()
	if t.check(rs.size() == 2, "failure and next successful action"):
		t.eq(rs[0].event, "write_failed", "failure recorded")
		t.check(not rs[0].has("income"), "no phantom income")
		t.eq(int(rs[1].before), 150, "next cash transaction uses correct starting point")
		t.eq(int(rs[1].after), 120, "only successful movement")
	_done()

func test_research_profile_never_replaces_the_regular_save_or_backup() -> void:
	var dedicated := Journal.profile_path(Save.EXPERIMENT_PATH)
	t.eq(dedicated, "user://campaign_evolution_v1_ledger.json", "a dedicated profile")
	t.check(dedicated != Save.PATH and dedicated != Save.EXPERIMENT_PATH, "neither live file")
	t.check(Journal.profile_path("user://campaign_evolution_demo_v1.json") != dedicated, "demo separated")

func test_minimum_uses_free_attacks_real_offers_and_no_future_coins() -> void:
	var arms := Arms.empty()
	var b := Body.sanitize({"missing": ["shinR"]})
	t.eq(Journal.minimum_cost(b, arms, 32).cost, 0, "hop with one sound leg and strike")
	b = Body.sanitize({"missing": ["forearmR", "forearmL"]})
	t.eq(Journal.minimum_cost(b, arms, 32).cost, 0, "kick with two healthy legs")
	b = Body.sanitize({"fractures": {"shinR": 3, "shinL": 2}})
	var untouched := b.duplicate(true)
	t.eq(Journal.minimum_cost(b, arms, 8).cost, Body.set_price("shinL", 2, 8), "only the cheaper leg needs treatment")
	t.eq(b, untouched, "probe leaves the fighter untouched")
	b = Body.sanitize({"missing": ["shinR", "shinL"]})
	var q := Journal.minimum_cost(b, arms, 32)
	t.eq(q.cost, mini(Body.elixir_price(32), 40 + Body.pro_step_price("peg", 0)), "one peg plus a smith upgrade or an elixir")
	t.eq(Journal.minimum_cost(b, arms, 0).cost, null, "unknown stage has no quote")

func test_buy_stack_has_no_durable_gap_between_debit_and_inventory() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	var old_kit := Net.my_kit.duplicate(true)
	Save.set_value("coins", 110)
	Save.set_value("kit", {})
	_start()
	var purchase: Dictionary = menu.buy_supplies("thunderPot", 50, 3, "market")
	t.eq(purchase.got, 2, "only two affordable pots")
	var saved: Dictionary = Save._read(Save.path)
	var previous_save: Dictionary = Save._read(Save.path + ".bak")
	t.eq(int(previous_save.coins), 110, "interrupted before the atomic rename leaves full cash")
	t.eq(int(previous_save.kit.get("thunderPot", 0)), 0, "and no items")
	t.eq(int(saved.coins), 10, "committed cash")
	t.eq(int(saved.kit.thunderPot), 2, "both committed items")
	t.eq(Net.my_kit.get("thunderPot"), 2, "published after commit")
	var rows := _rows()
	if t.check(rows.size() == 4, "two receipts, one order, one saved inventory"):
		t.eq(rows[2].reason, "cash", "order limited by wallet")
		t.eq(int(rows[2].received), 2, "partial quantity")
		t.eq(int(rows[3].balance), 10, "final snapshot agrees")
	Save.begin_result()
	t.eq(menu.buy_supplies("bandage", 1, 1, "supply").got, 0, "refuse nested settlement")
	t.check(Save.commit_result(), "outer transaction intact")
	t.eq(menu.coins(), 10, "no nested charge")
	t.eq(_rows().size(), 4, "no ghost receipts")
	Save.load_save()
	t.eq(menu.coins(), 10, "reload agrees")
	t.eq(menu.kit().get("thunderPot"), 2, "reload has both pots")
	Net.my_kit = old_kit
	menu.free()
	_done()

func test_gate_update_reaches_guest_with_or_without_journal() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"yard", "role":"guest", "headless":true, "seed":1, "decrees":[], "hazards":[]})
	menu.match_ = m
	Save.box_begin({"coins":60}, "coop", 123)
	var initial = Save.journal
	Save.journal = null
	menu._on_net("yard_next", {"g":{"s":3,"l":1,"b":[[3,"ladder"]]}}, 1)
	t.eq(m.yard.gate_info.get("s"), 3, "ordinary guest receives the gate via the menu")
	_start()
	var update := {"g":{"s":4,"l":1,"b":[[4,"boss"]]}}
	menu._on_net("yard_next", update, 1)
	t.eq(Save.journal.at, Vector2i(4, 1), "first observed stage")
	t.eq(m.yard.gate_info.get("b"), [{"bout":4, "kind":"boss"}], "boss card forwarded")
	menu._on_net("yard_next", update, 1)
	menu._on_net("yard_next", {"g":{"s":5,"l":1,"b":[[5,"ladder"]]}}, 1)
	t.eq(m.yard.gate_info.get("s"), 5, "later gate still forwarded")
	t.eq(_rows().size(), 1, "one boundary across repeated packets")
	_done()
	Save.journal = initial
	Save.box_end()
	menu.match_ = null
	menu.free()
	m.queue_free()
	await get_tree().physics_frame
