extends Node
## Advance just the gaze clock so the fighters stay exactly on or off the announced line.

var t
const DT := 1.0 / 120.0

func _bout(phase: int, kind := "medusa", off := "") -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5,
		"loadout": {"main": "gladius", "off": off}, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3.ZERO)
	var e: Dictionary
	if kind in ["basilisk", "griffin", "phoenix"]:
		e = m.spawn_beast({"beast": kind, "team": Match.ENEMY_TEAM, "boss": true, "pos": Vector3(0, 0.1, 5), "yaw": PI})
	else:
		var spec := m.enemy_spec({"e": kind, "boss": phase > 0}, 0, 1)
		spec.pos = Vector3(0, 0.1, 5)
		spec.yaw = PI
		e = m.spawn_fighter(spec)
	if phase > 0:
		t.eq(e.f.boss_key, kind, "the match identifies this boss's stare")
		t.eq(e.f.boss_phase, 1, "the boss starts in its first phase")
		e.f.boss_phase = phase
	m.gaze.update(0.0)
	m.gaze.states[e.id].t = 0.0
	return m

func test_wing_gust_reserves_the_warning_and_opens_only_on_a_miss() -> void:
	for species in ["griffin", "phoenix"]:
		var m := _bout(2, species)
		var f: Beast = m.enemies()[0].f
		# Advance only the cast. Before their first physics step the flyers'
		# necks have not yet turned towards the target.
		var eye := Gaze.eye_of(f)
		m.me.f.torso.global_position = eye[0] + eye[1] * 3.0
		f.boss_open(0.3)
		m.gaze.update(DT)
		t.eq(f.boss_warn_kind, "", "no gust during a counter window")
		f.boss_step(0.31)
		m.gaze.update(DT)
		t.eq(f.boss_warn_kind, "gust", "the wing animation has a matching HUD cue")
		t.check(not f._boss_can_start(), "no pounce during the gust")
		if species == "phoenix":
			m.me.f.teleport(Vector3(10.0, 0.0, 0.0))
		m.gaze.update(1.11)
		t.eq(f.boss_open_t > 0.0, species == "phoenix", "evading the cone earns a counter")
		t.check(f.boss_warn_kind.is_empty() and not f.has_meta("gaze_held"), "wings released")
		m.free()

func test_medusa_locks_in_each_phase_and_leaves_time_to_step_out() -> void:
	for phase in [1, 2, 3]:
		var m := _bout(phase)
		var e = m.enemies()[0]
		var st: Dictionary = m.gaze.states[e.id]
		m.gaze.update(DT)
		var wind: float = [1.7, 1.5, 1.3][phase - 1]
		t.eq(e.f.boss_warn_kind, "gaze", "the boss warning starts with the visible line")
		t.eq(e.f.boss_warn_len, wind, "phase %d announces the whole wind-up" % phase)
		var line: Vector3 = st.d
		e.f.boss_phase = 3
		m.gaze.update(wind - DT)
		t.eq(m.me.f.stone_n, 0, "a phase change cannot shorten the warning")
		m.gaze.update(2.0 * DT)
		t.eq(st.phase, "hold", "the line lands on the waiting fighter")
		t.eq(e.f.boss_warn_t, 0.0, "the warning ends at impact")
		t.check(e.f.has_meta("gaze_held"), "Medusa is still occupied by the beam")
		t.eq(Stone.state_of(m.me.f).size(), 1, "only one limb at first")
		m.me.f.teleport(Vector3(9, 0, 0))
		m.gaze.update(0.25)
		t.check(absf(line.angle_to(st.d) - 0.1 * (phase - 1)) < 0.001, "the held line turns at its original phase's speed")
		m.gaze.update(0.56)
		t.eq(st.phase, "rest", "missing the next pulse breaks the hold")
		t.eq(Stone.state_of(m.me.f).size(), 1, "no further stone after leaving the line")
		t.check(e.f.boss_open_t > 0.0 and not e.f.has_meta("gaze_held"), "the escape buys a counter")
		m.free()

func test_a_full_stare_grows_from_two_limbs_to_three_to_a_statue() -> void:
	for phase in [1, 2, 3]:
		var m := _bout(phase)
		var e = m.enemies()[0]
		for i in 600:
			m.gaze.update(DT)
			if m.gaze.states[e.id].phase == "rest":
				break
		t.eq(Stone.state_of(m.me.f).size(), [2, 3, Stone.GROUPS.size()][phase - 1], "phase %d lands every pulse at 120 Hz" % phase)
		t.eq(m.me.f.petrified, phase == 3, "only staying through the entire last phase turns a fresh fighter into a statue")
		t.eq(e.f.boss_open_t, 0.0, "all the pulses landed")
		m.free()

func test_the_basilisk_recovers_sooner_but_still_turns_one_limb() -> void:
	for phase in [1, 2, 3]:
		var m := _bout(phase, "basilisk")
		var e = m.enemies()[0]
		var st: Dictionary = m.gaze.states[e.id]
		m.gaze.update(DT)
		t.eq(e.f.boss_warn_t, [1.5, 1.3, 1.1][phase - 1], "phase %d gives the announced warning" % phase)
		m.gaze.update(float(st.t) + DT)
		t.eq(Stone.state_of(m.me.f).size(), 1, "one limb turns")
		t.eq(st.phase, "rest", "never held")
		t.eq(st.t, 11.0 - phase, "phase %d sets the rest" % phase)
		t.eq(e.f.boss_open_t, 0.0, "a hit leaves no opening")
		m.free()

func test_dodging_the_announced_line_ends_the_cast_at_once() -> void:
	for kind in ["medusa", "basilisk"]:
		var m := _bout(3, kind)
		var e = m.enemies()[0]
		var st: Dictionary = m.gaze.states[e.id]
		m.gaze.update(DT)
		t.eq(e.f.boss_warn_kind, "gaze", "%s announces the stare" % kind)
		m.me.f.teleport(Vector3(4, 0, 0))
		m.gaze.update(float(st.t) + DT)
		t.eq(st.phase, "rest", "a miss does not track back to the fighter")
		t.check(e.f.boss_open_t > 0.0 and e.f.boss_warn_t == 0.0, "a miss leaves the boss open")
		m.me.f.teleport(Vector3.ZERO)
		m.gaze.update(1.0)
		t.eq(m.me.f.stone_n, 0, "safe to step back in and counter")
		m.free()

func test_medusa_waits_for_melee_and_loses_her_stare_if_knocked_down() -> void:
	var m := _bout(1)
	var e = m.enemies()[0]
	var st: Dictionary = m.gaze.states[e.id]
	e.f.boss_warn("thrust", 0.5)
	m.gaze.update(DT)
	t.eq(e.f.boss_warn_kind, "thrust", "the gaze cannot steal a warning")
	e.f.boss_warn("thrust", 0.0)
	e.bot.state = "attack"
	m.gaze.update(DT)
	t.eq(st.phase, "idle", "wait for the swing to finish")
	e.bot.state = "guard"
	e.f.boss_open(0.5)
	m.gaze.update(DT)
	t.eq(st.phase, "idle", "a counter window stays open")
	e.f.boss_step(0.6)
	m.gaze.update(DT)
	t.eq(st.phase, "wind", "now free to stare")
	e.f.fall(1.0, true)
	m.gaze.update(2.0)
	t.eq(st.phase, "rest", "the knockdown interrupts the cast")
	t.check(not e.f.has_meta("gaze_held") and e.f.boss_warn_t == 0.0 and m.me.f.stone_n == 0, "no beam, warning or petrification left over")

func test_catching_the_gaze_on_a_shield_also_buys_a_counter() -> void:
	var m := _bout(2, "medusa", "roundShield")
	var e = m.enemies()[0]
	m.gaze.update(DT)
	var st: Dictionary = m.gaze.states[e.id]
	var me: Fighter = m.me.f
	var shield: Weapon = me.weapons.L
	var middle: Vector3 = shield.global_transform * shield.local_box().get_center()
	shield.global_position += me.torso.global_position - st.d * 0.3 - middle
	t.check(Gaze.shielded(me, st.d, me.torso.global_position), "the shield covers the fighter")
	m.gaze.update(float(st.t) + DT)
	t.check(st.phase == "rest" and me.stone_n == 0 and e.f.boss_open_t > 0.0, "a block stops the beam and leaves Medusa open")

func test_nonboss_and_player_gazes_keep_the_original_sweep() -> void:
	for player in [false, true]:
		var m := _bout(1 if player else 0)
		var e = m.enemies()[0]
		e.f.player = player
		m.gaze.update(DT)
		t.eq(e.f.boss_warn_t, 0.0, "ordinary stare has no boss warning")
		m.me.f.teleport(Vector3(4, 0, 0))
		m.gaze.update(float(Gaze.SPECS.medusa.wind) + DT)
		t.eq(m.gaze.states[e.id].phase, "hold", "an ordinary stare still sweeps after a miss")
		t.eq(e.f.boss_open_t, 0.0, "no boss counter window")
		m.free()
