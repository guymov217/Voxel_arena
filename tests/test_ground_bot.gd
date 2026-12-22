extends Node
## Freeze the fighters, advance only tactical time and use real loadouts.
const Tactics := preload("res://scripts/units/enemy_tactics.gd")
var t

func _room() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none", "respawn":false},
		"headless":true, "decrees":[], "hazards":[], "seed":51})
	m.set_physics_process(false)
	m.mode = "campaign"
	m.evolution = true
	m.enemy_tactics = Tactics.new(m)
	m.me.f.teleport(Vector3(0, 0.1, 0))
	m.me.f.state = "down"
	return m

func _unit(m: Match, key: String, distance: float) -> Dictionary:
	var spec := m.enemy_spec({"e":key}, 0, 1)
	spec.tactical_kind = key
	spec.pos = Vector3(0, 0.1, distance)
	spec.yaw = PI
	return m.spawn_fighter(spec)

func test_last_archers_make_one_short_approach_between_shots() -> void:
	var m := _room()
	var a := m.enemy_tactics
	var near := _unit(m, "sagittarius", 5.0)
	var far := _unit(m, "sagittarius", 7.0)
	var f: Fighter = m.me.f
	f.cord_legs = 0.0
	t.check(f.fights_down(), "player still has a ground attack")
	a.tick(1.0, 43, m.entities)
	a.tick(6.75, 43, m.entities)
	t.check(not a.order_for(near).has("close_on"), "no instant rush after a fall")
	a.tick(7.0, 43, m.entities)
	t.check(a.order_for(near).get("close_on") == f and not a.order_for(far).has("close_on"), "one bow closes while the other provides cover")
	var inp: Dictionary = near.bot.update(0.01, f, m._tactical_world(near))
	t.check(inp.mz > 0 and not inp.power and not inp.get("kick",false), "walks without firing or a remote kick")
	near.f.teleport(Vector3(0,0.1,0.70))
	inp = near.bot.update(0.01, f, m._tactical_world(near))
	t.check(inp.get("kick",false), "attempts an ordinary kick in physical range")
	a.tick(7.5, 43, m.entities)
	t.check(not a.order_for(near).has("close_on") and not a.order_for(far).has("close_on"), "one attempt, then back to archery")
	m.free()

func test_drawing_or_protected_archers_hold_range() -> void:
	var m := _room()
	var a := m.enemy_tactics
	var bow := _unit(m, "sagittarius", 5.0)
	var f: Fighter = m.me.f
	a.tick(1.0, 43, m.entities)
	a.tick(9.0, 43, m.entities)
	t.check(not a.order_for(bow).has("close_on"), "normal knockdown cannot start an approach")
	f.cord_legs = 0.0
	a.tick(10.0, 43, m.entities)
	bow.bot.draw_t = 0.7
	a.tick(16.0, 43, m.entities)
	t.check(not a.order_for(bow).has("close_on"), "never interrupt a draw")
	bow.bot.draw_t = -0.1
	a.tick(16.3, 43, m.entities)
	t.check(a.order_for(bow).get("close_on") == f, "can approach after releasing")
	a.tick(20.0, 43, m.entities)
	t.check(not a.order_for(bow).has("close_on"), "failed approach also times out")
	var ally := _unit(m, "shieldbearer", 4.0)
	a.tick(26.1, 43, m.entities)
	t.check(not a.order_for(bow).has("close_on"), "melee protection restored")
	ally.team = 0
	a.tick(27.0, 43, m.entities)
	a.tick(33.1, 43, m.entities)
	t.check(not a.order_for(bow).has("close_on"), "upright player ally also prevents exposure")
	m.free()

func test_a_lone_shield_can_close_but_cannot_kick_on_broken_legs() -> void:
	var m := _room()
	var a := m.enemy_tactics
	m.mode = "training" # equip his standard shield without a ladder weapon roll
	var guard := _unit(m, "shieldbearer", 3.0)
	m.mode = "campaign"
	var f: Fighter = m.me.f
	f.state = "stand"
	guard.f.arm.R.fore.missing = true
	a.tick(1.0, 11, m.entities)
	var world := m._tactical_world(guard)
	var inp: Dictionary = guard.bot.update(0.05, f, world)
	t.check(guard.f.weapons.L.is_shield and inp.mz <= 0, "shield alone still guards first")
	for i in range(16):
		inp = guard.bot.update(0.1, f, world)
	t.check(inp.mz <= 0.0, "no new pressure against a standing target")
	f.state = "down"
	f.cord_legs = 0.0
	for i in range(16):
		inp = guard.bot.update(0.1, f, world)
	t.check(inp.mz > 0.0 and not inp.get("kick", false), "no longer stuck outside kick range")
	guard.f.teleport(Vector3(0,0.1,0.70))
	inp = guard.bot.update(0.01, f, world)
	t.check(inp.get("kick", false), "ordinary close kick is available")
	guard.f.cord_legs = 0.0
	a.tick(3.0, 11, m.entities)
	inp = guard.bot.update(0.01, f, m._tactical_world(guard))
	t.check(not inp.get("kick", false), "leg injury still prevents the kick")
	m.free()

func test_shield_is_a_last_resort_on_the_sand() -> void:
	var m := _room()
	m.mode = "training"
	var soldier := _unit(m, "shieldbearer", 0.9)
	var archer := _unit(m, "sagittarius", 3.0)
	m.mode = "campaign"
	var f: Fighter = soldier.f
	var bot: Bot = soldier.bot
	t.check(not Bot._melee_support(archer.f), "bow cannot shelter an isolated shield")
	f.cord_legs = 0.0
	f.state = "down"
	m.enemy_tactics.tick(1.0,11,m.entities)
	var world := m._tactical_world(soldier)
	bot.update(0.01, m.me.f, world)
	t.check(bot._tactical_weapon("R") == f.weapons.R and bot._tactical_weapon("L") == null, "prefer the surviving blade")
	f.arm.R.fore.missing = true
	bot.update(0.01, m.me.f, world)
	t.check(bot._tactical_weapon("L") == f.weapons.L and bot.tactical_side == "L", "use the shield with a working arm")
	f.net_timer = 1.0
	bot.update(0.01, m.me.f, world)
	t.check(bot._tactical_weapon("L") == null, "a net still holds")
	f.net_timer = 0.0
	bot.update(0.01, m.me.f, m._tactical_world(soldier,false,true))
	t.check(bot._tactical_weapon("L") == null, "AI feature switch respected")
	m.free()

func test_archer_closes_on_the_grounded_player_it_can_reach() -> void:
	var m := _room()
	var a := m.enemy_tactics
	var bow := _unit(m, "sagittarius", 5.0)
	var other := _unit(m, "recruit", 3.0)
	other.team = 0
	other.f.team = 0
	other.f.player = true
	other.f.state = "down"
	other.f.cord_legs = 0.0
	m.me.f.cord_legs = 0.0
	m.me.f.teleport(Vector3(0,0.1,-9))
	a.tick(1.0, 43, m.entities)
	a.tick(7.1, 43, m.entities)
	t.check(a.order_for(bow).get("close_on") == other.f, "nearby teammate chosen instead of distant host")
	other.f.state = "rising"
	a.tick(7.35,43,m.entities)
	t.check(not a.order_for(bow).has("close_on"), "new get-up cancels the single approach")
	m.free()

func test_failed_pickup_does_not_preempt_close_combat_forever() -> void:
	var m := _room()
	m.mode = "training"
	var guard := _unit(m, "shieldbearer", 0.9)
	var f: Fighter = guard.f
	var b: Bot = guard.bot
	var w := f.release("R")
	var world := {"loose":[w]}
	var target: Fighter = m.me.f
	target.state = "stand"
	t.check(b._wrestle(Match.TICK, target, world, {}) != null, "try a loose weapon first")
	# The grip is nearby in plan view, but the hand never closes on it.
	var yielded_to_combat := false
	for i in 300:
		f.time += Match.TICK
		if b._wrestle(Match.TICK, target, world, {}) == null:
			yielded_to_combat = true
			break
	t.check(yielded_to_combat and w.holder == null, "return to fighting without granting a pickup")
	t.check(b._wrestle(Match.TICK, target, world, {}) == null, "give the next swing room")
	target.teleport(Vector3(0,0,6))
	t.check(b._wrestle(Match.TICK, target, world, {}) != null, "a distant threat gives time to recover the weapon")
	target.teleport(Vector3.ZERO)
	f.time += 5.0
	t.check(b._wrestle(Match.TICK, target, world, {}) != null, "retry after the cooldown")
	m.free()
