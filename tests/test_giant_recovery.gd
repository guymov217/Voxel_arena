extends Node

var t
const STEP := 1.0 / 120.0

func _player() -> Fighter:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var f := w.fighter(Vector3.ZERO, 0.0, {})
	f.player = true
	return f

func _attacker() -> Fighter:
	var f := Fighter.new()
	add_child(f)
	f.team = 1
	f.S = 3.0
	f.is_bot = true
	return f

func _just_stood(f: Fighter) -> void:
	f.fall(0.0, true)
	f.control(STEP, {})
	f.rise_t = 1.0
	f.control(STEP, {})

func test_repeated_giant_knockdowns_do_not_restart_the_fall_or_the_rise() -> void:
	var f := _player()
	var giant := _attacker()
	var by_giant := f.giant_hit_from(giant)
	t.check(by_giant and f.knock_down(0.45, true, by_giant), "a giant's first blow still fells the player")
	var original_timer := f.down_timer
	f.knock_down(1.8, true, by_giant)
	t.eq(f.down_timer, original_timer, "another hit while down leaves the existing timer alone")
	for step in 320:
		f.control(STEP, {})
		if step % 6 == 0:
			f.knock_down(1.8, true, by_giant)
		if f.state == "stand":
			break
		await get_tree().physics_frame
	t.eq(f.state, "stand", "the player gets back up under repeated knockdown attempts")
	t.check(not f.knock_down(1.8, true, by_giant), "the giant cannot instantly put the player down again")
	f.time += Fighter.GIANT_STAND_GRACE + STEP
	t.check(f.knock_down(1.8, true, by_giant), "the giant can knock the player down again after the brief grace")

func test_giant_recovery_does_not_protect_against_damage_disability_or_limp() -> void:
	var f := _player()
	var giant := _attacker()
	_just_stood(f)
	t.eq(f.state, "stand", "the player is within the standing grace")
	var blow := {"impulse": 45.0, "hardness": 0.8, "point": f.torso.global_position, "dir": Vector3.BACK, "by_giant": f.giant_hit_from(giant)}
	f.stagger = 0.9
	var hp := f.torso.hp
	var res := f.apply_hit(f.torso, blow)
	t.check(res.dmg > 0.0 and f.torso.hp < hp and f.state == "stand", "the giant's hit damages and staggers without restarting a fall")
	f.limp = true
	f.control(STEP, {})
	t.eq(f.state, "down", "the player can still choose to go limp")
	f.limp = false
	_just_stood(f)
	f.blood = 10.0
	f.control(STEP, {})
	t.eq(f.state, "down", "actual incapacity still puts the player down")
	f.blood = 100.0
	_just_stood(f)
	f.torso.hp = 1.0
	f.apply_hit(f.torso, blow)
	t.eq(f.state, "dead", "a lethal giant attack still kills during the grace")

func test_size_alone_does_not_protect_against_another_player() -> void:
	var f := _player()
	var other := _attacker()
	other.is_bot = false
	other.player = true
	_just_stood(f)
	t.check(not f.giant_hit_from(other), "a human-controlled opponent never qualifies as a giant foe")
	t.check(f.knock_down(1.0, true, f.giant_hit_from(other)), "a PvP knockdown can still interrupt recovery")

func test_local_autopilot_gets_the_same_finite_recovery_window() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "headless": true, "autopilot": true, "training": {"enemy": "none", "immortal": false}})
	var f: Fighter = m.me.f
	var giant := _attacker()
	var by_giant := f.giant_hit_from(giant)
	t.check(m.me.has("bot") and by_giant, "the local benchmark pilot is treated as the player")
	f.fall(0.0, true)
	f.control(STEP, {})
	t.eq(f.state, "rising", "the local pilot starts getting up")
	t.check(not f.knock_down(1.8, true, by_giant), "the giant cannot interrupt the start of this rise")
	f.time += Fighter.GIANT_RISE_GRACE + STEP
	t.check(f.knock_down(1.8, true, by_giant), "a stalled rise does not extend the window indefinitely")

func test_a_fresh_giant_hit_cannot_interrupt_the_first_frame_of_a_rise_with_stun() -> void:
	var f := _player()
	f.fall(0.0, true)
	f.control(STEP, {})
	t.eq(f.state, "rising", "the player has begun the rise")
	f.note_jolt(true)
	f.concussion = 1.0
	f.control(STEP, {})
	t.eq(f.state, "rising", "a temporary stun from a giant cannot restart the fall")
	f.concussion = 1.0
	f.note_jolt(false)
	f.control(STEP, {})
	t.eq(f.state, "down", "a different source can still stun the player")

func test_a_boulder_cannot_reset_a_recovery() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:giant", "immortal": false}, "headless": true})
	var f: Fighter = m.me.f
	var g: Fighter = m.enemies()[0].f
	_just_stood(f)
	var arm: VoxelPart = f.by_name.forearmL
	m.throwables.explode("boulder", arm.global_position, g, Vector3.DOWN, f, arm)
	t.check(f._recent_giant_jolt() and f.state == "stand", "Polyphemus's projectile uses the same protection as a melee hit")

func test_the_old_stun_cannot_knock_the_player_down_after_the_window_expires() -> void:
	var f := _player()
	f.fall(0.0, true)
	f.control(STEP, {})
	f.time += Fighter.GIANT_RISE_GRACE - 0.05
	f.note_jolt(true)
	f.concussion = 1.0
	f.rise_t = 1.0
	f.control(STEP, {})
	t.eq(f.state, "stand", "even a slow recovery finishes")
	f.time += 0.3
	t.check(not f.knock_down(1.0, true, true), "the standing half-second starts on the actual rise")
	f.time += 0.3
	f.control(STEP, {})
	t.eq(f.state, "stand", "the old hit cannot cause another fall without a new impact")
	t.check(f.knock_down(1.0, true, true), "a new hit can now fell the player")

func test_repeated_stuns_cannot_block_the_start_of_the_rise() -> void:
	var f := _player()
	f.fall(0.2, true)
	for step in 30:
		f.note_jolt(true)
		f.concussion = 1.0
		f.control(STEP, {})
	t.eq(f.state, "rising", "temporary stun lets the original countdown finish")
	f.brain_floor = 0.9
	f.control(STEP, {})
	t.eq(f.state, "down", "permanent injury still prevents standing")

func _torso_damage(f: Fighter, from_giant: bool) -> float:
	var hit := {"impulse": 7.0, "hardness": 0.7, "type": "blunt",
		"point": f.torso.global_position, "dir": Vector3.BACK, "by_giant": from_giant}
	return f.apply_hit(f.torso, hit).dmg

func test_followup_damage_is_reduced_only_for_a_recovering_player() -> void:
	var f := _player()
	f.sturdy_arms = true
	var normal := _torso_damage(f, false)
	t.check(is_equal_approx(_torso_damage(f, true), 0.65 * normal), "a giant's trunk hit has less chance to disable both legs")
	f.fall(1.8, true)
	t.check(is_equal_approx(_torso_damage(f, true), 0.4 * normal), "a follow-up still deals damage")
	t.check(is_equal_approx(_torso_damage(f, false), normal), "another player's hit has its ordinary force")
	f.blood = 10.0
	t.check(is_equal_approx(_torso_damage(f, true), normal), "a fighter unable to get up does not receive indefinite damage reduction")
	f.blood = 100.0
	f.limp = true
	t.check(is_equal_approx(_torso_damage(f, true), normal), "choosing to go limp cannot reduce incoming hits")
	f.limp = false
	f.sturdy_arms = false
	t.check(is_equal_approx(_torso_damage(f, true), normal), "Extreme keeps full damage")

func test_slow_rise_does_not_soften_an_incoming_hit() -> void:
	var f := _player()
	f.fall(0.0, true)
	f.control(STEP, {})
	f.time += Fighter.GIANT_RISE_GRACE + STEP
	t.check(not f._recovering_from_fall(), "a stalled rise still expires")
	f.rise_t = 1.0
	f.control(STEP, {})
	t.check(f.just_stood_from_fall() and not f._recovering_from_fall(), "waiting to aim is separate from damage protection")
	t.check(f.knock_down(1.1, true, true), "an incoming hit can still knock the player down")

func test_a_voluntary_kneel_does_not_refresh_giant_recovery() -> void:
	var f := _player()
	_just_stood(f)
	f.time += Fighter.GIANT_STAND_GRACE + STEP
	f.control(STEP, {"kneel": true})
	t.check(f.kneeling, "the player knelt voluntarily")
	f.rise_t = 1.0
	f.control(STEP, {})
	t.eq(f.state, "stand", "the player stood from the voluntary kneel")
	t.check(not f.just_stood_from_fall() and f.knock_down(1.1, true, true), "kneeling cannot be used to buy recovery")
