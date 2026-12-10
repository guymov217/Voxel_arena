extends Node
## A giant is not made to crawl by two blows of a hammer, one to each leg, and he does not fall to any kick of a small gladiator (the owner: "the giants are disabled so easily by a blow of a hammer to the
## legs, and start crawling at once", and "a giant should not fall so easily from any kick of a small gladiator").
##
## The bone: the one blow that cracked a giant's leg bone broke it through as well (the blow's own crater into the bone asked for the break a second time, and a cracked bone breaks under any blow), so
## a blow to each leg and he was down: now a blow however hard only cracks a giant's limb bone, it breaks through under a second, separate blow (Fighter.sturdy_giant_limb, `giant_crack_grace` after the
## crack, as a player's arm does), and a man's leg breaks as it did.
## The kick: it took the legs from under a giant as it does from a man (the chance had nothing of his size in it): a plain kick's chance now counts the size of the one who kicks against the one kicked
## (Combat.kick_sweep), a man's against a man, or a giant's against anyone, as it was.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": [], "headless": true, "seed": 5})
	m.me.f.teleport(Vector3(30, 0, 30))
	return m

func _foe(m: Match, spec: Dictionary) -> Fighter:
	var e = m.spawn_fighter(spec)
	e.erase("bot")
	e.drive = func(_e): return {}
	e.f.teleport(Vector3(0, 0.1, 0))
	return e.f

func _giant(m: Match, kind: String) -> Fighter:
	return _foe(m, m.enemy_spec({"e": kind, "boss": true}, 0, 1))

func _man(m: Match) -> Fighter:
	return _foe(m, {"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})

## A blow of a hammer (J, hard, a crushing head) on the outside of `part`, as Combat._blow brings it to Fighter.apply_hit.
func _hammer(f: Fighter, part: VoxelPart, J: float) -> void:
	var gt := part.global_transform
	var bx := gt.basis.orthonormalized() * Vector3(1, 0, 0)
	var sgn := 1.0 if String(part.part_name).ends_with("R") else -1.0
	var lps := part.local_positions()
	var c: float = part.vf * part.part_scale
	var best := -INF
	var at_l := Vector3(part.half_ext.x * sgn, 0, 0)
	for i in lps.size():
		if part.alive[i] != 1:
			continue
		var q: Vector3 = lps[i]
		if absf(q.y) > c * 1.1 or absf(q.z) > c * 1.1:
			continue
		if q.x * sgn > best:
			best = q.x * sgn
			at_l = q
	f.apply_hit(part, {"impulse": J, "type": "blunt", "hardness": 0.9, "heavy": clampf(J / 60.0, 0.0, 1.0), "point": gt * at_l, "dir": -bx * sgn, "weapon": true, "wsz": 3.0, "hand": 9.0})

func test_one_hammer_blow_cracks_a_giants_leg_bone_and_does_not_break_it() -> void:
	seed(21)
	for kind in ["cyclops", "minotaur", "troll", "titan"]:
		var m := _match()
		var f := _giant(m, kind)
		await _steps(150)
		var shin: VoxelPart = f.by_name["shinR"]
		_hammer(f, shin, 60.0)
		await _steps(20)
		t.check(shin.fracture == 1 and not shin.fractured, "%s: a hammer blow of J 60 cracks the bone of his shin and no more (fracture %d)" % [kind, shin.fracture])
		t.check(f.can_stand() and f.state == "stand", "%s: and he stands on it" % kind)
		m.queue_free()
		await _steps(4)

func test_the_bone_breaks_under_a_second_blow_not_in_the_same_flurry() -> void:
	seed(22)
	for kind in ["cyclops", "titan"]:
		var m := _match()
		var f := _giant(m, kind)
		await _steps(150)
		var shin: VoxelPart = f.by_name["shinL"]
		_hammer(f, shin, 60.0)
		await _steps(120)   # (a second: a swing's time)
		_hammer(f, shin, 60.0)
		await _steps(20)
		t.check(shin.fracture == 1 and not shin.fractured, "%s: a second blow a second after the first is the same flurry: the bone is cracked still" % kind)
		var blows := 0
		while not shin.fractured and blows < 8:
			await _steps(int((Fighter.giant_crack_grace + 0.5) * 120.0))
			_hammer(f, shin, 60.0)
			await _steps(20)
			blows += 1
		t.check(shin.fractured and blows == Fighter.GIANT_BREAK_BLOWS, "%s: it breaks through under %d separate blows after the crack (%d, fracture %d)" % [kind, Fighter.GIANT_BREAK_BLOWS, blows, shin.fracture])
		m.queue_free()
		await _steps(4)

func test_a_giant_takes_a_few_blows_to_the_legs_to_crawl_not_two() -> void:
	seed(23)
	var m := _match()
	var f := _giant(m, "troll")
	await _steps(150)
	var crawl_at := -1
	for k in 14:
		_hammer(f, f.by_name["shinR" if k % 2 == 0 else "shinL"], 60.0)
		await _steps(130)   # (a hammer's swing: a second and a bit)
		if crawl_at < 0 and (f.state == "down" or f.crawling or not f.can_stand()):
			crawl_at = k + 1
			break
	t.check(crawl_at >= 7, "a troll is on his feet through the first six blows to his legs, one after the other (down at blow %d)" % crawl_at)
	t.check(crawl_at != -1 and crawl_at <= 10, "but the legs go in the end, a few blows on (down at blow %d)" % crawl_at)
	m.queue_free()

func test_a_mans_leg_breaks_as_it_did() -> void:
	seed(24)
	var m := _match()
	var f := _man(m)
	await _steps(150)
	var shin: VoxelPart = f.by_name["shinR"]
	_hammer(f, shin, 60.0)
	await _steps(20)
	t.check(shin.fractured, "a hammer blow of J 60 breaks a man's shin through (fracture %d)" % shin.fracture)
	m.queue_free()

func test_a_kicks_chance_to_fell_counts_the_size_of_the_man_kicked() -> void:
	# J 20, he is on the move, out of breath and a little reeling: the worst case a man has met.
	var man := Combat.kick_sweep(20.0, true, true, 0.1, 1.0, 1.0)
	t.check(absf(man - (0.12 + 0.12 + 0.015) * (20.0 / 22.0)) < 1e-6, "a man's kick on a man is the chance it was (%.4f)" % man)
	for s in [2.0, 2.3, 2.6, 3.2]:
		var g := Combat.kick_sweep(20.0, true, true, 0.1, 1.0, s)
		t.check(g <= man * 0.26 and g > 0.0, "on a giant of %.1f it is a fraction of that (%.4f against %.4f)" % [s, g, man])
	t.check(Combat.kick_sweep(20.0, true, true, 0.1, 2.6, 1.0) == man, "a giant's kick on a man is as it was")
	t.check(Combat.kick_sweep(20.0, true, true, 0.1, 2.0, 3.2) < man and Combat.kick_sweep(20.0, true, true, 0.1, 2.0, 3.2) > Combat.kick_sweep(20.0, true, true, 0.1, 1.0, 3.2), "a smaller giant's kick on a bigger is between the two")
	t.check(Combat.kick_sweep(20.0, false, false, 0.0, 1.0, 2.6) == 0.0, "a giant standing quiet, fresh and steady is never swept")

func test_a_small_mans_kicks_on_a_giants_leg_have_little_chance_of_felling_him() -> void:
	seed(25)
	var m := _match()
	var v := _giant(m, "cyclops")
	var a = m.spawn_fighter({"kind": "bot", "name": "A", "loadout": {}, "team": 2, "pos": Vector3(0, 0, -3), "yaw": 0.0})
	a.erase("bot")
	var st := {"n": 0}
	a.drive = func(_e):
		var o := {"kick": st.n % 70 == 35}
		st.n += 1
		return o
	await _steps(150)
	var sh: VoxelPart = v.by_name["shinR"]
	var sweeps := []
	m.combat.hit.connect(func(h): if h.get("kick", false) and h.char == v: sweeps.append(float(h.res.get("sweep", -1.0))))
	# (Square before his right leg, a kick's length off, before each kick: a kick moves a man, and one that goes between his legs lands nowhere.)
	for k in 30 * 70:
		if k % 70 == 0:
			a.f.teleport(Vector3(sh.global_position.x, 0.1, sh.global_position.z - 1.0))
			a.f.yaw = 0.0
		await get_tree().physics_frame
		a.f.stamina = 100.0
		v.stamina = 20.0   # (out of breath: the worst case, as a man's test of it)
		if sweeps.size() >= 2:
			break
	t.check(sweeps.size() >= 1, "the kicks land on his shin (%d of them)" % sweeps.size())
	t.check(sweeps.all(func(s): return s >= 0.0 and s < 0.05), "and each has at the most one chance in twenty of felling him, out of breath as he is (%s)" % str(sweeps))
	t.check(v.state == "stand", "he stands (%s)" % v.state)
	m.queue_free()
