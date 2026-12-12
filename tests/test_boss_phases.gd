extends Node
## Match owns opt-in and presentation. A boss uses the same vitality as the
## health plate, including cumulative injuries, rather than a second HP bar.

var t

func _arena(who := "none") -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": who, "immortal": false, "respawn": false},
		"headless": true, "seed": 13, "decrees": [], "hazards": []})
	return m

func test_only_the_boss_in_a_mixed_group_gets_phases() -> void:
	var m := _arena()
	for is_boss in [false, true]:
		var f: Fighter = m.spawn_fighter(m.enemy_spec({"e": "champion", "boss": is_boss}, 0, 1)).f
		var b: Beast = m.spawn_beast(m.enemy_spec({"beast": "lion", "boss": is_boss}, 0, 1)).f
		for foe in [f, b]:
			t.eq(foe.boss_phase, int(is_boss), "phase one is exclusive to bosses")
			foe.blood = 34.0
			t.eq(foe.boss_step(0.01), is_boss, "a hard hit can cross both thresholds at once")
			t.eq(foe.boss_phase, 3 if is_boss else 0, "no intermediate phase or escort buff")
		if is_boss:
			t.eq([f.boss_key, b.boss_key], ["champion", "lion"], "stable identifiers without matching displayed names")
	t.eq(m.me.f.boss_phase, 0, "the player is never opted in")

func test_live_phase_boundaries_and_no_retrigger_on_healing() -> void:
	var m := _arena("foe:talos")
	var f: Fighter = m.enemies()[0].f
	t.eq(f.boss_phase, 1, "start in the first phase")
	f.blood = 70.1
	t.check(not f.boss_step(0.01), "still above the threshold")
	f.blood = 70.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.eq(f.boss_phase, 2, "the match advances the phase on the host")
	f.blood = 100.0
	t.check(not f.boss_step(0.01) and f.boss_phase == 2, "healing never replays phase two")
	f.torso.hp = 35.0
	t.check(not f.boss_step(0.01, false), "a guest waits for its authoritative status")
	t.check(f.boss_step(0.01) and f.boss_phase == 3, "the torso can trigger fury even with full blood")
	t.check(not f.boss_step(0.01), "phase effects fire once")

func test_the_practice_troll_gets_the_moves_without_boss_defences() -> void:
	var m := _arena("foe:troll")
	var f: Fighter = m.enemies()[0].f
	t.eq(f.boss_key, "troll", "practice encounter")
	t.eq(f.boss_phase, 1, "the Troll also shows the attack tell")
	t.check(not f.boss and is_equal_approx(float(f.mods.blow), 0.75), "the new blow multiplier, no additional armour")
	var boss := m.enemy_spec({"e": "troll", "boss": true}, 0, 1)
	var escort := m.enemy_spec({"e": "troll"}, 0, 1)
	t.check(is_equal_approx(float(boss.mods.blow), 0.75), "the same multiplier on a Troll boss")
	t.check(is_equal_approx(float(escort.mods.blow), 0.58), "the ordinary Troll keeps its original strength")

func test_a_dummy_never_telegraphs_discarded_attacks() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:cyclops", "behaviour": "still"}, "headless": true})
	t.eq(m.enemies()[0].f.boss_phase, 0, "a stationary dummy has no attack gauge")

func test_the_backswing_cannot_hit_before_the_warning_ends() -> void:
	var m := _arena("foe:talos")
	var f: Fighter = m.enemies()[0].f
	var w: Weapon = f.weapons.R
	var victim: VoxelPart = m.me.f.torso
	var g := {"att": w, "vic": victim, "J": 10.0, "rank": 0, "type": "blunt",
		"mat": "steel", "box": {}, "p": victim.global_position}
	w.linear_velocity = Vector3.RIGHT * 9.0
	m.combat.vel[w.get_instance_id()] = [w.linear_velocity, Vector3.ZERO]
	f.boss_warn("chop", 0.6)
	t.check(m.combat._blow(g).is_empty(), "no early hit even if the backswing touches the player")
	f.boss_step(0.61)
	t.check(not m.combat._blow(g).is_empty(), "the same physical contact deals damage after release")
	m.combat.cool.clear()
	f.boss_open(0.9)
	t.check(m.combat._blow(g).is_empty(), "lowering the mace does not punish a counter")

func test_warning_cancellation_expiry_and_disabling_injuries() -> void:
	var m := _arena("foe:cyclops")
	var f: Fighter = m.enemies()[0].f
	var calls := []
	f.boss_warning.connect(func(who): calls.append(who.boss_warn_kind))
	f.boss_warn("sweep", 0.7)
	f.boss_warn("gaze", 0.0)
	f.boss_step(0.3)
	t.check(f.boss_warn_kind == "sweep" and is_equal_approx(f.boss_warn_t, 0.4), "unrelated cancellation ignored")
	f.boss_step(0.41)
	t.eq([f.boss_warn_t, f.boss_warn_len, f.boss_warn_kind], [0.0, 0.0, ""], "no stale warning")
	f.boss_open(1.2)
	f.boss_warn("chop", 0.5)
	t.eq(calls, ["sweep"], "an opening cannot sound the next warning")
	f.boss_step(1.21)
	f.boss_warn("chop", 0.5)
	t.eq(calls, ["sweep", "chop"], "the next attack can now start")
	f.petrified = true
	f.boss_step(0.1)
	t.eq([f.boss_warn_kind, f.boss_open_t], ["", 0.0], "a statue cannot attack")
	f.petrified = false
	f.boss_open(1.2)
	f.die("wounds")
	t.eq(f.boss_open_t, 0.0, "death cancels presentation immediately")

func _contact(f: Fighter, held: bool) -> float:
	return f.apply_hit(f.torso, {"type": "blunt", "impulse": 5.0, "weapon": true, "hand": 5.0,
		"thrown": not held, "point": f.torso.global_position, "dir": Vector3.BACK, "hardness": 0.7}).dmg

func test_only_a_melee_counter_in_the_last_phase_gets_the_bonus() -> void:
	var m := _arena("foe:cyclops")
	var f: Fighter = m.enemies()[0].f
	f.boss_phase = 2
	f.boss_open(0.75)
	var early := _contact(f, true)
	f.boss_phase = 3
	var counter := _contact(f, true)
	var ranged := _contact(f, false)
	f.boss_step(0.8)
	t.check(early > 0.0 and is_equal_approx(counter, early * 1.25), "fury exposes a weakness")
	t.check(is_equal_approx(early, _contact(f, true)), "the bonus ends with the opening")
	t.check(is_equal_approx(ranged, _contact(f, false)), "thrown attacks are unchanged")
