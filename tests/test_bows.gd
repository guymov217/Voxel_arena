extends Node
## Bows and crossbows: an arrow strikes as hard as the bow was drawn and stays in point first;
## the bow is hard to shoot well (short draws, long holds, tired arms and moving all throw it
## off); arrows and bolts fly fast and near straight.

var t

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3})
	m.me.f.teleport(Vector3(0, 0, -10))
	return m

func _victim(m: Match, pos: Vector3) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": pos, "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

func test_an_arrow_hurts_as_hard_as_the_bow_was_drawn() -> void:
	var m := _match()
	var lost := []
	for pw in [0.25, 1.0]:
		var v := _victim(m, Vector3(pw * 8.0, 0, 0))
		for i in 20:
			await get_tree().physics_frame
		var hp0 := v.total_hp()
		var p: Vector3 = v.torso.global_position + Vector3(0, 0, v.torso.half_ext.z * 0.5)
		m.throwables.explode("pot_arrow", p, m.me.f, Vector3(0, 0, 1), v, v.torso, pw)
		lost.append(hp0 - v.total_hp())
	t.check(lost[1] > lost[0] * 2.0, "a full draw hits much harder than a quarter one (%.1f vs %.1f hp)" % [lost[1], lost[0]])
	m.queue_free()

func test_a_stuck_arrow_is_point_first_in_the_wound() -> void:
	var m := _match()
	var v := _victim(m, Vector3(0, 0, 0))
	for i in 20:
		await get_tree().physics_frame
	var dir := Vector3(0, 0, -1)
	var p: Vector3 = v.torso.global_position + Vector3(0, 0.1, v.torso.half_ext.z * 0.7)
	m.throwables.explode("pot_arrow", p, m.me.f, dir, v, v.torso, 1.0)
	t.check(v.torso.stuck.size() == 1, "the arrow stays in him")
	if v.torso.stuck.size() == 1:
		var a: Node3D = v.torso.stuck[0]
		var tip_dir: Vector3 = a.global_transform.basis.z.normalized()
		t.check(tip_dir.dot(dir) > 0.9, "its point goes in first (%.2f)" % tip_dir.dot(dir))
		var tip_l: Vector3 = v.torso.global_transform.affine_inverse() * (a.global_transform * Vector3(0, 0, 0.32))
		var h: Vector3 = v.torso.half_ext
		t.check(absf(tip_l.x) < h.x and absf(tip_l.y) < h.y and absf(tip_l.z) < h.z, "the point is inside him")
		var tail_l: Vector3 = v.torso.global_transform.affine_inverse() * (a.global_transform * Vector3(0, 0, -0.26))
		t.check(absf(tail_l.z) > h.z, "and the fletching stands out of him")
	m.queue_free()

func test_the_bow_is_hard_to_shoot_well() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	var th: Throwables = m.throwables
	var best := th._bow_wobble(f, 1.0, 0.5)
	t.check(th._bow_wobble(f, 0.4, 0.5) > best * 2.0, "a short draw scatters")
	t.check(th._bow_wobble(f, 1.0, 3.0) > best * 2.0, "so does a full draw held too long")
	f.stamina = 5.0
	t.check(th._bow_wobble(f, 1.0, 0.5) > best * 2.0, "and a tired arm")
	f.stamina = 100.0
	t.check(Throwables.ARROW_SPEED.x + Throwables.ARROW_SPEED.y > 50.0 and Throwables.BOLT_SPEED > 50.0, "arrows and bolts fly fast and flat")
	m.queue_free()

## A guest's archer is the host's own archer: the bow drawn on his button, and the arrow loosed
## at the point his crosshair is on, sent in his input packet (once he could not aim at all).
func test_a_guest_looses_at_his_own_crosshair() -> void:
	var m := _match()
	var e = m.spawn_fighter({"kind": "remote", "peer": 77, "name": "Guest", "loadout": {"main": "bow"}, "team": 0, "pos": Vector3(0, 0, 0), "yaw": 0.0})
	var mark := Vector3(6.0, 1.2, 10.0)   # off to his right, not where he faces
	var arrow = null
	var drew := 0.0
	for i in 220:
		var inp := {"look": {"yaw": atan2(mark.x, mark.z), "pitch": 0.0}, "main": {"x": 0.1, "y": 0.2}, "power": i < 150, "aimAt": mark}
		Net.inputs[77] = PlayerInput.unpack(PlayerInput.pack(inp))
		await get_tree().physics_frame
		var bow: Weapon = e.f.weapons.R
		if bow:
			drew = maxf(drew, float(bow.get_meta("draw", 0.0)))
		for it in m.items.list:
			if arrow == null and str(it.type).begins_with("pot_arrow") and it.owner == e.f:
				arrow = it.duplicate()
	t.check(drew > 0.5, "his button drew the bow (draw %.2f)" % drew)
	t.check(arrow != null, "an arrow was loosed")
	if arrow:
		var v: Vector3 = arrow.vel
		var want: Vector3 = mark - e.f.torso.global_position
		var ang := rad_to_deg(Vector2(v.x, v.z).angle_to(Vector2(want.x, want.z)))
		t.check(absf(ang) < 10.0, "toward his crosshair, not where he faced (%.1f degrees off)" % ang)
	Net.inputs.erase(77)
	m.queue_free()

## A shot leaves from the crosshair's own line of sight, beside the bow: it flies under the
## crosshair at every distance, not across it from the right shoulder.
func test_a_shot_leaves_from_the_line_of_sight() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "loadout": {"main": "bow", "off": ""}})
	var bow := Vector3(-0.3, 1.4, 0.4)
	var cam := Vector3(-1.0, 1.9, -2.2)
	var aim := Vector3(0.0, 1.3, 25.0)
	var p: Vector3 = m.throwables._on_sight(bow, {"aimAt": aim, "aimFrom": cam})
	var n := (aim - cam).normalized()
	var off := (p - cam) - n * (p - cam).dot(n)
	t.check(off.length() < 0.01, "the shot starts on the line of sight (%.3f m off it)" % off.length())
	t.check(p.distance_to(bow) < 1.2, "beside the bow (%.2f m from it)" % p.distance_to(bow))
	t.check(m.throwables._on_sight(bow, {"aimAt": aim}).is_equal_approx(bow), "with no line of sight sent (an old guest) it leaves from the bow")
	m.queue_free()

func test_a_bot_archer_does_not_shoot_every_arrow_at_the_middle_of_the_chest() -> void:
	# User: they always shot at the centre of the chest, and a man standing still was hit there
	# every time. Aimed from eight metres at a man standing still: the marks spread over him.
	seed(11)
	var m := _match()
	var v := _victim(m, Vector3(0, 0, 0))
	await get_tree().physics_frame
	var from := v.torso.global_position + Vector3(0, 0.4, -8.0)
	var chest := v.torso.global_position
	var near_chest := 0
	var heights := []
	var n := 200
	for i in n:
		var at: Vector3 = m.throwables.bot_aim({}, v, from, 40.0, 0.01)
		heights.append(at.y)
		if at.distance_to(chest) < 0.08:
			near_chest += 1
	heights.sort()
	var spread: float = float(heights[int(n * 0.9)]) - float(heights[int(n * 0.1)])
	t.check(near_chest < n / 5, "few within a hand of the chest's middle (%d of %d)" % [near_chest, n])
	t.check(spread > 0.4, "the marks run from the legs to the head (%.2f m between the 10th and 90th)" % spread)
	m.queue_free()

## And they miss (user: the archers' arrows never missed): from seven paces a good archer's mark is on
## a man standing still about every other time, on one who strafes about every third, a poor archer's
## fewer still (three in four before, a man on the move as often as one standing). A mark is on him
## if it is within a hand's breadth of his axis, between the sand and the top of his head, where he
## will be when the arrow comes.
func test_a_bot_archer_misses_a_man_now_and_then() -> void:
	seed(11)
	var m := _match()
	var v := _victim(m, Vector3(0, 0, 0))
	for i in 30:
		await get_tree().physics_frame
	var base: Vector3 = v.torso.global_position
	var from := base + Vector3(0, 0.4, -7.5)
	var share := func(diff: float, vel: Vector3) -> float:
		v.torso.linear_velocity = vel
		var e := {"bot": {"diff": diff}}
		var n := 800
		var hit := 0
		for i in n:
			var at: Vector3 = m.throwables.bot_aim(e, v, from, 50.0, 0.015)
			var where: Vector3 = base + vel * (at.distance_to(from) / 50.0)
			if Vector2(at.x - where.x, at.z - where.z).length() <= 0.25 and at.y > v.ground_level and at.y < v.ground_level + 1.75:
				hit += 1
		return float(hit) / float(n)
	var good_still: float = share.call(0.9, Vector3.ZERO)
	var good_strafe: float = share.call(0.9, Vector3(4.0, 0, 0))
	var good_walk: float = share.call(0.9, Vector3(0, 0, 2.0))
	var poor_still: float = share.call(0.5, Vector3.ZERO)
	var poor_strafe: float = share.call(0.5, Vector3(4.0, 0, 0))
	v.torso.linear_velocity = Vector3.ZERO
	t.check(good_still > 0.35 and good_still < 0.68, "a good archer's marks are on a man standing still about every other time (%.0f%%)" % (100.0 * good_still))
	t.check(good_strafe < good_still - 0.05 and good_strafe < 0.5, "on one who strafes, fewer (%.0f%%)" % (100.0 * good_strafe))
	t.check(good_walk < good_still - 0.05 and good_walk < 0.55, "and on one who walks (%.0f%%)" % (100.0 * good_walk))
	t.check(poor_still < good_still - 0.1 and poor_still < 0.42, "a poor archer's, fewer than his (%.0f%%)" % (100.0 * poor_still))
	t.check(poor_strafe < good_strafe and poor_strafe < 0.35, "the poor one's at a man who strafes fewest (%.0f%%)" % (100.0 * poor_strafe))
	m.queue_free()

## A bow takes two good hands, one to hold it and one to draw the string (user: with one hand out the
## player can shoot no more): arrows fly from a man with both arms, from none with an arm broken (the
## bow's own or the other), nor from the one good hand that took the fallen bow up.
func _guest(m: Match):
	return m.spawn_fighter({"kind": "remote", "peer": 77, "name": "Guest", "loadout": {"main": "bow"}, "team": 0, "pos": Vector3(0, 0, 0), "yaw": 0.0})

func _break_arm(f: Fighter, side: String) -> void:
	f.sturdy_arms = false   # (a player's arm only cracks at the first blow)
	f._fracture(f.arm[side].fore, Vector3.ZERO, 40.0, {}, 2)

## Holds the button for 2.5 s at a mark ahead (breaking `side`'s arm at frame `break_at`, if given): the
## most the bow was drawn before and after, and whether any arrow flew.
func _volley(m: Match, e, break_at := -1, side := "L") -> Dictionary:
	var mark := Vector3(0.0, 1.2, 12.0)
	var before := 0.0
	var after := 0.0
	var flew := false
	for i in 200:
		if i == break_at:
			_break_arm(e.f, side)
		var inp := {"look": {"yaw": 0.0, "pitch": 0.0}, "main": {"x": 0.0, "y": 0.2}, "power": i < 150, "aimAt": mark}
		Net.inputs[77] = PlayerInput.unpack(PlayerInput.pack(inp))
		await get_tree().physics_frame
		for sd in ["R", "L"]:
			var bw = e.f.weapons.get(sd)
			if bw and bw.design.has("shoots"):
				if break_at >= 0 and i > break_at:
					after = maxf(after, float(bw.get_meta("draw", 0.0)))
				else:
					before = maxf(before, float(bw.get_meta("draw", 0.0)))
		for it in m.items.list:
			if str(it.type).begins_with("pot_arrow") and it.owner == e.f:
				flew = true
	Net.inputs.erase(77)
	return {"before": before, "after": after, "flew": flew}

func test_a_bow_is_drawn_with_two_good_hands() -> void:
	var m := _match()
	var e = _guest(m)
	for i in 30:
		await get_tree().physics_frame
	t.check(e.f.bow_hands_ok(), "both his hands work")
	var r: Dictionary = await _volley(m, e)
	t.check(r.flew and r.before > 0.5, "he draws and looses (draw %.2f)" % r.before)
	m.queue_free()

func test_a_bow_is_not_drawn_with_the_other_arm_broken() -> void:
	var m := _match()
	var e = _guest(m)
	for i in 30:
		await get_tree().physics_frame
	_break_arm(e.f, "L")
	t.check(e.f.arm_broken("L") and not e.f.bow_hands_ok(), "his left arm is broken, so one hand is out")
	var r: Dictionary = await _volley(m, e)
	t.check(not r.flew, "no arrow flies")
	t.check(r.before == 0.0, "the string is not drawn (draw %.2f)" % r.before)
	m.queue_free()

func test_a_draw_begun_is_let_down_when_an_arm_breaks() -> void:
	var m := _match()
	var e = _guest(m)
	for i in 30:
		await get_tree().physics_frame
	var r: Dictionary = await _volley(m, e, 60, "L")
	t.check(r.before > 0.2, "he had begun to draw (draw %.2f)" % r.before)
	t.check(r.after == 0.0, "the string goes slack the moment the arm breaks (draw %.2f)" % r.after)
	t.check(not r.flew, "and the arrow is not loosed when he lets go")
	m.queue_free()

func test_the_one_good_hand_cannot_shoot_a_bow_taken_up_from_the_sand() -> void:
	var m := _match()
	var e = _guest(m)
	var f: Fighter = e.f
	for i in 30:
		await get_tree().physics_frame
	_break_arm(f, "R")   # the bow's own arm: the bow falls
	for i in 40:
		await get_tree().physics_frame
	var lost: Weapon = null
	for lw in Combat.current.loose_weapons:
		if is_instance_valid(lw) and lw.design.has("shoots"):
			lost = lw
	t.check(lost != null and f.weapons.R == null, "the bow fell from the broken arm")
	if lost:
		t.check(f.pick_up("L", lost), "the left hand took it up")
		for i in 30:
			await get_tree().physics_frame
		var r: Dictionary = await _volley(m, e)
		t.check(not r.flew and r.before == 0.0, "but it will not draw with one hand (draw %.2f, arrows: %s)" % [r.before, r.flew])
	m.queue_free()

## The player is told why the string will not come back (once in a while, never while he is not trying).
func test_the_player_is_told_why_the_bow_will_not_draw() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "loadout": {"main": "bow", "off": ""}})
	for i in 20:
		await get_tree().physics_frame
	var f: Fighter = m.me.f
	var bow: Weapon = f.weapons.R
	t.check(bow != null, "he holds a bow")
	var notes := []
	m.feed.connect(func(txt): notes.append(txt))
	_break_arm(f, "L")
	m.throwables._draw_bow(m.me, bow, {"power": false}, 0.016)
	t.eq(notes.size(), 0, "he is told nothing while he is not drawing")
	for i in 30:
		m.throwables._draw_bow(m.me, bow, {"power": true}, 0.016)
	t.eq(notes.size(), 1, "told once as he tries, not at every frame")
	m.time += 5.0
	m.throwables._draw_bow(m.me, bow, {"power": true}, 0.016)
	t.eq(notes.size(), 2, "and again a while later")
	t.check(float(bow.get_meta("draw", 0.0)) == 0.0, "the string is not drawn")
	m.queue_free()

## A bot archer with an arm out has nothing to loose: he comes in and fights, not circles at range.
func test_an_archer_who_cannot_draw_comes_in_instead_of_circling_at_range() -> void:
	var m := _match()
	var e = m.spawn_fighter({"kind": "bot", "name": "A", "loadout": {"main": "bow", "off": ""}, "team": 2, "pos": Vector3(0, 0, 0), "yaw": 0.0, "diff": 0.7, "personality": "archer"})
	var v := _victim(m, Vector3(0, 0, 7.0))
	for i in 40:
		await get_tree().physics_frame
	var b: Bot = e.bot
	var inp: Dictionary = b.update(1.0 / 120.0, v, m._world_of(e))
	t.check(absf(float(inp.mz)) < 0.1, "at the range he likes he holds his ground (mz %.2f)" % float(inp.mz))
	_break_arm(e.f, "L")
	inp = b.update(1.0 / 120.0, v, m._world_of(e))
	t.check(float(inp.mz) > 0.3, "with an arm broken he walks in on the man (mz %.2f)" % float(inp.mz))
	m.queue_free()
