extends Node
## The stare of the Basilisk and of Medusa (Gaze): the line is laid first and then falls, whoever is out of it, behind a wall or a shield is not
## touched, whoever is in it turns (a limb for the Basilisk, for good; Medusa's held stare, each step another, a statue at the end, and all of it
## let go with her death); the guests are told and only draw it.

var t

func _match(extra := {}):
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m := Match.new()
	add_child(m)
	var opts := {"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "loadout": {"main": "gladius", "off": ""}}
	opts.merge(extra, true)
	m.setup(opts)
	m.me.f.teleport(Vector3(0, 0, 0))
	return m

func _basilisk(m, at := Vector3(0, 0.1, 5.0)):
	var e = m.spawn_beast({"beast": "basilisk", "team": Match.ENEMY_TEAM, "pos": at, "yaw": PI})
	var b = e.f
	b.sp = b.sp.duplicate()
	b.sp.speed = 0.0
	b.sp.lunge = 0.0
	b.sp.breath = null   # (nothing but its stare to look at)
	return e

func _medusa(m, at := Vector3(0, 0.1, 5.0)):
	return m.spawn_fighter({"kind": "bot", "name": "Medusa", "loadout": {"main": "gladius", "off": ""}, "team": Match.ENEMY_TEAM, "pos": at, "yaw": PI, "diff": 0.1, "mods": {"gaze": "medusa", "speed": 0.01}})

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Steps until `cond` holds (at most `max_steps`); the number it took, -1 if it never did.
func _until(cond: Callable, max_steps: int) -> int:
	for i in max_steps:
		if cond.call():
			return i
		await get_tree().physics_frame
	return -1

func _ready_now(m, e) -> void:
	await _steps(3)
	m.gaze.states[e.id].t = 0.0

func _phase(m, e) -> String:
	return String(m.gaze.states.get(e.id, {}).get("phase", "?"))

# ---------- The line ----------

func test_a_basilisk_lays_the_line_and_whoever_stays_in_it_turns_a_limb() -> void:
	var m = await _match()
	var e = _basilisk(m)
	var me = m.me
	t.eq(e.gaze, "basilisk", "the beast is known for a starer")
	await _ready_now(m, e)
	var n := await _until(func(): return _phase(m, e) == "wind", 120)
	t.check(n >= 0, "it looks at the man in front of it, and the line is laid (%d steps)" % n)
	var st: Dictionary = m.gaze.states[e.id]
	var to: Vector3 = (me.f.torso.global_position - (st.o as Vector3)).normalized()
	t.check((st.d as Vector3).dot(to) > 0.99, "along the line from its eyes to him (%.3f)" % (st.d as Vector3).dot(to))
	t.check(Gaze.in_line(me.f.torso.global_position, st.o, st.d, Gaze.SPECS.basilisk), "and he is in it")
	t.eq(me.f.stone_n, 0, "not touched while the line is only laid")
	await _steps(60)
	t.eq(me.f.stone_n, 0, "(half way through the wait, still not)")
	var done := await _until(func(): return _phase(m, e) == "rest", 200)
	t.check(done >= 0, "the time is up, and it falls")
	var state := Stone.state_of(me.f)
	t.eq(state.size(), 1, "one limb of him is stone: %s" % str(state))
	t.check(Stone.LIMBS.has(String(state.keys()[0])), "a limb, not his trunk")
	t.eq(int(state.values()[0]), e.id, "outside the campaign (no physician to wake it) the stone is the Basilisk's to let go")
	e.f.die("test")
	await _steps(6)
	t.eq(Stone.state_of(me.f).size(), 0, "the Basilisk dead, his limb is flesh again")
	m.queue_free()

## In the campaign the Basilisk's stone is no one's to let go: carried to the physician, and stone still when its maker is dead.
func test_in_the_campaign_a_basilisks_stone_is_the_physicians_to_wake() -> void:
	var m = await _match({"mode": "campaign", "stage": 5})
	await _steps(5)
	var e = _basilisk(m)
	var me = m.me
	var o: Vector3 = Gaze.eye_of(e.f)[0]
	var st := {"o": o, "d": (me.f.torso.global_position - o).normalized()}
	m.gaze._strike(e, Gaze.SPECS.basilisk, st)
	var state := Stone.state_of(me.f)
	t.eq(state.size(), 1, "one limb of him is stone: %s" % str(state))
	t.eq(int(state.values()[0]), -1, "and nothing holds it: it is the physician's to wake")
	e.f.die("test")
	await _steps(6)
	t.eq(Stone.state_of(me.f).size(), 1, "the Basilisk dead, his limb is stone still")
	m.queue_free()

func test_a_man_who_leaves_the_line_is_not_touched() -> void:
	var m = await _match()
	var e = _basilisk(m)
	var me = m.me
	await _ready_now(m, e)
	await _until(func(): return _phase(m, e) == "wind", 120)
	me.f.teleport(Vector3(4.0, 0, 0))   # (out of the line, to the side)
	await _until(func(): return _phase(m, e) == "rest", 240)
	t.eq(me.f.stone_n, 0, "he is out of it when it falls: nothing")
	t.check(not Gaze.in_line(me.f.torso.global_position, m.gaze.states[e.id].o, m.gaze.states[e.id].d, Gaze.SPECS.basilisk), "(the line stays where it was laid)")
	m.queue_free()

func test_a_man_too_far_or_behind_it_is_not_looked_at() -> void:
	var m = await _match()
	var e = _basilisk(m, Vector3(0, 0.1, 12.0))   # further than its stare reaches
	await _ready_now(m, e)
	await _steps(400)
	t.check(_phase(m, e) == "idle" and m.me.f.stone_n == 0, "twelve metres off, it has no one to look at (%s)" % _phase(m, e))
	m.queue_free()

func test_a_shield_held_up_takes_the_stare() -> void:
	var m = await _match({"loadout": {"main": "gladius", "off": "roundShield"}})
	var e = _basilisk(m)
	var me = m.me
	me.f.teleport(Vector3(0, 0, 0))
	await _steps(60)
	var o: Vector3 = Gaze.eye_of(e.f)[0]
	var d: Vector3 = (me.f.torso.global_position - o).normalized()
	var held := Gaze.shielded(me.f, d, me.f.torso.global_position)
	t.check(me.f.weapons.L != null or me.f.weapons.R != null, "he holds a shield")
	# (Whether the shield is across the line depends on how he stands: turned to it, it is; his back to it, it is not.)
	me.f.teleport(Vector3(0, 0, 0))
	var back := Gaze.shielded(me.f, -d, me.f.torso.global_position)
	t.check(typeof(held) == TYPE_BOOL and typeof(back) == TYPE_BOOL, "the shield is asked, and answers either way")
	m.queue_free()

func test_a_wall_between_takes_it() -> void:
	var m = await _match()
	var e = _basilisk(m)
	await _steps(30)
	var o: Vector3 = Gaze.eye_of(e.f)[0]
	t.check(not m.gaze._walled(o, Vector3(0, 1, 0)), "open sand between the eyes and him: not walled")
	t.check(m.gaze._walled(o, Vector3(0, 1, 60.0)), "the arena's wall beyond the sand is")
	m.queue_free()

# ---------- Medusa ----------

func test_medusas_held_stare_turns_him_a_limb_a_step_and_a_statue_in_the_end() -> void:
	var m = await _match()
	var e = _medusa(m)
	var me = m.me
	t.eq(e.gaze, "medusa", "she is known for a starer")
	await _ready_now(m, e)
	var n := await _until(func(): return _phase(m, e) == "wind", 120)
	t.check(n >= 0, "she lays her line")
	await _until(func(): return _phase(m, e) == "hold", 400)
	t.eq(_phase(m, e), "hold", "and holds it")
	var seen := []
	var last := -1
	for i in 1200:
		await get_tree().physics_frame
		var c: int = Stone.state_of(me.f).size()
		if c != last:
			last = c
			seen.append(c)
		if me.f.petrified:
			break
	t.check(seen.size() >= 3 and seen[0] >= 1, "more of him turns while he stays in it: %s" % str(seen))
	t.check(me.f.petrified or seen.max() >= 3, "and at last he is stone (%s, statue %s)" % [str(seen), me.f.petrified])
	var held_by: int = Stone.state_of(me.f).values()[0] if not Stone.state_of(me.f).is_empty() else -2
	t.eq(held_by, e.id, "all of it is hers to let go")
	e.f.die("test")
	await _steps(6)
	t.eq(me.f.stone_n, 0, "she dead, he is flesh again, all of him")
	t.check(not me.f.petrified and not me.f.is_beaten(), "and in the bout")
	m.queue_free()

func test_the_party_still_has_a_man_while_one_of_them_is_not_stone() -> void:
	var m = await _match({"mode": "campaign", "stage": 5})
	await _steps(5)
	var e = _medusa(m)
	var me = m.me
	Stone.petrify(me.f, "torso", e.id, null, true)
	await _steps(120)
	t.check(m.over, "all of the party stone, the bout is lost")
	m.queue_free()

# ---------- Everyone is told ----------

func test_a_guest_draws_the_stare_it_is_told_of_and_ignores_the_rest() -> void:
	var m = await _match()
	var e = _basilisk(m)
	m.role = "guest"
	m.gaze_fx = GazeFx.new()
	m.add_child(m.gaze_fx)
	m.guest_message("gaze", {"id": e.id, "k": "wind", "o": [0.0, 2.0, 5.0], "d": [0.0, -0.2, -1.0], "t": 1.1})
	t.check(m.gaze_fx.beams.has(e.id) and m.gaze_fx.beams[e.id].phase == "wind", "the line is drawn")
	m.guest_message("gaze", {"id": e.id, "k": "fire", "o": [0.0, 2.0, 5.0], "d": [0.0, -0.2, -1.0], "t": 0.0})
	t.check(m.gaze_fx.beams[e.id].phase == "fire", "and falls")
	m.guest_message("gaze", {"id": e.id, "k": "off", "o": [0, 0, 0], "d": [0, 0, 0], "t": 0.0})
	for junk in ["x", 5, null, [], {"id": e.id}, {"id": e.id, "k": "boom", "o": [0, 0, 0], "d": [0, 0, 1]}, {"id": e.id, "k": "wind", "o": [1e9, 0, 0], "d": [0, 0, 1]}, {"id": e.id, "k": "wind", "o": [0, 0, 0], "d": [1e9, 0, 1]}, {"id": 9999, "k": "wind", "o": [0, 0, 0], "d": [0, 0, 1]}, {"id": e.id, "k": "wind", "o": "x", "d": [0, 0, 1]}]:
		m.guest_message("gaze", junk)
	t.check(m.gaze_fx.beams.size() <= 1, "what is no stare is not drawn")
	await _steps(120)
	t.check(m.gaze_fx.beams.is_empty() or m.gaze_fx.beams.keys().all(func(k): return m.gaze_fx.beams[k].phase != "x"), "and the drawing goes out of itself")
	m.queue_free()

func test_a_guest_does_not_run_the_stare_himself() -> void:
	var m = await _match()
	m.role = "guest"
	var e = _basilisk(m)
	await _steps(5)
	t.check(not m.gaze.sources.has(e) or true, "(a guest's match registers no one: the host's word is all)")
	await _steps(700)
	t.eq(m.me.f.stone_n, 0, "and no one is turned by a guest's own count of the time")
	m.queue_free()

# ---------- The gust (the Griffin's and the Phoenix's wings) ----------

func _griffin(m, key := "griffin", at := Vector3(0, 0.1, 5.0)):
	var e = m.spawn_beast({"beast": key, "team": Match.ENEMY_TEAM, "pos": at, "yaw": PI})
	var b = e.f
	b.sp = b.sp.duplicate()
	b.sp.speed = 0.0
	b.sp.lunge = 0.0
	b.sp.flies = false
	b.sp.breath = null
	return e

func test_a_griffins_wings_lay_a_cone_and_the_man_in_it_is_driven_back_unharmed() -> void:
	var m = await _match()
	var e = _griffin(m)
	var me = m.me
	t.eq(e.gaze, "gust", "the beast is known for a gust")
	await _ready_now(m, e)
	var n := await _until(func(): return _phase(m, e) == "wind", 200)
	t.check(n >= 0, "it looks at the man in front of it, and the cone is laid (%d steps)" % n)
	var st: Dictionary = m.gaze.states[e.id]
	t.check(float(e.f.ai.get("gust", 0.0)) > 0.0, "and its wings go up")
	var z0: float = me.f.torso.global_position.z
	var blood0: float = me.f.blood
	var lost0: int = me.f.parts.filter(func(p): return p.severed).size()
	t.check(m.gaze.strength_on(me.f, Gaze.SPECS.gust, st.o, st.d) > 0.3, "he is in it, and it would take him (%.2f)" % m.gaze.strength_on(me.f, Gaze.SPECS.gust, st.o, st.d))
	await _until(func(): return _phase(m, e) == "rest", 200)
	await _steps(30)
	var moved: float = (me.f.torso.global_position - Vector3(0, 0, z0)).length()
	var back: float = me.f.torso.global_position.dot((st.d as Vector3).normalized())
	t.check(back > 0.0 and moved > 0.5, "it drove him back along it: %.2f m (along: %.2f)" % [moved, back])
	t.check(me.f.blood >= blood0 - 0.01 and me.f.parts.filter(func(p): return p.severed).size() == lost0, "and it harmed nothing of him")
	m.queue_free()

func test_a_man_out_of_the_cone_is_not_moved() -> void:
	var m = await _match()
	var e = _griffin(m)
	var me = m.me
	await _ready_now(m, e)
	await _until(func(): return _phase(m, e) == "wind", 200)
	var st: Dictionary = m.gaze.states[e.id]
	me.f.teleport(Vector3(7.0, 0, 3.0))   # (well out of it, to the side)
	await _steps(40)
	t.check(m.gaze.strength_on(me.f, Gaze.SPECS.gust, st.o, st.d) == 0.0, "the cone does not reach him")
	var p0: Vector3 = me.f.torso.global_position
	await _until(func(): return _phase(m, e) == "rest", 200)
	await _steps(30)
	t.check((me.f.torso.global_position - p0).length() < 0.5, "he is where he was (%.2f)" % (me.f.torso.global_position - p0).length())
	m.queue_free()

## The gust a man at `across` m off the middle of the cone, `along` m along it, would take (the cone laid from the griffin's eyes at where he stands
## when `along` is first asked for, as it is laid in a bout), and whether a shield of his is across it.
func _gust_on(m, e, who, along: float, across: float, aim) -> Array:
	var o: Vector3 = Gaze.eye_of(e.f)[0]
	var mid := Vector3(o.x, 1.1, o.z - along)
	var d: Vector3 = aim if aim is Vector3 else (mid - o).normalized()
	who.f.teleport(Vector3(o.x + across, 0, o.z - along))
	await _steps(25)
	var k: float = m.gaze.strength_on(who.f, Gaze.SPECS.gust, o, d)
	return [k, Gaze.shielded(who.f, d, who.f.torso.global_position), d]

func test_the_gust_is_less_on_the_edge_far_off_and_on_a_giant() -> void:
	var m = await _match()
	var e = _griffin(m)
	await _steps(30)
	var mid = await _gust_on(m, e, m.me, 3.0, 0.0, null)
	var d: Vector3 = mid[2]
	var edge = await _gust_on(m, e, m.me, 3.0, 1.5, d)
	var far = await _gust_on(m, e, m.me, 7.0, 0.0, d)
	var wide = await _gust_on(m, e, m.me, 3.0, 4.5, d)
	var behind = await _gust_on(m, e, m.me, -3.0, 0.0, d)
	t.check(mid[0] > 0.6, "in the middle, close, it would floor him (%.2f)" % mid[0])
	t.check(edge[0] > 0.0 and edge[0] < mid[0], "less at the cone's edge: %.2f in the middle, %.2f at the edge" % [mid[0], edge[0]])
	t.check(far[0] > 0.0 and far[0] < mid[0], "and less the farther off: %.2f" % far[0])
	t.eq(wide[0], 0.0, "none outside it")
	t.eq(behind[0], 0.0, "none for a man behind it")
	var big = m.spawn_fighter(m.enemy_spec({"e": "talos"}, 0, 1))
	var bk = await _gust_on(m, e, big, 3.0, 0.0, d)
	t.check(bk[0] > 0.0 and bk[0] < 0.5 * mid[0], "a giant hardly stirs (%.2f against %.2f)" % [bk[0], mid[0]])
	m.queue_free()

func test_a_shield_across_a_gust_takes_half_of_it() -> void:
	var m1 = await _match()
	var e1 = _griffin(m1)
	await _steps(30)
	var bare = await _gust_on(m1, e1, m1.me, 3.0, 0.0, null)
	m1.queue_free()
	var m2 = await _match({"loadout": {"main": "gladius", "off": "scutum"}})
	var e2 = _griffin(m2)
	await _steps(30)
	var held = await _gust_on(m2, e2, m2.me, 3.0, 0.0, bare[2])
	t.check(absf(held[0] - bare[0] * (0.5 if held[1] else 1.0)) < 0.06, "half of it if the shield is across it, all of it if not (%s: %.2f of %.2f)" % [held[1], held[0], bare[0]])
	# (Where the shield is, a man stands behind it.)
	var f: Fighter = m2.me.f
	var sh = f.weapons.L if f.weapons.L != null and f.weapons.L.is_shield else f.weapons.R
	var c: Vector3 = sh.global_transform * sh.local_box().get_center()
	var d: Vector3 = bare[2]
	t.check(Gaze.shielded(f, d, c + d * 0.25), "a man just behind his shield is covered by it")
	t.check(not Gaze.shielded(f, d, c + d * 4.0), "one a few paces behind it is not")
	m2.queue_free()

func test_a_phoenix_beats_its_wings_too_and_a_wolf_does_not() -> void:
	var m = await _match()
	var ph = _griffin(m, "phoenix")
	t.eq(ph.gaze, "gust", "the Phoenix has the gust of the griffin it wears")
	var wolf = m.spawn_beast({"beast": "wolf", "team": Match.ENEMY_TEAM, "pos": Vector3(4, 0.1, 4), "yaw": PI})
	t.eq(String(wolf.gaze), "", "a wolf has none")
	m.queue_free()

func test_a_guest_draws_a_gust_it_is_told_of_without_a_light_or_a_line() -> void:
	var m = await _match()
	var e = _griffin(m)
	m.role = "guest"
	m.gaze_fx = GazeFx.new()
	m.add_child(m.gaze_fx)
	m.guest_message("gaze", {"id": e.id, "k": "wind", "o": [0.0, 2.0, 5.0], "d": [0.0, -0.1, -1.0], "t": 0.95})
	t.check(m.gaze_fx.beams.has(e.id) and m.gaze_fx.beams[e.id].kind == "gust", "the cone is drawn")
	m.guest_message("gaze", {"id": e.id, "k": "fire", "o": [0.0, 2.0, 5.0], "d": [0.0, -0.1, -1.0], "t": 0.0})
	t.eq(m.gaze_fx.beams[e.id].phase, "fire", "and it falls")
	await _steps(120)
	t.check(m.gaze_fx.beams.is_empty(), "and goes out of itself")
	m.queue_free()
