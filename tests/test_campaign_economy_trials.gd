extends Node
## Campaign prices and opt-in laboratory rules. Exercise the actual physician and smith, the gate
## shown by both roles, and the victory decision made by the host.
const Trials = preload("res://scripts/game/campaign_trials.gd")
var t

func test_boss_prices_follow_ordinary_bouts_only_when_selected() -> void:
	Trials.set_for_test("")
	Save.new_rules(true)
	var before := []
	for n in range(1, 65):
		before.append(Body.price_unit(n))
	t.eq(Body.set_price("shinR", 3, 4), 80, "control before first boss")
	t.eq(Body.set_price("shinR", 3, 48), 569, "control before boss twelve")
	Trials.set_for_test("care")
	var prior := 0
	for n in range(1, 65):
		var current := Body.price_unit(n)
		t.check(current >= prior, "medical unit at %d never steps down" % n)
		if n % 4 != 0:
			t.eq(current, before[n - 1], "ordinary fee unchanged at %d" % n)
		prior = current
	t.eq(Body.set_price("shinR", 3, 4), 51, "first boss interpolation")
	t.eq(Body.set_price("shinR", 3, 48), 407, "later boss interpolation")
	t.eq(Body.set_price("shinR", 3, 64), 537, "final boss extrapolation")
	t.eq(Body.bout_pay(64), 1555, "the doctor's trial cannot reduce the prize")
	Save.new_rules(false)
	t.eq(Body.set_price("shinR", 3, 48), 569, "no change to classic campaign")
	Trials.set_for_test("")

func test_stock_repairs_cost_no_more_than_selling_and_rebuying() -> void:
	var id := "steelLorica"
	var worn := [id]
	var w := Armory.clean_wear({id:{"torso": range(120)}}, worn)
	Save.new_rules(true)
	Trials.set_for_test("")
	var sold := Armory.take_off(worn, id)
	var repurchased := Armory.buy(sold.worn, id)
	t.eq(Armory.mend_cost(id, w), int(sold.cost) + int(repurchased.cost), "bound is the net replacement price")
	t.eq(Armory.mend_all(w, worn).cost, 100, "summary and transaction agree")
	t.eq(Armory.mend_cost(id, {}), 0, "no wear")
	t.eq(Armory.mend_cost(id, {id:{"torso": [1, 2]}}), 2, "light wear")
	t.eq(Armory.mend_cost("leatherJerkin", {"leatherJerkin":{"torso": range(50)}}), 23, "odd retail price rounds the refund down")
	var custom := Armory.design_piece("torso", "steel", 0.0, 1.0, false, true)
	var key := Armory.design_id(custom)
	Data.armor[key] = custom
	var count := Armory.design_cells(custom)
	var full_wear := {key:{"torso":range(count)}}
	t.eq(Armory.mend_cost(key, full_wear), count, "custom armour keeps material pricing")
	Data.armor.erase(key)
	Save.box_begin()
	t.eq(Armory.mend_cost(id, w), 120, "free arena does not inherit campaign repair prices")
	Save.box_end()
	Save.new_rules(false)
	t.eq(Armory.mend_cost(id, w), 120, "classic prices remain untouched")
	Trials.set_for_test("")

func test_arm_guard_bills_observed_in_party_journeys() -> void:
	_check_arm_guard("manicaL", [80, 87, 91])
	_check_arm_guard("manica", [69])

func _check_arm_guard(id: String, bills: Array) -> void:
	var worn := [id]
	var sale := Armory.take_off(worn, id)
	var replacement := Armory.buy(sale.worn, id)
	var net := int(sale.cost) + int(replacement.cost)
	t.eq(net, 35, "replacement after resale")
	Save.new_rules(true)
	for lost in bills:
		var left := int(lost)
		var cells := {}
		for part in Data.armor[id].parts:
			if left == 0:
				break
			var n := mini(left, Data.armor[id].parts[part].size())
			cells[part] = range(n)
			left -= n
		var wear := Armory.clean_wear({id:cells}, worn)
		t.eq(Armory.clean_wear(wear, sale.worn), {}, "sale removes the old damage")
		Save.new_rules(false)
		t.eq(Armory.mend(wear, id).cost, lost, "matched the original repair bill")
		Save.new_rules(true)
		t.eq(Armory.mend(wear, id), {"cost":net, "wear":{}}, "single repair in Evolution")
		t.eq(Armory.mend_all(wear, worn).cost, net, "same total at checkout")
	Trials.set_for_test("")
	Save.new_rules(false)

func test_party_smith_follows_current_host_without_overwriting_local_rules() -> void:
	var bow := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	var id := "steelLorica"
	var wear := {id:{"torso":range(120)}}
	Save.new_rules(false)
	Save.new_rules(true, true)
	Save.box_begin({}, "coop", 9001)
	t.eq([Arms.design_price(bow), Armory.mend_cost(id, wear)], [146, 100], "host uses party prices")
	Save.accept_host_rules(false, 9001, 1)
	t.eq([Arms.design_price(bow), Armory.mend_cost(id, wear)], [56, 120], "guest in classic")
	Save.accept_host_rules(true, 9001, 2)
	t.eq([Arms.design_price(bow), Armory.mend_cost(id, wear)], [146, 100], "guest in Evolution")
	Save.box_end()
	t.eq([Arms.design_price(bow), Armory.mend_cost(id, wear)], [56, 120], "back to solo")
	Save.new_rules(false, true)

func test_survival_offer_matches_capacity_and_wire_preview() -> void:
	Trials.set_for_test("crowd")
	var saturated := []
	for n in range(1, 65):
		for size_ in range(1, 5):
			if GateChoice.survival_trial(n, size_):
				saturated.append([n, size_])
	t.eq(saturated, [[43,4],[49,4],[50,4],[58,4],[59,4]], "only the five capped offers, including the different line-up at 59")
	Trials.set_for_test("")
	t.check(not GateChoice.survival_trial(43, 4), "default remains the original offer")
	var packet := {"s":57, "l":1, "b":[[57, "ladder"], [59, "crowd"]], "extra":[[], []], "survival_bout":59}
	var seen := YardPlay.clean_gate(packet)
	t.check(seen.b[1].get("survival") == true, "host's preview travels independently of the guest's debug switches")
	t.check(not seen.b[0].has("survival"), "normal offer stays normal")
	packet.survival_bout = 57
	t.check(not YardPlay.clean_gate(packet).b[1].has("survival"), "a different offer cannot claim the bonus")
	packet.b[1][0] = 57
	t.check(not YardPlay.clean_gate(packet).b[1].has("survival"), "a non-saturated card is rejected")
	var holder := Control.new()
	add_child(holder)
	var gate := GateScreen.open(holder, seen.b, 57, 4, {"party":true, "host":false, "previews":false})
	gate._focus(1, false)
	await get_tree().process_frame
	var card: Dictionary = gate.cards[1]
	var detail: VBoxContainer = card.detail
	t.eq(detail.find_child("GatePrize", true, false).text, Loc.t("%d denarii") % Body.bout_pay(57), "base uses actual stage")
	t.eq(detail.find_child("SurvivalPrize", true, false).text, Loc.t("%d denarii") % Body.bout_pay(57, true), "bonus shown before the vote")
	t.check(detail.find_child("SurvivalCondition", true, false).is_visible_in_tree(), "guest sees condition")
	t.check(detail.get_combined_minimum_size().y <= 194, "the conditional reward fits the banner")
	var normal := Match.bout_foes(57, 4, 59, false)
	t.eq(card.specs.map(func(foe): return foe.spec.name), normal.map(func(foe): return foe.spec.name), "preview uses standard roster")
	holder.queue_free()
	await get_tree().process_frame

func test_host_awards_conditional_prize_once_from_final_bodies() -> void:
	Trials.set_for_test("crowd")
	for saved in [true, false]:
		var m := Match.new()
		add_child(m)
		m.setup({"mode":"campaign", "role":"host", "stage":57, "bout":59, "evolution":true, "coop":true, "headless":true, "crowd":true,
			"peers":[{"id":2, "name":"G1"}, {"id":3, "name":"G2"}, {"id":4, "name":"G3"}], "decrees":[], "hazards":[]})
		m.set_physics_process(false)
		var regular := Data.stage(57, 4, 59, false)
		t.eq(m.stage_info.rounds[0].map(func(e): return e.e), regular.rounds[0].map(func(e): return e.e), "ordinary line-up even when original crowd roster would substitute an enemy")
		t.eq(m.stage_info.survival_ids.size(), 4, "roster locked on entry")
		var friend: Dictionary = m.humans()[1]
		friend.resume_until = 120000
		t.check(m._whole_party_survived(119999), "reserved body is still alive")
		t.check(not m._whole_party_survived(120000), "expiry ends bonus eligibility before the next cleanup tick")
		friend.erase("resume_until")
		var original_id: int = friend.id
		friend.id = 999999
		t.check(not m._whole_party_survived(0), "substitution cannot recover the bonus")
		friend.id = original_id
		friend.f.dying = 3.0
		t.check(not m._whole_party_survived(0), "a dying fighter cannot earn double")
		if saved:
			friend.f.lift()
		t.eq(m._whole_party_survived(0), saved, "a rescue restores eligibility")
		m._spawn_late()
		for e in m.enemies():
			e.beaten = true
		m._check_round(Match.TICK)
		t.check(m.over, "a party loss of bonus never changes the winner")
		t.eq(m.bout_purse.base + m.bout_purse.rounds, Body.bout_pay(57, saved), "resolve the two components before rounding")
		var awarded := m.round_pay
		m._check_round(Match.TICK)
		t.eq(m.round_pay, awarded, "the second verdict does not pay again")
		m.queue_free()
		await get_tree().process_frame
	Trials.set_for_test("")

func test_purse_requires_true_fresh_start_or_reset() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	Trials.set_for_test("")
	t.eq(Trials.opening_coins(60, true), 60, "baseline reset")
	Trials.set_for_test("purse")
	Save.new_rules(false)
	CampaignRun.begin("ironman")
	menu._campaign_lost({})
	t.eq(menu.coins(), 60, "classic reset")
	Save.new_rules(true)
	CampaignRun.begin("ironman")
	menu._campaign_lost({})
	t.eq(menu.coins(), 150, "fresh after total loss")
	Save.write_coins(60, "reset")
	menu._finish_opening(0, true)
	t.eq(menu.coins(), 60, "existing balances are not a start")
	menu._opening_run = 0
	menu._finish_opening(0, true)
	t.eq(menu.coins(), 150, "explicit reset followed by Evolution selection")
	Save.box_begin(menu._coop_fresh(60), "coop", 123456)
	menu._opening_run = 123456
	menu._finish_opening(123455, true)
	t.eq(menu.coins(), 60, "another run cannot trigger the opening")
	menu._finish_opening(123456, true)
	t.eq(menu.coins(), 150, "new party member")
	Save.write_coins(60, "reset")
	Save.box_end()
	Save.box_begin(menu._coop_fresh(), "coop", 123456)
	menu._finish_opening(123456, true)
	t.eq(menu.coins(), 60, "reconnecting does not pay again")
	Save.box_end()
	menu.free()
	Trials.set_for_test("")

func test_relief_targets_only_ordinary_purses_and_named_chapters() -> void:
	var key := "VA_RELIEF_CHAPTERS"
	var had := OS.has_environment(key)
	var old := OS.get_environment(key)
	Trials.set_for_test("relief")
	for invalid in ["", "0", "9", "1,9", "1,", "1.0", "1,all"]:
		OS.set_environment(key, invalid)
		t.eq(Trials.relief_for(1, 100), 0, "invalid scope " + invalid)
	OS.set_environment(key, "1,3")
	Save.new_rules(true)
	for stage in range(1, 65):
		var expected := roundi(Body.bout_pay(stage) * 0.05) if stage % 4 != 0 and (stage <= 8 or (stage >= 17 and stage <= 24)) else 0
		t.eq(Trials.relief_for(stage, Body.bout_pay(stage)), expected, "ordinary stage %d" % stage)
		for card in GateChoice.at(stage, false):
			t.eq(int(card.get("relief", 0)), 0 if card.kind in ["boss", "crowd"] else expected, "preview at stage %d" % stage)
	var fee := Body.set_price("shinR", 3, 3)
	Save.new_rules(false)
	t.check(not GateChoice.at(1, false)[0].has("relief"), "classic preview stays unchanged")
	t.eq(PartyGlory.bonus(100, true), 20, "relief does not affect favourite share")
	Trials.set_for_test("favourite")
	t.eq(PartyGlory.bonus(100, true), 15, "favourite trial")
	t.eq(PartyGlory.bonus(100), 20, "classic favourite")
	t.eq(Trials.relief_for(1, 100), 0, "an environment scope alone activates nothing")
	t.eq(Body.set_price("shinR", 3, 3), fee, "same physician quote")
	var packet := {"s":1, "l":1, "b":[[1, "ladder"], [1, "crowd"]], "extra":[[], []], "relief":roundi(Body.bout_pay(1) * 0.05)}
	var cards: Array = YardPlay.clean_gate(packet).b
	t.eq(cards[0].get("relief"), packet.relief, "host preview accepted")
	t.check(not cards[1].has("relief"), "crowd takes no supplement")
	packet.relief += 1
	t.check(not YardPlay.clean_gate(packet).b[0].has("relief"), "other amounts rejected")
	if had:
		OS.set_environment(key, old)
	else:
		OS.unset_environment(key)
	Trials.set_for_test("")

func test_offer_change_revokes_votes_without_changing_the_roster() -> void:
	var yard := YardPlay.new(self)
	yard.picks = {1:1, 2:0}
	yard.update_condition(false)
	t.eq(yard.picks.size(), 2, "unchanged vote retained")
	yard.update_condition(true)
	t.check(yard.picks.is_empty(), "new condition requires a new vote")
	yard.picks[1] = 1
	yard.update_condition(false)
	t.check(yard.picks.is_empty(), "no stale conditional choice")

func test_relief_settles_as_a_single_supplement() -> void:
	var key := "VA_RELIEF_CHAPTERS"
	var had := OS.has_environment(key)
	var old := OS.get_environment(key)
	OS.set_environment(key, "1")
	Trials.set_for_test("relief")
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "role":"local", "stage":1, "bout":1, "evolution":true, "headless":true, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	for e in m.enemies():
		e.beaten = true
	m._check_round(Match.TICK)
	var standard := Body.bout_pay(1)
	t.eq(m.bout_purse.base + m.bout_purse.rounds, standard + roundi(standard * 0.05), "gate quote equals settled fixed pay")
	t.eq(Body.bout_pay(1), standard, "underlying table intact")
	m.queue_free()
	await get_tree().process_frame
	if had:
		OS.set_environment(key, old)
	else:
		OS.unset_environment(key)
	Trials.set_for_test("")

func test_experiment_saves_are_isolated_and_repeatable() -> void:
	const NORMAL := "user://sample.json"
	Trials.set_for_test("bogus")
	t.eq(Trials.profile_path(NORMAL), NORMAL, "unknown settings cannot change production path")
	Trials.set_for_test("purse,care")
	var mixed := Trials.profile_path(NORMAL)
	t.check(mixed != NORMAL, "ordinary saves never used for a trial")
	Trials.set_for_test("CARE, purse, care")
	t.eq(Trials.profile_path(NORMAL), mixed, "the same flags reopen the same save")
	t.check(Trials.profile_path("user://sample_ledger.json") != mixed, "study save is independent")
	Trials.set_for_test("care")
	t.check(Trials.profile_path(NORMAL) != mixed, "changing the trial set starts a separate case")
	Trials.set_for_test("")
