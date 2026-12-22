extends RefCounted
## VA_JOURNEY_HUNTER=1, a separate ranged pilot for campaign_journey.
## The journey performs clinic/repairs first. Gear comes from Quick start,
## the armourer and the market. All shots are ordinary button holds/releases.

const Coach := preload("res://tools/campaign_coach.gd")
const Supplies := preload("res://tools/campaign_supplies.gd")
const LESSONS := ["ictus", "vis", "spiritus", "corium", "firmitas", "sanguis"]

static func _weapon(j) -> bool:
	var a: Dictionary = Arms.fit_hands(j.menu.arms(), j.menu.body()).arms
	j.menu.set_arms(a)
	var hands := Arms.hands_of(j.menu.body())
	if hands.R and hands.L:
		if Arms.family(a.main) == "bow" and a.off == null:
			# Optional follow-up for a pilot who could only pay for a plain
			# bow on switching. Do not sell first or borrow the care reserve.
			if j.refit_from > 0 and j.serial >= j.refit_from and not j.plain_bow and Arms.arrow_effect(a.main).is_empty():
				var improved := ForgeLib.build_from_ware("bow", ["poisonArrows"])
				var swap := Arms.buy_design(a, improved, "", -1, "R", hands)
				if swap.has("arms") and j.menu.coins() >= swap.cost + 50 and j.buy("forge", "bow.refit", swap.cost):
					j.menu.set_arms(swap.arms)
			return true
		# Price both legal orders with the same trade-ins before releasing
		# the shield. An adaptive seat follows the same rule as a hunter.
		var sale := Arms.sell(a, "L") if a.off != null else {"arms":a, "cost":0}
		if not sale.has("arms"):
			return false
		var choices := [false] if j.plain_bow else [true, false]
		for poison in choices:
			var bow := ForgeLib.build_from_ware("bow", ["poisonArrows"] if poison else [])
			var order := Arms.buy_design(sale.arms, bow, "", -1, "R", hands)
			if not order.has("arms"):
				return false
			if order.cost + sale.cost > j.menu.coins() and (poison or a.off != null):
				continue
			if a.off != null:
				if not j.buy("weapon", "sale", sale.cost):
					return false
				j.menu.set_arms(sale.arms)
			if j.buy("forge", "bow.poisonArrows" if poison else "bow", order.cost):
				if not poison and not j.plain_bow:
					j.purchases.back().fallback = "poisonArrows"
				j.menu.set_arms(order.arms)
				return true
	elif hands.R or hands.L:
		# If the doctor cannot restore two working hands, trade the now
		# unusable bow in for a one-handed melee weapon in the sound hand.
		var held = a.main if hands.R else a.off
		if held == null or Arms.is_stick(held) or Arms.family(held) in ["bow", "shield"]:
			for key in ["gladius", "dagger"]:
				var trade := Arms.buy(a, key, "", "R" if hands.R else "L", hands)
				if trade.has("arms") and j.buy("weapon", key, trade.cost):
					j.menu.set_arms(trade.arms)
					break
	return false

static func _stock(j, id: String, count: int, reserve := 0) -> void:
	var market := Throwables.ARROWS.has(id)
	var price := int(Data.shop.throwables[id].price)
	if market:
		if not Market.is_open(id, Market.opened(j.party, j.stage, 1)):
			return
		price = Market.price(id, price, j.stage)
	var category := "market" if market else "supply"
	while j.menu.kit().get(id, 0) < count and Throwables.bag_has_room(j.menu.kit(), id):
		var before := int(j.menu.coins())
		if before < reserve + price:
			break
		var order: Dictionary = j.menu.buy_supplies(id, price, 1, category)
		j.purchases.append({"category":category, "item":id, "price":price,
			"paid":order.got == 1, "before":before, "after":j.menu.coins()})
		if order.got != 1:
			break

static func equip(j) -> void:
	if Save.arena() or Save.result_pending():
		return
	var bow := _weapon(j)
	_stock(j, "bandage", 1)
	# Keep mobile. Upgrade each slot once, without selling and rebuying
	# lighter pieces on subsequent visits. Save up if the next piece is dear.
	var wanted := ["leatherJerkin" if j.stage < 10 else "scaleMail", "vambraces",
		"helmet" if j.stage < 8 else "murmilloHelm", "greaves"]
	if j.stage >= 12:
		wanted.append("cuisses")
	var reserve := 0
	for id in wanted:
		var worn: Array = j.menu.worn_armor()
		if worn.has(id) or (j.archers > 0 and worn.any(func(piece): return Armory.clashes(piece, id))):
			continue
		var order := Armory.buy(worn, id)
		if not order.has("worn"):
			continue
		if not j.buy("armour", id, order.cost):
			reserve = order.cost
			break
		j.menu.set_worn_armor(order.worn)
	_stock(j, "bread", 1)
	if bow and j.stage >= 2:
		var active: bool = j.space_from > 0 and j.serial >= j.space_from
		_stock(j, "frostArrow", 3 if active else 1, 0 if GateChoice.boss_bout(j.stage) else reserve)
	if bow and j.volley_from > 0 and j.serial >= j.volley_from:
		_stock(j, "blastArrow", 5, 80)
	if j.stage >= 8:
		_stock(j, "bandage", 2, reserve)
	if bow and j.stage >= 12:
		_stock(j, "bodkinArrow", 1, reserve)
	# Keep medical cash once ordinary purses can support it.
	reserve = maxi(reserve, 50 if j.stage >= 8 else 15)
	while j.menu.coins() >= reserve + 40:
		var stats: Dictionary = j.menu.training_stats()
		var choices := LESSONS.duplicate()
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
	Coach.choose(j.menu, j.run_id)

## Select a single number key at a time. Inventory order changes after use.
static func _hotkey(e: Dictionary, t: float, foe, bow: bool) -> int:
	if t < e.get("hunter_next_key", 0.20):
		return -1
	e.hunter_next_key = t + 0.20
	var bar := Throwables.hotbar_of(e.get("inventory", {}))
	var id := ""
	if "bandage" in bar and Supplies._needs_bandage(e.f):
		id = "bandage"
	elif "bread" in bar and e.f.blood <= 60.0:
		id = "bread"
	elif bow and foe != null and e.f.arrow_pick == "":
		if _kite(e, foe):
			return -1  # Keep the built-in arrow against a closing human.
		if e.get("hunter_volley", false) and "blastArrow" in bar and _range_safe(e, foe):
			id = "blastArrow"
		elif "frostArrow" in bar and (e.get("hunter_space", false) or foe is Beast or foe.boss_phase > 0):
			id = "frostArrow"
		elif "bodkinArrow" in bar and foe.weapons.L != null and foe.weapons.L.is_shield:
			id = "bodkinArrow"
	if id == "":
		return -1
	e.hunter_next_key = t + 0.75
	return bar.find(id)

# Solo-only area shots. Check the distance again at release in case
# the chosen target has closed the gap during a draw.
static func _range_safe(e: Dictionary, foe: Fighter) -> bool:
	return e.f.torso.global_position.distance_squared_to(foe.torso.global_position) > 4.0 * 4.0

static func _step_clear(world: Dictionary, origin: Vector3, dir: Vector3) -> bool:
	var next := origin + dir * 2.0
	var half := ArenaMap.half_of(world.map)
	if ArenaMap.round_of(world.map):
		if Vector2(next.x, next.z).length() > Arena.RADIUS - 0.8:
			return false
	elif absf(next.x) > half.x - 0.8 or absf(next.z) > half.y - 0.8:
		return false
	return ArenaMap.line_clear(world.obstacles, origin, next) and world.hazards.danger_flee(next) == Vector3.ZERO

static func _kite(e: Dictionary, foe: Fighter) -> bool:
	return e.get("hunter_kite", false) and not (foe is Beast) and foe.boss_phase <= 0

## During nocking turn into the run. Sprint requires positive forward input.
## Pick a clear lane away from nearby visible enemies. Settle and reacquire
## the target before drawing, or before release for the running draw.
static func _run_clear(e: Dictionary, m: Match, world: Dictionary, origin: Vector3, inp: Dictionary, running_draw := false) -> bool:
	var remaining: float = e.get("hunter_ready", 0.0) - m.time
	if running_draw:
		# Aim for the last 0.55 s of the draw. The normal turn limit
		# applies even on the first frame of reacquisition.
		remaining = 1.29 - float(e.get("hunter_hold", 0.0))
	if remaining <= 0.24 or e.f.stamina < 30.0 or e.f.net_timer > 0.0:
		return false
	if not e.has("hunter_lane") or not _step_clear(world, origin, e.hunter_lane):
		var away := Vector3.ZERO
		for other in m.entities:
			if other.team == e.team or not is_instance_valid(other.f) or not other.f.alive:
				continue
			var pos: Vector3 = other.f.torso.global_position
			var delta := origin - pos
			delta.y = 0.0
			if delta.length_squared() < 81.0 and ArenaMap.line_clear(world.obstacles, origin, pos):
				away += delta / maxf(0.5, delta.length_squared())
		if away.length_squared() < 0.001:
			return false
		var side: float = e.get("hunter_side", 1.0 if e.id % 2 else -1.0)
		e.erase("hunter_lane")
		for angle in [0.7, -0.7, 1.35, -1.35, 0.0]:
			var step := away.normalized().rotated(Vector3.UP, side * float(angle))
			if _step_clear(world, origin, step):
				e.hunter_lane = step
				break
	if not e.has("hunter_lane"):
		return false
	var lane: Vector3 = e.hunter_lane
	var facing := Match.ease_yaw(e.f.yaw, atan2(lane.x, lane.z), Match.TICK)
	var local := lane.rotated(Vector3.UP, -facing)
	inp.look.yaw = facing
	inp.mx = local.x
	inp.mz = local.z
	inp.sprint = local.z > 0.3
	return true

static func _move(e: Dictionary, m: Match, foe: Fighter, inp: Dictionary, range_m: float) -> void:
	var origin: Vector3 = e.f.torso.global_position
	var world := m._world_of(e)
	var step := m.hazards.danger_flee(origin)
	var yaw: float = inp.look.yaw
	var sprint := step != Vector3.ZERO
	var running := _kite(e, foe)
	if not sprint and (running or e.get("hunter_space", false)) and range_m < 9.0 and _run_clear(e, m, world, origin, inp, running):
		return
	if not sprint:
		var toward := Vector3(sin(yaw), 0.0, cos(yaw))
		var side := Vector3(toward.z, 0.0, -toward.x)
		if foe.boss_warn_t > 0.0 and foe.boss_warn_len - foe.boss_warn_t > 0.18:
			e.hunter_evade = m.time + 0.65  # cross the leap, even after the strip empties
		var dodge: bool = e.get("hunter_evade", 0.0) > m.time or (foe is Beast and range_m < 6.5)
		sprint = dodge or range_m < 4.0
		var dir: float = e.get("hunter_side", 1.0 if e.id % 2 else -1.0)
		var back := 0.30 if dodge else (0.9 if range_m < 6.0 else 0.0)
		if range_m > 14.0 and not dodge:
			back = -0.8
		# Briefly plant the feet when releasing with room to spare.
		if not sprint and range_m > (4.5 if running else 7.0) and e.get("hunter_hold", 0.0) > 1.35:
			return
		for factor in [dir, -dir]:
			var option := (side * float(factor) - toward * back).normalized()
			if _step_clear(world, origin, option):
				step = option
				e.hunter_side = factor
				break
		if step == Vector3.ZERO:
			var middle := Vector3(-origin.x, 0, -origin.z).normalized()
			if _step_clear(world, origin, middle):
				step = middle
	var local := step.rotated(Vector3.UP, -yaw)
	inp.mx = local.x
	inp.mz = local.z
	inp.sprint = sprint and e.f.stamina > 26.0

## Trace the crosshair on release, including intervening cover. Match.aim_point
## normally takes this ray from a rendered camera. Here it starts at eye level.
static func _sight(f: Fighter, inp: Dictionary) -> void:
	var look: Dictionary = inp.look
	var dir := Vector3(sin(look.yaw) * cos(look.pitch), sin(look.pitch), cos(look.yaw) * cos(look.pitch))
	var from := f.head.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir * 80.0)
	var mine: Array[RID] = []
	for p in f.parts:
		mine.append(p.get_rid())
	for w in f.weapons.values():
		if w:
			for body in w.bodies():
				mine.append(body.get_rid())
	ray.exclude = mine
	var hit := f.get_world_3d().direct_space_state.intersect_ray(ray)
	inp.aimFrom = from
	inp.aimAt = hit.get("position", from + dir * 40.0)

# Fixed lineup only. Delay the observed aim point, never movement, the
# release button or the ray origin. A new target starts with a fresh mark.
static func delayed_mark(e: Dictionary, point: Vector3) -> Vector3:
	var delay := int(e.get("hunter_mark_delay", 0))
	if delay <= 0:
		return point
	if not e.has("hunter_history"):
		e.hunter_history = []
	var history: Array = e.hunter_history
	history.append(point)
	if history.size() > delay:
		return history.pop_front()
	return history.front()

static func drive(e: Dictionary, m: Match, target, normal: Dictionary) -> Dictionary:
	var f: Fighter = e.f
	if m.mode != "campaign" or normal.get("revive", false) or not f.alive or f.dying > 0.0 or f.petrified:
		return normal
	var bow := Fighter.is_bow(f.weapons.R) and f.bow_hands_ok() and f.held_item == null
	var foe: Fighter = target.f if target != null and is_instance_valid(target.f) and target.f.alive else null
	var inp := {"main":{"x":0.30, "y":0.45}, "power":false} if bow else normal.duplicate()
	var slot := _hotkey(e, m.time, foe, bow)
	if slot >= 0:
		inp.useItem = slot
	if foe == null:
		e.erase("hunter_history")
		if bow:
			inp.look = {"yaw":f.yaw, "pitch":0.0}
		e.hunter_hold = 0.0
		return inp
	var at := foe.torso.global_position
	var range_m := f.torso.global_position.distance_to(at)
	if not bow:
		e.erase("hunter_history")
		var delta := at - f.torso.global_position
		inp.look = {"yaw":Match.ease_yaw(f.yaw, atan2(delta.x, delta.z), Match.TICK), "pitch":0.0}
		e.hunter_hold = 0.0
		return inp
	# Estimate lead from successive observations. Do not inspect navigation,
	# velocity, AI or intended targets. A new mark takes time to acquire.
	if e.get("hunter_foe") != target.id:
		e.hunter_foe = target.id
		e.erase("hunter_history")
		e.erase("hunter_head_offset")
		e.hunter_mark = at
		e.hunter_seen = m.time
		e.hunter_lead = Vector3.ZERO
	if m.time - e.hunter_seen >= 0.12:
		var movement: Vector3 = at - e.hunter_mark
		e.hunter_lead = (movement * minf(2.5, range_m / 7.0)).limit_length(1.5)
		e.hunter_mark = at
		e.hunter_seen = m.time
		e.erase("hunter_head_offset")
	var point: Vector3 = e.hunter_mark + e.hunter_lead
	# Only the optional fixed-lineup study samples the head together with
	# the torso. Keep the continuous reference pilot's live correction.
	var has_head: bool = is_instance_valid(foe.head) and not foe.head.severed
	if e.get("hunter_sample_head", false) and not e.has("hunter_head_offset"):
		e.hunter_head_offset = foe.head.global_position - at if has_head else Vector3.ZERO
	if not _kite(e, foe) and has_head and (foe.boss_phase > 0 or range_m < 9.0 or e.get("hunter_volley", false)):
		var offset: Vector3 = e.hunter_head_offset if e.get("hunter_sample_head", false) else foe.head.global_position - at
		point += offset * (0.95 if foe is Beast or e.get("hunter_volley", false) else 0.78)
	var to := delayed_mark(e, point) - f.head.global_position
	var yaw := Match.ease_yaw(f.yaw, atan2(to.x, to.z), Match.TICK)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	inp.look = {"yaw":yaw, "pitch":pitch}
	if f.state == "stand":
		_move(e, m, foe, inp, range_m)
	var hold: float = e.get("hunter_hold", 0.0)
	if m.time < e.get("hunter_ready", 0.20) or f.state == "rising" or is_instance_valid(f.grabbed_by):
		e.hunter_hold = 0.0
		return inp
	if hold == 0.0 and not ArenaMap.line_clear(m._world_of(e).obstacles, f.torso.global_position, at):
		return inp
	var draw := (0.94 if range_m < 3.0 else (1.28 if range_m < 6.0 else 1.6)) * (1.0 + 0.6 * clampf(1.0 - f.stamina / 100.0, 0.0, 1.0))
	if _kite(e, foe):
		draw = maxf(1.6, draw)
	if hold < draw:
		inp.power = true
		e.hunter_hold = hold + Match.TICK
	else:
		if f.arrow_pick == "blastArrow" and e.get("hunter_volley", false) and not _range_safe(e, foe):
			var cancel := Throwables.hotbar_of(e.get("inventory", {})).find("blastArrow")
			if cancel >= 0:
				inp.useItem = cancel
				inp.power = true
				return inp
		# Apply a small sight drift on top of the weapon's normal scatter.
		inp.look.yaw = Match.ease_yaw(f.yaw, atan2(to.x, to.z) + 0.013 * sin(1.3 * m.time), Match.TICK)
		inp.look.pitch += 0.013 * cos(1.8 * m.time)
		_sight(f, inp)
		e.hunter_hold = 0.0
		e.erase("hunter_lane")
		e.hunter_ready = m.time + 0.85
	return inp
