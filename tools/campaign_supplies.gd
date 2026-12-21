extends RefCounted
## Optional VA_JOURNEY_SUPPLIES=1 pilot. Invoke shop(menu, stage, party, card,
## purchases) on the currently active profile after medical care and equipment.
## Invoke drive(entity, match, nearest_enemy, normal_input) on the human input
## hook. Only the real shop and the real input handlers move coins or items.

const POT := "thunderPot"
const WIND_SECONDS := 1.1  # PlayerInput: time holding F to reach full charge.
const FIRE_AT := 0.85
const SAFE := 5.0  # includes some room for target movement during the throw

static func shop(menu, stage: int, party: bool, card: Dictionary, purchases: Array) -> void:
	if Save.arena() or stage < 1 or stage > Ladder.BOUTS.size() or Save.result_pending():
		return
	var dangerous: bool = card.get("kind") in ["boss", "crowd"] or GateChoice.boss_bout(stage)
	var list := [POT, "bandage", "bread"] if dangerous else ["bandage", "bread"]
	var table: Dictionary = Data.shop.get("throwables", {})
	var opened := Market.opened(party, stage, 1)
	for id in list:
		var bag: Dictionary = menu.kit()
		# Replenish only a spent item. Keep the bag from a previous visit.
		if not table.has(id) or int(bag.get(id, 0)) > 0 or not Throwables.bag_has_room(bag, id):
			continue
		var price := int(table[id].price)
		var category := "supply"
		if id == POT:
			if Market.tab_of(id) == "" or not Market.is_open(id, opened) or not Arms.hands_of(menu.body()).values().has(true):
				continue
			category = "market"
			price = Market.price(id, price, stage)
		elif menu.kit_use(id) != "self":
			continue
		var before := int(menu.coins())
		if price <= 0 or price > before:
			continue
		var order: Dictionary = menu.buy_supplies(id, price, 1, category)
		purchases.append({"category":category, "item":id, "price":price,
			"paid":order.got == 1, "before":before, "after":menu.coins()})

static func _needs_bandage(f: Fighter) -> bool:
	if f.torso.hp <= 75.0:
		return true
	var flow := 0.0
	for part in f.parts:
		flow += part.bleed + part.artery
		if flow >= 0.8 or (flow > 0.1 and f.blood < 75.0):
			return true
	return false

static func _safe(e: Dictionary, m: Match, target, preparing: bool) -> bool:
	if not target or target.team == e.team or not is_instance_valid(target.f) or not target.f.alive:
		return false
	var origin: Vector3 = e.f.torso.global_position
	var aim: Vector3 = target.f.torso.global_position
	var range_m := Vector2(aim.x - origin.x, aim.z - origin.z).length()
	if range_m < (7.0 if preparing else SAFE) or range_m > 16.0:
		return false
	for ally in m.entities:
		if ally.id == e.id or ally.team != e.team or not is_instance_valid(ally.f) or not ally.f.alive:
			continue
		var pos: Vector3 = ally.f.torso.global_position
		if pos.distance_to(aim) <= SAFE or pos.distance_to(Geometry3D.get_closest_point_to_segment(pos, origin, aim)) < 0.85:
			return false
	return true

static func drive(e: Dictionary, m: Match, target, normal: Dictionary) -> Dictionary:
	if e.kind not in ["local", "remote"] or not is_instance_valid(e.f):
		return normal
	var f: Fighter = e.f
	var inp := normal.duplicate()
	# A failed hotkey is not permission to throw the equipped sword. Do not
	# carry any prior bot release or number key into a supply decision.
	for key in ["throw", "throwPower", "throwOther", "charging", "useItem"]:
		inp.erase(key)
	if inp.get("revive", false) or not f.alive or f.dying > 0.0 or f.state != "stand" or f.holding != null or is_instance_valid(f.grabbed_by) or f._beast_has_me():
		e.erase("supply_wind")
		return inp
	if e.has("throw_q") or f.throw_anim != null or m.time < float(e.get("supply_next", 0.25)):
		return inp
	var bar := Throwables.hotbar_of(e.get("inventory", {}))
	var slot := bar.find(POT)
	if f.held_item != null:
		if f.held_item.get("id") != POT or slot < 0:
			e.erase("supply_wind")
			return inp
		if not f.hand_works(f.held_item.side) or not _safe(e, m, target, false):
			# Same number puts an unthrown pot away, without consuming it.
			e.erase("supply_wind")
			e.supply_next = m.time + 0.6
			inp.useItem = slot
			return inp
		var at: Vector3 = target.f.torso.global_position
		var delta := at - f.head.global_position
		var orders := {"aimAt":at, "look":{"yaw":atan2(delta.x, delta.z),
			"pitch":atan2(delta.y, Vector2(delta.x, delta.z).length())}}
		var wind := float(e.get("supply_wind", 0.0))
		if wind < FIRE_AT:
			e.supply_wind = minf(1.0, wind + Match.TICK / WIND_SECONDS)
			orders.charging = e.supply_wind
		else:
			orders.throw = true
			orders.throwPower = wind
			e.erase("supply_wind")
			e.supply_next = m.time + 1.4
		return orders
	e.erase("supply_wind")
	var heal := -1
	if bar.has("bandage") and _needs_bandage(f):
		heal = bar.find("bandage")
	elif bar.has("bread") and f.blood <= 61.0:
		heal = bar.find("bread")
	if heal >= 0:
		e.supply_next = m.time + 0.8
		inp.useItem = heal
	elif slot >= 0 and f.item_hand() != "" and _safe(e, m, target, true):
		# Select first. Only a later frame with the pot actually in hand may wind up.
		e.supply_next = m.time + 0.1
		return {"useItem":slot}
	return inp
