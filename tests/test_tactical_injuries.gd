extends Node

const Tactics = preload("res://scripts/units/enemy_tactics.gd")
var t

func _room() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true,
		"decrees": [], "hazards": [], "seed": 51})
	m.set_physics_process(false)
	m.enemy_tactics = Tactics.new(m)
	m.me.f.teleport(Vector3(0, 0.1, 0))
	return m

func _unit(m: Match, key: String, at: Vector3) -> Dictionary:
	var spec := m.enemy_spec({"e": key}, 0, 1)
	spec.tactical_kind = key
	spec.pos = at
	spec.yaw = PI
	return m.spawn_fighter(spec)

func _boss(m: Match, key: String) -> Beast:
	var b: Beast = m.spawn_beast(m.enemy_spec({"beast": key, "boss": true}, 0, 1)).f
	b.campaign_injury = true
	b.boss_phase = 2
	return b

func test_doctor_pinned_out_of_range_releases_claim_to_able_partner() -> void:
	var m := _room()
	var patient := _unit(m, "champion", Vector3(0, 0.1, 3))
	patient.f.blood = 58.0
	var one := _unit(m, "medicus", Vector3(0, 0.1, 8))
	var two := _unit(m, "medicus", Vector3(1, 0.1, 3))
	one.bot.ability_t = 0.0
	two.bot.ability_t = 0.0
	var a := m.enemy_tactics
	a.tick(0.0, 29, m.entities)
	t.eq(a.order_for(one).get("patient"), patient.f, "first doctor claims a patient")
	a.tick(1.6, 29, m.entities)
	t.eq(a.order_for(two).get("patient"), patient.f, "partner takes over after no progress toward the patient")
	t.check(not a.order_for(one).has("patient"), "claim stays exclusive")
	var world := m._tactical_world(two)
	var before: Dictionary = two.bot.update(0.4, m.me.f, world)
	t.check(before.get("crouch", false), "second doctor prepares")
	a.tick(2.7, 29, m.entities)
	t.eq(a.order_for(two).get("patient"), patient.f, "ongoing treatment takes precedence even after the first doctor recovers")
	patient.f.teleport(Vector3(6, 0.1, 3))
	var after: Dictionary = two.bot.update(0.7, m.me.f, m._tactical_world(two))
	t.check(not after.has("ability") and two.bot.ability_t >= 2.0, "breaking range interrupts instead of healing across the arena")
	m.queue_free()

func test_hurt_partner_can_still_hold_the_front_but_not_flank() -> void:
	var m := _room()
	var one := _unit(m, "dimachaerus", Vector3(1.5, 0.1, 2))
	var two := _unit(m, "dimachaerus", Vector3(0, 0.1, 2))
	two.bot._tactical_sample("legL", 0.4, false, 0.3)
	m.me.f.yaw = 0.0
	var a := m.enemy_tactics
	a.tick(1.0, 37, m.entities)
	t.eq(a.order_for(one).role, "assassin", "lower id can now take over from a limping partner")
	t.eq(a.order_for(two).role, "", "the man with the bad leg keeps the front")
	one.f.concussion = 0.5
	a.tick(1.3, 37, m.entities)
	t.check(not a.order_for(one).has("goal"), "a head injury prevents a new approach from the side")
	one.f.arm.R.fore.missing = true
	one.bot._tactical_injury(0.01)
	t.check(one.bot.att_side == "L" and not one.bot._tactical_switch_ok(), "no dual combo back onto a lost arm")
	m.queue_free()

func test_lost_hydra_lead_aborts_the_winding_pair() -> void:
	var m := _room()
	var b := _boss(m, "hydra")
	var head: VoxelPart = b.heads[0]
	b._strike(head, 0.5, 1.0)
	b._boss_following_head(head, b.torso.global_position)
	t.check(b.wind.size() >= 2 and b.boss_warn_t > 0.0, "combination announced")
	head.parent_part.hanging = true
	b._tick_strikes(0.01)
	t.check(b.wind.is_empty() and b.pending.is_empty() and b.strikes.is_empty() and b.boss_warn_t == 0.0,
		"no head or neck strikes on the cancelled warning")
	m.queue_free()

func test_tail_and_wing_loss_stop_dependent_moves() -> void:
	var m := _room()
	var b := _boss(m, "manticore")
	b._start_volley()
	t.check(b.ai.get("volley", 0.0) > 0.0 and b.boss_warn_t > 0.0, "volley announced")
	b.by_name.tail.hanging = true
	b._campaign_injury_step(0.01)
	t.check(b.ai.volley == 0.0 and b.boss_warn_t == 0.0, "tail loss clears both projectile timer and warning")
	b._start_volley()
	t.check(b.ai.volley == 0.0, "an intact stinger on a failed tail does not restart")
	var bird := _boss(m, "griffin")
	bird.ai.mode = "swoop"
	bird.ai.swoop_kind = "dive"
	bird.flying = true
	bird._boss_begin("dive", 0.6, 1.0)
	bird.wings[0].hanging = true
	bird._campaign_injury_step(0.01)
	t.check(not bird.flying and not bird.can_fly() and bird.boss_warn_t == 0.0, "a disabled wing immediately ends the windup and lift")
	m.queue_free()

func test_bear_rears_without_active_claws() -> void:
	var m := _room()
	var b: Beast = m.spawn_beast(m.enemy_spec({"beast": "bear"}, 0, 1)).f
	b.campaign_injury = true
	b.set_campaign_order({}, func(_target): return true)
	b.target = m.me.f
	b.teleport(Vector3(0, 0.1, 1))
	b.ai.mode = "stalk"
	b.ai.rear_cool = 0.0
	b.control(1.0 / 120.0)
	var paw: VoxelPart = b.by_name.legFL
	t.check(b.ai.rear > 1.0 and not b.strikes.has(paw) and not b.strikes_with(paw), "standing up does not activate the claws")
	b.ai.rear = 0.401
	b.control(1.0 / 120.0)
	t.check(b.strikes_with(paw), "the claws activate on the actual slam")
	m.queue_free()

func test_wolves_trade_the_arc_when_a_leg_fails() -> void:
	var m := _room()
	var pack := []
	for i in 2:
		var spec := m.enemy_spec({"beast": "wolf"}, i, 2)
		spec.pos = Vector3(1.5 * i, 0.1, 3)
		var e: Dictionary = m.spawn_beast(spec)
		e.f.campaign_injury = true
		pack.append(e)
	var a := m.enemy_tactics
	a.tick(1.0, 39, m.entities)
	t.eq(a.order_for(pack[1]).role, "wolf_flank", "one healthy wolf takes the outer line")
	pack[1].f.by_name.legBL.hanging = true
	pack[1].f._campaign_injury_step(0.01)
	a.tick(1.3, 39, m.entities)
	t.eq(a.order_for(pack[1]).role, "", "injured wolf loses its flanking assignment")
	t.eq(a.order_for(pack[0]).role, "wolf_flank", "the other wolf can now circle")
	m.queue_free()

func test_champion_waits_for_a_clear_head_and_observes_real_shoves() -> void:
	var m := _room()
	var leader := _unit(m, "champion", Vector3(0, 0.1, 3))
	var a := m.enemy_tactics
	for i in 4:
		a.tick(float(i), 37, m.entities)
		a.record_shove(m.me.f)
	leader.f.concussion = 0.6
	a.tick(3.3, 37, m.entities)
	t.check(not a.order_for(leader).has("adapt"), "no new counter during concussion")
	leader.f.concussion = 0.0
	a.tick(3.6, 37, m.entities)
	t.eq(a.order_for(leader).get("adapt"), "shove", "when able again, adapts to what was witnessed")
	a.tick(6.7, 37, m.entities)
	t.check(not a.order_for(leader).has("adapt"), "three-second counter ends even before the history expires")
	m.queue_free()

func test_reactive_pack_charges_share_the_same_windup_window() -> void:
	var m := _room()
	var pack := []
	var a := m.enemy_tactics
	for i in 2:
		var spec := m.enemy_spec({"beast": "hyena"}, i, 2)
		spec.pos = Vector3(0.8 if i else -0.8, 0.1, 1)
		var e: Dictionary = m.spawn_beast(spec)
		var f: Beast = e.f
		f.target = m.me.f
		f.fury = 0.5
		f.ai.mode = "stalk"
		f.set_campaign_order({}, a.begin_beast.bind(e))
		pack.append(f)
	a.tick(1.0, 13, m.entities)
	for f: Beast in pack:
		f._hit_react(f.torso, {"impulse": 8.0}, {})
	t.check(pack[0].campaign_committed() and pack[0].ai.mode == "charge", "a direct counter commits the first hunter")
	t.check(not pack[1].campaign_committed() and pack[1].ai.mode == "recover", "the other hunter waits")
	a.tick(2.0, 13, m.entities)
	var next: Beast = pack[1]
	next.time += 1.0
	next._hit_react(next.torso, {"impulse": 8.0}, {})
	t.check(next.campaign_committed() and next.ai.mode == "charge", "the second hunter can react after the window")
	m.queue_free()
