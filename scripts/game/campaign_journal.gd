extends RefCounted
## Local, opt-in campaign research. One file per installation, one anonymous
## participant per saved character. No display names, addresses, designs or
## packet payloads. No random draws, so recording doesn't change combat seeds.
const Trials := preload("res://scripts/game/campaign_trials.gd")
const Story := preload("res://scripts/game/campaign_story.gd")
const PATH := "user://campaign_ledger.jsonl"

var path := PATH
var _session := "%d-%d" % [int(Time.get_unix_time_from_system() * 1000000), Time.get_ticks_usec()]
var _seq := 0
var _trials := []
var _pending: Array[Dictionary] = []
var _failed := false
var role := "local"
var party_size := 1
var visit := 0
var at := Vector2i.ZERO

static func profile_path(original: String) -> String:
	return original.trim_suffix(".json") + "_ledger.json"

func _init(target := PATH) -> void:
	path = target
	for key in Trials.FEATURES:
		if Trials.enabled(key):
			_trials.append(key)

func isolate_session(tag: String) -> void:
	# Test or pilot runs must never append to a human study.
	path = "user://campaign_%s_%s_ledger.jsonl" % [tag, _session]

func _event(profile: Node, event: String, details := {}) -> Dictionary:
	var party: bool = profile.coop()
	var prefix := "coop_" if party else ""
	var run: int = profile.box_run if party else profile.evolution_run(false)
	if run == 0:
		run = int(profile.get_value("run_seed", 0))
	var stage := int(profile.get_value(prefix + "stage", 1))
	var lap := int(profile.get_value(prefix + "lap", 1))
	if party and role == "guest":
		stage = at.x
		lap = at.y
	_seq += 1
	var row := {"event": event, "schema": 1, "trials": _trials, "time_ms": Time.get_ticks_msec(),
		"evolution": profile.evolution_active(party), "revision": profile.evolution_revision(party), "receipt": "%s-%d" % [_session, _seq], "run": run, "visit": visit,
		"party": party, "party_size": party_size if party else 1, "role": role if party else "local",
		"lap": int(details.get("lap", lap)), "stage": int(details.get("stage", stage)),
		"bout": int(details.get("bout", 0)), "attempt": int(profile.get_value(prefix + "attempt", 0))}
	# The host's serial is carried in the last component of the result ID.
	var id := str(details.get("result_id", details.get("id", ""))).split("/")
	if id.size() == 6 and id[5].is_valid_int():
		row.attempt = int(id[5])
	_pending.append(row)
	return row

## Stage pay, round, bonuses and missions are facts. The post-bout report's
## estimated balance includes care the player might decline, so never use it.
func cash(profile: Node, after: int, category: String, item: String, trade_in: int, result: Dictionary) -> void:
	var before := int(profile.get_value("coins", 60))
	var delta := after - before
	var row := _event(profile, "cash", result)
	row.category = category
	row.item = "custom" if item.begins_with("custom_") else item
	row.before = before
	row.after = after
	row.delta = delta
	var adjustment := category in ["restore", "reset", "adjustment"]
	var earnings := category in ["purse", "purse_late", "missions"]
	row.restore = delta if adjustment else 0
	row.income = maxi(0, delta) if earnings else 0
	row.credit = 0 if adjustment or earnings else maxi(trade_in, delta)
	row.charge = row.income + row.credit + row.restore - delta
	if category in ["purse", "purse_late"] and result.get("report") is Dictionary:
		var split = result.report.get("purse")
		if split is Dictionary:
			var parts := {}
			for k in ["base", "rounds", "crowd", "fav", "ring"]:
				parts[k] = int(split.get(k, 0))
			# A guest may not have earned the centre bonus.
			if parts.base + parts.rounds + parts.crowd + parts.fav == delta:
				parts.ring = 0
			if parts.base + parts.rounds + parts.crowd + parts.fav + parts.ring == delta:
				row.parts = parts

## Record the actual saved stock separately from charges. A partially filled
## order, a used item and a restore can all change it by different amounts.
static func _stock(value) -> Dictionary:
	var items := {}
	if value is Dictionary:
		for key in Data.shop.get("throwables", {}):
			if value.has(key) and (value[key] is int or value[key] is float):
				items[key] = int(value[key])
	return items

func checkpoint(profile: Node, balance: int) -> void:
	var row := _event(profile, "checkpoint")
	row.balance = balance

func stock(profile: Node, value) -> void:
	var row := _event(profile, "inventory")
	row.stock = _stock(value)
	row.balance = int(profile.get_value("coins", 60))

func order(profile: Node, item: String, requested: int, received: int, reason: String) -> void:
	var row := _event(profile, "order")
	row.item = item
	row.requested = requested
	row.received = received
	row.reason = reason
	# A successful order shares its commit with the item's inventory row.
	if received == 0:
		flush(OK)

## Entry and departure snapshots, before shopping and after shopping. The game
## never receives a suggested purchase, an invented bill or a replacement item.
func boundary(profile: Node, event: String, details: Dictionary, current: Vector2i, size: int, kind: String) -> void:
	role = kind
	party_size = size
	at = current
	if event == "yard":
		visit += 1
	var row := _event(profile, event, details)
	row.balance = int(profile.get_value("coins", 60))
	row.stock = _stock(profile.get_value("kit", {}))
	row.crowd = details.get("crowd") == true
	row.ring = details.get("ring") == true
	row.arena = ArenaMap.clean_choice(details.get("arena"))
	var arm: Dictionary = Arms.sanitize(profile.get_value("arms", {}))
	row.weapon_voxels = []
	for side in ["R", "L"]:
		var design = arm.main if side == "R" else arm.off
		row.weapon_voxels.append(design.voxels.size() - arm.wear[side].size() if design else 0)
	row.rack = arm.rack.size()
	row.armour = []
	for id in Armory.sanitize(profile.get_value("armor_worn", [])):
		row.armour.append("custom" if str(id).begins_with("custom_") else id)
	row.training = Training.sanitize(profile.get_value("trainer", {}))
	var body := Body.sanitize(profile.get_value("body", {}))
	row.fractures = body.fractures.size()
	row.missing = body.missing.size()
	# Price quotes are only evidence of a possible cost. No synthetic charge.
	if row.stage > 0:
		var worn := Armory.sanitize(profile.get_value("armor_worn", []))
		var wear := Armory.clean_wear(profile.get_value("armor_wear", {}), worn)
		var q := Story.costs(row.balance, row.stage, body, arm, wear, worn)
		row.quote = {"care": q.treat, "repair": q.repair}
		if event in ["yard", "yard_gate"]:
			row.minimum = minimum_cost(body, arm, row.stage)
	flush(OK)

## Save calls this only after the profile write, once for a whole result batch.
## A failed commit must not leave receipts for earnings that were rolled back.
func flush(error: int) -> void:
	if _pending.is_empty():
		return
	var rows := _pending
	_pending = []
	if error != OK:
		rows = [{"event": "write_failed", "error": error, "receipt": rows[0].receipt, "run": rows[0].run}]
	if _failed:
		return
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		for row in rows:
			file.store_line(JSON.stringify(row))
		file.flush()
		_failed = file.get_error() != OK
		file.close()
	else:
		_failed = true
	if _failed:
		push_warning("Campaign journal unavailable. Recording stopped for this session.")

## A gait and a legal strike at the gate, not a recommendation to buy gear.
## A standing fighter can kick with two sound legs or strike with one usable
## arm (including a bare fist or fixed hook). A damaged weapon can be dropped.
## No price for selling, repairing, or replacing it can improve that free option.
## Values match VoxelPart._function_now, Fighter.apply_body and can_stand.
static func _mobility(b: Dictionary) -> String:
	var legs := 0.0
	var good_feet := 0
	var arm := false
	for side in ["L", "R"]:
		var leg := 1.0
		for limb in ["thigh", "shin"]:
			var key: String = limb + side
			var level := int(b.fractures.get(key, 0))
			if key in b.missing:
				leg = 0.0
			elif ("leg" + side) in b.stone:
				leg = minf(leg, Stone.FN)
			elif key in b.prosthetics:
				leg = minf(leg, Body.pro_fn(b.prosthetics[key], Body.pro_level(b, key)))
			elif level >= 2:
				leg = minf(leg, 0.04)
			else:
				# Old scar geometry can remove fewer cells than the original
				# wound. Use the worst case, never a false positive for fitness.
				var lost := float(b.scars.get(key, []).size()) / maxi(1, Body.voxel_count(key))
				leg = minf(leg, (1.0 - 0.6 * lost) * (0.75 if level == 1 else 1.0))
		legs += leg
		if leg >= 0.3:
			good_feet += 1
		var sound: bool = not b.stone.has("arm" + side)
		for limb in ["upperArm", "forearm"]:
			var key: String = limb + side
			if key in b.missing or int(b.fractures.get(key, 0)) >= 2:
				sound = false
		arm = arm or sound
	if b.fractures.has("pelvis"):
		legs *= 0.5
	if legs <= 0.6:
		# Verify that the damaged geometry cannot change a negative result.
		for key in b.scars:
			if key.begins_with("thigh") or key.begins_with("shin"):
				return "unknown"
		return "down"
	return "ready" if arm or good_feet == 2 else "unknown"

## Cost-ordered search of real, available treatments. Routes involving uncertain
## movement, or too many combinations to price at gate time, stay unmeasured.
static func minimum_cost(body: Dictionary, arms: Dictionary, stage: int) -> Dictionary:
	var unknown := {"cost": null, "reason": "unmeasured"}
	if stage < 1 or Arms.sanitize(arms).main.is_empty():
		return unknown
	var frontier := [{"body": Body.sanitize(body), "price": 0, "steps": []}]
	var seen := {}
	while not frontier.is_empty():
		var i := 0
		for j in range(1, frontier.size()):
			if frontier[j].price < frontier[i].price:
				i = j
		var node: Dictionary = frontier.pop_at(i)
		var b: Dictionary = node.body
		var key := JSON.stringify([b.missing, b.fractures, b.prosthetics, b.pro_up, b.stone, b.fresh, b.scars])
		if seen.has(key):
			continue
		seen[key] = true
		if seen.size() > 48:
			return unknown
		match _mobility(b):
			"ready":
				return {"cost": node.price, "reason": "ready" if node.price == 0 else "care", "steps": node.steps}
			"unknown":
				return unknown
		for offer in Body.offers(b, stage):
			var id: String = offer.id
			if id.begins_with("glassEye:") or id.begins_with("hook:") or id.begins_with("blade:"):
				continue
			frontier.append({"body": Body.apply(b, id), "price": node.price + int(offer.price), "steps": node.steps + [id]})
		for part in b.prosthetics:
			if b.prosthetics[part] == "peg":
				var upgrade := Body.upgrade_prosthetic(b, part)
				if not upgrade.has("error"):
					frontier.append({"body": upgrade.body, "price": node.price + upgrade.cost, "steps": node.steps + ["upgrade:" + part]})
	return {"cost": null, "reason": "blocked"}
