extends Node
## A push kick (user, #352 and again: a long press of the kick's key is a hard kick to the belly, not a charged one, and the man who kicks is not launched by it): the key tapped is the kick it
## ever was; held past the knee coming up, the kick waits there, the knee up and the heel drawn in, and past PUSH_ARM s of the press it goes out by itself, at one strength whatever the hold,
## the foot at his waist, the man sent back (not up, not far) and often felled; the man who kicks is not carried with it; it costs breath; a man out of breath or knocked down lets it go
## as a plain kick; the held key goes over the wire.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## A fresh match with a kicker (his input: the kick on the first step, the key held for `hold` seconds) and a man standing before him, and what came of it: {hits: [[J, dmg, push, where the foot met him
## (y), winded, the part, the key still down]...], vmax (the victim's top speed), vrise (how high his trunk went), dx, dz, fell, wind: samples [s, the kick's wind state, its clock, how long held,
## stamina, the key down], held_s (how long the kick waited wound), dzpeak and dxpeak (how far back and aside his trunk went at the most), kicker, victim, match, kmax (the kicker's top flat speed), kup (his top upward speed), kcarried (how far his trunk was carried,
## m)}. `breath` is the kicker's stamina at the start, `during` a callback (steps, kicker) now and then, `gap` how far apart their trunks stand (m).
func _duel(hold: float, sd: int, breath := 100.0, during := Callable(), gap := 0.85) -> Dictionary:
	seed(100 + sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3 + sd, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -12))
	var a = m.spawn_fighter({"kind": "bot", "name": "A", "loadout": {}, "team": 2, "pos": Vector3(0, 0, -gap), "yaw": 0.0})
	a.erase("bot")
	var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": PI})
	v.erase("bot")
	v.drive = func(_e): return {}
	var st := {"kick": false, "hold": false}
	a.drive = func(_e):
		var o := {"kick": st.kick, "kickHold": st.hold}
		st.kick = false
		return o
	await _steps(100)
	a.f.stamina = breath
	var out := {"hits": [], "vmax": 0.0, "vrise": 0.0, "dx": 0.0, "dz": 0.0, "dzpeak": 0.0, "dxpeak": 0.0, "fell": false, "wind": [], "held_s": 0.0, "kicker": a.f, "victim": v.f, "match": m, "struck_while_held": 0, "kicker_fell": false, "kmax": 0.0, "kup": 0.0, "kcarried": 0.0}
	m.combat.hit.connect(func(h):
		if h.get("kick", false) and h.char == v.f:
			out.hits.append([float(h.get("J", 0.0)), float(h.res.get("dmg", 0.0)), float(h.get("push", 0.0)), (h.get("p", Vector3.ZERO) as Vector3).y, bool(h.res.get("winded", false)), String(h.part.part_name), st.hold])
			if a.f.kick_wind == 1:
				out.struck_while_held += 1)
	var x0: float = v.f.torso.global_position.x
	var z0: float = v.f.torso.global_position.z
	var y0: float = v.f.torso.global_position.y
	var kz0: float = a.f.torso.global_position.z
	st.kick = true
	st.hold = hold > 0.0
	var t_hold := 0.0
	for k in int((hold + 1.4) * 120.0):
		await get_tree().physics_frame
		if st.hold:
			t_hold += 1.0 / 120.0
			if t_hold >= hold:
				st.hold = false
		if a.f.kick_wind == 1:
			out.held_s += 1.0 / 120.0
		if k % 6 == 0:
			out.wind.append([k / 120.0, a.f.kick_wind, a.f.kick_timer, a.f.kick_hold, a.f.stamina, st.hold])
		if during.is_valid():
			during.call(k, a.f)
		out.vmax = maxf(out.vmax, v.f.torso.linear_velocity.length())
		out.vrise = maxf(out.vrise, v.f.torso.global_position.y - y0)
		out.dzpeak = maxf(out.dzpeak, absf(v.f.torso.global_position.z - z0))
		out.dxpeak = maxf(out.dxpeak, absf(v.f.torso.global_position.x - x0))
		var kv: Vector3 = a.f.torso.linear_velocity
		out.kmax = maxf(out.kmax, Vector2(kv.x, kv.z).length())
		out.kup = maxf(out.kup, kv.y)
		if v.f.state != "stand":
			out.fell = true
		if a.f.state != "stand":
			out.kicker_fell = true
	out.dx = v.f.torso.global_position.x - x0
	out.dz = v.f.torso.global_position.z - z0
	out.kcarried = absf(a.f.torso.global_position.z - kz0)
	return out

func _free(d: Dictionary) -> void:
	d.match.queue_free()

## The kicker's breath a half second after the key was pressed (a sample of `wind`).
func _breath_at_half_second(d: Dictionary) -> float:
	for w in d.wind:
		if w[0] >= 0.5:
			return w[4]
	return -1.0

func test_a_tap_of_the_key_is_the_plain_kick_it_was() -> void:
	var d := await _duel(0.0, 0)
	var winds: Array = d.wind.filter(func(w): return w[1] != 0)
	t.check(winds.is_empty(), "a tap never winds the kick up")
	t.check(d.hits.size() == 1 and absf(d.hits[0][0] - 20.0) < 0.5 and d.hits[0][2] == 0.0, "the kick lands as it did: J %s" % str(d.hits))
	t.check(not d.fell and d.vmax < 2.0, "and shoves him a little (his top speed %.2f)" % d.vmax)
	t.check(d.kicker.kick_timer == 0.0 and d.kicker.kick_wind == 0 and d.kicker.kick_push == 0.0, "and is over")
	_free(d)
	# The key let go a moment after the knee is up, short of a long press: the plain kick, from where the knee is.
	var d2 := await _duel(0.2, 1)
	t.check(d2.hits.size() == 1 and d2.hits[0][2] == 0.0 and absf(d2.hits[0][0] - 20.0) < 0.5, "held a moment and let go, it is the plain kick (J %s)" % str(d2.hits))
	_free(d2)

func test_a_long_press_waits_with_the_knee_up_and_goes_out_by_itself() -> void:
	var d := await _duel(1.0, 2)
	var held: Array = d.wind.filter(func(w): return w[1] == 1)
	t.check(held.size() >= 2, "the kick waits, wound, while the key is down (%d samples)" % held.size())
	var steady: bool = held.all(func(w): return absf(w[2] - (Fighter.KICK_TIME - Fighter.PUSH_AT)) < 0.002)
	t.check(steady, "its clock held where the knee is up (%s)" % str(held.slice(0, 3)))
	t.check(d.struck_while_held == 0, "and no blow lands from the foot while it is held")
	t.check(absf(d.held_s - Fighter.PUSH_HOLD) < 0.03, "it waits no longer than the long press asks (%.2f s held past the knee; it asks %.2f)" % [d.held_s, Fighter.PUSH_HOLD])
	var out: Array = d.wind.filter(func(w): return w[1] == 2 and w[5])
	t.check(not out.is_empty(), "and it goes out by itself, with the key still down (%d samples)" % out.size())
	t.check(d.hits.size() == 1 and d.hits[0][2] == 1.0 and d.hits[0][0] >= 27.0, "and lands once, as a push kick (%s)" % str(d.hits))
	t.check(d.hits.size() == 1 and d.hits[0][6], "the key not yet let go when it lands")
	_free(d)

func test_the_push_kick_costs_breath_over_the_kicks_twelve() -> void:
	var plain := await _duel(0.0, 3)
	var plain_left := _breath_at_half_second(plain)
	_free(plain)
	await _steps(2)
	var hard := await _duel(1.0, 3)
	var hard_left := _breath_at_half_second(hard)
	_free(hard)
	t.check(plain_left > 0.0 and plain_left - hard_left >= Fighter.PUSH_COST - 3.0, "it takes its breath: %.0f left after a plain kick, %.0f after a push kick (it costs %.0f over)" % [plain_left, hard_left, Fighter.PUSH_COST])

## The voxels a man has lost: what the same body of another man, untouched, has over him.
func _lost(whole: Fighter, hurt: Fighter) -> int:
	var n := 0
	for i in hurt.parts.size():
		n += int(whole.parts[i].alive_count) - int(hurt.parts[i].alive_count)
	return n

## User ("really strong"): a push kick shoves hard but wounds modestly: its blow is J 28 (the plain kick's is 20; it was 40, which took 62 voxels off a belly, 5% of his blood and hurt an organ).
func test_a_push_kick_wounds_modestly_not_a_third_more_than_a_plain_one() -> void:
	var plain := await _duel(0.0, 30)
	var plain_lost := _lost(plain.kicker, plain.victim)
	_free(plain)
	var d := await _duel(1.0, 31)
	var lost := _lost(d.kicker, d.victim)
	var blood: float = 100.0 - d.victim.blood
	t.check(d.hits.size() == 1 and d.hits[0][0] < 30.0 and d.hits[0][0] > 20.0, "its blow is between the plain kick's and what it was (J %s)" % str(d.hits))
	t.check(lost > plain_lost and lost < 40, "it takes a few dozen voxels, more than the plain kick (%d against %d), not the 62 it took" % [lost, plain_lost])
	t.check(blood < 2.5, "and under two and a half per cent of his blood (%.1f), not five" % blood)
	t.check(d.vmax > 3.0, "while it sends him back as hard as it did (%.1f m/s)" % d.vmax)
	_free(d)

func test_the_strength_is_the_same_however_long_the_key_is_held() -> void:
	# (Not a charge: held for a little over the long press or for a long while, the same kick.)
	var rows := []
	for hold in [0.4, 0.7, 1.3]:
		var d := await _duel(hold, 4)
		rows.append({"J": d.hits[0][0] if d.hits.size() > 0 else 0.0, "push": d.hits[0][2] if d.hits.size() > 0 else -1.0, "v": d.vmax, "winded": d.hits.size() > 0 and d.hits[0][4]})
		_free(d)
		await _steps(2)
	t.check(rows.all(func(r): return r.push == 1.0 and r.J >= 27.0 and r.winded), "each lands as the one push kick and takes his wind (%s)" % str(rows))
	t.check(absf(rows[0].J - rows[2].J) < 0.5 and absf(rows[0].v - rows[1].v) < 0.2 * rows[0].v and absf(rows[0].v - rows[2].v) < 0.2 * rows[0].v, "the blow and the shove are the same (J %.1f, %.1f, %.1f; his top speed %.1f, %.1f, %.1f m/s)" % [rows[0].J, rows[1].J, rows[2].J, rows[0].v, rows[1].v, rows[2].v])

func test_a_push_kick_lands_on_his_belly_in_one_blow() -> void:
	# (The foot comes out at the height of his belt, not up at his chest nor down at his shins, whether he stands close or a pace off, and the foot that has landed lands no more.)
	for gap in [0.75, 0.85, 0.95]:
		var d := await _duel(0.6, 5, 100.0, Callable(), gap)
		t.check(d.hits.size() == 1, "one blow, the foot pressed on him lands no more (gap %.2f: %d hits)" % [gap, d.hits.size()])
		if d.hits.size() >= 1:
			var y: float = d.hits[0][3]
			t.check(y > 0.8 and y < 1.15, "at his belly (the foot met him at %.2f m up on his %s, gap %.2f)" % [y, d.hits[0][5], gap])
			t.check(d.hits[0][5] == "torso", "on his trunk, not his legs nor his arms nor his head (%s, gap %.2f)" % [d.hits[0][5], gap])
			t.check(d.hits[0][4], "and it takes his wind (gap %.2f)" % gap)
		_free(d)
		await _steps(2)

func test_a_push_kick_sends_him_straight_back_not_up_and_the_kicker_is_not_carried_with_it() -> void:
	var d := await _duel(0.6, 6)
	t.check(d.dzpeak > 0.2 and d.dxpeak < 0.4 * d.dzpeak + 0.05, "he goes back along the line from the kicker, not aside (%.2f m along at the most, %.2f m across)" % [d.dzpeak, d.dxpeak])
	t.check(d.vmax > 2.2 and d.vmax < 5.0, "sent back, not launched: his top speed %.1f m/s" % d.vmax)
	t.check(d.vrise < 0.3, "and not up: his trunk rose %.2f m" % d.vrise)
	t.check(not d.kicker_fell and d.kicker.state == "stand", "the kicker stays on his feet through it (%s)" % d.kicker.state)
	t.check(d.kmax < 0.6 and d.kup < 0.5 and d.kcarried < 0.15, "and is not driven by it: his trunk's top speed %.2f m/s flat, %.2f up, carried %.2f m" % [d.kmax, d.kup, d.kcarried])
	_free(d)

func test_a_push_kick_throws_a_man_off_his_feet_far_oftener_than_a_plain_one() -> void:
	var fell_full := 0
	var fell_plain := 0
	var shoved := 0.0
	var moved := 0
	var peaks := []
	for sd in 6:
		var f := await _duel(0.6, 10 + sd)
		var p := await _duel(0.0, 10 + sd)
		fell_full += 1 if f.fell else 0
		fell_plain += 1 if p.fell else 0
		shoved += f.dzpeak
		moved += 1 if f.vmax > 2.5 else 0
		peaks.append("%.2f%s/%s" % [f.dzpeak, "F" if f.fell else "", ",".join(f.hits.map(func(h): return "%s@%.2f" % [h[5], h[3]]))])
		_free(f)
		_free(p)
	t.check(fell_full >= 3, "a push kick fells him most times (%d of 6)" % fell_full)
	t.check(fell_plain <= 1, "a plain one hardly ever (%d of 6)" % fell_plain)
	t.check(moved >= 6, "and it never fails to move him: every one of 6 shoves him at over 2.5 m/s, on his feet or off (%d: %s)" % [moved, str(peaks)])
	t.check(shoved / 6.0 > 0.8, "and sends him back (%.2f m at the most, on the average)" % (shoved / 6.0))

func test_a_man_out_of_breath_lets_the_long_press_go_as_a_plain_kick() -> void:
	# Breath for the kick, and little over: not enough for the hard one (it takes its ten over the kick's twelve), so the kick that goes out is the plain one, at once, the key still down.
	var d := await _duel(1.2, 20, 17.0)
	var wound: Array = d.wind.filter(func(w): return w[1] != 0)
	t.check(wound.is_empty(), "it does not wait wound for a hard kick he has not the breath for (%d samples)" % wound.size())
	t.check(d.hits.size() == 1 and d.hits[0][2] == 0.0 and absf(d.hits[0][0] - 20.0) < 0.5, "it is the plain kick (%s)" % str(d.hits))
	t.check(d.kicker.kick_timer == 0.0 and d.kicker.kick_wind == 0 and d.kicker.kick_push == 0.0, "and the kick is over, not hung (the breath got back in it does not wind it up again)")
	_free(d)
	# With the breath for it the same press is the hard kick.
	var d2 := await _duel(1.2, 20, 12.0 + Fighter.PUSH_COST + 6.0)
	t.check(d2.hits.size() == 1 and d2.hits[0][2] == 1.0, "and with the breath it is the push kick (%s)" % str(d2.hits))
	_free(d2)

func test_a_man_knocked_down_in_the_wind_up_does_not_hang_the_kick() -> void:
	var drop := func(k: int, f: Fighter) -> void:
		if k == 24:
			f.fall(30.0, true)
	var d := await _duel(1.5, 21, 100.0, drop)
	t.check(d.kicker.kick_timer == 0.0 and d.kicker.kick_wind == 0 and d.kicker.kick_hold == 0.0, "the kick is over (clock %.2f, wind-up %d)" % [d.kicker.kick_timer, d.kicker.kick_wind])
	_free(d)

func test_a_push_kick_lands_on_a_beast_as_a_blow_and_a_shove() -> void:
	# (A beast is not sent back with the whole of him as a man is, nor felled as lightly when it is bigger than the man: the blow and the trunk's shove, no more.)
	var landed := 0
	for gap in [0.9, 1.0, 1.1, 1.2]:
		seed(100)
		var m := Match.new()
		add_child(m)
		m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
		m.me.f.teleport(Vector3(0, 0, -12))
		var a = m.spawn_fighter({"kind": "bot", "name": "A", "loadout": {}, "team": 2, "pos": Vector3(0, 0, -gap), "yaw": 0.0})
		a.erase("bot")
		var b = m.spawn_beast({"beast": "boar", "team": 1, "pos": Vector3(0, 0.1, 0.0), "yaw": PI, "harmless": true})
		var st := {"kick": false, "hold": false}
		a.drive = func(_e):
			var o := {"kick": st.kick, "kickHold": st.hold}
			st.kick = false
			return o
		await _steps(100)
		var hits := []
		m.combat.hit.connect(func(h):
			if h.get("kick", false) and h.char == b.f:
				hits.append([float(h.get("J", 0.0)), float(h.get("push", 0.0))]))
		st.kick = true
		st.hold = true
		var t_hold := 0.0
		for k in int(2.0 * 120.0):
			await get_tree().physics_frame
			if st.hold:
				t_hold += 1.0 / 120.0
				if t_hold >= 0.6:
					st.hold = false
		if hits.size() > 0:
			landed += 1
			t.check(hits.size() == 1 and hits[0][1] > 0.99 and hits[0][0] >= 27.0, "it lands once and as a push kick (%s, gap %.1f)" % [str(hits), gap])
		t.check(a.f.kick_timer == 0.0 and a.f.kick_wind == 0, "and the kick ends (gap %.1f)" % gap)
		m.queue_free()
		await _steps(2)
	t.check(landed >= 1, "it landed on the boar at one of the gaps at least (%d of 4)" % landed)

## The height (m) of a man's foot above the sand: the sole of the shin of `side`.
func _sole_y(f: Fighter, side: String) -> float:
	var shin: VoxelPart = f._legs[side][1]
	return (shin.global_transform * Vector3(0, -shin.half_ext.y, 0)).y

## A man walking on (`inputs`: mx, mz, sprint; none, he stands) who presses the kick `delay` s into the walk and holds the key for `hold` s, nobody before him, and how his kick came out: {side (the leg
## that kicked), foot (the kicking foot's top height, m), low (his trunk's lowest, m), pushed, pace (his flat speed as the key went down, m/s), wound (his top flat speed once the knee is held up, m/s),
## slow (his lowest flat speed through the first 0.4 s of the kick), model (what share of his walk a guest's model of him is given, MovePredictor, with the knee held)}.
func _stride(delay: float, hold: float, inputs: Dictionary, sd: int) -> Dictionary:
	seed(300 + sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 7 + sd, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -30))
	var a = m.spawn_fighter({"kind": "bot", "name": "A", "loadout": {}, "team": 2, "pos": Vector3(0, 0, -12), "yaw": 0.0})
	a.erase("bot")
	var st := {"kick": false, "hold": false}
	a.drive = func(_e):
		var o := {"kick": st.kick, "kickHold": st.hold, "mx": float(inputs.get("mx", 0.0)), "mz": float(inputs.get("mz", 0.0)), "sprint": bool(inputs.get("sprint", false))}
		st.kick = false
		return o
	await _steps(100)
	if inputs.has("mx") or inputs.has("mz"):
		await _steps(int((1.2 + delay) * 120.0))
	var f: Fighter = a.f
	var lv: Vector3 = f.torso.linear_velocity
	var out := {"side": "?", "foot": 0.0, "low": 9.0, "pushed": false, "pace": Vector2(lv.x, lv.z).length(), "wound": 0.0, "slow": 99.0, "model": 1.0}
	st.kick = true
	st.hold = hold > 0.0
	var t_hold := 0.0
	var steps := int((hold + 0.9) * 120.0)
	for k in steps:
		await get_tree().physics_frame
		if st.hold:
			t_hold += 1.0 / 120.0
			if t_hold >= hold:
				st.hold = false
		out.side = f.kick_side
		out.foot = maxf(out.foot, _sole_y(f, f.kick_side))
		out.low = minf(out.low, f.torso.global_position.y)
		if f.kick_push > 0.0:
			out.pushed = true
		var w: Vector3 = f.torso.linear_velocity
		var pace_now := Vector2(w.x, w.z).length()
		if f.kick_wind == 1 and f.kick_hold > 0.08:
			out.wound = maxf(out.wound, pace_now)
			out.model = f.walk_pace() / maxf(0.01, f.pace_now)
		if k >= 12 and k < 48:
			out.slow = minf(out.slow, pace_now)
	m.queue_free()
	await _steps(2)
	return out

## User: "the push kick does not always come out right, and when it is while walking he cannot kick upward, he is in the middle of a step". The one behind is the leg that kicks (the other, ahead of him or in
## the air mid-step, carries him), the right as it was where they stand level.
func test_the_leg_that_kicks_in_a_stride_is_the_one_behind() -> void:
	# (feet ahead of the trunk, in m along the way he goes; and whether each is in the air)
	t.check(Fighter.kick_leg_of(0.0, 0.0, false, false) == "R", "standing level, the right as it was")
	t.check(Fighter.kick_leg_of(-0.3, 0.3, false, false) == "R" and Fighter.kick_leg_of(0.3, -0.3, false, false) == "L", "both feet down: the one behind kicks, either")
	t.check(Fighter.kick_leg_of(-0.5, -0.3, true, false) == "L", "the right foot in the air (it will come down ahead), the left down behind it: the left kicks")
	t.check(Fighter.kick_leg_of(-0.3, -0.5, false, true) == "R", "the left foot in the air, the right down: the right kicks")
	t.check(Fighter.kick_leg_of(0.4, -0.6, true, false) == "L", "and the foot in the air counts as ahead wherever it is on its way")
	t.check(Fighter.kick_leg_of(INF, 0.2, false, false) == "L" and Fighter.kick_leg_of(0.2, INF, false, false) == "R", "a leg that cannot kick does not (INF), whichever it is")
	t.check(Fighter.kick_leg_of(INF, INF, false, false) == "R", "and with neither able it is the right, as it was")

func test_a_push_kick_in_a_stride_comes_up_and_the_man_stands_to_it() -> void:
	# A man standing: the foot goes up to his belt. Walking, running, going aside: the same, at whatever step he is in (nine of them across the walk, as the press falls on them).
	var still := await _stride(0.0, 0.6, {}, 0)
	t.check(still.pushed and still.foot > 1.0 and still.side == "R", "standing, the right foot comes up to %.2f m" % still.foot)
	var sides := {}
	for mode in [["walking", {"mz": 1.0}, 0.7], ["running", {"mz": 1.0, "sprint": true}, 0.7], ["going aside", {"mx": 1.0}, 99.0]]:   # (aside, the weight goes over the foot that carries him, sideways: no pace asked)
		var worst := 9.0
		var low := 9.0
		var all_pushed := true
		var at := 0.0
		var wound_ratio := 0.0
		for i in 9:
			var d := float(i) * 0.075
			var r := await _stride(d, 0.6, mode[1], i)
			sides[r.side] = true
			if r.foot < worst:
				worst = r.foot
				at = d
			low = minf(low, r.low)
			all_pushed = all_pushed and r.pushed
			wound_ratio = maxf(wound_ratio, r.wound / maxf(0.1, r.pace))
		t.check(all_pushed, "%s: every one goes out as the push kick" % mode[0])
		t.check(worst > 0.7, "%s: the foot comes up to his belt at every step (lowest %.2f m, the press %.3f s into the walk; standing it is %.2f; it was 0.1 to 0.3 m)" % [mode[0], worst, at, still.foot])
		t.check(low > 0.85, "%s: and his trunk does not sink over the foot that carries him (lowest %.2f m)" % [mode[0], low])
		t.check(wound_ratio < float(mode[2]), "%s: he stands to it, not walking on over the foot (his pace with the knee held is at most %.2f of what it was)" % [mode[0], wound_ratio])
	t.check(sides.has("L") and sides.has("R"), "both legs are used for it, by where the feet are (%s)" % str(sides.keys()))
	var walk := await _stride(0.2, 0.6, {"mz": 1.0}, 3)
	t.check(absf(walk.model - Fighter.PUSH_STILL) < 0.01, "a guest's model of his walk is held to it as the host holds him (%.2f of his pace)" % walk.model)

## A man alone (bare, or with a sword and a shield) who throws a push kick at nothing, and how it looked: {lean (the trunk's lean, rad, forward positive, as the foot is out the farthest), head (the head's), reach (how far
## out of his trunk the foot goes, m), top (the kicking ankle's greatest height at the blow, m), behind (how far behind his trunk the foot is, at the most, in the half second after the kick; 0 if never),
## set (where the foot stands half a second after it, m ahead of his trunk)}.
func _look(armed: bool) -> Dictionary:
	seed(300)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 7, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -30))
	var a = m.spawn_fighter({"kind": "bot", "name": "A", "loadout": ({"main": "gladius", "off": "roundShield"} if armed else {}), "team": 2, "pos": Vector3(0, 0, -12), "yaw": 0.0})
	a.erase("bot")
	var st := {"kick": false, "hold": false}
	a.drive = func(_e):
		var o := {"kick": st.kick, "kickHold": st.hold}
		st.kick = false
		return o
	await _steps(100)
	var f: Fighter = a.f
	st.kick = true
	st.hold = true
	var out := {"lean": 9.0, "head": 9.0, "reach": 0.0, "top": 0.0, "behind": 0.0, "set": 9.0}
	var t_hold := 0.0
	var end_k := -1
	for k in 300:
		await get_tree().physics_frame
		if st.hold:
			t_hold += 1.0 / 120.0
			if t_hold >= 0.6:
				st.hold = false
		var shin: VoxelPart = f._legs[f.kick_side][1]
		var foot: Vector3 = shin.global_transform * Vector3(0, -shin.half_ext.y, 0)
		var ahead := foot.z - f.torso.global_position.z   # (he faces +z)
		if f.kick_wind == 2 and f.kick_strike():
			out.top = maxf(out.top, foot.y)
			if ahead > out.reach:
				out.reach = ahead
				out.lean = f.torso.global_transform.basis.y.z
				out.head = f.head.global_transform.basis.y.z
		elif f.kick_timer <= 0.0 and f.kick_wind == 0 and out.reach > 0.0:
			if end_k < 0:
				end_k = k
			var after := float(k - end_k) / 120.0
			if after < 0.5:
				out.behind = minf(out.behind, ahead)
			elif out.set > 8.0:
				out.set = ahead
	m.queue_free()
	await _steps(2)
	return out

## User: "from the pictures the player kicks like an idiot, it looks too silly". The trunk went in over the leg (upright at the blow, then pitched forward after it), the leg was thrown dead straight and
## then whipped back behind him, the foot left half a metre behind him to plant where it fell. Now the body behind the foot is a line leaning away from it, the knee is not locked, and the foot is set down
## under him, and the head is not tipped back with the trunk: the blow's reach and its height (the belly) are as they were.
func test_a_push_kick_leans_back_into_it_and_the_foot_is_set_down_under_him() -> void:
	for armed in [false, true]:
		var who := "armed" if armed else "bare"
		var o := await _look(armed)
		t.check(o.reach > 0.7, "%s: the foot goes out to %.2f m ahead of his trunk" % [who, o.reach])
		t.check(o.top > 0.85 and o.top < 1.15, "%s: at his belly, not up at his chest (the ankle at %.2f m)" % [who, o.top])
		t.check(o.lean < -0.1, "%s: the trunk leans back into the blow, away from the foot (%.2f rad, forward positive; it was upright: -0.03)" % [who, o.lean])
		t.check(o.head > -0.25, "%s: and his head is not tipped back with it, up at the sky: his eyes stay on the man he kicks (%.2f rad; it was -0.34)" % [who, o.head])
		t.check(o.behind > -0.15, "%s: the foot is not whipped back behind him after it (%.2f m behind his trunk at the most; it was 0.5)" % [who, o.behind])
		t.check(o.set > -0.05 and o.set < 0.3, "%s: and it is set down under him, a half second on (%.2f m ahead of his trunk; it was 0.17 behind)" % [who, o.set])

func test_a_tap_of_the_key_in_a_stride_does_not_stop_the_man() -> void:
	# (The plain kick is thrown on the move as it was: only the push kick is stood to.)
	var r := await _stride(0.2, 0.0, {"mz": 1.0}, 0)
	t.check(not r.pushed and r.slow > 0.6 * r.pace, "his pace through a plain kick (lowest %.2f m/s of %.2f)" % [r.slow, r.pace])

func test_the_held_key_goes_over_the_wire() -> void:
	var inp := {"mx": 1.0, "mz": -1.0, "sprint": true, "crouch": true, "jump": true, "kick": true, "kickHold": true, "grabHands": "both", "grip": true, "revive": true, "depthOn": true, "depth": 0.5, "aimAt": Vector3(1, 2, 3), "aimFrom": Vector3(0, 1, 0), "look": {"yaw": 1.5, "pitch": 0.2}, "seq": 77}
	var back := PlayerInput.unpack(PlayerInput.pack(inp))
	t.check(back.kickHold and back.kick and back.sprint and back.crouch and back.jump and back.grip and back.revive and back.depthOn and back.grabHands == "both" and int(back.seq) == 77, "the key held comes out held, and every other flag with it")
	inp.kickHold = false
	back = PlayerInput.unpack(PlayerInput.pack(inp))
	t.check(not back.kickHold and back.kick and back.grip and back.depthOn and int(back.seq) == 77, "and let go comes out let go, the kick's tap and the rest as they were")
	inp.erase("kickHold")
	t.check(not PlayerInput.unpack(PlayerInput.pack(inp)).kickHold, "an input that says nothing of it is not holding it")
