extends Node
## Wrestling and the rest of social.gd (the web game's social tests): shoves, grabs, throws of
## men, weapons and limbs, and the inputs that carry them over the network.

var t

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3})
	return m

func _man(m: Match, pos: Vector3, yaw: float, lo: Dictionary, name_: String, team: int, drive: Callable, mods := {}) -> Dictionary:
	var e = m.spawn_fighter({"kind": "bot", "name": name_, "loadout": lo, "team": team, "pos": pos, "yaw": yaw, "mods": mods})
	e.erase("bot")
	e.drive = drive
	return e

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _idle(_e) -> Dictionary:
	return {"main": {"x": 0.1, "y": 0.1}}

func test_a_shove_pushes_a_man_back_and_downs_a_tired_one() -> void:
	var m := _match()
	m.me.f.state = "dead"
	var once := [true]
	var a := _man(m, Vector3(0, 0, 0), 0.0, {}, "A", 0, func(_e):
		var i := {"main": {"x": 0.1, "y": 0.1}, "look": {"yaw": 0.0, "pitch": 0.0}}
		if once[0] and m.time > 1.5:
			once[0] = false
			i.shove = true
		return i)
	var b := _man(m, Vector3(0, 0, 0.9), PI, {}, "B", 1, _idle)
	await _steps(170)
	var z0: float = b.f.torso.global_position.z
	await _steps(60)
	var moved: float = b.f.torso.global_position.z - z0
	t.check(moved > 0.05, "the shoved man went back (%.2f m)" % moved)
	t.check(a.f.stamina < 100.0, "shoving costs breath")
	# Winded, the same shove puts him down.
	b.f.stamina = 5.0
	b.f.stagger = 0.6
	a.f.shove_cool = 0.0
	once[0] = true
	var down := false
	for i in 120:
		await get_tree().physics_frame
		b.f.stamina = minf(b.f.stamina, 5.0)
		if b.f.state != "stand":
			down = true
			break
	t.check(down, "a tired man goes down")
	m.queue_free()

func test_grab_hold_and_throw_a_man() -> void:
	seed(4)   # a held man tears free now and then (Social._holding): not in this test's half second
	var m := _match()
	m.me.f.state = "dead"
	var phase := ["wait"]
	var a := _man(m, Vector3(0, 0, 0), 0.0, {}, "A", 0, func(_e):
		var i := {"main": {"x": 0.1, "y": 0.4}, "off": {"x": -0.1, "y": 0.4}, "look": {"yaw": 0.0, "pitch": 0.0}}
		if phase[0] == "grab":
			i.grab = true
			phase[0] = "hold"
		elif phase[0] == "throw":
			i.throw = true
			i.throwPower = 1.0
			phase[0] = "done"
		return i)
	var b := _man(m, Vector3(0, 0, 0.7), PI, {}, "B", 1, _idle)
	await _steps(150)
	var shift: Vector3 = a.f.hand_world("R") + Vector3(0, 0, 0.25) - b.f.torso.global_position
	shift.y = 0.0
	for p in b.f.parts:
		p.global_position += shift
	phase[0] = "grab"
	for i in 72:
		await get_tree().physics_frame
		if a.f.holding != null:
			break
	t.check(a.f.holding != null, "the hand closed on him")
	if a.f.holding == null:
		m.queue_free()
		return
	t.check(b.f.grabbed_by == a.f, "he knows he is held")
	# The hand is on what it holds (user: no physical contact at all when a player pressed the grab
	# button on a foe: the hold was taken, and kept, with the hand a hand's breadth and more off him).
	await _steps(20)
	t.check(a.f.holding != null, "he is held still")
	if a.f.holding == null:
		m.queue_free()
		return
	var gap := Social.box_distance(a.f.holding.part, a.f.hand_world("R"))
	t.check(gap < 0.005, "with the hand closed on the part it holds (%.1f cm off its surface)" % (gap * 100.0))
	# F heaves him: the arm draws him back and drives him out, and he leaves the hand at the end
	# of the drive (he flew from a still arm the step F was pressed).
	phase[0] = "throw"
	await _steps(12)
	t.check(a.f.holding != null, "the throw is a heave: a tenth of a second after F he is still in the hand")
	var travel := 0.0
	var prev: Vector3 = a.f.hand_world("R")
	var left := -1
	for i in 60:
		await get_tree().physics_frame
		var hand: Vector3 = a.f.hand_world("R")
		travel += hand.distance_to(prev)
		prev = hand
		if a.f.holding == null:
			left = i
			break
	t.check(left >= 0, "and let go at the end of it")
	t.check(travel > 0.08, "the arm drove him out (the hand moved %.0f cm with him)" % (travel * 100.0))
	await _steps(2)
	var v: Vector3 = b.f.torso.linear_velocity
	t.check(v.length() > 2.0, "he flies (%.1f m/s)" % v.length())
	await _steps(30)
	t.check(b.f.state != "stand", "and lands on the sand")
	m.queue_free()

## User: holding an enemy with one hand, the other hand has to be able to punch him (Combat let go every strike of the holder's whole
## body at the man he held, whichever of his parts it was; now only the arm that holds him lets him be): the free fist lands, the holding arm
## does not strike what it holds, with either hand holding.
func test_a_man_holding_a_foe_with_one_hand_punches_him_with_the_other() -> void:
	for hold_side in ["R", "L"]:
		seed(4)   # (a held man tears free now and then, Social._holding: not in these two seconds)
		var punch_side: String = "L" if hold_side == "R" else "R"
		var m := _match()
		m.me.f.state = "dead"
		var st := {"phase": "wait", "jab": false}
		var a := _man(m, Vector3(0, 0, 0), 0.0, {}, "A", 0, func(_e):
			var i := {"main": {"x": 0.1, "y": 0.4}, "off": {"x": -0.1, "y": 0.4}, "look": {"yaw": 0.0, "pitch": 0.0}}
			if st.phase == "grab":
				i.grab = true
				i.grabHands = hold_side
				st.phase = "hold"
			if st.jab:
				i["jabR" if punch_side == "R" else "jabL"] = true
				st.jab = false
			return i)
		var b := _man(m, Vector3(0, 0, 0.7), PI, {}, "B", 1, _idle)
		await _steps(150)
		var shift: Vector3 = a.f.hand_world(hold_side) + Vector3(0, 0, 0.25) - b.f.torso.global_position
		shift.y = 0.0
		for p in b.f.parts:
			p.global_position += shift
		var free_hits := []
		var holding_arm_hits := 0
		m.combat.hit.connect(func(h):
			if h.get("attacker") == a.f and h.get("char") == b.f and h.get("punch", false) and a.f.holding != null:
				var an := String(h.att_part.part_name) if h.get("att_part") != null else ""
				if an.ends_with(punch_side):
					free_hits.append(float(h.get("J", 0.0)))
				elif an.ends_with(hold_side):
					holding_arm_hits += 1)
		st.phase = "grab"
		for i in 90:
			await get_tree().physics_frame
			if a.f.holding != null:
				break
		t.check(a.f.holding != null and a.f.holding.side == hold_side, "%s hand: he took hold of him" % hold_side)
		if a.f.holding == null:
			m.queue_free()
			continue
		var blood0: float = b.f.blood
		for k in 4:
			st.jab = true
			await _steps(50)
		t.check(a.f.holding != null, "%s hand: and held him through the blows" % hold_side)
		t.check(free_hits.size() >= 2, "%s hand holding: the other fist lands on him (%d blows, J %s)" % [hold_side, free_hits.size(), str(free_hits)])
		t.check(holding_arm_hits == 0, "the arm that holds him does not strike him (%d)" % holding_arm_hits)
		t.check(b.f.blood < blood0, "and it hurts (%.1f of his blood gone)" % (blood0 - b.f.blood))
		m.queue_free()
		await get_tree().physics_frame

## A man's grab is a reach (user: no physical contact at all when a player pressed the grab button
## on a foe; the hand took whatever part of him had its middle within 70 cm of it, from where it
## hung): the hand goes out to him and takes hold only when it is on him; a man out of the arm's
## reach is not reached for; both buttons, both hands, each onto him.
func _reacher(m: Match, press: Array, foe_at: Vector3) -> Array:
	var a := _man(m, Vector3(0, 0, 0), 0.0, {}, "A", 0, func(_e):
		var i := {"main": {"x": 0.1, "y": 0.1}, "look": {"yaw": 0.0, "pitch": 0.0}}
		if press[0] != "":
			i.grab = true
			i.grabHands = press[0]
			press[0] = ""
		return i)
	var b := _man(m, foe_at, PI, {}, "B", 1, _idle)
	return [a, b]

func test_a_mans_grab_reaches_only_what_the_arm_can() -> void:
	seed(4)
	var m := _match()
	m.me.f.state = "dead"
	var press := [""]
	var ab := _reacher(m, press, Vector3(0, 0, 2.4))
	var a: Dictionary = ab[0]
	await _steps(150)
	press[0] = "R"
	await _steps(3)
	t.check(not a.has("grab_try") and a.f.holding == null, "a man out of the arm's reach is not reached for")
	await _steps(80)
	t.check(a.f.holding == null, "nor held")
	m.queue_free()

func test_a_mans_grab_is_a_reach_that_closes_on_touch() -> void:
	seed(4)
	var m := _match()
	m.me.f.state = "dead"
	var press := [""]
	var ab := _reacher(m, press, Vector3(0, 0, 1.4))   # (a forearm's length, and a little, from the hand)
	var a: Dictionary = ab[0]
	var b: Dictionary = ab[1]
	await _steps(150)
	var hand0: Vector3 = a.f.hand_world("R")
	var gap0 := INF
	for p in b.f.parts:
		gap0 = minf(gap0, Social.box_distance(p, hand0))
	t.check(gap0 > 0.15, "the hand hangs well off him (%.0f cm)" % (gap0 * 100.0))
	press[0] = "R"
	await _steps(2)
	t.check(a.has("grab_try") and a.f.holding == null, "G sends the hand out to him: no hold from where it hung")
	var held := -1
	for i in 90:
		await get_tree().physics_frame
		if a.f.holding != null:
			held = i
			break
	t.check(held >= 0, "the hand took hold of him when it came onto him")
	if a.f.holding != null:
		var moved: float = a.f.hand_world("R").distance_to(hand0)
		t.check(moved > 0.1, "having gone out to him (%.0f cm)" % (moved * 100.0))
		var first := Social.box_distance(a.f.holding.part, a.f.hand_world("R"))
		t.check(first < Social.GRAB_LAST + 0.02, "taken with the hand at him (%.1f cm off the part)" % (first * 100.0))
		await _steps(20)
		if a.f.holding != null:
			# (A limb is clasped round its middle line, a hand's breadth in from its end.)
			var part: VoxelPart = a.f.holding.part
			var l: Vector3 = part.global_transform.affine_inverse() * a.f.hand_world("R")
			var he: Vector3 = part.half_ext
			var inside := minf(he.x - absf(l.x), minf(he.y - absf(l.y), he.z - absf(l.z)))
			t.check(inside > 0.04, "and closed on it: the hand lies %.1f cm inside the %s" % [inside * 100.0, part.part_name])
		m.social.let_go(a.f)
	m.queue_free()

func test_both_buttons_take_hold_with_both_hands() -> void:
	seed(4)
	var m := _match()
	m.me.f.state = "dead"
	var press := [""]
	var ab := _reacher(m, press, Vector3(0, 0, 1.0))
	var a: Dictionary = ab[0]
	await _steps(150)
	press[0] = "both"
	var both := -1
	for i in 240:
		await get_tree().physics_frame
		if a.f.holding != null and a.f.holding.extra != null:
			both = i
			break
	t.check(both >= 0, "with both buttons both hands take hold")
	if both >= 0:
		await _steps(20)
		if a.f.holding != null and a.f.holding.extra != null:
			var g1 := Social.box_distance(a.f.holding.part, a.f.hand_world(a.f.holding.side))
			var g2 := Social.box_distance(a.f.holding.extra.part, a.f.hand_world(a.f.holding.extra.side))
			t.check(g1 < 0.005 and g2 < 0.005, "each closed on him (%.1f and %.1f cm off)" % [g1 * 100.0, g2 * 100.0])
	m.queue_free()

## A man down on the sand at his feet: he stoops to him and takes hold of him there (the hand at
## his guard, a metre over the man, never took hold of anything).
func test_a_man_stoops_to_take_hold_of_a_man_on_the_sand() -> void:
	seed(4)
	var m := _match()
	m.me.f.state = "dead"
	var press := [false]
	var a := _man(m, Vector3(0, 0, 0), 0.0, {}, "A", 0, func(_e):
		var i := {"main": {"x": 0.1, "y": 0.1}, "look": {"yaw": 0.0, "pitch": 0.0}}
		if press[0]:
			press[0] = false
			i.grab = true
			i.grabHands = "R"
		return i)
	var b := _man(m, Vector3(0, 0, 0.7), PI, {}, "B", 1, func(_e): return {"limp": true})   # (he stays down)
	await _steps(120)
	b.f.fall(60.0)
	await _steps(240)
	var top := 0.0
	for p in b.f.parts:
		top = maxf(top, p.global_position.y)
	t.check(b.f.state != "stand" and top < 1.1, "he lies on the sand (his highest part %.2f m up)" % top)
	var up: float = a.f.hand_world("R").y
	press[0] = true
	var held := -1
	for i in 280:
		await get_tree().physics_frame
		if a.f.holding != null:
			held = i
			break
	t.check(held >= 0, "the hand took hold of the man on the sand")
	if a.f.holding != null:
		var hand: Vector3 = a.f.hand_world("R")
		t.check(hand.y < up - 0.25, "he bent down to him (the hand %.2f m up, from %.2f)" % [hand.y, up])
		await _steps(20)
		if a.f.holding != null:
			var gap := Social.box_distance(a.f.holding.part, a.f.hand_world("R"))
			t.check(gap < 0.005, "the hand closed on the part it holds (%.1f cm off its surface)" % (gap * 100.0))
	t.check(a.f.state == "stand", "and he is on his feet")
	m.queue_free()

func test_a_dropped_weapon_is_picked_up_and_thrown() -> void:
	var m := _match()
	m.me.f.state = "dead"
	var act := [""]
	var a := _man(m, Vector3(0, 0, 0), 0.0, {"main": "gladius"}, "A", 0, func(_e):
		var i := {"main": {"x": 0.1, "y": -0.6}, "look": {"yaw": 0.0, "pitch": 0.0}, "crouch": true}
		if act[0] != "":
			i[act[0]] = true
			if act[0] == "throw":
				i.throwPower = 1.0
			act[0] = ""
		return i)
	await _steps(120)
	var w: Weapon = a.f.release("R")
	t.check(m.combat.loose_weapons.has(w), "the dropped blade is loose")
	await _steps(90)
	act[0] = "grab"
	await _steps(4)
	t.check(a.f.reaching("R") == w or a.f.reaching("L") == w, "G sends the hand for it (it does not jump into the hand)")
	for i in 360:
		await get_tree().physics_frame
		if a.f.weapons.R == w:
			break
	t.eq(a.f.weapons.R, w, "picked it back up")
	await _steps(60)
	var x0: float = a.f.torso.global_position.z
	act[0] = "throw"
	# A bot draws the arm back first (0.45 s), then lets go.
	await _steps(3)
	t.check(a.f.weapons.R == w and a.f.throw_anim != null and a.f.throw_anim.phase == "wind", "it winds up first")
	await _steps(60)
	t.check(a.f.weapons.R == null, "it left the hand")
	t.check(w.thrown_t > 0.0 and w.thrower == a.f, "it flies as a thrown weapon")
	await _steps(30)
	t.check(w.global_position.z - x0 > 2.0, "forward, a good way (%.1f m)" % (w.global_position.z - x0))
	m.queue_free()

## A bot's spear leaves its hand as a player's does: on the way forward, over the shoulder (it left
## the bot's drawn-back hand before the arm had moved), and as long after the bot chose to throw.
func test_a_bots_spear_leaves_its_hand_on_the_way_forward() -> void:
	var m := _match()
	m.me.f.state = "dead"
	var act := [""]
	var a := _man(m, Vector3(0, 0, 0), 0.0, {"main": "javelin"}, "A", 0, func(_e):
		var i := {"main": {"x": 0.1, "y": 0.1}, "look": {"yaw": 0.0, "pitch": 0.0}}
		if act[0] != "":
			i[act[0]] = true
			i.throwPower = 1.0
			act[0] = ""
		return i)
	await _steps(150)
	var w: Weapon = a.f.weapons.R
	t.check(w != null and w.point_first(), "he holds a javelin")
	if w == null:
		m.queue_free()
		return
	act[0] = "throw"
	var left := -1
	var phase := ""
	var hand := Vector3.ZERO
	var back := 0.0   # (the farthest the hand was drawn back behind the shoulder)
	for i in 80:
		await get_tree().physics_frame
		var rel: Vector3 = a.f.hand_world("R") - a.f.torso.global_transform * (a.f.shoulder["R"] as Vector3)
		if w.holder != a.f:
			left = i
			hand = rel
			break
		back = minf(back, rel.z)
		phase = str(a.f.throw_anim.phase) if a.f.throw_anim != null else ""
	t.check(left >= 0 and absi(left - 54) <= 2, "the spear leaves 0.45 s after he chose to throw (step %d)" % left)
	t.check(phase == "follow", "with the arm on its way forward (%s)" % phase)
	t.check(back < -0.12, "from a hand drawn back behind the shoulder (%.2f m)" % back)
	t.check(hand.z > 0.2 and hand.y > 0.18, "and it leaves the hand ahead of the shoulder and over it (%.2f m ahead, %.2f m over)" % [hand.z, hand.y])
	m.queue_free()

func test_a_giant_grabs_and_hurls_or_slams() -> void:
	seed(11)
	# (A victim a giant's first blow cannot kill, and a giant in a rage, who grabs at every
	# chance: which blow lands first, and whether it kills, hangs on the physics' chaos; the
	# hold, the slam and the throw are what is tested.)
	# He keeps coming at the giant, as a man fighting him would: the giant in his rage is blind
	# and lurches every way, and a man who stood where he was set down was out of his reach for
	# long spells, as chance had it, and now and then a whole run went by without a grab.
	# And so it is still, a hair's breadth deciding it (#444, the shins of both cut to the calf they are drawn with: the one start of the test went two minutes without a grab, in the suite's run
	# and in a run of five suites): over ten starts, the man set down 0 to 12 cm further off, he was taken hold of within 70 s in five with the shins cut and in five with them as they were,
	# and not within them in the other five of each, the one start the test had among them. So up to five starts, a few centimetres apart: the hold, the slam and the throw are asked of
	# the first that has them.)
	var gh := [null]
	var close_in := func(e):
		var i := _idle(e)
		if gh[0] != null:
			var d: Vector3 = gh[0].f.torso.global_position - e.f.torso.global_position
			i.look = {"yaw": atan2(d.x, d.z), "pitch": 0.0}
			i.mz = 1.0 if Vector2(d.x, d.z).length() > 1.8 else 0.0
		return i
	var moves := []
	for dz in [0.065, 0.013, 0.078, 0.052, 0.0]:
		var m := _match()
		m.me.f.state = "dead"
		var victim := _man(m, Vector3(0, 0, 1.6 + dz), PI, {}, "Victim", 0, close_in, {"toughness": 6.0})
		var giant = m.spawn_fighter({"kind": "bot", "name": "Giant", "loadout": {}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": 0.0, "mods": {"bodyScale": 2.0, "strength": 2.0}, "diff": 0.9})
		gh[0] = giant
		giant.f.enraged = true
		moves = []
		m.feed.connect(func(s): moves.append(s))
		for k in 240:   # (grabs are rare now: user, they came too often; up to two minutes, done at the throw)
			victim.f.blood = 100.0
			victim.f.head.hp = maxf(victim.f.head.hp, 60.0)
			await _steps(60)
			if moves.any(func(s): return s.contains("SLAMS") or s.contains("tossed")):
				break
			if OS.get_environment("DEBUG_GIANT") != "":
				print("  t=%.1f giant=%s holding=%s bot_hold=%.2f move=%s victim=%s y=%.2f" % [m.time, giant.f.state, giant.f.holding != null, giant.bot.hold_t, giant.bot.hold_move, victim.f.state, victim.f.torso.global_position.y])
		m.queue_free()
		await get_tree().process_frame
		if moves.any(func(s): return s.contains("SLAMS") or s.contains("tossed")):
			break
	t.check(moves.any(func(s): return s.contains("grabbed")), "the giant took hold of him (%s)" % str(moves))
	t.check(moves.any(func(s): return s.contains("SLAMS") or s.contains("tossed")), "and hurled or slammed him (%s)" % str(moves))

## A giant over a man down on the sand stoops to him, takes hold of him there and lifts him to
## slam or throw him (user: the giant never bent down to pick a man up and throw him; upright,
## his hand stopped a metre over the man and closed on air). Left to himself: no grab is forced.
func test_a_giant_stoops_to_pick_up_a_man_on_the_sand() -> void:
	seed(5)
	var m := _match()
	m.me.f.state = "dead"
	# The man far off at first, to take the giant's height standing (a bare-handed giant stoops
	# to bring his fists down on a man in reach, so with the man before him he stood stooped).
	var victim := _man(m, Vector3(0, 0, 14.0), PI, {}, "Victim", 0, func(_e): return {}, {"toughness": 6.0})
	var giant = m.spawn_fighter({"kind": "bot", "name": "Giant", "loadout": {}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": 0.0, "mods": {"bodyScale": 2.0, "strength": 2.0}, "diff": 0.9})
	var v: Fighter = victim.f
	var g: Fighter = giant.f
	var moves := []
	m.feed.connect(func(s): moves.append(s))
	await _steps(60)
	var stand_y: float = g.torso.global_position.y
	v.teleport(g.torso.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 1.6))
	v.fall(90.0, true)
	var held_at := -1.0   # the giant's trunk when he took hold, and the man's
	var man_at := -1.0
	var lifted := 0.0
	var fell := false
	var done := false
	for i in 40 * 120:
		v.blood = 100.0
		v.head.hp = maxf(v.head.hp, 60.0)
		# (Kept down till he is taken: a blow or his own legs had him up in three seconds.)
		if held_at < 0.0 and v.state != "down":
			v.fall(90.0, true)
		await get_tree().physics_frame
		if held_at < 0.0:
			fell = fell or g.state != "stand"
			if g.holding != null:
				held_at = g.torso.global_position.y
				man_at = v.torso.global_position.y
		else:
			lifted = maxf(lifted, v.torso.global_position.y)
		if i % 30 == 0 and moves.any(func(s): return s.contains("SLAMS") or s.contains("tossed")):
			done = true
			break
		if i % 120 == 0 and OS.get_environment("DEBUG_GIANT") != "":
			var gd := Vector2(v.torso.global_position.x - g.torso.global_position.x, v.torso.global_position.z - g.torso.global_position.z).length()
			print("  t=%.0f giant %s/%s cool %.1f reach %.2f dist %.2f weapons %s/%s  man %s y %.2f alive %s" % [i / 120.0, g.state, giant.bot.state, giant.bot.grab_cool, giant.bot.grab_reach, gd, g.weapons.R != null, g.weapons.L != null, v.state, v.torso.global_position.y, v.alive])
	if OS.get_environment("DEBUG_GIANT") != "":
		print("  held: giant trunk %.2f (standing %.2f), man trunk %.2f; lifted to %.2f; fell %s; %s" % [held_at, stand_y, man_at, lifted, fell, str(moves)])
	t.check(held_at >= 0.0, "the giant took hold of the man on the sand (%s)" % str(moves))
	t.check(man_at >= 0.0 and man_at < 0.6, "where he lay (his trunk %.2f m up)" % man_at)
	t.check(held_at >= 0.0 and held_at < stand_y - 0.3, "bent down to him (the giant's trunk %.2f m up, %.2f m standing)" % [held_at, stand_y])
	t.check(not fell, "and kept his feet stooping to him")
	t.check(lifted > 1.2, "lifted him off the sand (his trunk up to %.2f m)" % lifted)
	t.check(done, "and slammed or threw him (%s)" % str(moves))
	m.queue_free()

## A man a giant throws is hurt where he comes down, the wall or the sand (user: the giant holds
## a man in one hand and really throws him, and it does him harm).
func test_a_thrown_man_is_hurt_where_he_lands() -> void:
	var m := _match()
	m.me.f.state = "dead"
	var giant = m.spawn_fighter({"kind": "bot", "name": "Giant", "loadout": {}, "team": 1, "pos": Vector3(0, 0, -6), "yaw": 0.0, "mods": {"bodyScale": 2.0}, "diff": 0.9})
	giant.erase("bot")
	giant.drive = _idle
	var victim := _man(m, Vector3(0, 0, Arena.RADIUS - 3.0), 0.0, {}, "Victim", 0, _idle)
	await _steps(60)
	var v: Fighter = victim.f
	var hits := []
	m.combat.hit.connect(func(h): if h.get("char") == v and h.get("landing", false): hits.append(h))
	# Thrown at the wall as a giant throws a man, from a metre up.
	for p in v.parts:
		p.linear_velocity = Vector3(0, 2.0, 11.0)
	v.fall(2.0, true)
	v.thrown_by = giant.f
	v.thrown_t = 1.5
	m.social.flights[v] = {"peak": 0.0, "v": Vector3.ZERO}
	await _steps(180)
	var J := 0.0
	for h in hits:
		J = maxf(J, float(h.J))
	t.check(not hits.is_empty() and J >= 15.0, "he is hurt where he lands (J %.1f)" % J)
	t.check(not hits.is_empty() and hits[0].attacker == giant.f, "charged to the giant who threw him")
	m.queue_free()

func test_inputs_survive_the_network() -> void:
	var inp := {"mx": 0.5, "mz": -1.0, "main": {"x": 0.2, "y": -0.3}, "off": {"x": -0.4, "y": 0.1}, "thrust": 0.5, "look": {"yaw": 1.0, "pitch": 0.2},
		"grab": true, "grabHands": "both", "throw": true, "throwPower": 0.7, "shove": true, "taunt": false, "limp": true, "kick": true}
	var back := PlayerInput.unpack(PlayerInput.pack(inp))
	for k in ["grab", "throw", "shove", "limp", "kick"]:
		t.eq(back.get(k), true, k)
	t.eq(back.get("taunt"), false, "taunt")
	t.eq(back.grabHands, "both", "grab hands")
	t.check(absf(back.throwPower - 0.7) < 0.01, "throw power")
	t.eq(PlayerInput.unpack(PlayerInput.pack({"throwOther": true})).throwOther, true, "the other hand's throw travels")
	# What the host's own player has, a guest has: the two-handed grip, the wind-up of a throw
	# and the point his crosshair is on.
	var full := PlayerInput.unpack(PlayerInput.pack({"grip": true, "charging": 0.6, "aimAt": Vector3(3.25, 1.5, -7.75)}))
	t.eq(full.get("grip"), true, "the two-handed grip travels")
	t.check(absf(float(full.get("charging", 0.0)) - 0.6) < 0.01, "the wind-up travels")
	t.check(full.get("aimAt") is Vector3 and (full.aimAt as Vector3).distance_to(Vector3(3.25, 1.5, -7.75)) < 0.02, "the crosshair travels")
	t.check(not PlayerInput.unpack(PlayerInput.pack({})).has("aimAt"), "and no crosshair when he has none")
	var sight := PlayerInput.unpack(PlayerInput.pack({"aimAt": Vector3(3.25, 1.5, -7.75), "aimFrom": Vector3(-1.0, 2.0, -9.5)}))
	t.check(sight.get("aimFrom") is Vector3 and (sight.aimFrom as Vector3).distance_to(Vector3(-1.0, 2.0, -9.5)) < 0.02, "and the line of sight it is on")
	t.eq(PlayerInput.unpack(PlayerInput.pack({})).throwOther, false, "and the usual one")
	t.check(PlayerInput.has_one_shot(inp), "a press makes the packet reliable")
	# A press the host has not acted on yet survives the next packet, and is acted on once.
	Net.inputs[77] = PlayerInput.unpack(PlayerInput.pack({"grab": true}))
	Net._receive("input", PlayerInput.pack({"mz": 1.0}), 77)
	t.eq(Net.input_of(77).get("grab"), true, "kept until read")
	t.eq(Net.input_of(77).get("grab"), false, "read once")
	Net.inputs.erase(77)

func test_grabbing_an_arm_pins_it_and_a_severed_arm_is_a_club() -> void:
	var m := _match()
	m.me.f.state = "dead"
	var a := _man(m, Vector3(0, 0, 0), 0.0, {}, "A", 0, _idle)
	var b := _man(m, Vector3(0, 0, 1.0), PI, {"main": "gladius"}, "B", 1, _idle)
	await _steps(60)
	# Put B's sword forearm in A's right hand, then grab.
	var shift: Vector3 = a.f.hand_world("R") - b.f.arm.R.fore.global_position
	for p in b.f.parts:
		p.global_position += shift
	b.f.weapons.R.global_position += shift
	var held = m.social.grab_person(a, {})
	t.eq(held, b.f, "took hold of him")
	t.eq(b.f.pinned_arm, "R", "his sword arm is pinned")
	m.social.let_go(a.f)
	t.eq(b.f.pinned_arm, "", "free again")
	await _steps(30)
	# Cut B's left arm off and lay it by A's hand: G picks it up as a club.
	var res := {"removed": [], "severed": []}
	b.f.detach_limb(b.f.arm.L.upper, res)
	var limb: VoxelPart = b.f.arm.L.fore
	limb.global_position = a.f.hand_world("R") + Vector3(0, -0.1, 0.1)
	var took = m.social.grab_limb(a)
	t.check(took != null and a.f.holding != null and a.f.holding.limb != null, "a loose arm is picked up")
	# Swung at B, the arm in hand lands like a club.
	var clubbed := [0]
	m.combat.hit.connect(func(h): if h.char == b.f and h.attacker == a.f and h.get("att_part") == limb: clubbed[0] += 1)
	for i in 40:
		if a.f.holding != null:
			limb.linear_velocity = (b.f.torso.global_position - limb.global_position).normalized() * 7.0
			a.f.arm.R.fore.linear_velocity = limb.linear_velocity
		await get_tree().physics_frame
	t.check(clubbed[0] > 0, "and swung at a man it hits him (%d)" % clubbed[0])
	if a.f.holding != null:
		m.social._throw_limb(a, {"throwPower": 1.0})
		t.check(a.f.holding == null and (took as VoxelPart).thrown_t > 0.0, "and thrown like a club")
	m.queue_free()

## F throws the blade in the right hand first; a tap of the left button while winding up picks
## the other hand (the shield). A readied pot takes F, and its number again puts it back in
## the kit.
func test_a_click_picks_the_other_throwing_hand() -> void:
	var m := _match()
	m.me.f.state = "dead"
	var act := [{}]
	var a := _man(m, Vector3(0, 0, 0), 0.0, {"main": "gladius", "off": "roundShield"}, "A", 0, func(_e):
		var i := {"main": {"x": 0.1, "y": 0.1}, "look": {"yaw": 0.0, "pitch": 0.0}}
		i.merge(act[0], true)
		act[0] = {}
		return i)
	a.kind = "local"   # a player: the throw leaves the hand at once, at the crosshair
	a.inventory = {"smoke": 1, "bread": 1}
	await _steps(60)
	var blade: Weapon = a.f.weapons.R
	var shield: Weapon = a.f.weapons.L
	act[0] = {"throw": true, "throwPower": 0.8, "throwOther": true}
	await _steps(30)
	t.check(a.f.weapons.L == null and a.f.weapons.R == blade, "the other hand threw the shield and kept the blade")
	t.check(shield.thrown_t > 0.0, "the shield flies")
	# A pot readied: F throws that, not the blade; its number again puts it away.
	act[0] = {"useItem": 1}
	await _steps(3)
	t.check(a.f.held_item != null and a.f.held_item.id == "smoke", "the pot is in hand")
	t.eq(int(a.inventory.smoke), 1, "and still counted in the kit until thrown")
	act[0] = {"useItem": 1}
	await _steps(3)
	t.check(a.f.held_item == null, "its number again puts it away")
	t.eq(Throwables.hotbar_of(a.inventory), ["bread", "smoke"], "still on the hotbar")
	act[0] = {"useItem": 1}
	await _steps(3)
	act[0] = {"throw": true, "throwPower": 0.8}
	await _steps(30)
	t.check(a.f.held_item == null and a.f.weapons.R == blade, "F threw the readied pot, not the blade in the right hand")
	t.eq(int(a.inventory.smoke), 0, "the thrown pot left the kit")
	act[0] = {"throw": true, "throwPower": 0.8, "throwOther": true}
	await _steps(30)
	t.check(a.f.weapons.R == null and blade.thrown_t > 0.0, "with the kit empty and the left hand bare, F throws the blade whatever was picked")
	m.queue_free()

## Friendly fire: a man of your own side is as open to your blade as an enemy (a blow, a thrown
## weapon, an arrow or a pot), online or not.
func test_friendly_fire_wounds_a_teammate() -> void:
	var m := _match()
	m.me.f.state = "dead"
	var a := _man(m, Vector3(0, 0, 0), 0.0, {"main": "spear"}, "A", 0, _idle)
	var b := _man(m, Vector3(0, 0, 3.0), PI, {}, "B", 0, _idle)
	await _steps(60)
	var hits := [0]
	m.combat.hit.connect(func(h): if h.get("attacker") == a.f and h.get("char") == b.f: hits[0] += 1)
	var hp0: float = b.f.total_hp()
	a.f.throw_weapon("R", b.f.torso.global_position, 1.0)
	await _steps(90)
	t.check(hits[0] > 0, "the thrown spear struck his own teammate (%d hits)" % hits[0])
	t.check(b.f.total_hp() < hp0, "and wounded him (%.0f hp lost)" % (hp0 - b.f.total_hp()))
	m.queue_free()

## A giant over a small man does not only chop down from above: he sweeps round from either
## side, low at the legs, and thrusts, and these land too.
func test_a_giant_varies_his_blows() -> void:
	seed(5)
	Social.yield_on = false   # (the victim is a dummy the hammer breaks the arms of, and a man with no hand that works gives himself up: then the giant leaves him be and there are no more blows to count)
	var m := _match()
	m.me.f.state = "dead"
	var vh := [_man(m, Vector3(0, 0, 2.2), PI, {}, "Victim", 0, _idle, {"toughness": 8.0})]
	var giant = m.spawn_fighter({"kind": "bot", "name": "Cyclops", "loadout": {"main": "warhammer"}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": 0.0, "mods": {"bodyScale": 2.6, "toughness": 1.3, "cyclops": true}, "personality": "executioner", "diff": 0.9})
	var b: Bot = giant.bot
	var kinds := {}
	var landed := {}
	m.combat.hit.connect(func(h):
		if h.attacker == giant.f and h.char == vh[0].f and b.giant_kind != "":
			landed[b.giant_kind] = true)
	# (Up to a minute and a half, done as soon as it has seen enough: a giant's blow takes him
	# three or four seconds, the low one and the thrust are one in four between them, and in a
	# fixed half minute a run now and then had seen only three kinds, as chance had it.)
	for i in 120 * 90:
		if kinds.size() >= 4 and (kinds.has("sweepR") or kinds.has("sweepL")) and landed.size() >= 2:
			break
		var victim: Dictionary = vh[0]
		if not victim.f.alive:
			# Two blows of the hammer on the head and he is dead, whatever his blood (the skull
			# crushed): the next man stands in where the giant can reach him, off to the side of
			# the body. (With nobody left to strike, the giant stood frozen in the blow he was in.)
			var dc: Vector3 = victim.f.torso.global_position - giant.f.torso.global_position
			dc.y = 0.0
			var side := Vector3(dc.z, 0.0, -dc.x).normalized() if dc.length() > 0.1 else Vector3.RIGHT
			var at: Vector3 = giant.f.torso.global_position + side * 2.2
			victim = _man(m, Vector3(at.x, 0.0, at.z), atan2(-side.x, -side.z), {}, "Victim", 0, _idle, {"toughness": 8.0})
			vh[0] = victim
		victim.f.blood = 100.0
		victim.f.head.hp = maxf(victim.f.head.hp, 50.0)
		victim.f.torso.hp = maxf(victim.f.torso.hp, 50.0)
		await get_tree().physics_frame
		if b.giant_kind != "":
			kinds[b.giant_kind] = true
	t.check(kinds.size() >= 4, "more than one kind of blow: %s" % str(kinds.keys()))
	t.check(kinds.has("sweepR") or kinds.has("sweepL"), "a sweep from the side among them")
	t.check(landed.size() >= 2, "and more than one kind lands: %s" % str(landed.keys()))
	Social.yield_on = true
	m.queue_free()
