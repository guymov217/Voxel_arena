extends "res://tools/campaign_journey.gd"
## A controlled late-game encounter, never a progression or affordability sample.
## Run the same list on both builds. No prior wounds, earned skills or settlement.
const RANGED = preload("res://tools/campaign_hunter.gd")
const ARMOUR := ["murmilloHelm", "steelLorica", "manica", "manicaL", "cuisses", "steelGreaves"]
var arrivals := []
var sample_head := false
var mark_delay_ticks := 0

func _ready() -> void:
	# Measure sensitivity to an older aim point, not network or human skill.
	# No effect on the live game or continuous campaign.
	var delay := OS.get_environment("VA_LINEUP_MARK_TICKS")
	if not delay.is_empty():
		if not delay.is_valid_int() or int(delay) < 0 or int(delay) > HZ:
			push_error("VA_LINEUP_MARK_TICKS must be between 0 and 120")
			get_tree().quit(2)
			return
		mark_delay_ticks = int(delay)
	sample_head = OS.get_environment("VA_LINEUP_SAMPLE_HEAD") == "1"
	if OS.has_environment("VA_REPLAY_BOUT") or OS.has_environment("VA_CAPTURE_BOUT"):
		push_error("Lineups do not support snapshot capture or replay")
		get_tree().quit(2)
		return
	await super._ready()

func gate() -> Dictionary:
	var card := super.gate()
	if stage == 64:
		card.arena = "dragon_lair"
	return card

func play(spec: Dictionary) -> Dictionary:
	var count := int(spec.get("players", 0))
	var bows := int(spec.get("bows", 0))
	var bout := int(spec.get("fixed", 0))
	if continuous or hunter or not coach or not supplies or count not in range(1, 5) \
			or bows < 0 or bows > count or (bout != 24 and bout not in range(33, 65)) \
			or int(spec.get("seed", 0)) < 1 or int(spec.get("seconds", 240)) < 1:
		push_error("Use BUILD + SUPPLIES with a fixed bout 24 or 33–64, positive seed and 0–players bows.")
		return {"id":spec.get("id", ""), "reason":"error"}
	archers = bows
	alternate = RANGED
	arrivals.clear()
	var config := {"id":"fixed-%d-%d-%d-%d" % [bout, count, bows, int(spec.seed)],
		"fixed":bout, "players":count, "seed":int(spec.seed), "budget":1, "seconds":int(spec.get("seconds", 240)),
		"policy":0, "route":"ladder", "opening":150}
	return await super.play(config)

func visit(i: int, _card: Dictionary, _checkpoint_bout := false) -> Dictionary:
	activate(i)
	var arms := Arms.empty()
	var kit := {"bandage":1, "bread":1}
	if _hunter_for(i):
		var bow := ForgeLib.build_from_ware("bow", ["poisonArrows"])
		arms = Arms.buy_design(arms, bow, "", -1, "R").arms
		kit = {"bandage":2, "bread":1, "frostArrow":1, "bodkinArrow":1}
	else:
		arms = Arms.buy(arms, "spear" if i % 2 == 0 else "gladius").arms
		arms = Arms.buy(arms, "scutum").arms
		for step in [["L", "temper"], ["R", "whetstone"], ["R", "whetstone"]]:
			arms = Arms.upgrade(arms, step[0], step[1]).arms
	var held := Arms.loadout(arms)
	# Approximate the lessons at first entry to 46 and 58 on the reference route.
	var stats := {"corium":33,"firmitas":33,"ictus":30,"sanguis":33,"spiritus":33,"vis":30}
	if stage >= 57:
		stats = {"corium":45,"firmitas":45,"ictus":30,"sanguis":42,"spiritus":36,"vis":30}
	for key in stats:
		stats[key] = mini(stats[key], Training.cap(key, stage))
	var loadout := {"main":held.main, "off":held.off, "armor":ARMOUR.duplicate(), "armor_wear":{}}
	var person := {"id":i+1, "name":"Pilot%d" % (i+1), "loadout":loadout, "worn":held.worn,
		"body":menu.body(), "kit":kit, "mods":Training.mods_for("campaign", false, stats)}
	print("LINEUP_SEAT ", JSON.stringify({"id":trial, "seat":i+1, "main":_name_of(held.main),
		"fingerprint":JSON.stringify(person).sha256_text()}))
	return person

func _drive(e: Dictionary, m: Match) -> Dictionary:
	e.hunter_sample_head = sample_head
	e.hunter_mark_delay = mark_delay_ticks
	while arrivals.size() < m.pace.entered:
		arrivals.append(snappedf(m.time, 0.01))
	return super._drive(e, m)

func fight(card: Dictionary, limit: int, spec: Dictionary) -> Dictionary:
	var row := await super.fight(card, limit, spec)
	row.arrivals = arrivals.duplicate()
	row.bows = archers
	row.sample_head = sample_head
	row.mark_delay_ticks = mark_delay_ticks
	row.limit_s = limit
	return row
