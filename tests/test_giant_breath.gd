extends Node

var t

func test_a_giants_wind_scales_with_size_and_keeps_one_blow_in_reserve() -> void:
	var f := Fighter.new()
	for size in [2.0, 4.0]:
		f.S = size
		f.stamina = 100.0
		f.spend_breath(40.0)
		t.check(is_equal_approx(f.stamina, 100.0 - 40.0 / size), "the same effort costs less breath of a larger giant")
		f.spend_breath(600.0)
		t.eq(f.stamina, Fighter.GIANT_BLOW_RESERVE, "a single drain cannot empty the giant's reserve")
	f.S = 1.0
	f.stamina = 25.0
	f.spend_breath(10.0)
	t.eq(f.stamina, 15.0, "a human still spends the original amount")
	f.spend_breath(20.0)
	t.eq(f.stamina, 0.0, "a human can still run out of breath")
	f.S = 4.0
	f.player = true
	f.stamina = 25.0
	f.spend_breath(30.0)
	t.eq(f.stamina, 0.0, "a player made large by a decree keeps normal discrete breath rules")
	f.free()

func _training() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "headless": true, "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3.ZERO)
	return m

func test_a_winded_titan_starts_a_blow_but_cannot_spam_shoves() -> void:
	var m := _training()
	var e: Dictionary = m.spawn_fighter(m.enemy_spec({"e": "titan", "boss": true}, 0, 1))
	var f: Fighter = e.f
	var bot: Bot = e.bot
	f.teleport(Vector3(0, 0, 0.85 * f.S))
	f.yaw = PI
	f.stamina = 45.0
	t.check(m.social.shove(e), "a giant with wind to spare shoves")
	t.check(is_equal_approx(f.stamina, 45.0 - 8.0 / f.S), "a giant's shove spends the reduced cost")
	t.check(not m.social.shove(e), "a repeated shove still has its cooldown")
	f.shove_cool = 0.0
	f.shove_t = 0.0
	f.spend_breath(600.0)
	t.check(not m.social.shove(e), "a giant cannot spend the last blow on a spacing shove")
	m.me.f.state = "stand"
	bot.think = 0.0
	bot.update(1.0 / 120.0, m.me.f)
	t.eq(bot.state, "attack", "the armed bot starts a weapon attack exactly at the reserve")
	e.erase("bot")
	e.drive = func(_e): return {"mz": 1.0, "sprint": true, "power": true}
	for step in 16:
		await get_tree().physics_frame
		t.check(f.stamina >= Fighter.GIANT_BLOW_RESERVE, "continuous exertion cannot cut into the reserve")

func test_a_winded_colossus_can_choose_an_unarmed_blow() -> void:
	var m := _training()
	var e: Dictionary = m.spawn_fighter(m.enemy_spec({"e": "giant", "boss": true}, 0, 1))
	var f: Fighter = e.f
	var bot: Bot = e.bot
	f.teleport(Vector3(0, 0, 0.65 * f.S))
	f.yaw = PI
	f.spend_breath(600.0)
	bot.think = 0.0
	bot.boulder_t = 5.0
	bot._colossus(1.0 / 120.0, m.me.f, m.me.f.torso.global_position, 0.65 * f.S, {})
	t.check(not bot.cmove.is_empty(), "the colossus starts a close attack at the reserve")
