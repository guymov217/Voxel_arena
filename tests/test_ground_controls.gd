extends Node
## Deliberate movement and weapon orders from the sand, including older guest packets.

var t

func _room() -> Match:
	var m := Match.new()
	add_child(m)
	m.stage_in = false
	var kit := {"main": "gladius", "off": "scutum"}
	m.setup({"mode": "campaign", "role": "host", "stage": 1, "evolution": true, "coop": true, "headless": true, "seed": 8,
			"loadout": kit, "peers": [{"id": 77, "name": "Friend", "loadout": kit, "body": {"prosthetics": {"forearmR": "blade"}}}], "decrees": [], "hazards": []})
	return m

func _down(f: Fighter) -> void:
	f.cord_legs = 0.0
	f.state = "down"
	f.mark_eased.R = [0.1, 0.15]
	f.mark_eased.L = [0.1, 0.15]
	t.check(f.fights_down(), "conscious, unable to rise")

func test_manual_ground_orders() -> void:
	var m := _room()
	var f: Fighter = m.me.f
	var attack := {"mx": 0.5, "mz": 1.0, "main": {"x": 0.65, "y": 0.15}, "power": true, "grabHands": "R"}
	f.state = "down"
	t.eq(Match._manual_ground_input(f, attack), attack, "ordinary knockdowns unchanged")
	_down(f)
	var copy := attack.duplicate(true)
	var swing := Match._manual_ground_input(f, attack)
	t.check(swing.get("lieFace", false) and swing.mx == 0 and swing.mz == 0, "a moving sword mark frees both arms")
	t.eq(attack, copy, "the original command is intact")
	var move := Match._manual_ground_input(f, {"mz": 1.0})
	t.check(move.get("lieFace", false) and move.mz == 1.0, "crawl resumes immediately, facing the aim")
	t.eq(Match._manual_ground_input(f, {}), {}, "no turn at rest")
	var guard := attack.merged({"grabHands": "L", "offThrust": 1.0}, true)
	t.eq(Match._manual_ground_input(f, guard).mz, 1.0, "shield hand alone cannot cancel a crawl")
	var held := attack.merged({"main": {"x": 0.1, "y": 0.15}}, true)
	t.eq(Match._manual_ground_input(f, held).mz, 1.0, "a steady guard is not a swing")
	for k in ["grab", "limp", "throw", "charging"]:
		var other := attack.duplicate()
		other[k] = 0.8 if k == "charging" else true
		t.eq(Match._manual_ground_input(f, other), other, "no override for " + k)
	f.two_side = "L"
	t.eq(Match._manual_ground_input(f, {"offThrust": 1.0, "mz": 1.0}).mz, 0.0, "off-hand sword can stab")
	f.two_side = "R"
	f.arm.R.fore.missing = true
	t.eq(Match._manual_ground_input(f, attack).mz, 1.0, "a missing hand cannot interrupt movement")
	f.arm.R.fore.missing = false
	f.weapons.R.stuck = {}
	t.eq(Match._manual_ground_input(f, attack).mz, 1.0, "a lodged blade can still be pulled free")
	f.weapons.R.stuck = null
	var design: Dictionary = f.weapons.R.design
	f.weapons.R.design = design.merged({"shoots": "arrow"})
	t.eq(Match._manual_ground_input(f, attack).mz, 1.0, "drawing a bow leaves movement alone")
	f.weapons.R.design = design
	f.net_timer = 0.5
	t.eq(Match._manual_ground_input(f, attack), attack, "net holds")
	f.net_timer = 0.0
	f.concussion = 0.95
	t.eq(Match._manual_ground_input(f, attack), attack, "no control while dazed")
	m.queue_free()

func test_host_and_guest_ground_orders() -> void:
	var m := _room()
	var friend: Dictionary = m.entities.filter(func(e): return e.kind == "remote")[0]
	var old = Net.inputs.get(77)
	_down(m.me.f)
	_down(friend.f)
	t.check(friend.f.fixed_hand.R, "guest wears a fitted blade")
	var swing := {"main": {"x": 0.6, "y": 0.1}, "mz": 1.0, "power": true, "grabHands": "R"}
	t.eq(Match._manual_ground_input(friend.f, swing).mz, 0.0, "a fitted blade can swing")
	friend.f.arm.R.upper.fractured = true
	t.eq(Match._manual_ground_input(friend.f, swing).mz, 1.0, "a fitted blade on a broken arm cannot swing")
	friend.f.arm.R.upper.fractured = false
	m.probe_input = {"mz": 1.0, "thrust": 1.0}
	Net.inputs[77] = PlayerInput.unpack(PlayerInput.pack(m.probe_input).slice(0, 12))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for e in [m.me, friend]:
		t.check(e.input.get("lieFace", false) and e.input.mz == 0.0, "manual strike takes priority for " + e.kind)
	t.check(m.probe_input.mz == 1.0 and Net.inputs[77].mz == 1.0 and not Net.inputs[77].has("lieFace"), "host and guest command buffers stay unmodified")
	m.evo_off.append("injuries")
	await get_tree().physics_frame
	t.check(friend.input.mz == 1.0 and not friend.input.has("lieFace"), "injuries disabled")
	m.evo_off.clear()
	m.me.drive = func(_e): return {"mz": 1.0, "thrust": 1.0}
	await get_tree().physics_frame
	t.check(m.me.input.mz == 1.0 and not m.me.input.has("lieFace"), "driver commands are never rewritten")
	if old != null:
		Net.inputs[77] = old
	else:
		Net.inputs.erase(77)
	m.queue_free()

func test_ground_with_an_item() -> void:
	var m := _room()
	var f: Fighter = m.me.f
	_down(f)
	var sword := {"mz": 1.0, "power": true, "grabHands": "R", "main": {"x": 0.6, "y": 0.1}}
	var other := {"mz": 1.0, "power": true, "grabHands": "L", "off": {"x": -0.6, "y": 0.1}}
	m.throwables.hold_item(m.me, "pot_fire", "firePot")
	t.check(f.held_item.side == "L" and f.weapons.L == null and f.weapons.R != null, "a pot replaces the shield")
	t.eq(Match._manual_ground_input(f, sword).mz, 0.0, "the sword can still swing")
	t.eq(Match._manual_ground_input(f, other).mz, 1.0, "moving a pot alone does not stop a crawl")
	t.eq(Match._manual_ground_input(f, {"mz": 1.0, "thrust": 1.0}).mz, 1.0, "no line thrust with an item readied")
	m.throwables.hold_item(m.me, "torch", "torch")
	t.check(f.held_item.side == "L" and f.weapons.L == f.held_item.weapon, "the torch is a real off-hand weapon")
	t.eq(Match._manual_ground_input(f, other).mz, 0.0, "a torch can swing")
	var charge := other.merged({"charging": 0.8})
	t.eq(Match._manual_ground_input(f, charge), charge, "winding up the torch takes priority")
	f.throw_anim = {"phase": "follow", "side": "L", "t": 0.1}
	t.eq(Match._manual_ground_input(f, sword), sword, "no override while following through")
	f.throw_anim = null
	m.throwables.put_away(m.me)
	m.queue_free()

func test_a_grounded_spearman_makes_space_to_thrust() -> void:
	var m := _room()
	m.set_physics_process(false)
	var target: Fighter = m.me.f
	target.teleport(Vector3.ZERO)
	_down(target)
	var fighter: Dictionary = m.spawn_fighter({"kind":"bot", "name":"Guard", "loadout":{"main":"spear"},
		"team":1, "pos":Vector3(0,0,0.8), "yaw":PI, "mods":{}, "personality":"standard"})
	var f: Fighter = fighter.f
	_down(f)
	var bot: Bot = fighter.bot
	m.enemy_tactics = Match.ENEMY_TACTICS.new(m)
	var world := m._tactical_world(fighter)
	world.coordinated = true
	var step := bot.update(Match.TICK, target, world)
	t.check(step.mz < 0.0 and step.lieFace, "too near the point, crawl back while facing the opponent")
	f.teleport(Vector3(0,0,1.16))
	var pressed := false
	for frame in 240:
		var order := bot.update(Match.TICK, target, world)
		if order.get("power", false):
			pressed = true
			t.eq(order.mz, 0.0, "plant the weapon arm during the stroke")
			break
	t.check(pressed, "at the new distance the spear can attack again")
	f.teleport(Vector3(0,0,0.8))
	f.net_timer = 1.0
	bot = Bot.new(f, 0.8, "standard", 7)
	t.check(bot.update(Match.TICK, target, world).mz >= 0.0, "nets still prevent escape")
	f.net_timer = 0.0
	f.cord_legs = 1.0
	t.check(bot.update(Match.TICK, target, world).mz >= 0.0, "temporary knockdown unchanged")
	m.free()
