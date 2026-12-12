extends Node

var t

func _room() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3})
	m.set_physics_process(false)
	m.me.f.teleport(Vector3.ZERO)
	return m

func _mammoth(m: Match) -> Beast:
	var b: Beast = m.spawn_beast({"beast": "mammoth", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 3), "yaw": PI}).f
	b.target = m.me.f
	b.boss_phase = 1
	b.campaign_injury = true
	return b

func test_mammoth_lines_up_a_working_tusk_and_commits_to_it() -> void:
	var m := _room()
	var b := _mammoth(m)
	var left: Vector3 = b.by_name.tuskTipL.global_position
	var right: Vector3 = b.by_name.tuskTipR.global_position
	t.eq(b._mammoth_gore_side(left), 1.0, "lining up the left tusk turns the head right")
	t.eq(b._mammoth_gore_side(right), -1.0, "lining up the right tusk turns the head left")
	b.ai.gore_side = b._mammoth_gore_side(left)
	b.ai.gore = true
	b._strike(b.head, 0.5, 1.5, [b.head, Vector3.UP])
	t.check(b.boss_warn_t > 0.0 and not b.strikes_with(b.by_name.tuskTipL), "the warning precedes the attack")
	b.by_name.tuskMidL.hanging = true
	b._tick_strikes(0.01)
	t.check(not b.strikes.has(b.head) and not b.pending.has(b.head) and b.boss_warn_t == 0.0,
		"a lost tusk cancels the announced lunge instead of redirecting it")
	t.eq(b._mammoth_gore_side(left), -1.0, "next time only the intact side is available")
	m.queue_free()

func test_mammoth_without_a_working_tusk_can_still_stamp() -> void:
	var m := _room()
	var b := _mammoth(m)
	b.by_name.tuskL.severed = true
	b.by_name.tuskTipR.hp = 0.0
	t.check(b.horn_fn() > 0.2, "there is still enough ivory to pass the aggregate horn check")
	b._abilities(0.01, m.me.f, Vector3.FORWARD, 3.0, PI)
	t.check(not b.strikes.has(b.head) and b.boss_warn_t == 0.0, "neither disconnected nor ruined tips start a gore")
	b.ai.bite_cool = 0.0
	b.control(1.0 / 120.0)
	t.check(b._stomping(), "the forefeet remain available at close range")
	m.queue_free()
