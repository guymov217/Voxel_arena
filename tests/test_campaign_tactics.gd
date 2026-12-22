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

func test_start_intervals_and_down_target_keep_a_single_front() -> void:
	var m := _room()
	var first := _unit(m, "hoplite", Vector3(0.0, 0.1, 2.1))
	var later := _unit(m, "recruit", Vector3(1.2, 0.1, 2.0))
	var a := m.enemy_tactics
	a.tick(1.0, 16, m.entities)
	t.check(a.begin(first, m.me.f), "first attack consumes the early window")
	a.tick(1.79, 16, m.entities)
	t.check(not a.begin(later, m.me.f), "second attack still waits at 0.79 seconds")
	a.tick(1.80, 16, m.entities)
	t.check(a.begin(later, m.me.f), "second attack can start at 0.80 seconds")
	a.tick(2.25, 17, m.entities)
	t.check(a.begin(first, m.me.f), "veteran group can alternate at 0.45 seconds")
	m.me.f.net_timer = 1.0
	a.tick(2.70, 17, m.entities)
	t.check(not a.begin(later, m.me.f), "secondary attacker does not start on the trapped player")
	t.check(a.begin(first, m.me.f), "nearest front attacker keeps the existing attack path")
	t.check(not Tactics.eligible(m.me), "a player entity never joins the squad")
	m.queue_free()

func test_medic_claim_is_unique_and_damage_restarts_preparation() -> void:
	var m := _room()
	var patient := _unit(m, "champion", Vector3(0.0, 0.1, 3.0))
	patient.f.blood = 56.0
	var one := _unit(m, "medicus", Vector3(0.0, 0.1, 4.0))
	var two := _unit(m, "medicus", Vector3(1.0, 0.1, 3.0))
	one.bot.ability_t = 0.0
	two.bot.ability_t = 0.0
	var a := m.enemy_tactics
	a.tick(1.0, 29, m.entities)
	t.eq(a.order_for(one).get("patient"), patient.f, "first doctor has the patient")
	t.check(not a.order_for(two).has("patient"), "one doctor at a time")
	var world := m._tactical_world(one)
	var in_progress: Dictionary = one.bot.update(0.45, m.me.f, world)
	t.check(in_progress.get("crouch", false) and not in_progress.has("ability"), "visible preparation before the heal")
	one.bot._on_hit(one.f, {"dmg": 7.0})
	var cancelled: Dictionary = one.bot.update(0.6, m.me.f, world)
	t.check(not cancelled.has("ability") and one.bot.ability_t >= 2.0, "real damage interrupts treatment")
	one.bot.react = ""
	var completed_at := -1
	for frame in 380:
		var completed: Dictionary = one.bot.update(1.0 / 120.0, m.me.f, world)
		if completed.has("ability") and completed.ability.type == "heal":
			completed_at = frame
			break
	t.check(completed_at >= 350, "two-second cooldown and fresh preparation precede the existing heal")
	m.queue_free()

func test_archer_checks_friendly_lane_and_picks_side_location() -> void:
	var m := _room()
	var archer := _unit(m, "sagittarius", Vector3(0.0, 0.1, 8.0))
	var helper := _unit(m, "hoplite", Vector3(0.0, 0.1, 4.0))
	var a := m.enemy_tactics
	a.tick(1.0, 37, m.entities)
	var from: Vector3 = archer.f.torso.global_position + Vector3.UP * 0.2
	t.check(not a.arrow_lane(archer, m.me.f, from), "a live ally blocks the line")
	t.check(a.arrow_position(archer, m.me.f) is Vector3, "a legal side angle is available")
	var arrow: Weapon = archer.f.weapons.R
	var shot_from: Vector3 = arrow.global_transform * arrow.center_of_mass + Vector3.UP * 0.15
	helper.f.teleport(shot_from.lerp(m.me.f.torso.global_position, 0.5) - Vector3.UP * 0.3)
	arrow.set_meta("draw", 0.9)
	m.throwables._draw_bow(archer, arrow, {"tactical_bow": m.me.f, "tactical_bow_release": true}, 1.0 / 120.0)
	t.eq(float(arrow.get_meta("nock", 0.0)), 0.0, "at actual release the ally cancels the arrow")
	helper.f.teleport(Vector3(4.0, 0.1, 4.0))
	arrow.set_meta("draw", 0.9)
	m.throwables._draw_bow(archer, arrow, {"tactical_bow": m.me.f, "tactical_bow_release": true}, 1.0 / 120.0)
	t.check(float(arrow.get_meta("nock", 0.0)) > 0.5, "clear lane allows the normal release")
	m.queue_free()

func test_unusable_right_arm_uses_left_blade_and_injury_hysteresis() -> void:
	var m := _room()
	var e := _unit(m, "dimachaerus", Vector3(0.0, 0.1, 1.35))
	var b: Bot = e.bot
	t.check(e.f.weapons.L != null, "a fighter begins with a left-hand blade")
	e.f.arm.R.fore.missing = true
	b._tactical_injury(1.0 / 120.0)
	t.eq(b.tactical_side, "L", "a missing hand immediately yields to the healthy hand")
	t.eq(b._tactical_weapon("R"), null, "the damaged side never supplies a weapon")
	b._tactical_sample("legR", 0.44, false, 0.20)
	t.check(not b.tactical_leg_hurt(), "a brief continuous dip has no tactical effect")
	b._tactical_sample("legR", 0.44, false, 0.05)
	t.check(b.tactical_leg_hurt(), "a sustained 0.44 function changes role")
	b._tactical_sample("legR", 0.55, false, 0.8)
	t.check(b.tactical_leg_hurt(), "the middle band retains the prior state")
	b._tactical_sample("legR", 0.63, false, 0.5)
	t.check(not b.tactical_leg_hurt(), "recovery requires sustained function above 0.60")
	m.queue_free()

func test_witnessed_losses_lower_morale_without_forcing_surrender() -> void:
	var m := _room()
	var coward := _unit(m, "coward", Vector3(0.0, 0.1, 2.0))
	var first := _unit(m, "recruit", Vector3(0.0, 0.1, 3.0))
	var captain := _unit(m, "praetorian", Vector3(1.2, 0.1, 3.0))
	var a := m.enemy_tactics
	a.tick(1.0, 10, m.entities)
	t.eq(a.morale[coward.id].value, 45.0, "coward begins with lower courage")
	first.f.alive = false
	a.tick(1.2, 10, m.entities)
	t.check(a.order_for(coward).get("shaken", false), "a nearby witnessed loss causes caution")
	captain.f.alive = false
	a.tick(1.4, 10, m.entities)
	t.check(a.order_for(coward).get("retreat") is Vector3, "a second witnessed loss causes a bounded retreat")
	t.check(not coward.get("yielded", false), "fear does not drive the surrender mechanism")
	a.tick(3.9, 10, m.entities)
	t.check(not a.order_for(coward).has("retreat"), "retreat ends after two seconds")
	m.queue_free()

func test_shields_form_a_screen_and_one_eligible_duelist_flanks() -> void:
	var m := _room()
	var archer := _unit(m, "sagittarius", Vector3(0.0, 0.1, 5.0))
	var primary := _unit(m, "hoplite", Vector3(0.3, 0.1, 3.1))
	var second := _unit(m, "shieldbearer", Vector3(1.5, 0.1, 3.1))
	var duelist := _unit(m, "dimachaerus", Vector3(2.5, 0.1, 2.6))
	var a := m.enemy_tactics
	m.me.f.yaw = 0.0
	a.tick(1.0, 37, m.entities)
	t.eq(a.order_for(primary).get("screen_id"), archer.id, "front shield screens the vulnerable archer")
	t.eq(a.order_for(second).get("role"), "shield_flank", "supporting shield keeps a different line")
	t.eq(a.order_for(duelist).get("role"), "assassin", "one eligible duelist gets the flank order")
	t.check(a.order_for(duelist).get("goal") is Vector3, "the flanker has a route while the opponent faces the front")
	primary.f.alive = false
	second.f.alive = false
	a.tick(1.3, 37, m.entities)
	t.eq(a.order_for(duelist).get("role"), "", "without a close fighter the duelist returns to normal")
	m.queue_free()

func test_dependent_boss_strike_cancels_only_its_own_warning() -> void:
	var m := _room()
	var hydra: Beast = m.spawn_beast(m.enemy_spec({"beast": "hydra", "boss": true}, 0, 1)).f
	hydra.campaign_injury = true
	hydra.boss_phase = 2
	var lead: VoxelPart = hydra.heads[0]
	hydra._strike(lead, 0.5, 1.0)
	hydra._boss_following_head(lead, hydra.torso.global_position)
	var follower = hydra.heads.filter(func(h): return h != lead and hydra.wind.has(h))[0]
	follower.hanging = true
	hydra._tick_strikes(0.01)
	t.check(not hydra.wind.has(follower) and hydra.boss_warn_t > 0.0, "a failed follower cannot cancel the still-valid leader's warning")
	lead.hanging = true
	hydra._tick_strikes(0.01)
	t.check(hydra.boss_warn_t == 0.0 and not hydra.wind.has(lead), "a failed leading head cancels its own attack and warning")
	m.queue_free()

func test_campaign_autopilot_pilot() -> void:
	for evolution in [false, true]:
		var m := Match.new()
		m.stage_in = false
		add_child(m)
		m.setup({"mode": "campaign", "evolution": evolution, "stage": 37, "bout": 37, "headless": true,
			"autopilot": true, "autopilot_diff": 0.95, "seed": 71, "decrees": [], "hazards": [],
			"loadout": {"main": "gladius", "off": "roundShield", "armor": ["helmet", "lorica", "manica", "greaves"]}})
		var snapshots := {}
		var repeated := 0
		var last_at := -100.0
		var starts := 0
		var low_gap := INF
		var player = m.me.f
		for frame in range(2400):
			await get_tree().physics_frame
			if m.enemy_tactics != null:
				var a := m.enemy_tactics
				var stat: Dictionary = a.starts.get(player.get_instance_id(), {})
				if not stat.is_empty() and float(stat.at) > last_at:
					low_gap = minf(low_gap, float(stat.at) - last_at)
					last_at = stat.at
					starts += 1
				for o in a.orders.values():
					if o.role != "":
						snapshots[o.role] = int(snapshots.get(o.role, 0)) + 1
			repeated = maxi(repeated, m.entities.size() - 1)
			if m.over:
				break
		print("campaign pilot stage 37 seed 71 evolution=%s time=%.2f blood=%.1f alive=%s max_foes=%d starts=%d min_gap=%.3f roles=%s" \
			% [evolution, m.time, player.blood, player.alive, repeated, starts, low_gap, snapshots])
		t.check(m.time > 1.0 and repeated >= 2, "the campaign simulation took place")
		if evolution:
			t.check(starts > 0 and low_gap >= 0.4499, "physical campaign agents use the late-round start interval")
			t.check(not Tactics.eligible(m.me), "the autopilot player remains out of tactical control")
		else:
			t.eq(m.enemy_tactics, null, "classic campaign does not activate tactical AI")
		m.queue_free()
		await get_tree().process_frame

func test_bear_approach_releases_a_physically_stalled_rise_only() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "stage":33, "bout":33, "evolution":true, "headless":true,
		"decrees":[], "hazards":[], "seed":5})
	for i in 4:
		await get_tree().physics_frame
	m.set_physics_process(false)
	var bear: Beast = m.enemies()[0].f
	var hero: Fighter = m.me.f
	t.check(bear.campaign_active() and bear.species == "bear", "ordinary campaign bear")
	hero.state = "rising"
	hero.rise_t = 1.0
	hero.rise_stall = 0.49
	t.check(not bear._bear_needs_space(hero, 1.1), "normal get-up")
	hero.rise_stall = 0.5
	t.check(bear._bear_needs_space(hero, 1.1), "bear backs off a stalled player")
	t.check(not bear._bear_needs_space(hero, 1.4 * bear.S), "already enough room")
	hero.kneeling = true
	t.check(not bear._bear_needs_space(hero, 1.1), "no voluntary kneeling exploit")
	hero.kneeling = false
	hero.blood = 10.0
	t.check(not bear._bear_needs_space(hero, 1.1), "not fit to rise")
	hero.blood = 100.0
	bear.ai.rear = 0.6
	t.check(not bear._bear_needs_space(hero, 1.1), "finish a slam")
	bear.ai.rear = 0.0
	bear.hug = {"target":hero}
	t.check(not bear._bear_needs_space(hero, 1.1), "do not cancel a hold")
	bear.hug = null
	bear.set_campaign_order({}, Callable())
	t.check(not bear._bear_needs_space(hero, 1.1), "no change outside directed campaign fights")
	m.free()

func test_stampede_calls_the_bound_start_in_target_actor_order() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 47, "bout": 47, "evolution": true, "headless": true,
		"decrees": [], "hazards": [], "seed": 1})
	for i in 4:
		await get_tree().physics_frame
	var e: Dictionary = m.enemies()[0]
	var rhino: Beast = e.f
	t.check(rhino.campaign_active() and rhino.target == m.me.f, "the campaign installed the real rhino callback")
	m.enemy_tactics.starts.clear()
	t.check(rhino._campaign_begin(), "first attack is accepted")
	t.eq(int(m.enemy_tactics.starts[m.me.f.get_instance_id()].actor), int(e.id), "window is charged to this target and records the rhino")
	t.check(not rhino._campaign_begin(), "second attempt observes the same window")
	m.queue_free()

func test_costume_follows_spawn_not_injury_triggered_orders() -> void:
	const Costume := preload("res://scripts/fighter/role_costume.gd")
	var m := _room()
	m.mode = "campaign"
	m.evolution = true
	var plain := m.enemy_spec({"e": "recruit"}, 0, 1)
	plain.pos = Vector3(0, 0.1, 3.4)
	plain.loadout.off = ""
	var buddy: Dictionary = m.spawn_fighter(plain)
	# Use the authored shields, independent of early campaign gear rolls.
	var guard: Dictionary
	for i in 2:
		var shield := m.enemy_spec({"e": "shieldbearer"}, i, 2)
		shield.loadout = {"main": "gladius", "off": "scutum", "armor": []}
		shield.pos = Vector3(0.5 + i, 0.1, 3.4)
		guard = m.spawn_fighter(shield)
	var duelist := _unit(m, "dimachaerus", Vector3(-4.0, 0.1, 11))
	t.eq(duelist.f.get_meta("role_costume", 0), Costume.FLANKER, "the specialist arrives dressed outside engagement range")
	var shirt: VoxelPart = duelist.f.torso
	var drawing = shirt.get_meta("role_drawing", null)
	t.check(is_instance_valid(drawing), "scarf is drawn before the first order")
	t.eq(m._spawn_msg(duelist).get("costume", 0), Costume.FLANKER, "the spawn also clothes the guest before snapshots")
	m.enemy_tactics.tick(1.0, 37, m.entities)
	buddy.f.blood = 40.0
	m.enemy_tactics.tick(1.3, 37, m.entities)
	t.eq(m.enemy_tactics.order_for(guard).get("role"), "shield_flank", "the injury changes the guard's order")
	t.check(not guard.f.torso.has_meta("role_drawing"), "the shield carrier did not get a new item of clothing")
	t.eq(shirt.get_meta("role_drawing", null), drawing, "the specialist retains the original mesh")
	var medic := _unit(m, "medicus", Vector3(-1, 0.1, 4))
	var leader := _unit(m, "champion", Vector3(-1, 0.1, 6))
	var other := _unit(m, "praetorian", Vector3(-1, 0.1, 8))
	t.eq(medic.f.get_meta("role_costume", 0), Costume.MEDIC, "healer arrives with pack")
	t.eq(leader.f.get_meta("role_costume", 0), Costume.CAPTAIN, "captain has a badge")
	t.eq(other.f.get_meta("role_costume", 0), 0, "second officer has no duplicate command badge")
	m.queue_free()

func test_costume_reaches_guest_before_first_snapshot() -> void:
	const Costume := preload("res://scripts/fighter/role_costume.gd")
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "role": "guest", "stage": 9, "evolution": true,
		"headless": true, "seed": 1, "decrees": [], "hazards": []})
	m.set_physics_process(false)
	var e: Dictionary = m.spawn_fighter({"id": 21, "kind": "bot", "team": 1, "name": "Test", "costume": Costume.FLANKER,
		"pos": Vector3(2, 0.1, 6), "loadout": {"main": "gladius"}})
	t.eq(e.f.get_meta("role_costume", 0), Costume.FLANKER, "honor the host assignment without simulating a role")
	t.check(e.f.torso.has_meta("role_drawing"), "the guest has the costume immediately")
	m.queue_free()

func test_a_rising_player_does_not_trigger_a_second_windup_from_the_leader() -> void:
	var m := _room()
	var front := _unit(m, "hoplite", Vector3(0, 0.1, 2))
	var a := m.enemy_tactics
	a.tick(1.0, 26, m.entities)
	var player: Fighter = m.me.f
	t.check(a.begin(front, player), "a normal attack is possible")
	player.state = "rising"
	player.kneeling = false
	a.tick(1.6, 26, m.entities)
	t.check(player.can_stand() and not a.begin(front, player), "the leader waits for the actual rise")
	t.eq(a.starts[player.get_instance_id()].at, 1.0, "a rejected attempt did not spend a start")
	player.state = "stand"
	a.tick(1.8, 26, m.entities)
	t.check(a.begin(front, player), "no extra invulnerability after standing up")
	m.queue_free()

func _bow_party(m: Match) -> Dictionary:
	var shooter: Dictionary = m.spawn_fighter({"kind": "remote", "peer": 77, "name": "Archer", "team": 0,
		"loadout": {"main": "bow"}, "pos": Vector3(2, 0.1, -5.25), "yaw": 0.0})
	var lead := _unit(m, "recruit", Vector3(0.0, 0.1, 1.5))
	var spare := _unit(m, "recruit", Vector3(2.0, 0.1, 4.0))
	m.mode = "campaign"
	m.evolution = true
	m.evolution_bout = 58
	m.role = "host"
	m.coop = true
	m.players_count = 2
	m.enemy_tactics = Tactics.new(m)
	return {"bow": shooter, "lead": lead, "spare": spare}

func test_party_diverts_one_free_melee_fighter_for_a_short_sprint() -> void:
	var m := _room()
	var group := _bow_party(m)
	var a := m.enemy_tactics
	var w: Weapon = group.bow.f.weapons.R
	var spare: Dictionary = group.spare
	a.tick(1.0, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "a bow on its own is no lure")
	w.set_meta("draw", 0.6)
	a.tick(1.25, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "ordinary one-second focus remains")
	a.tick(2.1, 16, m.entities)
	t.check(a.order_for(spare).target == m.me, "no early campaign diversion")
	a.tick(2.4, 17, m.entities)
	t.check(a.order_for(spare).target == m.me, "this detour is too long for a new squad")
	a.tick(2.7, 58, m.entities)
	t.check(a.order_for(spare).target == group.bow and a.order_for(spare).role == "pursuit", "the late squad sends its spare fighter")
	t.check(a.order_for(group.lead).target == m.me, "one guard remains on the front")
	var inp := {"mx": 0.0, "mz": 0.45}
	spare.bot._tactical_position(m._tactical_world(spare), group.bow.f, inp, 0.0)
	t.check(inp.get("sprint", false) and inp.mz == 1.0, "a pursuit uses normal sprint input")
	var end := float(a.order_for(spare).get("pursue_until", 0.0))
	a.tick(3.1, 58, m.entities)
	t.check(end > 3.1 and a.order_for(spare).get("pursue_until") == end, "repeated draws cannot extend the sprint")
	a.tick(5.5, 58, m.entities)
	t.check(a.order_for(spare).role != "pursuit" and a.next_pursuit > 5.5, "the whole squad waits before another attempt")
	m.queue_free()

func test_party_respects_visibility_rescues_and_attack_commitments() -> void:
	var m := _room()
	var group := _bow_party(m)
	var spare: Dictionary = group.spare
	var shooter: Dictionary = group.bow
	var a := m.enemy_tactics
	shooter.f.weapons.R.set_meta("nock", 0.5)
	m._map_obs = [{"min": Vector2(-3, -3), "max": Vector2(3, -2)}]
	a.tick(1.0, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "no pursuit through a wall")
	m._map_obs.clear()
	m.throwables.zones.append({"type": "smoke", "p": shooter.f.torso.global_position, "r": 1.5, "t": 3.0})
	a.tick(2.1, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "no pursuit through smoke")
	m.throwables.zones.clear()
	shooter.lift_target = m.me.id
	a.tick(2.4, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "no extra pressure during a rescue")
	shooter.erase("lift_target")
	spare.bot.state = "attack"
	a.tick(2.7, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "a windup stays on its target")
	spare.bot.state = "guard"
	spare.f.kick_timer = 0.3
	a.tick(3.0, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "a committed kick is not redirected")
	spare.f.kick_timer = 0.0
	a.begin(group.lead, shooter.f)
	a.tick(3.3, 58, m.entities)
	t.check(a.order_for(spare).target == m.me, "an archer under attack draws no extra pressure")
	a.tick(4.2, 58, m.entities)
	a.tick(4.5, 58, m.entities)
	t.check(a.order_for(spare).role == "pursuit", "a visible recent release draws a free runner")
	m.me.f.teleport(Vector3(2, 0.1, 2.5))
	a.tick(4.8, 58, m.entities)
	t.check(a.order_for(spare).role != "pursuit", "a defender can intercept the sprint")
	m.evolution_bout = 60
	t.check(not Tactics.new(m).party_pressure, "the gate's actual boss card is exempt")
	m.evolution_bout = 58
	m.evolution = false
	t.check(not Tactics.new(m).party_pressure, "classic campaign is unchanged")
	m.evolution = true
	m.role = "guest"
	t.check(not Tactics.new(m).party_pressure, "guests do not issue orders")
	m.queue_free()

func test_party_with_several_bows_has_one_shared_pursuit() -> void:
	var m := _room()
	var group := _bow_party(m)
	m.me.f.teleport(Vector3(0, 0.1, -9))
	group.lead.f.teleport(Vector3(-2, 0.1, 4))
	group.bow.f.weapons.R.set_meta("draw", 0.8)
	for count in [3, 4]:
		var partner: Dictionary = m.spawn_fighter({"kind": "remote", "peer": 77 + count, "name": "Guest",
			"team": 0, "loadout": {"main": "bow"}, "pos": Vector3(-2 if count == 3 else -6, 0.1, -5.25), "yaw": 0.0})
		partner.f.weapons.R.set_meta("draw", 0.7)
		m.players_count = count
		var a := Tactics.new(m)
		a.tick(2.0, 58, m.entities)
		var runners := a.orders.values().filter(func(o): return o.role == "pursuit")
		t.eq(runners.size(), 1, "one runner for the whole squad against %d players" % count)
		t.check(a.order_for(group.lead).target != a.order_for(group.spare).target, "keep separate assignments")
		if not runners.is_empty():
			var runner: Dictionary = group.lead if a.order_for(group.lead).role == "pursuit" else group.spare
			a.observe_target(runner, m.me)
			t.check(a.order_for(runner).role != "pursuit" and not a.order_for(runner).has("pursue_until"), "new target inherits no extra sprint")
	m.queue_free()

func _shield_lane(m: Match) -> Dictionary:
	m.me.f.teleport(Vector3(-9, 0.1, -6))
	var shooter: Dictionary = m.spawn_fighter({"kind": "remote", "peer": 77, "name": "Archer", "team": 0,
		"loadout": {"main": "bow"}, "pos": Vector3(0, 0.1, -4), "yaw": 0.0})
	var guard := _unit(m, "shieldbearer", Vector3(0, 0.1, 5))
	m.mode = "campaign"
	m.evolution = true
	m.evolution_bout = 58
	m.role = "host"
	m.coop = true
	m.players_count = 2
	m.enemy_tactics = Tactics.new(m)
	return {"guard": guard, "shooter": shooter}

func test_party_shield_needs_a_visible_draw_and_drops_after_release() -> void:
	var m := _room()
	var lane := _shield_lane(m)
	var e: Dictionary = lane.guard
	var w: Weapon = lane.shooter.f.weapons.R
	var a := m.enemy_tactics
	w.set_meta("draw", 0.7)
	a.tick(1.0, 16, m.entities)
	t.check(not a.order_for(e).has("bow_seen"), "no early guard order")
	m.throwables.zones.append({"type": "smoke", "p": lane.shooter.f.torso.global_position, "r": 1.5, "t": 3.0})
	a.tick(1.25, 17, m.entities)
	t.check(not a.order_for(e).has("bow_seen"), "no sight through smoke")
	m.throwables.zones.clear()
	a.tick(1.5, 17, m.entities)
	t.check(not a.order_for(e).has("bow_seen"), "the partner still has his attention after the smoke")
	a.tick(2.5, 17, m.entities)
	t.check(a.order_for(e).has("bow_seen") and not a.order_for(e).has("cover_until"), "recognition takes time")
	a.tick(3.0, 17, m.entities)
	var world := m._tactical_world(e)
	var normal := {"mx": 0.1, "mz": 0.6, "off": {"x": -0.28, "y": 0.27}}
	var raised := normal.duplicate(true)
	e.bot._tactical_position(world, lane.shooter.f, raised, 0.0)
	t.check(raised.off.y > 0.6 and raised.off.x > 0.0, "a trained guard covers his face")
	e.f.arm.L.fore.fractured = true
	e.bot._tactical_position(world, lane.shooter.f, normal, 0.0)
	t.check(normal.off.y == 0.27, "a broken arm cannot raise the shield")
	raised.off = normal.off
	t.eq(raised, normal, "only the shield mark changed")
	e.f.arm.L.fore.fractured = false
	w.set_meta("draw", 0.0)
	w.set_meta("nock", 0.8)
	a.tick(3.25, 17, m.entities)
	t.check(a.order_for(e).has("cover_until"), "already raised for the arrow in flight")
	a.tick(3.75, 17, m.entities)
	t.check(not a.order_for(e).has("cover_until"), "reloading cannot renew cover")
	w.set_meta("draw", 0.9)
	a.tick(4.0, 17, m.entities)
	a.tick(6.1, 17, m.entities)
	t.check(not a.order_for(e).has("cover_until"), "a held draw cannot pin the guard")
	m.queue_free()

func test_party_shield_intercepts_a_frontal_arrow_with_its_actual_geometry() -> void:
	var m := _room()
	var lane := _shield_lane(m)
	var e: Dictionary = lane.guard
	var guard: Fighter = e.f
	var shooter: Fighter = lane.shooter.f
	shooter.weapons.R.set_meta("draw", 0.8)
	var dt := 1.0 / 120.0
	for i in 120:
		m.enemy_tactics.tick(i * dt, 58, m.entities)
		shooter.control(dt, {})
		guard.control(dt, e.bot.update(dt, shooter, m._tactical_world(e)))
		await get_tree().physics_frame
	t.check(m.enemy_tactics.order_for(e).has("cover_until"), "the shield is actually raised when the arrow lands")
	var dir := (guard.head.global_position - shooter.head.global_position).normalized()
	var point := guard.head.global_position - dir * guard.head.half_ext.z
	var impact := []
	m.combat.hit.connect(func(h): impact.append(h.res))
	m.throwables._dart("pot_arrow", point, shooter, dir, guard, guard.head, 1.0)
	t.check(impact.size() == 1 and impact[0].get("blocked", false), "the real shield catches a frontal shot")
	t.check(guard.head.bleed == 0.0 and guard.head.stuck.is_empty(), "the covered face is untouched")
	m.queue_free()

func test_interrupted_bot_resets_its_plan_without_reserving_the_lane() -> void:
	var m := _room()
	var archer := _unit(m, "sagittarius", Vector3(0.0, 0.1, 8.0))
	var w: Weapon = archer.f.weapons.R
	m.enemy_tactics.tick(1.0, 37, m.entities)
	archer.f.daze(0.25)
	archer.bot.draw_t = 1.3
	w.set_meta("draw", 0.95)
	var inp := {"tactical_bow":m.me.f, "tactical_bow_release":true, "tactical_bow_draw":1.3}
	m.throwables._draw_bow(archer, w, inp, Match.TICK)
	t.eq([archer.bot.draw_t, w.get_meta("draw")], [0.0, 0.0], "the archer must start a new draw")
	t.check(m.enemy_tactics.arrow_ready(m.me.f) and m.items.list.is_empty(), "no projectile took the lane")
	w.set_meta("nock", 0.5)
	archer.bot.draw_t = -0.3
	m.throwables._draw_bow(archer, w, {"power":true}, Match.TICK)
	t.check(float(w.get_meta("nock")) > 0.0 and float(w.get_meta("nock")) < 0.5, "prior reload keeps ticking")
	t.eq(archer.bot.draw_t, -0.3, "interruption cannot skip a prior shot delay")
	m.queue_free()
