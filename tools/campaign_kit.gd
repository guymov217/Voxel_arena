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
var archers := -1 # Omitted: ordinary paid-kit probe without ablation or telemetry.
var trial := {}
var reserve_key := "second_melee"
var reserve_delay := -1 # Seconds before melee entry, 0 for the simultaneous control.
var deferred := {}
var keep_spear_range := false
var spacing := {}
var spear_aim := false
var held_point = null
var thigh_aim := false
var spear_trace := false
var output := {}

func _list(key: String, fallback: String) -> Array:
	if key == "BOUTS":
		return [str(BOUT)]
	if key == "RULES":
		return ["evolution"]
	return super._list(key, fallback)

func _ready() -> void:
	spear_aim = OS.get_environment("KIT_SPEAR_AIM") == "1"
	thigh_aim = OS.get_environment("KIT_SPEAR_LEGS") == "1"
	spear_trace = thigh_aim or OS.get_environment("KIT_SPEAR_TRACE") == "1"
	if (thigh_aim and not spear_aim) or OS.get_environment("KIT_SPEAR_LEGS") not in ["", "0", "1"] or OS.get_environment("KIT_SPEAR_TRACE") not in ["", "0", "1"]:
		push_error("Use KIT_SPEAR_TRACE=0/1 or KIT_SPEAR_LEGS=0/1. Leg aim requires KIT_SPEAR_AIM=1.")
		get_tree().quit(2)
		return
	keep_spear_range = OS.get_environment("KIT_SPEAR_RANGE") == "1"
	if OS.has_environment("KIT_ARCHERS"):
		var selected := OS.get_environment("KIT_ARCHERS")
		if selected not in ["0", "1", "2"]:
			push_error("KIT_ARCHERS must be 0, 1 or 2")
			get_tree().quit(2)
			return
		archers = int(selected)
	if OS.has_environment("KIT_SECOND_MELEE"):
		var delay := OS.get_environment("KIT_SECOND_MELEE")
		if delay not in ["0", "5", "6", "7"]:
			push_error("KIT_SECOND_MELEE must be 0, 5, 6 or 7")
			get_tree().quit(2)
			return
		reserve_delay = int(delay)
		if archers < 0:
			archers = 2
	if OS.has_environment("KIT_FIRST_MELEE"):
		var delay := OS.get_environment("KIT_FIRST_MELEE")
		if delay not in ["0", "6"] or (delay == "6" and reserve_delay > 0):
			push_error("KIT_FIRST_MELEE must be 0 or 6. Defer only one gladiator.")
			get_tree().quit(2)
			return
		if reserve_delay <= 0:
			reserve_key = "first_melee"
			reserve_delay = int(delay)
		if archers < 0:
			archers = 2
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
	if (blade not in ["spear", "gladius"] or lessons not in [0, 8] or ((keep_spear_range or spear_aim or spear_trace) and blade != "spear")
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
	if archers >= 0:
		trial = {}
		# Match emits the campaign banner after drawing both waves, before the
		# base probe records the initial queue length for its arrival clock.
		m.banner.connect(_select_wave.bind(m), CONNECT_ONE_SHOT)
	get_tree().physics_frame.connect(_verify.bind(m), CONNECT_ONE_SHOT)

func _select_wave(_title: String, _sub: String, m: Match) -> void:
	var opening := m.enemies()
	if m.time != 0.0 or opening.size() != 2 or m.late_specs.size() != 2 or m.late_wave.size() != 2:
		return
	var roster := []
	for e in opening:
		if e.spec.get("tactical_kind") != "murmillo":
			return
		roster.append(_gear(e.spec))
	for spec in m.late_specs:
		if spec.get("tactical_kind") != "sagittarius" or not spec.loadout.main.has("shoots"):
			return
		roster.append(_gear(spec))
	trial = {"archers": archers, "drawn": roster, "rng_state": str(m.rng.state),
			"contacts_by_id": {}, "first_in_s": -1.0, "first_out_s": -1.0,
			"opening": {"seconds": 0.0, "taken": 0, "dealt": 0, "both_near_ticks": 0}}
	# Keep the first N pre-rolled slots and positions. Do not call enemy_spec
	# again, regenerate gear or advance the match RNG to compensate.
	if archers < 2:
		m.late_wave = m.late_wave.slice(0, archers)
		m.late_specs = m.late_specs.slice(0, archers)

	if reserve_delay >= 0:
		_queue_melee(m, opening)

# Both melee slots are rolled before any orders. For the reverse comparison
# also require the first fighter to use both hands and the other a shield.
func _queue_melee(m: Match, opening: Array) -> void:
	var first := reserve_key == "first_melee"
	var e: Dictionary = opening[0 if first else 1]
	if m.entities.back() != opening[1] or m.next_id != opening[1].id + 1 or not m._party_reserve.is_empty() \
			or m.pace.pattern != "staggered" or not is_equal_approx(m.late_at, 12.0):
		trial = {}
		return
	if first:
		var sword: Weapon = e.f.weapons.R
		var shield: Weapon = opening[1].f.weapons.L
		if not is_instance_valid(sword) or not sword.design.get("twoHanded", false) or not e.f.two_handed \
				or not is_instance_valid(shield) or not shield.is_shield:
			push_error("Expected the two-handed fighter first and the shield fighter second.")
			trial = {}
			return
	var spec: Dictionary = e.spec.duplicate(true)
	var bot_seed: int = e.bot.rng.seed
	deferred = {"kit": spec.loadout.duplicate(true), "mods": spec.mods.duplicate(true), "seed": bot_seed,
			"next_id": m.next_id, "slot": e.f.slot}
	trial[reserve_key] = {"id": e.id, "scheduled_s": reserve_delay, "entered_s": -1.0,
			"bot_seed": str(bot_seed), "verified": false, "wave_deadline_s": m.late_at}
	if reserve_delay == 0:
		return
	spec._training_seed = bot_seed
	spec.id = e.id
	spec.slot = e.f.slot
	m._remove_entity(e)
	m._party_reserve = {"spec": spec, "at": float(reserve_delay), "warned": false}

func _check_melee(m: Match, foes: Array) -> void:
	var check: Dictionary = trial[reserve_key]
	var e = m.entity_by_id(check.id)
	if e == null:
		return
	check.entered_s = snappedf(m.time, 0.001)
	check.on_time = absf(m.time - reserve_delay) <= 1.0 / HZ
	check.position = str(e.spec.pos)
	check.verified = (m._party_reserve.is_empty() and e.spec.tactical_kind == "murmillo"
			and e.spec.loadout == deferred.kit and e.spec.mods == deferred.mods and e.bot.rng.seed == deferred.seed
			and e.f.slot == deferred.slot and (reserve_key != "first_melee" or e.f.two_handed))
	if reserve_delay > 0:
		# Explicitly restoring a lower id still advances Match.next_id by one.
		# Restore the archer cursor only if no other fighter used the slot.
		if m.next_id != deferred.next_id + 1 or m.entity_by_id(deferred.next_id) != null:
			check.verified = false
		else:
			m.next_id = deferred.next_id
		foes.append(e)
	if not check.verified:
		push_error("Melee fighter or roster changed during the gate trial.")
		get_tree().quit(2)

static func _gear(spec: Dictionary) -> Dictionary:
	var kit: Dictionary = spec.loadout
	return {"name": spec.name, "role": spec.tactical_kind, "main": kit.main.get("name", ""),
			"off": kit.off.get("name", ""), "armor": kit.armor.duplicate(), "position": str(spec.pos),
			"kit_hash": JSON.stringify(kit).hash()}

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
	_sample_range(m, hero)
	if spear_trace:
		output = {"thigh_aim": thigh_aim, "marks": {}, "redirected": 0, "spear": {}, "other": {},
			"by_part": {}, "by_target": {}}
		m.combat.hit.connect(_outgoing.bind(m, hero.weapons.R.get_instance_id()))
	if spear_aim:
		held_point = null
		m.me.drive = _crosshair_input.bind(m)

	if archers >= 0:
		if trial.is_empty() or m.late_specs.size() != archers or m.late_wave.size() != archers:
			push_error("Unexpected bout 43 roster or timing. No matched trial possible.")
			get_tree().quit(2)
			return
		m.combat.hit.connect(_contact.bind(m))
		_sample_opening(m)

# Repeat the normal local bot update. The human input path supplies aimAt
# on a thrust. This probe takes the bot's chosen mark once at the beginning
# of a press and holds it in world space. Never steer a committed thrust.
func _crosshair_input(e: Dictionary, m: Match) -> Dictionary:
	var f: Fighter = e.f
	var target = m.nearest_enemy(e)
	if target != null:
		var delta: Vector3 = target.f.torso.global_position - f.torso.global_position
		f.yaw = atan2(delta.x, delta.z)
	var bot: Bot = e.bot
	var inp := bot.update(1.0 / HZ, target.f if target else null, m._world_of(e))
	if float(inp.get("thrust", 0.0)) <= 0.5 or Bot.style_of(f.weapons.R) != "spear":
		held_point = null
	elif held_point == null and target != null and bot.stab_at != "":
		held_point = Bot.stab_mark(target.f, bot.stab_at)
		if spear_trace:
			output.marks[bot.stab_at] = int(output.marks.get(bot.stab_at, 0)) + 1
		# The normal low mark is the midline between the legs. Sample a single
		# exposed target at press time, retaining the old mark if neither is usable.
		if thigh_aim and bot.stab_at == "legs" and target.f.state == "stand":
			var origin: Vector3 = f.weapons.R.grip_world()
			var nearest := INF
			for key in ["thighL", "thighR"]:
				var part: VoxelPart = target.f.by_name.get(key)
				if not is_instance_valid(part) or part.severed or part.missing or part.hanging or part.hp <= 0.0:
					continue
				var dist := origin.distance_squared_to(part.global_position)
				if dist < nearest:
					nearest = dist
					held_point = part.global_position
			if nearest < INF:
				output.redirected += 1
		spacing.aim_presses += 1
	if held_point != null:
		inp.aimAt = held_point
	return inp

# Combat emits the original impact type even when a plate turns a point
# into a bruise. Keep those reports distinct from damaging, unblocked points.
static func _count_impact(stats: Dictionary, h: Dictionary, shield: bool) -> void:
	var res: Dictionary = h.res
	var damage := float(res.get("dmg", 0.0))
	var point: bool = h.get("type") == "point"
	var stopped: bool = res.get("stopped", false)
	var blocked: bool = res.get("blocked", false)
	var clean_point := point and not stopped and not blocked and damage > 0.0
	stats.contacts = int(stats.get("contacts", 0)) + 1
	stats.positive = int(stats.get("positive", 0)) + int(damage > 0.0)
	stats.damage = float(stats.get("damage", 0.0)) + damage
	stats.armor = int(stats.get("armor", 0)) + int(res.get("armor", false))
	stats.stopped = int(stats.get("stopped", 0)) + int(stopped)
	stats.blocked = int(stats.get("blocked", 0)) + int(blocked)
	stats.shield = int(stats.get("shield", 0)) + int(shield)
	stats.points = int(stats.get("points", 0)) + int(point)
	stats.clean_points = int(stats.get("clean_points", 0)) + int(clean_point)
	stats.clean_point_damage = float(stats.get("clean_point_damage", 0.0)) + (damage if clean_point else 0.0)

func _outgoing(h: Dictionary, m: Match, main_id: int) -> void:
	var hero: Fighter = m.me.f
	var victim = h.get("char")
	if h.get("attacker") != hero or victim == hero or not h.get("res") is Dictionary:
		return
	var w = h.get("weapon")
	# Use the original paid weapon ID, even if the hit dislodged it before
	# the batch of combat signals was delivered. Throws are not melee.
	var spear: bool = is_instance_valid(w) and w.get_instance_id() == main_id and not h.get("thrown", false)
	var part = h.get("part")
	# Fighter.apply_hit also sets blocked for invulnerability and stone.
	var shield: bool = h.res.get("blocked", false) and is_instance_valid(victim) and not victim.untouchable \
		and is_instance_valid(part) and not part.stone
	_count_impact(output.spear if spear else output.other, h, shield)
	if not spear:
		return
	var region := String(part.part_name) if is_instance_valid(part) else "unknown"
	var id := "unknown"
	for e in m.entities:
		if e.f == victim:
			id = str(e.id)
			break
	_count_impact(output.by_part.get_or_add(region, {}), h, shield)
	_count_impact(output.by_target.get_or_add(id, {}), h, shield)

# The stock personalities are shared with opponents. Override only this
# pilot's copy and restore its normal preference if the spear is lost.
func _sample_range(m: Match, hero: Fighter) -> void:
	var bot: Bot = m.me.bot
	var normal := bot.p
	var extended := normal.duplicate()
	extended.erase("ideal")
	spacing = {"spear_aim":spear_aim, "aim_presses":0, "spear_range":keep_spear_range, "ticks":0, "without_spear":0,
		"standing_pair":0, "inside_thrust":0}
	while is_instance_valid(m) and not m.is_queued_for_deletion() and not m.over and is_instance_valid(hero) and hero.alive:
		var weapon = hero.weapons.R
		var spear := Bot.style_of(weapon) == "spear"
		if keep_spear_range:
			bot.p = extended if spear else normal
		spacing.ticks += 1
		if not spear:
			spacing.without_spear += 1
		elif hero.state == "stand":
			var target = m.nearest_enemy(m.me)
			if target != null and target.f.state == "stand":
				var delta: Vector3 = target.f.torso.global_position - hero.torso.global_position
				spacing.standing_pair += 1
				if Vector2(delta.x, delta.z).length() < 0.7 * (0.7 * hero.S + 0.95 * weapon.reach):
					spacing.inside_thrust += 1
		await get_tree().physics_frame

# Positive damage contacts in each direction, by entity id. Two archers
# can have the very same display name. No assumption about blood loss.
func _contact(h: Dictionary, m: Match) -> void:
	if not h.get("res") is Dictionary or float(h.res.get("dmg", 0.0)) <= 0.0:
		return
	var incoming: bool = h.get("char") == m.me.f
	if not incoming and h.get("attacker") != m.me.f:
		return
	var other = h.get("attacker" if incoming else "char")
	var id := "unknown"
	for e in m.entities:
		if e.f == other:
			id = str(e.id)
			break
	var key := "taken" if incoming else "dealt"
	var first := "first_in_s" if incoming else "first_out_s"
	if trial[first] < 0:
		trial[first] = snappedf(m.time, 0.001)
	if not trial.contacts_by_id.has(id):
		trial.contacts_by_id[id] = {"taken": 0, "dealt": 0, "first_in_s": -1.0, "first_out_s": -1.0}
	var pair: Dictionary = trial.contacts_by_id[id]
	if pair[first] < 0:
		pair[first] = snappedf(m.time, 0.001)
	pair[key] += 1
	if m.time < 12.0 - 0.00001:
		trial.opening[key] += 1

# Compare the same interval even when there will be no reinforcement.
# Stop at the last tick before normal entry, earlier if the fight ends.
func _sample_opening(m: Match) -> void:
	var foes := m.enemies()
	var stats: Dictionary = trial.opening
	var hero: Fighter = m.me.f
	while is_instance_valid(m) and not m.is_queued_for_deletion() and not m.over and m.time < 12.0 - 0.00001:
		if reserve_delay >= 0 and trial[reserve_key].entered_s < 0.0:
			_check_melee(m, foes)
		var near := 0
		for e in foes:
			var foe: Fighter = e.f
			if is_instance_valid(foe) and foe.alive and foe.state == "stand" and foe.torso.global_position.distance_squared_to(hero.torso.global_position) <= 4.0:
				near += 1
		if near == 2 and m.time > 0.0:
			stats.both_near_ticks += 1
		stats.seconds = snappedf(m.time, 0.001)
		stats.blood = snappedf(hero.blood, 0.001)
		stats.vitality = snappedf(hero.vitality(), 0.001)
		stats.state = hero.state
		await get_tree().physics_frame

func _play(id: int, pilot: String, sd: int, seconds: int, rule: String) -> Dictionary:
	var row := await super._play(id, pilot, sd, seconds, rule)
	row.kit = bill.merged(observed)
	row.spacing = spacing
	if spear_trace:
		row.spear_output = output
	if archers >= 0:
		row.archer_trial = trial
	return row
