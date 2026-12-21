extends Node
## Diagnostic only. Real opening, no teleports or forced decisions.
const HZ := 120
const DELAY := 30
const LIMIT := 10 * HZ
const ACTIONS := ["neutral", "left", "right", "back", "guard"]

var observe_ticks := 150
var m: Match
var hero: Fighter
var foes: Array
var row: Dictionary
var action: String
var focus: Dictionary
var arms: Dictionary
var last_state: String

func _ready() -> void:
	var first := int(OS.get_environment("FIRST_SEED")) if OS.has_environment("FIRST_SEED") else 1
	var count := int(OS.get_environment("SEEDS")) if OS.has_environment("SEEDS") else 2
	var stage := int(OS.get_environment("STAGE")) if OS.has_environment("STAGE") else 43
	if OS.has_environment("RESPONSE_TICKS"):
		observe_ticks = int(OS.get_environment("RESPONSE_TICKS"))
	if observe_ticks < DELAY or observe_ticks > LIMIT:
		push_error("Expected a 30–1200 tick observation window.")
		get_tree().quit(2)
		return
	if Engine.physics_ticks_per_second != HZ or first < 1 or count < 1 or count > 100 or stage not in [41, 42, 43, 45, 46, 47]:
		push_error("Expected 120 Hz, 1–100 positive seeds and an ordinary chapter-six stage.")
		get_tree().quit(2)
		return
	Fighter.stance_default_word = "light"
	Combat.canonical = true
	# The first room after startup can differ from later rooms by a
	# millimetre. Warm the runtime without using this room as a control.
	action = "neutral"
	await _play(first, stage)
	for sd in range(first, first + count):
		var baseline := []
		for response in ACTIONS:
			action = response
			await _play(sd, stage)
			if action == "neutral":
				baseline = row.prefix
			row.paired = not baseline.is_empty() and baseline == row.prefix
			print("CAMPAIGN_RESPONSE ", JSON.stringify(row))
	get_tree().quit()

func _play(sd: int, stage: int) -> void:
	var _previous := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	seed(sd)
	m = Match.new()
	m.stage_in = false
	add_child(m)
	m.setup({"mode":"campaign", "evolution":true, "stage":stage, "bout":43, "lap":1, "crowd":false,
		"seed":sd, "headless":true, "decrees":[], "hazards":[],
		"loadout":{"main":"gladius", "off":"roundShield", "armor":["helmet","manica","greaves"]}})
	hero = m.me.f
	foes = m.enemies()
	arms = {}
	focus = {}
	last_state = hero.state
	row = {"stage":stage,"bout":43,"seed":sd,"action":action,"arena":m.arena.theme,"hz":HZ,
		"trials":OS.get_environment("VA_CAMPAIGN_TRIALS"),"prefix":[],"initial":[],"starts":[],
		"observation":observe_ticks,"first":-1,"actor":-1,"lock":-1,"respond":-1,"contacts":[],"clashes":[],"falls":[],"rises":[],
		"damage":0.0,"premature":false,"first_damage":-1,"first_damage_actor":-1}
	for e in foes:
		row.initial.append([e.id, _distance(e), e.spec.get("tactical_kind", ""), e.f.weapons.R.design.get("name","")])
		for w in e.f.weapons.values():
			if not is_instance_valid(w):
				continue
			for hand in ["R","L"]:
				var own: Weapon = hero.weapons[hand]
				if not is_instance_valid(own):
					continue
				var a := own.get_instance_id()
				var b: int = w.get_instance_id()
				arms["%d:%d" % [mini(a,b),maxi(a,b)]] = [e.id, hand]
	m.me.drive = _orders
	m.combat.hit.connect(_contact)
	m.combat.clang.connect(_clash)
	# The physics_frame signal precedes Match._physics_process. Sample
	# finished ticks and submit orders from the regular player input callback.
	for i in range(LIMIT + 2):
		await get_tree().physics_frame
		_sample()
		if m.over or not hero.alive or m.tick >= LIMIT or (row.first >= 0 and m.tick >= row.first + observe_ticks):
			break
	row.end = m.tick
	row.alive = hero.alive
	row.vitality = snappedf(hero.vitality(), 0.001)
	row.damage = snappedf(row.damage, 0.001)
	row.complete = row.first >= 0 and (m.over or not hero.alive or m.tick >= row.first + observe_ticks)
	m.queue_free()
	await get_tree().process_frame

func _distance(e: Dictionary) -> float:
	return snappedf(hero.torso.global_position.distance_to(e.f.torso.global_position), 0.001)

func _sample() -> void:
	if hero.state != last_state:
		if hero.state == "down":
			row.falls.append(m.tick)
		elif hero.state == "stand":
			row.rises.append(m.tick)
		last_state = hero.state
	if m.enemy_tactics == null:
		return
	if row.first >= 0 and not row.has("regroup_at") and "first_returns" in m.enemy_tactics:
		var recoveries: Dictionary = m.enemy_tactics.first_returns.get(hero.get_instance_id(), {})
		if recoveries.has(row.actor):
			row.regroup_at = m.tick
			row.regroup_until = roundi(float(recoveries[row.actor]) * HZ)
	var start: Dictionary = m.enemy_tactics.starts.get(hero.get_instance_id(), {})
	if not start.is_empty() and (row.starts.is_empty() or row.starts[-1].at != start.at):
		for e in foes:
			if e.id != start.actor:
				continue
			var motion := "other"
			if e.bot.state == "attack":
				for key in Bot.ATTACKS:
					if e.bot.attack == Bot.ATTACKS[key]:
						motion = key
						break
			row.starts.append({"actor":e.id,"tick":m.tick,"at":start.at,"motion":motion,"distance":_distance(e)})
			if row.first < 0:
				row.first = m.tick
				row.actor = e.id
				focus = e
			break
	if row.starts.size() == 1 and row.lock < 0 and focus.bot.state == "attack" and focus.bot.tactical_mark is Vector3 \
			and focus.bot.key > 0 and focus.bot.tactical_target == hero.get_instance_id():
		row.lock = m.tick
		row.lock_distance = _distance(focus)

func _orders(_e: Dictionary) -> Dictionary:
	var target := focus
	if target.is_empty():
		for e in foes:
			if target.is_empty() or _distance(e) < _distance(target):
				target = e
	var d: Vector3 = target.f.torso.global_position - hero.torso.global_position
	var yaw := Match.ease_yaw(hero.yaw, atan2(d.x, d.z), Match.TICK)
	var inp := {"mx":0.0,"mz":1.0,"look":{"yaw":yaw,"pitch":0.0},
		"main":{"x":0.1,"y":0.15},"off":{"x":-0.35,"y":0.1},"power":false}
	if row.first < 0 or m.tick < row.first + DELAY:
		return inp
	if row.respond < 0:
		row.respond = m.tick
		var pose := []
		for e in [m.me] + foes:
			for body in e.f.parts + e.f.weapons.values():
				if is_instance_valid(body):
					pose.append([body.global_transform, body.linear_velocity, body.angular_velocity])
		row.prefix = [row.first, row.actor, row.starts[0].motion, m.tick, hash(pose), hash(row.contacts), hash(row.clashes)]
	inp.mz = 0.0
	match action:
		"left": inp.mx = 1.0
		"right": inp.mx = -1.0
		"back": inp.mz = -1.0
		"guard":
			inp.off = {"x":-0.1,"y":0.75}
			inp.power = true
	return inp

func _contact(h: Dictionary) -> void:
	if h.get("char") != hero or not h.get("res") is Dictionary:
		return
	var actor := -1
	for e in foes:
		if e.f == h.get("attacker"):
			actor = e.id
			break
	var dmg := float(h.res.get("dmg", 0.0))
	# Combat judges the previous physics step. A hit reported on the
	# response tick already happened before those orders could have helped.
	var at := m.tick - 1
	var early: bool = row.first < 0 or at < row.first + DELAY
	row.contacts.append({"tick":at,"reported":m.tick,"actor":actor,"dmg":snappedf(dmg, 0.001),
		"blocked":h.res.get("blocked",false),"early":early,"kind":h.get("type",""),"weapon":is_instance_valid(h.get("weapon")),"kick":h.get("kick",false)})
	if dmg > 0.0:
		row.damage += dmg
		if row.first_damage < 0:
			row.first_damage = at
			row.first_damage_actor = actor
		if early:
			row.premature = true

func _clash(h: Dictionary) -> void:
	var pair: Array = arms.get(h.get("pair",""), [])
	if not pair.is_empty():
		row.clashes.append({"tick":m.tick-1,"actor":pair[0],"hand":pair[1],"J":snappedf(h.J,0.01)})
