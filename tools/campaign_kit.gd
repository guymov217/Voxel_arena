extends "res://tools/campaign_agent.gd"
## Solo Evolution bout 43 with real purchase functions and an isolated budget.
## Only the final fight is played. No progression or save data is fabricated.
const START := preload("res://scripts/ui/menu.gd").START_COINS
const BOUT := 43
const ARMOUR := ["murmilloHelm", "steelLorica", "manica", "manicaL", "steelGreaves"]

var blade := "spear"
var lessons := 8
var arms := {}
var armor := []
var equipment := ARMOUR.duplicate()
var training := {}
var receipts := []
var remaining := START
var bill := {}
var observed := {}

func _list(key: String, fallback: String) -> Array:
	if key == "BOUTS":
		return [str(BOUT)]
	if key == "RULES":
		return ["evolution"]
	return super._list(key, fallback)

func _ready() -> void:
	if OS.get_environment("KIT_CUISSES") == "1":
		equipment.append("cuisses")
	elif OS.get_environment("KIT_CUISSES") not in ["","0"]:
		push_error("KIT_CUISSES must be 0 or 1")
		get_tree().quit(2)
		return
	if OS.has_environment("KIT_MAIN"):
		blade = OS.get_environment("KIT_MAIN")
	if OS.has_environment("KIT_LESSONS"):
		lessons = int(OS.get_environment("KIT_LESSONS"))
	if (blade not in ["spear", "gladius"] or lessons not in [0, 8]
			or (OS.has_environment("KIT_LESSONS") and str(lessons) != OS.get_environment("KIT_LESSONS"))
			or (OS.has_environment("BOUTS") and OS.get_environment("BOUTS") != str(BOUT))
			or (OS.has_environment("RULES") and OS.get_environment("RULES") != "evolution")):
		push_error("Use bout 43, Evolution, KIT_MAIN=spear or gladius, KIT_LESSONS=0 or 8.")
		get_tree().quit(2)
		return
	if not _purchase():
		push_error("Could not purchase the complete campaign kit.")
		get_tree().quit(2)
		return
	print("CAMPAIGN_KIT ", JSON.stringify({"bill": bill, "receipts": receipts}))
	await super._ready()

func _pay(item: String, order: Dictionary, result: String) -> bool:
	var cost := int(order.get("cost", -1))
	if not order.has(result) or cost < 0 or cost > remaining:
		push_error("Purchase rejected for %s, balance %d, cost %d" % [item, remaining, cost])
		return false
	remaining -= cost
	receipts.append({"item": item, "paid": cost, "balance": remaining})
	return true

func _purchase() -> bool:
	# Conservative starting purse and ordinary base pay only. This is an
	# affordability check, not a claim about spending on the way here.
	for stage in range(1, BOUT):
		remaining += Body.bout_pay(stage)
	var budget := remaining
	arms = Arms.empty()
	for key in [blade, "scutum"]:
		var sale := Arms.buy(arms, key)
		if not _pay(key, sale, "arms"):
			return false
		arms = sale.arms
	for step in [["L", "temper"], ["R", "whetstone"], ["R", "whetstone"]]:
		var upgrade := Arms.upgrade(arms, step[0], step[1])
		if not _pay("%s.%s" % step, upgrade, "arms"):
			return false
		arms = upgrade.arms
	for key in equipment:
		var order := Armory.buy(armor, key)
		if not _pay(key, order, "worn") or order.refund != 0:
			return false
		armor = order.worn
	var gear_cost := budget - remaining
	for session in lessons:
		for id in Training.ORDER:
			var lesson := Training.buy(training, id, BOUT, remaining)
			if not _pay(id, lesson, "stats"):
				return false
			training = lesson.stats
	bill = {"opening": START, "ordinary_pay_1_42": budget - START,
		"gear": gear_cost, "training": budget - remaining - gear_cost,
		"spent": budget - remaining, "left": remaining, "main": blade, "off": "scutum",
		"armor": armor, "lessons_per_ability": lessons, "points": training}
	return armor == equipment and Armory.sanitize(armor) == equipment

func _prepare_kit(opts: Dictionary, m: Match) -> void:
	var loadout := Arms.loadout(arms.duplicate(true))
	opts.loadout = {"main": loadout.main, "off": loadout.off, "armor": armor.duplicate()}
	opts.worn = loadout.worn
	opts.mods = Training.mods_for("campaign", false, training)
	observed = {}
	get_tree().physics_frame.connect(_verify.bind(m), CONNECT_ONE_SHOT)

func _verify(m: Match) -> void:
	var hero: Fighter = m.me.f
	var expected := Training.mods_for("campaign", false, training)
	var valid := m.players_count == 1 and m.stage == BOUT and m.evolution_bout == BOUT and m.evolution
	var kg := 0.0
	for piece in armor:
		kg += Armory.kg(piece)
	valid = valid and is_equal_approx(hero.armor_weight(), kg)
	for side in ["R", "L"]:
		var design: Dictionary = arms.main if side == "R" else arms.off
		var weapon: Weapon = hero.weapons[side]
		valid = valid and is_instance_valid(weapon) and weapon.design.voxels == design.voxels
		valid = valid and is_equal_approx(weapon.design.sharpness, design.sharpness)
	for key in Training.VIRTUS_MODS:
		var factor := Match.PLAYER_BLEED if key == "bleed" else 1.0
		valid = valid and is_equal_approx(hero.mods.get(key, 1.0), expected.get(key, 1.0) * factor)
	if not valid:
		push_error("Equipped fighter does not match paid kit.")
		get_tree().quit(2)
		return
	observed = {"armor_kg": hero.armor_weight(), "reach_m": hero.weapons.R.reach,
		"sharpness": hero.weapons.R.design.sharpness, "two_handed": hero.two_handed}

func _play(id: int, pilot: String, sd: int, seconds: int, rule: String) -> Dictionary:
	var row := await super._play(id, pilot, sd, seconds, rule)
	row.kit = bill.merged(observed)
	return row
