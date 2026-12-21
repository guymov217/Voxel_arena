extends Node
## godot --headless --path . -- --probe campaign_structure
## VA_CAMPAIGN_TRIALS=care,repairs,crowd,favourite selects Evolution experiments.
## VA_STRUCTURE_DETAILS=1 prints stage prices. These are generated offers and
## prices, not battles or actual expenditures. Never write to a player profile.

const Trials := preload("res://scripts/game/campaign_trials.gd")
const STAGES := 64
var failed := 0
var summary := {}

func _check(ok: bool, reason: String) -> void:
	if ok:
		return
	failed += 1
	if failed <= 12:
		printerr("CAMPAIGN_STRUCTURE_FAILURE ", reason)

func _ready() -> void:
	if not "--probe" in OS.get_cmdline_user_args() or Edition.demo() or Ladder.BOUTS.size() != STAGES:
		printerr("campaign_structure requires --probe and the 64-stage full edition")
		get_tree().quit(2)
		return
	var prior := Save.data
	Save.data = {"evolution": true}
	summary.trials = Trials.FEATURES.filter(func(id): return Trials.enabled(id))
	_configurations()
	_routes()
	_prices()
	Save.data = prior
	summary.errors = failed
	print("CAMPAIGN_STRUCTURE ", JSON.stringify(summary))
	get_tree().quit(0 if failed == 0 else 1)

func _roster(st: Dictionary) -> Array:
	var names := []
	for wave in [st.rounds[0], st.late]:
		names.append(wave.map(func(f): return f.get("e", f.get("beast", ""))))
	return names

func _configurations() -> void:
	var normal := 0
	var crowd := 0
	var same23 := 0
	var capped := []
	var identical := []
	var survival := []
	var bots := 0
	var skill_cap := 0
	for n in range(1, STAGES + 1):
		var boss := GateChoice.boss_bout(n)
		if not boss and _roster(Data.stage(n, 2)) == _roster(Data.stage(n, 3)):
			same23 += 1
		for players in range(1, 5):
			var regular := Data.stage(n, players)
			var count: int = regular.rounds[0].size() + regular.late.size()
			for requested in ([false, true] if GateChoice.crowd_ok(n) else [false]):
				var conditional: bool = requested and GateChoice.survival_trial(n, players)
				var extra: bool = requested and not conditional
				var st := Data.stage(n, players, n, extra)
				var foes: Array = st.rounds[0] + st.late
				var context := "stage=%d players=%d crowd=%s" % [n, players, requested]
				_check(not st.rounds[0].is_empty() and foes.size() <= 6, "invalid roster " + context)
				_check(not boss or (foes.size() == 1 and foes[0].get("boss", false)), "boss count " + context)
				for f in foes:
					var damage := 1.0 + (0.10 if boss else 0.04) * (players - 1)
					_check(is_equal_approx(float(f.get("party_dmg", 1.0)), damage), "damage " + context)
				var preview := Match.bout_foes(n, players, n, extra)
				_check(preview.size() == foes.size(), "preview count " + context)
				for x in preview:
					if x.spec.kind == "bot":
						bots += 1
						if float(x.spec.diff) >= 1.0:
							skill_cap += 1
				if not requested:
					normal += 1
					continue
				crowd += 1
				_check(foes.size() == mini(6, count + 1), "crowd capacity " + context)
				if foes.size() == count:
					capped.append(n)
				if _roster(st) == _roster(regular):
					identical.append(n)
				if conditional:
					survival.append(n)
					_check(_roster(st) == _roster(regular), "survival roster " + context)
	_check(normal == 256 and crowd == 188, "configuration coverage")
	_check(capped == [43, 49, 50, 58, 59], "capped crowd offers")
	_check(survival == (capped if Trials.enabled("crowd") else []), "conditional offers")
	summary.configurations = {"regular": normal, "crowd": crowd, "total": normal + crowd,
		"same_roster_2v3": same23, "at_capacity": capped, "same_as_regular": identical,
		"survival": survival, "bots": bots, "bots_at_skill_cap": skill_cap}

func _routes() -> void:
	var routes := 0
	var selected := 0
	var courts := {}
	var seen := {}
	for draw in range(1, 65):
		var run_seed := hash([draw, 1])
		for policy in ["ladder", "other", "crowd"]:
			var won := []
			var previous := ""
			for stage in range(1, STAGES + 1):
				var offers := GateChoice.offers(stage, run_seed, won)
				GateChoice.assign_maps(offers, stage, 1, previous)
				if offers.is_empty():
					_check(false, "empty gate at %d" % stage)
					break
				var pick: Dictionary = offers[0]
				for card in offers:
					if card.kind == "crowd":
						seen[int(card.bout)] = true
					if card.kind == policy or (policy == "other" and stage == STAGES and not card.has("arena")):
						pick = card
				var id := int(pick.bout)
				var label := "draw=%d policy=%s stage=%d bout=%d" % [draw, policy, stage, id]
				_check(id not in won and (stage - 1) / 8 == (id - 1) / 8, "repeat or chapter " + label)
				_check((stage % 4 == 0) == GateChoice.boss_bout(id), "boss slot " + label)
				var extra: bool = pick.kind == "crowd" and not GateChoice.survival_trial(id, 4)
				var st := Data.stage(stage, 4, id, extra)
				_check(st.rounds[0].size() + st.late.size() <= 6, "capacity " + label)
				_check(Match.paid(st.stagePay) + Match.paid(st.roundPay) == Body.bout_pay(stage, extra), "stage pay " + label)
				won.append(id)
				previous = str(pick.get("arena", ArenaMap.COLOSSEUM))
				courts[previous] = int(courts.get(previous, 0)) + 1
				selected += 1
			_check(won.size() == STAGES and won.back() == STAGES, "incomplete route or wrong final boss")
			routes += 1
	_check(routes == 192 and selected == 12288 and courts.size() == 8 and seen.size() == 47, "route coverage")
	for id in courts:
		_check(id in ArenaMap.training_choices(), "unknown arena " + id)
	summary.routes = {"paths": routes, "choices": selected, "arenas": courts, "crowd_ids": seen.size()}

func _prices() -> void:
	var total := [0, 0, 0, 0]
	var skills := {}
	var fee := 0
	var lessons := 0
	var injuries := 0
	var favourite := 0
	var before_last := 0
	var first_three := []
	var relief := 0
	var detail := OS.get_environment("VA_STRUCTURE_DETAILS") == "1"
	for n in range(1, STAGES + 1):
		var pay := Body.bout_pay(n)
		var prize := 0
		for players in range(1, 5):
			var st := Data.stage(n, players)
			prize = Match.paid(st.stagePay)
			var paid := prize + Match.paid(st.roundPay)
			_check(paid == pay, "pay at %d for %d" % [n, players])
			total[players - 1] += paid
		if n <= 3:
			first_three.append(pay)
		if n < STAGES:
			before_last += pay
			favourite += PartyGlory.bonus(prize, true)
		relief += Trials.relief_for(n, pay)
		var fracture := Body.set_price("shinR", 3, n)
		if GateChoice.boss_bout(n):
			injuries += fracture
		for id in Training.ORDER:
			while Training.level(skills, id) < Training.cap(id, n):
				var result := Training.buy(skills, id, n, 999999)
				if result.has("error") or Training.level(result.stats, id) <= Training.level(skills, id):
					_check(false, "training %s at %d" % [id, n])
					break
				skills = result.stats
				fee += int(result.cost)
				lessons += 1
		if detail:
			print("CAMPAIGN_PRICES ", JSON.stringify({"stage": n, "pay": pay, "total": total[0], "unit": Body.price_unit(n),
				"fracture_2": Body.set_price("shinR", 2, n), "fracture_3": fracture, "medicine": Body.medicine_price(n),
				"elixir": Body.elixir_price(n), "lessons": lessons, "lesson_cost": fee}))
	# Recreate the loadout budget used by the stage 43 combat probe.
	var trained := {}
	var lesson_48 := 0
	for i in 8:
		for id in Training.ORDER:
			var result := Training.buy(trained, id, 43, 999999)
			if result.has("error"):
				_check(false, "stage 43 loadout %s" % id)
				break
			lesson_48 += int(result.cost)
			trained = result.stats
	var thunder := Market.price("thunderPot", Data.shop.throwables.thunderPot.price, 43)
	var kit := Armory.price("helmet")
	for item in Data.shop.bases:
		if item.key in ["gladius", "roundShield"]:
			kit += Arms.base_price(item)
	var steel := Armory.price("steelLorica") + Armory.price("murmilloHelm") + Armory.price("steelGreaves")
	var piece := "steelLorica"
	var wear := Armory.clean_wear({piece: {"torso": range(120)}}, [piece])
	var sold := Armory.take_off([piece], piece)
	var replacement := int(sold.cost) + int(Armory.buy(sold.worn, piece).cost)
	var repair := Armory.mend_cost(piece, wear)
	_check(first_three == [55, 71, 88] and before_last == 39949 and total == [41504, 41504, 41504, 41504], "base pay")
	_check(lessons == 77 and fee == 35460 and lesson_48 == 10320, "training prices")
	_check(injuries == (4704 if Trials.enabled("care") else 6614), "fracture stress test")
	_check(replacement == 100 and repair == (100 if Trials.enabled("repairs") else 120), "steel repair comparison")
	_check(kit == 260 and steel == 400, "gear prices")
	summary.economy = {"stages": STAGES, "base_by_party_size": total, "first_three": first_three,
		"base_before_last": before_last, "possible_favourite_before_last": favourite, "relief": relief,
		"stage_43_lessons_48": lesson_48, "stage_43_thunder_pot": thunder,
		"all_lessons": lessons, "all_lessons_cost": fee, "fracture_per_boss_total": injuries,
		"starter_kit": kit, "steel_kit": steel, "steel_repair": repair, "steel_replacement": replacement}
