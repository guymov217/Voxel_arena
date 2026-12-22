extends RefCounted
## Optional journey shopping policy. Only spends from the active seat after care.
## Keep the next large purchase affordable instead of exhausting the purse on
## lessons and then fighting with the training stick after a reset.
const ARMOUR := ["murmilloHelm", "steelLorica", "manica", "manicaL", "cuisses", "steelGreaves"]
const ORDER := ["corium", "ictus", "vis", "sanguis", "firmitas", "spiritus"]

## The clinic's ordinary bandaging cannot restore a missing upper arm.
## Use the real offer before partial care. A temporarily disabled shopper
## saves up for it instead of sinking the next purse into optional lessons.
static func restore(j) -> bool:
	var body: Dictionary = j.menu.body()
	var hands := Arms.hands_of(body)
	var needs: bool = not hands.L or not hands.R
	for limb in ["thighL", "thighR", "shinL", "shinR"]:
		if limb in body.missing or body.prosthetics.has(limb):
			needs = true
	if not needs:
		return true
	for offer in Body.offers(body, j.stage):
		if offer.id != "elixir:all":
			continue
		if not j.buy("care", offer.id, offer.price):
			return false
		j.menu.set_body(Body.apply(body, offer.id))
		# A shield may have been shelved to move a weapon into the
		# remaining left hand. Retrieve it first, then the main weapon.
		for side in ["L", "R"]:
			var a: Dictionary = j.menu.arms()
			if (side == "L" and a.off is Dictionary and a.off.get("kind") == "shield") or (side == "R" and not Arms.is_stick(a.main)):
				continue
			for i in range(a.rack.size() - 1, -1, -1):
				if (a.rack[i].get("kind") == "shield") != (side == "L"):
					continue
				var item := Arms.take_from_rack(a, i, side)
				if item.has("arms") and j.buy("weapon", "rack", item.cost):
					j.menu.set_arms(item.arms)
				break
		return true
	return false

static func _order(j, key: String, hand: String, hands: Dictionary) -> bool:
	var sale := Arms.buy(j.menu.arms(), key, "", hand, hands)
	if not sale.has("arms") or not j.buy("weapon", key, sale.cost):
		return false
	j.menu.set_arms(sale.arms)
	return true

# Limited to a repeat walk into a saved segment after the full helm was
# refused. Quote both pieces before spending so one cannot strand the other.
static func _budget_pair(j, worn: Array, helm: Dictionary) -> void:
	if not j.continuous or j.party or j.loadout_test or not worn.is_empty():
		return
	if not helm.has("worn") or helm.cost <= j.menu.coins() or int(j.visits.get(j.stage, 0)) < 2:
		return
	if GateChoice.boss_bout(j.stage) or not CampaignRun.walks_in(j.stage):
		return
	var head := Armory.buy(worn, "skullPlate")
	if not head.has("worn"):
		return
	var vest := Armory.buy(head.worn, "leatherJerkin")
	if not vest.has("worn") or vest.worn.size() != 2 or head.cost + vest.cost > j.menu.coins():
		return
	if j.buy("armour", "skullPlate", head.cost):
		j.menu.set_worn_armor(head.worn)
		if j.buy("armour", "leatherJerkin", vest.cost):
			j.menu.set_worn_armor(vest.worn)

static func _outfit(j) -> bool:
	var a: Dictionary = Arms.fit_hands(j.menu.arms(), j.menu.body()).arms
	j.menu.set_arms(a)
	var hands := Arms.hands_of(j.menu.body())
	if not (hands.R or hands.L):
		return false
	var side := "R" if hands.R else "L"
	var held = a.main if hands.R else a.off
	var starter: bool = held == null or Arms.is_stick(held) or held.get("kind") == "shield"
	var short_blade: bool = not starter and held.get("name") == Data.preset("dagger").name
	# On a new save a gladius is within reach. A reset can leave just
	# enough for a dagger. Trade it in as soon as the purse recovers.
	if starter or short_blade:
		if not _order(j, "gladius", side, hands):
			if starter:
				_order(j, "dagger", side, hands)
			return false
	if hands.R and hands.L and a.off == null and not _order(j, "scutum", "L", hands):
		return false
	for id in ARMOUR:
		var worn: Array = j.menu.worn_armor()
		if worn.has(id):
			continue
		var sale := Armory.buy(worn, id)
		if not sale.has("worn") or not j.buy("armour", id, sale.cost):
			if j.budget_armour and id == "murmilloHelm":
				_budget_pair(j, worn, sale)
			return false
		j.menu.set_worn_armor(sale.worn)
	# Alternate reach and close fighting in a team. Main hand exchanges
	# use the smith's net price and never displace a weapon in the other hand.
	if j.current % 2 == 0 and hands.R and Arms.family(j.menu.arms().main) == "blade":
		if not _order(j, "spear", "R", hands):
			return false
	for step in [[side, "whetstone"], [side, "whetstone"], ["L", "temper"]]:
		var upgrade := Arms.upgrade(j.menu.arms(), step[0], step[1])
		if upgrade.has("arms"):
			if not j.buy("upgrade", "%s.%s" % step, upgrade.cost):
				return false
			j.menu.set_arms(upgrade.arms)
	return true

static func equip(j) -> void:
	if _outfit(j):
		var reserve := 75 if j.supplies and GateChoice.boss_bout(j.stage) else 25
		# Buy the least trained abilities first. The trainer enforces every cap.
		while true:
			var stats: Dictionary = j.menu.training_stats()
			var choices := ORDER.duplicate()
			choices.sort_custom(func(a, b): return Training.level(stats, a) < Training.level(stats, b))
			var bought := false
			for id in choices:
				var lesson := Training.buy(stats, id, j.stage, j.menu.coins() - reserve)
				if lesson.has("stats") and j.buy("training", id, lesson.cost):
					j.menu.set_training_stats(lesson.stats)
					bought = true
					break
			if not bought:
				break
	j.coach.choose(j.menu, j.run_id)
