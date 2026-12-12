extends Node

var t

func _ring() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "headless": true, "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": []})
	return m

func _beast(m: Match, species: String, boss := true) -> Beast:
	var spec := m.enemy_spec({"beast": species, "boss": boss}, 0, 1)
	var e = m.spawn_beast(spec)
	var f: Beast = e.f
	f.target = m.me.f
	return f

func test_a_boss_bite_warns_before_contact_and_a_miss_leaves_an_opening() -> void:
	var m := _ring()
	var lion := _beast(m, "lion")
	t.eq(lion.boss_phase, 1, "a registered boss starts in phase one")
	lion._strike(lion.head, 0.35, 1.0)
	t.eq(lion.boss_warn_kind, "bite", "the existing wind-up announces the bite")
	t.check(lion.boss_warn_t >= 0.5 and not lion.strikes_with(lion.head), "the boss cannot hit before its tells are shown")
	lion._tick_strikes(0.56)
	t.check(lion.strikes_with(lion.head), "the bite can hit after the wind-up")
	var leg: VoxelPart = lion.by_name.legFL
	t.check(not lion._ready_to_strike(leg), "other attacks wait for the result")
	lion._boss_attack_tick(1.2)
	t.check(lion.boss_open_t > 0.75 and not lion.strikes_with(lion.head) and not lion._ready_to_strike(leg), "the miss opens the boss and blocks new attacks")
	var plain := _beast(m, "lion", false)
	plain._strike(plain.head, 0.35, 1.0)
	t.check(plain.boss_phase == 0 and plain.strikes_with(plain.head) and not plain.boss_attack_live(), "a normal lion retains its original strike timing")

func test_phase_three_keeps_even_a_landed_blow_punishable() -> void:
	var m := _ring()
	var hound := _beast(m, "cerberus")
	hound._strike(hound.head, 0.35, 1.0)
	hound.boss_contact += 1
	hound._boss_attack_tick(1.2)
	t.eq(hound.boss_open_t, 0.0, "a landed first-phase bite does not grant the full counter window")
	hound.boss_warn("", 0.0)
	hound.boss_phase = 3
	hound._strike(hound.head, 0.35, 1.0)
	hound.boss_contact += 1
	hound._boss_attack_tick(1.2)
	t.check(hound.boss_open_t > 0.4, "fury exposes the boss after a landed bite as well")

func test_hydra_and_cerberus_use_staggered_heads_in_phase_two() -> void:
	var m := _ring()
	for kind in ["hydra", "cerberus"]:
		var f := _beast(m, kind)
		f.boss_phase = 2
		var lead: VoxelPart = f.heads[0]
		f._strike(lead, 0.5, 1.0)
		f._boss_following_head(lead, f.torso.global_position)
		var followers: Array = f.heads.filter(func(h): return h != lead and f.wind.has(h))
		t.eq(followers.size(), 1, "only one other head joins the %s's strike" % kind)
		if not followers.is_empty():
			t.check(float(f.wind[followers[0]]) > float(f.wind[lead]) + 0.2, "the second head has its own wind-up")

func test_breath_and_volley_are_telegraphed_and_ranged_misses_recover() -> void:
	var m := _ring()
	var dragon := _beast(m, "dragon")
	dragon.ai.mode = "breathe"
	dragon.ai.t = 0.7
	dragon._boss_mode_warning(Vector3.FORWARD)
	t.eq(dragon.boss_warn_kind, "breath", "the fire preview starts at breath preparation")
	dragon._boss_attack_tick(2.0)
	t.check(dragon.boss_open_t == 0.0, "the stream can still reach the target after loading")
	dragon._boss_attack_tick(1.5)
	t.check(dragon.boss_open_t > 0.0, "a dodged breath exposes the dragon")
	var manticore := _beast(m, "manticore")
	manticore._start_volley()
	t.eq(manticore.boss_warn_kind, "volley", "the tail volley has a distinct warning")
	t.check(not manticore._boss_can_start(), "the volley cannot run concurrently with a bite")

func test_a_charger_and_a_flyer_advertise_their_attack() -> void:
	var m := _ring()
	var bull := _beast(m, "bull")
	bull.ai.t = 0.2
	bull._boss_mode_warning(Vector3.FORWARD)
	t.check(bull.boss_warn_kind == "charge" and bull.ai.t >= 0.55, "an initial charge cannot skip its warning")
	var griffin := _beast(m, "griffin")
	griffin.ai.mode = "swoop"
	griffin.ai.swoop_kind = "dive"
	griffin._boss_mode_warning(Vector3.FORWARD)
	t.check(griffin.boss_warn_kind == "dive" and griffin.ai.swoop_wind >= 0.6, "a flyer winds up before coming down")

func test_a_living_boss_opens_after_a_pounce_the_player_evades() -> void:
	var m := _ring()
	var lion := _beast(m, "lion")
	var player: Fighter = m.me.f
	lion.teleport(Vector3(0.0, 0.0, -8.0))
	player.teleport(Vector3(0.0, 0.0, 6.0))
	lion.ai.mode = "crouch"
	lion.ai.t = 0.2
	for step in 10:
		await get_tree().physics_frame
		if lion.boss_warn_kind == "pounce":
			break
	t.check(lion.boss_warn_kind == "pounce" and lion.ai.mode == "crouch", "the match exposes the crouch before starting the charge")
	player.teleport(Vector3(-10.0, 0.0, -8.0))
	for step in 440:
		await get_tree().physics_frame
		if lion.boss_open_t > 0.0:
			break
	t.check(lion.boss_open_t > 0.0 and lion.boss_contact == 0,
		"a player who dodges the warned attack gets a counter window (open %.2f, contacts %d, mode %s)" % [lion.boss_open_t, lion.boss_contact, lion.ai.mode])
