extends Node
## The counter must be readable, make actual contact and leave a way out.
## Exercise the same bot, weapon, stamina and fall rules used in Training.
var t
const DT := 1.0 / 120.0

func _setup(kind: String, gap: float) -> Match:
	seed(5)
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "headless":true, "training":{"enemy":"foe:" + kind,
		"difficulty":0.5, "respawn":false, "immortal":false}, "seed":5, "decrees":[], "hazards":[],
		"loadout":{"main":"gladius", "off":""}})
	var g: Fighter = m.enemies()[0].f
	g.teleport(Vector3(0, 0.1, gap * g.S))
	m.me.f.teleport(Vector3(0, 0.1, 0))
	g.yaw = PI
	return m

func test_committed_counter_can_be_dodged() -> void:
	var m := _setup("titan", 0.62)
	var e: Dictionary = m.enemies()[0]
	var g: Fighter = e.f
	var bot: Bot = e.bot
	var me: Fighter = m.me.f
	var warnings := 0
	var releases := 0
	var frozen := Vector3.ZERO
	for i in 65:
		if i == 36:
			frozen = bot.clinch_dir
			me.teleport(Vector3(2.0, 0.1, 2.0))
		g.boss_step(DT, false)
		var inp := bot.update(DT, me)
		if g.boss_warn_kind == "shove" and inp.get("crouch", false):
			warnings += 1
		if inp.get("shove", false):
			t.check(frozen.is_equal_approx(bot.clinch_dir), "the drive cannot swivel through a sidestep")
			t.check(inp.get("clinch", false), "targeted shove")
			releases += 1
			m.social.before(e, inp, DT)
	t.check(warnings * DT >= 0.4, "the arms brace before release")
	t.eq(releases, 1, "one release per warning")
	t.check(me.state == "stand" and g.boss_open_t > 0.0, "a miss leaves a counter window")
	m.queue_free()

func test_released_swing_and_recovery_cannot_be_cut_short() -> void:
	var m := _setup("talos", 0.82)
	var e: Dictionary = m.enemies()[0]
	var g: Fighter = e.f
	var bot: Bot = e.bot
	var me: Fighter = m.me.f
	bot.think = 0.0
	bot.grab_cool = 30.0
	for i in 190:
		g.boss_step(DT, false)
		bot.update(DT, me)
		if bot.key == 1:
			break
	t.check(bot.state == "attack" and bot.key == 1, "weapon already committed")
	me.teleport(g.torso.global_position - Vector3(0.0, 0.0, 0.35 * g.S))
	var swapped := false
	for i in 250:
		g.boss_step(DT, false)
		var inp := bot.update(DT, me)
		swapped = swapped or inp.has("clinchAt") or inp.get("shove", false)
		if g.boss_open_t > 0.0:
			break
	t.check(not swapped and g.boss_open_t > 1.0, "a released stroke must finish and leave an opening")
	m.queue_free()

func test_charging_under_the_swing_gets_a_single_counter_and_follow_up() -> void:
	for kind in ["titan", "minotaur", "troll", "cyclops", "talos", "giant"]:
		# Polyphemus can stamp a standing man at 0.72. Run under his
		# foot instead to exercise the brace, not an ordinary first stamp.
		var m := _setup(kind, 0.4 if kind == "giant" else 0.72)
		var me: Fighter = m.me.f
		var e: Dictionary = m.enemies()[0]
		var g: Fighter = e.f
		m.me.drive = func(_e):
			return {"faceAt":g.torso.global_position, "mz":1.0, "sprint":true}
		var orders := 0
		var first := -1
		var kicked := false
		var low := false
		var dropped := false
		var stepped := false
		var initial_gap := 0.0
		var opened := 0.0
		var shove_speed := 0.0
		var min_height := INF
		for i in 240:
			await get_tree().physics_frame
			var inp: Dictionary = e.get("input", {})
			var diff := me.torso.global_position - g.torso.global_position
			var gap := Vector2(diff.x, diff.z).length()
			if inp.has("clinchAt"):
				min_height = minf(min_height, g.torso.global_position.y / g.S)
			if inp.get("clinch", false) and inp.get("shove", false) and g.shove_t >= 0.28 and first < 0:
				first = i
				initial_gap = gap
				diff.y = 0.0
				shove_speed = me.torso.linear_velocity.dot(diff.normalized())
				stepped = bool(inp.get("crouch", false)) and inp.mz > 0.0
			if first < 0:
				continue
			if inp.get("clinch", false) and inp.get("shove", false):
				orders += 1
			dropped = dropped or me.state == "down"
			kicked = kicked or (g.kick_timer > 0.0 and g.stomp_at != null)
			low = low or g.boss_warn_kind == "chop"
			if i - first < 72:
				opened = maxf(opened, gap - initial_gap)
		print("   %s at %.2f s, %.2f m/s, gap +%.2f m, height %.2f, stamp %s, chop %s" % [kind, first * DT, shove_speed, opened, min_height, kicked, low])
		t.check(first >= 0 and first < 120 and stepped and orders == 1, "%s braces and steps into exactly one counter" % kind)
		t.check(min_height < 1.12, "%s lowers the torso under a normal standing guard" % kind)
		# Measure the impulse before the ragdoll can hit a knee or its own
		# equipment. Actual travel then varies with those collisions.
		t.check(dropped and shove_speed > 1.2 and opened > 0.0, "%s reverses the charge on impact" % kind)
		t.check(kicked or low, "%s stamps or draws a downward weapon strike" % kind)
		t.check(not (kicked and low), "%s leaves room to stand after a stamp" % kind)
		m.queue_free()
		for i in 3:
			await get_tree().physics_frame

func test_talos_does_not_grab_the_same_player_during_recovery() -> void:
	var m := _setup("talos", 0.5)
	var e: Dictionary = m.enemies()[0]
	var g: Fighter = e.f
	var bot: Bot = e.bot
	var me: Fighter = m.me.f
	bot.clinch_id = me.get_instance_id()
	bot.boss_shove_after = g.time + 2.0
	bot.grab_cool = 0.0
	me.state = "rising"
	# Give the same successful grab roll twice. Only the recovering
	# target of this particular shove is exempt.
	bot.rng.seed = 3
	var roll := bot.rng.state
	for i in 9000:
		roll = bot.rng.state
		if bot.rng.randf() < DT * Bot.GRAB_DOWN_RATE_ARMED:
			break
	bot.rng.state = roll
	bot._wrestle(DT, me, {}, {})
	t.check(bot.grab_reach <= 0.0 and not bot.boss_reaching, "let the player complete the rise")
	bot.clinch_id = 0
	bot.rng.state = roll
	bot._wrestle(DT, me, {}, {})
	t.check(bot.grab_reach > 0.0 and bot.boss_reaching, "a normal grab still starts with its warning")
	m.queue_free()

func test_new_counter_waits_until_half_a_second_after_a_slow_rise() -> void:
	var m := _setup("cyclops", 0.4)
	var bot: Bot = m.enemies()[0].bot
	var me: Fighter = m.me.f
	me.fall(0.0, true)
	me.control(DT, {})
	me.time += Fighter.GIANT_RISE_GRACE + 0.25
	me.rise_t = 1.0
	me.control(DT, {})
	t.eq(me.state, "stand", "the player stood after a long recovery")
	t.check(not bot._close_counter(DT, me, 0.4, {}), "no new shove on the first standing frame")
	me.time = me.stood_at + Fighter.GIANT_STAND_GRACE - DT
	t.check(not bot._close_counter(DT, me, 0.4, {}), "the full half-second is available")
	me.time = me.stood_at + Fighter.GIANT_STAND_GRACE
	t.check(bot._close_counter(DT, me, 0.4, {}), "the same giant can now brace")
	m.queue_free()

func test_a_forearm_brushing_a_leg_is_not_a_body_check() -> void:
	var m := _setup("cyclops", 2.0)
	var g: Fighter = m.enemies()[0].f
	var me: Fighter = m.me.f
	# Isolate fitted contact pairs, with no physics step or stored hand hit.
	for leg in [g.by_name.shinL, g.by_name.thighR]:
		me.arm.R.fore.global_position = leg.global_position
		me.v_smooth = Vector3.ZERO
		t.check(m.social._brace_contact(g, me), "holding ground still lets the giant drive through the guard")
		me.v_smooth = Vector3.BACK
		t.check(m.social._brace_contact(g, me), "running into the giant still meets the brace")
		me.v_smooth = Vector3.FORWARD
		t.check(not m.social._brace_contact(g, me), "a leg brushing only the retreating arm cannot floor a player")
	me.arm.R.fore.global_position = g.torso.global_position
	t.check(m.social._brace_contact(g, me), "the giant's body still checks an outstretched arm")
	me.arm.R.fore.global_position = g.by_name.shinL.global_position
	me.torso.global_position = g.by_name.shinL.global_position
	t.check(m.social._brace_contact(g, me), "the same leg still checks the player's body")
	m.queue_free()

func test_a_real_backstep_beats_the_cyclops_brace() -> void:
	var m := _setup("cyclops", 0.72)
	var e: Dictionary = m.enemies()[0]
	var g: Fighter = e.f
	var clock := {"tick": 0, "cue": -1}
	m.me.drive = func(_e):
		clock.tick += 1
		var retreat: bool = clock.cue >= 0 and clock.tick - clock.cue >= 24
		return {"look": {"yaw": 0.0, "pitch": 0.0}, "mx": 0.0, "mz": -1.0 if retreat else 1.0, "sprint": true}
	var released := false
	for i in 240:
		await get_tree().physics_frame
		if g.boss_warn_kind == "shove" and clock.cue < 0:
			clock.cue = clock.tick
		if e.get("input", {}).get("clinch", false) and g.shove_t > 0.0:
			released = true
			break
	t.check(released and clock.cue >= 0 and clock.tick - clock.cue >= 24, "the giant finished the announced shove")
	t.check(m.me.f.state == "stand" and g.boss_open_t > 0.0, "a sprint reversed after 200 ms escaped and left an opening")
	m.queue_free()
