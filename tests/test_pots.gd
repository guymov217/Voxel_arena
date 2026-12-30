extends Node
## The pots as the web game defined them: a thunder pot is a real blast; a nail pot sprays nails
## that stick in whoever is near and wound him; a caltrop pot scatters caltrops that go into the
## foot that steps on one, and he bleeds and limps.

var t

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3})
	return m

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _victim(m: Match, pos: Vector3, drive: Callable) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": pos, "yaw": PI})
	e.erase("bot")
	e.drive = drive
	return e.f

func _lost(f: Fighter) -> int:
	return f.parts.reduce(func(a, p): return a + p.fx.size() - p.alive_count, 0)

func test_a_thunder_pot_is_a_real_blast() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(30)
	var hp0 := v.total_hp()
	# (Burst against his flank, as a pot thrown at him bursts: the bite it takes is where it touches.)
	var tp: VoxelPart = v.torso
	m.throwables.explode("pot_thunder", tp.global_position + tp.global_basis.x.normalized() * (tp.half_ext.x + 0.05), m.me.f)
	await _steps(20)
	t.check(v.state != "stand", "he is blown off his feet")
	t.check(hp0 - v.total_hp() > 60.0 and _lost(v) > 20, "and really hurt (%.0f hp, %d voxels)" % [hp0 - v.total_hp(), _lost(v)])
	m.queue_free()

## A pot goes off d metres from a bare man on the sand; what it does to him.
func _blown(bomb: bool, d: float) -> Dictionary:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -14))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(40)
	var hp0 := v.total_hp()
	m.throwables.explode("pot_thunder", Vector3(d, 0.2, 0), m.me.f, null, null, null, 1.0, bomb)
	var down := false
	for i in 120:
		await get_tree().physics_frame
		down = down or v.state != "stand"
	var out := {"hp": hp0 - v.total_hp(), "of": hp0, "down": down}
	m.queue_free()
	return out

func test_thunder_opens_a_guard_without_destroying_a_fresh_armoured_chest() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var spec := m.enemy_spec({"e":"murmillo", "boss":false}, 0, 1)
	spec.loadout.armor = ["helmet", "lorica", "greaves", "manica"]
	spec.pos = Vector3(0, 0.1, 0)
	spec.yaw = PI
	var foe: Dictionary = m.spawn_fighter(spec)
	foe.erase("bot")
	foe.drive = func(_e): return {}
	var f: Fighter = foe.f
	await _steps(60)
	var point := f.torso.global_position + f.torso.global_basis.z.normalized() * (f.torso.half_ext.z + 0.05)
	m.throwables.explode("pot_thunder", point, m.me.f)
	t.check(f.state == "down" and f.down_timer <= 1.15, "a brief opening")
	t.check(_lost(f) > 0 and f.concussion > 0.1, "the burst still wounds and stuns")
	await _steps(2 * Engine.physics_ticks_per_second)
	t.check(f.alive and f.blood > 60.0, "intact armour prevents an immediate bleed-out")
	m.queue_free()

func test_thunder_has_a_short_fall_radius_and_cannot_renew_a_fall() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var close := _victim(m, Vector3(1.1, 0, 0), func(_e): return {})
	var outside := _victim(m, Vector3(-1.68, 0, 0), func(_e): return {})
	var far := _victim(m, Vector3(0, 0, 4), func(_e): return {})
	await _steps(40)
	var start := far.total_hp()
	var p := Vector3(0, close.torso.global_position.y, 0)
	m.throwables.explode("pot_thunder", p, m.me.f)
	t.check(close.state == "down", "the close target is knocked down")
	t.check(outside.state == "stand" and outside.concussion > 0.0, "the next ring is disruptive without a forced fall")
	t.eq(far.total_hp(), start, "no splash beyond the shockwave")
	close.down_timer = 0.2
	m.throwables.explode("pot_thunder", p, m.me.f)
	t.check(close.down_timer <= 0.2, "another burst cannot restart a fall")
	m.queue_free()

## A nearby pot still has a real impact. The Hot Potato bomb keeps
## its original, much stronger blast and wider range.
func test_a_thunder_pot_is_weaker_than_it_was_and_reaches_less_far() -> void:
	var near: Dictionary = await _blown(false, 0.9)
	var bomb: Dictionary = await _blown(true, 0.9)
	var mid: Dictionary = await _blown(false, 2.1)
	var edge: Dictionary = await _blown(false, 2.9)
	t.check(near.down and near.hp > 100.0 and near.hp < near.of * 0.26, "a nearby target falls and takes moderate damage (%.0f of %.0f hp)" % [near.hp, near.of])
	t.check(bomb.down and bomb.hp > near.hp * 1.3 and bomb.hp > bomb.of * 0.28, "the Hot Potato's bomb still goes off as the pot did (%.0f against %.0f hp)" % [bomb.hp, near.hp])
	t.check(not mid.down, "two metres off he keeps his feet")
	t.check(edge.hp < 1.0 and not edge.down, "and nearly three metres off nothing reaches him (%.0f hp)" % edge.hp)

func test_nails_fly_all_round_and_stick() -> void:
	seed(5)
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var v := _victim(m, Vector3(0, 0, 1.0), func(_e): return {})
	var by := _victim(m, Vector3(1.5, 0, 0.0), func(_e): return {})
	await _steps(30)
	var hp0 := v.total_hp()
	m.throwables.explode("pot_nail", Vector3(0, 1.0, 0), m.me.f)
	await _steps(40)
	var nails := func(f: Fighter) -> int: return f.parts.reduce(func(a, p): return a + p.stuck.filter(func(n): return is_instance_valid(n)).size(), 0)
	var bleed: float = v.parts.reduce(func(a, p): return a + p.bleed, 0.0)
	t.check(nails.call(v) >= 6, "a hail of nails stays stuck in the man by the pot (%d)" % nails.call(v))
	t.check(nails.call(by) >= 2, "and in the one standing further off in their way (%d)" % nails.call(by))
	t.check(bleed > 1.5, "the nails went into him and he bleeds (%.1f)" % bleed)
	t.check(_lost(v) >= 6, "each nail that went in left its hole (%d voxels)" % _lost(v))
	t.check(hp0 - v.total_hp() > hp0 * 0.035, "and they hurt him (%.0f of %.0f hp)" % [hp0 - v.total_hp(), hp0])
	t.check(v.alive and hp0 - v.total_hp() < hp0 * 0.6, "a nail pot wounds, it does not shred (%.0f of %.0f hp)" % [hp0 - v.total_hp(), hp0])
	await _steps(240)
	t.check(nails.call(v) >= 6, "four seconds on, the nails are still in him (%d)" % nails.call(v))
	m.queue_free()

## Whoever stands in a nail's line takes it (user): the one who threw the pot too, when it bursts
## right by him.
func test_nails_hit_whoever_is_in_their_way_the_thrower_too() -> void:
	seed(9)
	var m := _match()
	var me: Fighter = m.me.f
	await _steps(30)
	var hp0 := me.total_hp()
	m.throwables.explode("pot_nail", me.torso.global_position + Vector3(0, 0.0, 0.9), me)
	await _steps(40)
	var nails: int = me.parts.reduce(func(a, p): return a + p.stuck.filter(func(n): return is_instance_valid(n)).size(), 0)
	t.check(nails >= 3, "nails stick in the thrower in their way too (%d)" % nails)
	t.check(me.total_hp() < hp0, "and they hurt him (%.0f -> %.0f)" % [hp0, me.total_hp()])
	m.queue_free()

func test_caltrops_scatter_and_wound_the_foot_that_steps_on_one() -> void:
	seed(7)
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	m.throwables.explode("pot_caltrops", Vector3(0, 0.3, 2.0), m.me.f)
	await _steps(120)
	var cal: Array = m.items.list.filter(func(it): return it.type == "caltrop")
	t.check(cal.size() >= 8, "caltrops lie all over the sand (%d)" % cal.size())
	var v := _victim(m, Vector3(0, 0, -1.0), func(_e): return {"mz": -1.0})
	var hits := []
	m.combat.hit.connect(func(h): if h.char == v: hits.append(h))
	await _steps(600)
	t.check(not hits.is_empty() and hits.any(func(h): return String(h.part.part_name).begins_with("shin")), "walking over them, a spike goes into his foot (%d)" % hits.size())
	t.check(v.slow_timer > 0.0 or v.parts.any(func(p): return p.bleed > 0.0), "he bleeds and limps")
	m.queue_free()

## An anvil is no pot: thrown, it strikes the man it meets with its weight, drops off him and
## lies on the sand where it fell, whole.
func test_an_anvil_strikes_hard_and_lies_where_it_falls() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var v := _victim(m, Vector3(0, 0, 2.0), func(_e): return {})
	await _steps(30)
	var hp0 := v.total_hp()
	var it: Dictionary = m.items.throw_flat("pot_anvil", Vector3(0, 1.3, 0.3), v.torso.global_position, m.me.f, 8.0)
	await _steps(150)
	t.check(hp0 - v.total_hp() > 15.0, "it hurts him badly (%.0f hp)" % (hp0 - v.total_hp()))
	t.check(_lost(v) >= 8, "and crushes the flesh it lands on (%d voxels)" % _lost(v))
	t.check(m.items.list.has(it), "the anvil is still there, not shattered")
	t.check(it.grounded and float(it.p.y) < 0.3 and Vector2(it.p.x, it.p.z).distance_to(Vector2(0, 2.0)) < 1.5, "it dropped at his feet (%s)" % str(it.p))
	m.queue_free()

## The Hand of Jupiter: the glove from the market seizes the man in the crosshair for three seconds (no giants); he hangs off his feet where his captor looks, a tap of F hurls him that way
## at 19 m/s, and his landing hurts him by the speed he came down with. The glove is not used up: it recharges.
func test_the_hand_of_jupiter_holds_and_hurls_a_man() -> void:
	var m := _match()
	m.me.inventory = {"telekinesis": 1}
	m.me.f.teleport(Vector3(0, 0, -4))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(20)
	var me: Dictionary = m.me
	var phase := {"n": 0, "throw": false}
	me.drive = func(_e):
		phase.n += 1
		var out := {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(0, 1.4, -4), "aimAt": v.torso.global_position}
		if phase.n == 1:
			out["useItem"] = 0
		if phase.get("wheel", 0.0) != 0.0:
			out["wheel"] = phase.wheel
			phase.wheel = 0.0
		if phase.throw:
			out["throw"] = true
			phase.throw = false
		return out
	await _steps(3)
	t.eq(m.social.minds.size(), 1, "seized")
	t.eq(int(me.inventory.telekinesis), 1, "the glove is not used up")
	await _steps(90)
	t.check(v.torso.global_position.y > 1.3 and v.state != "stand", "he hangs off his feet (%.2f m up, %s)" % [v.torso.global_position.y, v.state])
	t.check(v.torso.global_position.z < -0.5, "drawn to where his captor looks (z %.2f)" % v.torso.global_position.z)
	var z_near := v.torso.global_position.z
	phase["wheel"] = 2.0
	await _steps(120)
	t.check(v.torso.global_position.z > z_near + 0.5, "the wheel pushes him off (z %.2f → %.2f)" % [z_near, v.torso.global_position.z])
	var blood_before := v.blood
	phase.throw = true
	await _steps(4)
	t.check(m.social.minds.size() == 1 and m.social.minds[0].flung, "F hurls him")
	t.check(v.torso.linear_velocity.z > 14.0, "the way his captor looks, and hard (vz %.1f)" % v.torso.linear_velocity.z)
	await _steps(200)
	t.check(m.social.minds.is_empty(), "the grip is done with him")
	t.check(_lost(v) > 20, "his landing hurt him, as a fall at 19 m/s does: the sand took flesh off him (%d voxels)" % _lost(v))
	t.check(v.alive and blood_before - v.blood < 25.0, "and he does not bleed to death of it, nothing was cut and no organ dug out of him (blood %.0f → %.0f; tests/test_landing.gd)" % [blood_before, v.blood])
	t.check(m.social.mind_wait(me) > 10.0, "and the glove recharges (%.0f s)" % m.social.mind_wait(me))
	t.eq(int(me.inventory.telekinesis), 1, "still in the bag")
	var packed := PlayerInput.pack({"aimAt": Vector3(1, 2, 3), "aimFrom": Vector3(0, 1, 0), "wheel": -2.0, "look": {"yaw": 0.0, "pitch": 0.0}})
	t.eq(float(PlayerInput.unpack(packed).get("wheel", 0.0)), -2.0, "a guest's wheel travels with his crosshair")
	m.queue_free()

## A try that finds nobody costs nothing (user): not a charge, not a moment of waiting, and he is told why.
func test_a_try_of_the_glove_that_finds_nobody_costs_nothing() -> void:
	var m := _match()
	m.me.inventory = {"telekinesis": 1}
	m.me.f.teleport(Vector3(6, 0, -4))
	var lines := []
	m.feed.connect(func(s): lines.append(String(s)))
	var g := _victim(m, Vector3(6, 0, 0), func(_e): return {})
	g.mods.bodyScale = 2.0
	g.S = 2.0
	await _steps(20)
	var me: Dictionary = m.me
	var aim := {"at": g.torso.global_position, "use": false}
	me.drive = func(_e):
		var out := {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(6, 1.4, -4), "aimAt": aim.at}
		if aim.use:
			out["useItem"] = 0
			aim.use = false
		return out
	aim.use = true
	await _steps(3)
	t.check(m.social.minds.is_empty() and int(me.inventory.telekinesis) == 1 and m.social.mind_wait(me) == 0.0, "a giant is beyond the grip, and the try costs nothing")
	t.check(lines.any(func(s): return s.contains("Too big")), "he is told it is too big (%s)" % str(lines))
	aim.at = Vector3(6, 1.0, -30)
	await _steps(3)
	aim.use = true
	await _steps(3)
	t.check(m.social.minds.is_empty() and m.social.mind_wait(me) == 0.0, "nobody in the crosshair: nothing is seized, and the glove is ready for the next try")
	t.check(lines.any(func(s): return s.contains("closes on nothing")), "he is told so (%s)" % str(lines))
	# Whom the grip would take, or the one too big (Social.mind_pick).
	var from := Vector3(6, 1.4, -4)
	var pick: Dictionary = m.social.mind_pick(me, from, (g.torso.global_position - from).normalized())
	t.check(pick.best == null and pick.big != null and is_same(pick.big.f, g), "the pick finds the giant as too big, and nobody to take")
	var v := _victim(m, Vector3(6, 0, 3), func(_e): return {})
	await _steps(10)
	pick = m.social.mind_pick(me, from, (v.torso.global_position - from).normalized())
	t.check(pick.best != null and is_same(pick.best.f, v), "and the man behind it as the one it would take")
	m.queue_free()

## It is never used up: it recharges in twenty seconds after each grip, and says so if tried too soon.
func test_the_glove_recharges_after_each_grip() -> void:
	var m := _match()
	m.me.inventory = {"telekinesis": 1}
	m.me.f.teleport(Vector3(0, 0, -4))
	var lines := []
	m.feed.connect(func(s): lines.append(String(s)))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(20)
	var me: Dictionary = m.me
	var use := {"n": 0}
	me.drive = func(_e):
		var out := {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(0, 1.4, -4), "aimAt": v.torso.global_position}
		if use.n > 0:
			out["useItem"] = 0
			use.n -= 1
		return out
	use.n = 1
	await _steps(3)
	t.eq(m.social.minds.size(), 1, "a grip")
	await _steps(380)
	t.check(m.social.minds.is_empty() and v.state != "stand" or v.state == "down", "it fades after its three seconds and he drops")
	var wait: float = m.social.mind_wait(me)
	t.check(wait > 15.0 and wait <= Social.MIND_RECHARGE, "the glove recharges from there (%.1f s)" % wait)
	use.n = 1
	await _steps(3)
	t.check(m.social.minds.is_empty() and lines.any(func(s): return s.contains("recharging")), "tried too soon, it says it is recharging (%s)" % str(lines.slice(-2)))
	me.mind_ready = m.time - 1.0
	use.n = 1
	await _steps(3)
	t.check(m.social.minds.size() == 1 and int(me.inventory.telekinesis) == 1, "ready again: a second grip, and the glove still in the bag")
	m.queue_free()

## F held (user: slam): he is driven into the sand where he hangs, and the men within three metres of the place but the captor's own side are thrown down.
func test_a_slam_drives_him_into_the_sand_and_throws_down_the_men_round_him() -> void:
	var m := _match()
	m.me.inventory = {"telekinesis": 1}
	m.me.f.teleport(Vector3(0, 0, -4))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	var near := _victim(m, Vector3(2.0, 0, -1.0), func(_e): return {})
	var far := _victim(m, Vector3(9.0, 0, -1.0), func(_e): return {})
	var ally = m.spawn_fighter({"kind": "bot", "name": "Ally", "loadout": {}, "team": int(m.me.team), "pos": Vector3(-2.0, 0, -1.0), "yaw": PI})
	ally.erase("bot")
	ally.drive = func(_e): return {}
	await _steps(30)
	var me: Dictionary = m.me
	var ph := {"n": 0, "charge": 0.0}
	me.drive = func(_e):
		ph.n += 1
		var out := {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(0, 1.4, -4), "aimAt": v.torso.global_position}
		if ph.n == 1:
			out["useItem"] = 0
		if ph.charge > 0.0:
			out["charging"] = ph.charge
		return out
	await _steps(60)
	t.eq(m.social.minds.size(), 1, "held")
	var blood0 := v.blood
	ph.charge = 0.3
	await _steps(10)
	t.check(m.social.minds.size() == 1 and not m.social.minds[0].flung, "a short hold of F only winds it up: he is still held")
	ph.charge = 0.7
	await _steps(4)
	t.check(m.social.minds.is_empty() or m.social.minds[0].slam, "F held far enough slams him")
	await _steps(30)
	t.check(_lost(v) > 100, "he is driven into the sand and loses voxels by the hundred (%d)" % _lost(v))
	t.check(near.state != "stand", "a man two metres from the place is thrown down (%s)" % near.state)
	t.check(ally.f.state == "stand", "the captor's own side is not (%s)" % ally.f.state)
	t.check(far.state == "stand", "nor a man nine metres off (%s)" % far.state)
	ph.charge = 0.0
	await _steps(5)
	await _steps(200)
	t.check(v.alive and blood0 - v.blood > 1.0 and blood0 - v.blood < 40.0, "and bleeds for it as a blow to the belly does, not out of him (blood %.0f → %.0f; tests/test_landing.gd)" % [blood0, v.blood])
	t.check(m.social.mind_wait(me) > 10.0 and bool(me.get("mind_f_block", false)) == false, "the glove recharges, and the F let go of is no throw")
	m.queue_free()

## A hard blow on the captor breaks the grip (user: counterplay), and so does his fall; a light one does not.
func test_a_hard_blow_on_the_captor_breaks_the_grip() -> void:
	var m := _match()
	m.me.inventory = {"telekinesis": 1}
	m.me.f.teleport(Vector3(0, 0, -4))
	var lines := []
	m.feed.connect(func(s): lines.append(String(s)))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(20)
	var me: Dictionary = m.me
	var ph := {"n": 0}
	me.drive = func(_e):
		ph.n += 1
		var out := {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(0, 1.4, -4), "aimAt": v.torso.global_position}
		if ph.n == 1:
			out["useItem"] = 0
		return out
	await _steps(30)
	t.eq(m.social.minds.size(), 1, "held")
	m.last_hit_of[me.f] = {"at": m.time, "J": Social.MIND_BREAK_J - 6.0, "attacker": v}
	await _steps(3)
	t.eq(m.social.minds.size(), 1, "a light blow (J %.0f) does not break it" % (Social.MIND_BREAK_J - 6.0))
	m.last_hit_of[me.f] = {"at": m.time, "J": Social.MIND_BREAK_J + 14.0, "attacker": v}
	await _steps(3)
	t.check(m.social.minds.is_empty(), "a hard one (J %.0f) does" % (Social.MIND_BREAK_J + 14.0))
	t.check(v.state == "down", "he falls free (%s)" % v.state)
	t.check(m.social.mind_wait(me) > 10.0 and lines.any(func(s): return s.contains("broken")), "and the glove has to recharge (%s)" % str(lines.slice(-1)))
	# The captor's own fall ends it too.
	me.mind_ready = m.time - 1.0
	ph.n = 0
	await _steps(30)
	t.eq(m.social.minds.size(), 1, "a second grip")
	me.f.die("test")
	await _steps(3)
	t.check(m.social.minds.is_empty(), "the captor dead, the grip is gone")
	m.queue_free()

## What a guest is told of a grip (the host's `mind` message, read as data) and what he draws and waits for.
func test_a_guest_draws_the_grip_the_host_tells_of_and_waits_for_his_glove() -> void:
	var m := _match()
	m.role = "guest"
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	var ve = m.entity_of(v)
	await _steps(5)
	m.guest_message("mind", {"k": "hold", "c": int(m.me.id), "t": int(ve.id), "left": 3.0})
	var links := m.mind_links()
	t.check(links.size() == 1 and is_same(links[0].t, v) and is_same(links[0].c, m.me.f), "the hand is drawn on the man it holds, from his captor")
	t.check(not m.local_mind().is_empty() and float(m.local_mind().left) > 2.0, "the captor's own screen has the ring (%s)" % str(m.local_mind().get("left")))
	m.guest_message("mind", {"k": "hurl", "c": int(m.me.id), "t": int(ve.id), "wait": 20.0})
	t.check(m.mind_links().is_empty() and m.local_mind().is_empty(), "let go: nothing is drawn")
	t.check(m.mind_wait_local() > 19.0, "and his glove is told to recharge (%.0f s)" % m.mind_wait_local())
	# Nonsense is no grip and no crash.
	m.guest_message("mind", {"k": "hold", "c": "x", "t": [1, 2], "left": "soon"})
	m.guest_message("mind", {"k": 5, "c": null, "t": 1e30})
	m.guest_message("mind", "hold")
	t.check(m.mind_links().is_empty(), "what is not a grip is not drawn")
	m.role = "local"
	m.queue_free()

## The hand, the tethers and the glow of a grip are made, follow the man and go when it lets go (JupiterFx; nothing of it is in a headless run, so one is made by hand here).
func test_the_grip_is_drawn_and_goes_when_it_lets_go() -> void:
	var m := _match()
	m.me.inventory = {"telekinesis": 1}
	m.me.f.teleport(Vector3(0, 0, -4))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(20)
	var fx := JupiterFx.new(m)
	m.add_child(fx)
	var me: Dictionary = m.me
	var ph := {"n": 0, "throw": false}
	me.drive = func(_e):
		ph.n += 1
		var out := {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(0, 1.4, -4), "aimAt": v.torso.global_position}
		if ph.n == 1:
			out["useItem"] = 0
		if ph.throw:
			out["throw"] = true
			ph.throw = false
		return out
	await _steps(30)
	t.eq(fx._vis.size(), 1, "a grip: one hand drawn")
	var vis: Dictionary = fx._vis[v]
	t.check((vis.aura as MeshInstance3D).global_position.distance_to(v.torso.global_position) < 0.5, "its glow is on the man")
	t.check(((vis.hand as Dictionary).root as Node3D).global_position.y > v.torso.global_position.y, "and its hand over his head")
	t.check(((vis.tether as MeshInstance3D).mesh as ImmediateMesh).get_surface_count() == 10, "three bolts of lightning run to him and two fork off them, each a soft ribbon and a hot one")
	ph.throw = true
	await _steps(120)
	t.check(fx._vis.is_empty(), "let go of, it is gone (%d left)" % fx._vis.size())
	fx.shock(Vector3(0, 0, 0), 3.0)
	fx.land(Vector3(0, 0.5, 0), 45.0, true)
	await _steps(5)
	t.check(not fx._rings.is_empty() and not fx._marks.is_empty(), "a landing: rings of shock, and a flash, cracks and bolts on the sand")
	await _steps(140)
	t.check(fx._rings.is_empty(), "a ring of shock spreads and goes")
	t.check(fx._marks.size() == 1 and String(fx._marks[0].kind) == "cracks", "the flash and the bolts go, the cracks in the sand stay a while")
	fx.track_flight(v)
	await _steps(5)
	t.eq(fx._flights.size(), 1, "a man in flight is followed by a trail")
	fx.queue_free()
	m.queue_free()

## The smoke pot (user: it looked horrible, and nobody could tell what it did: it did nothing): a cloud of smoke that stands eight seconds and that nobody sees across, whoever is in it
## seeing to arm's length and whoever is outside seeing nothing of what is inside it: a bot loses the man who hides in it, and finds him again when he comes out or comes near.
func test_a_smoke_screen_hides_a_man_from_the_bots_beyond_arms_reach() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -14))
	var a = m.spawn_fighter({"kind": "bot", "name": "Hunter", "loadout": {}, "team": 0, "pos": Vector3(0, 0, -7), "yaw": 0.0})
	a.erase("bot")
	a.drive = func(_e): return {}
	var b = m.spawn_fighter({"kind": "bot", "name": "Hider", "loadout": {}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": PI})
	b.erase("bot")
	b.drive = func(_e): return {}
	await _steps(30)
	t.check(m.nearest_enemy(a, true) == b, "with no smoke the hunter sees the man across the sand")
	m.throwables.explode("pot_smoke", Vector3(0, 0.3, 0), m.me.f)
	t.check(m.throwables.zones.any(func(z): return z.type == "smoke"), "a cloud of smoke stands where the pot broke")
	t.check(m.nearest_enemy(a, true) == null, "and the hunter has lost the man who is in it")
	t.check(m.nearest_enemy(a) == b, "(it is the bots' sight it takes: a player's crosshair finds him as it did)")
	b.f.teleport(Vector3(6, 0, 0))
	await _steps(10)
	t.check(m.nearest_enemy(a, true) == b, "the man who steps out of it is found again")
	b.f.teleport(Vector3(0, 0, 0))
	a.f.teleport(Vector3(0, 0, -1.2))
	await _steps(10)
	t.check(m.nearest_enemy(a, true) == b, "and one at arm's length is seen in the thick of it")
	a.f.teleport(Vector3(0, 0, -2.6))
	await _steps(10)
	t.check(m.nearest_enemy(a, true) == null, "but not two paces off")
	# Standing in it: what the screen shows (the HUD's haze), 0 outside to 1 at the middle, thinning with the cloud.
	t.check(m.throwables.smoke_depth(Vector3(0, 1.6, 0)) > 0.9 and m.throwables.smoke_depth(Vector3(9, 1.6, 0)) == 0.0, "the haze on the screen is full at its middle and nothing outside")
	for z in m.throwables.zones:
		if z.type == "smoke":
			z.t = 1.0
	t.check(m.throwables.smoke_depth(Vector3(0, 1.6, 0)) < 0.6, "and thins with it as it ends")
	for z in m.throwables.zones:
		if z.type == "smoke":
			z.t = 0.05
	await _steps(20)
	t.check(not m.throwables.has_smoke() and m.nearest_enemy(a, true) == b, "it is gone after its eight seconds, and the hunter sees him again")
	m.queue_free()

## The trader's wares (user: the beehive and the fireball gone, the sand pot and the smoke pot one,
## a water skin and a torch added): on the market as they are now, and an old bag's gone kinds
## under their new names.
func test_the_trader_wares_as_they_are_now() -> void:
	var sh: Dictionary = Data.shop.throwables
	for gone in ["beehive", "fireball", "sandPot"]:
		t.check(not sh.has(gone) and not Throwables.POTS.has(gone), "no %s on the market" % gone)
	for now in ["smoke", "torch", "waterSkin", "telekinesis"]:
		t.check(sh.has(now), "%s on the market" % now)
	var menu_s = load("res://scripts/ui/menu.gd")
	t.eq(menu_s.kit_use("waterSkin"), "self", "the water skin is poured over yourself (the physician's supplies)")
	t.eq(menu_s.kit_use("torch"), "throw", "the torch is taken in hand and thrown")
	var old := Net.sanitize_kit({"sandPot": 2, "smoke": 1, "beehive": 1, "fireball": 1})
	t.eq(int(old.get("smoke", 0)), 3, "an old bag's sand pots are smoke pots now")
	t.check(int(old.get("honey", 0)) == 1 and int(old.get("greekFire", 0)) == 1, "its beehive a honey pot, its fireball Greek fire")

## A torch in hand burns what its flame touches (anyone but him), and lowered into spilled oil the
## oil goes up; thrown, it burns where it lands; a water skin poured over a burning man puts him
## out (user: a torch that burns the foe, not only lights oil; a water skin).
func test_a_torch_burns_and_lights_oil_and_water_puts_it_out() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(30)
	var me: Dictionary = m.me
	me.inventory = {"torch": 2, "waterSkin": 1}
	var bar := Throwables.hotbar_of(me.inventory)
	m.throwables.use_item(me, bar.find("torch"))
	t.check(me.f.held_item != null and me.f.held_item.type == "torch", "the torch is in hand")
	await _steps(2)
	t.check(not Fire.is_burning(me.f), "it does not burn the man who holds it")
	# The flame put to his arm: he catches.
	var tip := Throwables.torch_tip(me.f)
	v.teleport(tip + Vector3(0, -1.25, 0.25))
	var touched := false
	for i in 60:
		await get_tree().physics_frame
		if Fire.is_burning(v):
			touched = true
			break
		tip = Throwables.torch_tip(me.f)
		var near: VoxelPart = v.arm.R.upper
		v.torso.global_position += tip - near.global_position
	t.check(touched, "what its flame touches catches fire")
	# Lowered into spilled oil: it goes up.
	var oil: Dictionary = m.throwables.add_zone("oil", Vector3(tip.x, 0, tip.z), 2.6, 14.0, null)
	m.throwables.ignite_oil(oil, me.f)
	await _steps(2)
	t.check(not m.throwables.zones.has(oil) or oil.t <= 0.0, "lit, the oil is gone")
	t.check(m.throwables.zones.any(func(z): return z.type == "fire" and Vector2(z.p.x - tip.x, z.p.z - tip.z).length() < 0.1 and z.r > 2.0), "and a fire as wide burns where it lay")
	# Thrown into oil on the sand five metres off: the oil goes up there too.
	var oil2: Dictionary = m.throwables.add_zone("oil", Vector3(6, 0, 6), 2.6, 14.0, null)
	m.throwables.explode("torch", Vector3(6.4, 0.05, 6.2), me.f)
	await _steps(2)
	t.check(oil2.t <= 0.0, "a torch thrown into spilled oil sets it ablaze")
	# Greek fire reaching oil sets it going as well.
	var oil3: Dictionary = m.throwables.add_zone("oil", Vector3(-6, 0, 6), 2.6, 14.0, null)
	m.throwables.add_liquid("fire", Vector3(-6.5, 0, 6.3), 0.4, me.f)
	await _steps(40)
	t.check(oil3.t <= 0.0, "burning oil from a Greek fire pot that runs into it lights it")
	# The water skin: his fire out.
	m.add_spot(me.f, me.f.torso, "fire", 8.0, v, null)
	t.check(Fire.is_burning(me.f), "set alight")
	m.throwables.put_away(me)
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("waterSkin"))
	t.check(not Fire.is_burning(me.f), "the water skin puts the fire on him out")
	t.eq(int(me.inventory.get("waterSkin", 0)), 0, "and it is used up")
	m.queue_free()

## The torch in the hand is a weapon (user: swing it too, not only throw it, a burning weapon): a
## stick with a burning head in the free hand (the right when both are empty), what it took the place
## of put out of sight and back in the hand when it is put away or thrown; every blow of it, a tap
## too, sets the man alight; thrown (F) it is used up out of the kit.
func test_the_torch_is_a_weapon_in_the_hand_and_every_blow_sets_alight() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(30)
	var me: Dictionary = m.me
	var f: Fighter = me.f
	me.inventory = {"torch": 2}
	var sword = f.weapons.R
	var shield = f.weapons.L
	t.check(sword != null and shield != null and shield.is_shield, "he starts with a sword in the right hand and a shield in the left")
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("torch"))
	var tw = Throwables.torch_weapon(f)
	t.check(tw != null and String(tw.design.get("name", "")) == "Torch" and String(tw.design.get("imbue", "")) == "fire", "the torch is a burning weapon in his hand")
	t.check(f.weapons.L == tw and f.weapons.R == sword and f.stowed.L == shield, "in the left hand, the shield put out of sight and the sword where it was")
	t.check(tw.mass > 0.25 and tw.mass < 1.0, "light as a stick of wood (%.2f kg)" % tw.mass)
	t.check(not Fire.is_burning(f), "it does not burn the man who holds it")
	# A blow of it, a light one: he is alight.
	m._coating({"char": v, "part": v.torso, "attacker": f, "J": 1.0, "weapon": tw, "p": v.torso.global_position})
	t.check(Fire.is_burning(v), "a tap of it sets him alight")
	# A sword's tap of the same weight does nothing (a coated blade burns on a blow, not a touch).
	var v2 := _victim(m, Vector3(3, 0, 0), func(_e): return {})
	m._coating({"char": v2, "part": v2.torso, "attacker": f, "J": 1.0, "weapon": sword, "p": v2.torso.global_position})
	t.check(not Fire.is_burning(v2), "a plain blade's tap does not")
	# Put away: the torch is gone from the hand, the shield is back in it, and the kit still has the torch.
	m.throwables.put_away(me)
	await _steps(10)
	t.check(f.held_item == null and Throwables.torch_weapon(f) == null and f.weapons.L == shield and f.weapons.R == sword, "put away, it is gone from the hand and the shield is back")
	t.eq(int(me.inventory.get("torch", 0)), 2, "nothing of the kit is spent")
	# Both hands empty: the torch goes in the right.
	for sd in ["R", "L"]:
		var lw = f.release(sd)
		if lw != null:
			if Combat.current:
				Combat.current.loose_weapons.erase(lw)
			lw.queue_free()
	await _steps(5)
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("torch"))
	t.check(f.weapons.R != null and f.weapons.R == Throwables.torch_weapon(f), "with both hands empty it is in the right")
	# Thrown (F): the weapon is gone from the hand, one torch of the kit is used up.
	m.throwables.throw_held(me, {"look": {"yaw": 0.0, "pitch": 0.0}, "throwPower": 0.8})
	await _steps(5)
	t.check(f.held_item == null and f.weapons.R == null, "thrown, it is gone from the hand")
	t.eq(int(me.inventory.get("torch", 0)), 1, "and one torch of the kit is used up")
	# Knocked out of the hand: it is not his to hold any more.
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("torch"))
	t.check(Throwables.torch_weapon(f) != null, "taken in hand again")
	var out = f.release("R")
	if out != null and Combat.current:
		Combat.current.loose_weapons.erase(out)
	await _steps(5)
	t.check(f.held_item == null, "knocked out of his hand, it is not held any more")
	m.queue_free()

## A torch does not burn for ever (user: it must be able to break at the end, it cannot be used without
## end): it burns down in the hand (and a little more with every blow it lands), the rag of its head
## burning away from the crown down; what is spent stays spent when it is put away and taken out
## again; when it is all burnt one torch of the kit is used up and the weapon it took the hand's
## place from is back.
func test_a_torch_burns_down_and_is_spent() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	await _steps(30)
	var me: Dictionary = m.me
	var f: Fighter = me.f
	me.inventory = {"torch": 2}
	var shield = f.weapons.L
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("torch"))
	var tw = Throwables.torch_weapon(f)
	t.check(tw != null, "the torch is in hand")
	t.check(Throwables.torch_gone(tw) == 0.0 and tw.flame_size == 1.0, "whole at first: its head all there")
	# Held, it burns down with time: half of its life, and the head is half gone (crown first).
	me.torch_burn = Throwables.TORCH_LIFE * 0.5
	await _steps(2)
	var half := Throwables.torch_gone(tw)
	t.check(half > 0.3 and half < 0.5, "half burnt, about 40%% of its head is gone (%.2f)" % half)
	var top_alive := false
	for i in tw.vox.size():
		if int(tw.vox[i][1]) == 16 and tw.alive[i] == 1:
			top_alive = true
	t.check(not top_alive, "the crown burnt first")
	t.check(tw.flame_size < 0.8, "and the flame is smaller (%.2f)" % tw.flame_size)
	# Put away and taken out again: it is not whole again.
	m.throwables.put_away(me)
	await _steps(5)
	t.eq(int(me.inventory.get("torch", 0)), 2, "put away, the kit still has both torches")
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("torch"))
	var tw2 = Throwables.torch_weapon(f)
	t.check(tw2 != null and tw2 != tw and Throwables.torch_gone(tw2) > 0.3, "taken out again, it is as burnt as it was (%.2f)" % Throwables.torch_gone(tw2))
	t.check(me.torch_burn >= Throwables.TORCH_LIFE * 0.5, "its burn is kept")
	# A blow it lands costs it more than the time.
	var before: float = me.torch_burn
	m.throwables.torch_struck(f, 0.2)
	t.eq(me.torch_burn, before, "a graze costs it nothing")
	m.throwables.torch_struck(f, 6.0)
	t.check(me.torch_burn >= before + Throwables.TORCH_BLOW - 0.001, "a blow costs it %.1f s of its life" % Throwables.TORCH_BLOW)
	# Used up: out of the hand, one torch of the kit gone, the shield back.
	me.torch_burn = Throwables.TORCH_LIFE - 0.01
	await _steps(4)
	t.check(f.held_item == null and Throwables.torch_weapon(f) == null, "burnt out, it is gone from his hand")
	t.eq(int(me.inventory.get("torch", 0)), 1, "one torch of the kit is used up")
	await _steps(10)
	t.check(f.weapons.L == shield and f.stowed.L == null, "and the shield is back in the hand")
	t.check(float(me.get("torch_burn", 0.0)) == 0.0, "the next torch is whole")
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("torch"))
	t.check(Throwables.torch_weapon(f) != null and Throwables.torch_gone(Throwables.torch_weapon(f)) == 0.0, "and it is, taken out")
	# Thrown: the one in the hand goes, and the next is whole too.
	me.torch_burn = Throwables.TORCH_LIFE * 0.3
	m.throwables.throw_held(me, {"look": {"yaw": 0.0, "pitch": 0.0}, "throwPower": 0.8})
	t.check(float(me.get("torch_burn", 0.0)) == 0.0, "thrown, its burn goes with it")
	m.queue_free()

## A torch knocked to pieces (a hard blow on its stick, an arm that swings it into a wall) is spent
## as well, and it breaks into ash and splinters: no broken torch is left lying on the sand to pick up.
func test_a_torch_knocked_to_pieces_is_spent_and_leaves_no_weapon() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	await _steps(30)
	var me: Dictionary = m.me
	var f: Fighter = me.f
	me.inventory = {"torch": 1}
	m.throwables.use_item(me, Throwables.hotbar_of(me.inventory).find("torch"))
	var tw = Throwables.torch_weapon(f)
	t.check(tw != null, "the torch is in hand")
	var loose_before: int = Combat.current.loose_weapons.size()
	# Its stick snapped through: the head goes with the piece that falls.
	var stick := []
	for i in tw.vox.size():
		if int(tw.vox[i][1]) == 8:
			stick.append(i)
	tw.remove_voxels(stick)
	var made: Array = tw.split_plan()
	t.check(not made.is_empty(), "the snapped stick falls into two pieces")
	for pc in made:
		t.check(tw._piece_weapon(pc).is_empty(), "and a piece of a torch is never a weapon of its own")
		tw.remove_voxels(pc)
	await _steps(4)
	t.check(f.held_item == null and Throwables.torch_weapon(f) == null, "spent: it is gone from his hand")
	t.eq(int(me.inventory.get("torch", 0)), 0, "and its torch is used up")
	t.eq(Combat.current.loose_weapons.size(), loose_before, "nothing of it lies on the sand")
	m.queue_free()

## The bees of a broken hive (a mystery amphora's): the swarm comes out short of the man and goes
## for him, and within a couple of seconds he is covered (a pot that broke on the sand five metres
## off did nothing: user).
func test_a_broken_hive_sends_its_swarm_at_the_nearest_foe() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	var v := _victim(m, Vector3(0, 0, 0), func(_e): return {})
	await _steps(30)
	m.throwables.explode("pot_bees", Vector3(0, 0.3, 5.0), m.me.f)
	t.check(v.bee_timer <= 0.0, "broken five metres short, the bees are not on him yet")
	t.eq(m.throwables.swarms.size(), 1, "a swarm is in the air")
	await _steps(int(2.5 * 120))
	t.check(v.bee_timer > 0.0, "and within two and a half seconds it has found him (bees for %.1f s)" % v.bee_timer)
	t.eq(m.throwables.swarms.size(), 0, "and the swarm in the air is gone, the bees on him now")
	m.queue_free()


## A thunder pot that goes off against a beast's flank blows the flesh out of that flank, where it
## went off, not out of the middle of each part it reached.
func test_a_thunder_pot_craters_the_spot_it_went_off_at() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "lion"}, "headless": true, "seed": 3})
	m.me.f.teleport(Vector3(0, 0, -14))
	await _steps(20)
	var lion = null
	for e in m.entities:
		if e.f is Beast:
			lion = e.f
	t.check(lion != null, "a lion to blow up")
	var tp: VoxelPart = lion.torso
	var side: Vector3 = tp.global_basis.x.normalized()
	var p: Vector3 = tp.global_position + side * (tp.half_ext.x + 0.05)
	var was := {}
	for part in lion.parts:
		for i in part.fx.size():
			if part.alive[i]:
				was[[part, i]] = part.world_of(i)
	m.throwables.explode("pot_thunder", p, m.me.f)
	var near := 0
	var lost := 0
	var on_side := 0
	for k in was:
		if not k[0].alive[k[1]]:
			lost += 1
			var w: Vector3 = was[k]
			if w.distance_to(p) < 0.4:
				near += 1
			if (w - tp.global_position).dot(side) > 0.0:
				on_side += 1
	t.check(lost >= 10, "it blows flesh away (%d voxels)" % lost)
	t.check(near >= lost * 0.7 and on_side >= lost * 0.8, "from where it went off (%d of %d within 0.4 m, %d on that flank)" % [near, lost, on_side])
	m.queue_free()

## A goat and the chickens out of their pots: there in the step the pot broke where nothing is
## drawn, as they always were; where the game brings things in over frames (a screen, Match.
## staging: the goat made in one step was a seventh of a second's stop, the six chickens a tenth),
## the goat is built over the frames that follow and the chickens come out one a frame.
func test_a_goat_and_the_chickens_come_out_of_their_pots() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	await _steps(10)
	var goats := func() -> int:
		return m.entities.filter(func(e): return e.f is Beast and String(e.f.species) == "goat").size()
	m.throwables.explode("pot_goat", Vector3(3, 0.3, 0), m.me.f)
	t.eq(goats.call(), 1, "without a screen the goat is out of its pot at once")
	var w0: int = m.combat.loose_weapons.size()
	m.throwables.explode("pot_chickens", Vector3(-3, 0.3, 0), m.me.f)
	t.eq(m.combat.loose_weapons.size(), w0 + 6, "and the six chickens")
	m.stage_always = true
	m.throwables.explode("pot_goat", Vector3(3, 0.3, 4), m.me.f)
	t.check(goats.call() == 1 and m.coming == 1, "brought in over frames, the next goat is on its way, not there yet")
	var w1: int = m.combat.loose_weapons.size()
	m.throwables.explode("pot_chickens", Vector3(-3, 0.3, 4), m.me.f)
	t.eq(m.combat.loose_weapons.size(), w1 + 1, "and one chicken is out, the rest to come")
	var n := 0
	while (goats.call() < 2 or m.combat.loose_weapons.size() < w1 + 6) and n < 900:
		await get_tree().physics_frame
		n += 1
	t.check(goats.call() == 2 and m.coming == 0, "the goat comes in (%d steps)" % n)
	t.eq(m.combat.loose_weapons.size(), w1 + 6, "and all six chickens")
	var harmless: int = m.entities.filter(func(e): return e.f is Beast and String(e.f.species) == "goat" and bool(e.get("harmless", false))).size()
	t.eq(harmless, 2, "both goats harm nobody")
	m.queue_free()

## A pot's nails are all of one shape and bounce one way: one of each made for every nail of the
## hundred and twenty was a part of the stop the pot made.
func test_a_pots_nails_are_of_one_shape() -> void:
	seed(5)
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -12))
	await _steps(5)
	m.throwables.explode("pot_nail", Vector3(0, 1.0, 0), m.me.f)
	var shapes := {}
	var bounces := {}
	var n := 0
	for fl in m.throwables.flying_nails:
		var b: RigidBody3D = fl.b
		n += 1
		bounces[b.physics_material_override] = true
		for c in b.get_children():
			if c is CollisionShape3D:
				shapes[c.shape] = true
	t.check(n >= 60, "the nails fly (%d)" % n)
	t.check(shapes.size() == 1 and bounces.size() == 1, "all of one shape and one way of bouncing (%d, %d)" % [shapes.size(), bounces.size()])
	if shapes.size() == 1:
		var bx: BoxShape3D = shapes.keys()[0]
		t.check(bx.size.is_equal_approx(Vector3(0.014, 0.014, 0.09)), "a nail's own")
	m.queue_free()
