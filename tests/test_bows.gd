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

func test_campaign_bow_recovery_for_host_guest_and_bot() -> void:
	var m := Match.new()
	add_child(m)
	m.stage_in = false
	m.setup({"mode":"campaign", "role":"host", "stage":1, "evolution":true, "coop":true,
		"headless":true, "seed":8, "decrees":[], "hazards":[], "loadout":{"main":"bow"},
		"peers":[{"id":77, "name":"Guest", "loadout":{"main":"bow"}}]})
	m.set_physics_process(false)
	var guest: Dictionary = m.entities.filter(func(e): return e.kind == "remote")[0]
	var bot: Dictionary = m.spawn_fighter({"kind":"bot", "name":"Archer", "personality":"archer",
		"team":1, "pos":Vector3(0, 0, 7), "yaw":PI, "loadout":{"main":"bow"}})
	var archers := [m.me, guest, bot]
	# Advance the bow handlers in isolation. No physics, hit, AI or item tick.
	for e in archers:
		e.f.mods.strength = 1.0
		e.f.stamina = 100.0
		e.input = {"power":true}
	for i in 193:
		m.throwables.update_shooters(Match.TICK)
	for e in archers:
		t.check(e.f.bow_tension and e.f.weapons.R.get_meta("draw", 0.0) == 1.0, "fresh full draw in 1.6 seconds")
		e.input = {"power":false, "aimAt":Vector3(1, 1, 12)}
	m.throwables.update_shooters(Match.TICK)
	for e in archers:
		var shots := m.items.list.filter(func(it): return it.owner == e.f and it.type == "pot_arrow")
		t.check(shots.size() == 1 and is_equal_approx(shots[0].power, 1.0), "first shot retains full power")
		t.check(not e.f.bow_tension and absf(e.f.stamina - 67.0) < 0.3, "same release cost for %s" % e.kind)
		# Credit the entire nock interval at the best untrained rest rate.
		e.f.stamina += 22.0 * 0.8
		e.input = {"power":true}
	for i in 95:
		m.throwables.update_shooters(Match.TICK)
	t.check(not guest.f.bow_tension and guest.f.weapons.R.get_meta("draw") == 0.0, "nocking still allows rest")
	for i in 193:
		m.throwables.update_shooters(Match.TICK)
	var draw: float = guest.f.weapons.R.get_meta("draw")
	t.check(draw > 0.87 and draw < 0.96, "an immediate repeat needs a longer draw")
	var before: float = guest.f.stamina
	guest.f.control(Match.TICK, guest.input)
	t.check(guest.f.stamina <= before, "standing with a taut string no longer refills stamina")
	var braced: float = guest.f.pace_now
	guest.input = {"power":false, "aimAt":Vector3(1, 1, 12)}
	m.throwables.update_shooters(Match.TICK)
	guest.f.control(Match.TICK, guest.input)
	t.check(absf(braced / guest.f.pace_now - 0.78) < 0.01, "release restores full movement during the nock")
	m.queue_free()

func test_a_disconnect_does_not_loose_the_guests_paid_arrow() -> void:
	var m := _match()
	m.set_physics_process(false)
	m.mode = "campaign"
	m.coop = true
	m.evolution = true
	m.role = "host"
	m.hold = false
	var guest: Dictionary = _guest(m)
	guest.input = {"power":true}
	guest.inventory = {"frostArrow":1}
	guest.f.arrow_pick = "frostArrow"
	var w: Weapon = guest.f.weapons.R
	for step in 120:
		m.throwables.update_shooters(Match.TICK)
	t.check(guest.f.bow_tension and w.get_meta("draw") > 0.2, "a guest is ready to loose")
	var n := m.items.list.size()
	m.reserve_bout_peer(77, 2)
	t.check(guest.has("resume_seat") and not guest.f.bow_tension and w.get_meta("draw") == 0.0, "disconnected seat drops the string immediately")
	m.throwables.update_shooters(Match.TICK)
	t.eq([m.items.list.size(), guest.inventory.frostArrow, guest.f.arrow_pick], [n, 1, "frostArrow"], "no automatic shot")
	m.queue_free()

func test_bow_effort_tracks_release_and_leaves_training_unchanged() -> void:
	var m := _match()
	var e: Dictionary = _guest(m)
	var w: Weapon = e.f.weapons.R
	for sample in [["training", false, 1.0, 1.0, 9.0], ["campaign", false, 1.0, 1.0, 9.0],
			["campaign", true, 0.2, 1.0, 0.0], ["campaign", true, 0.5, 1.0, 15.0],
			["campaign", true, 1.0, 1.2, 29.0]]:
		m.mode = sample[0]
		m.evolution = sample[1]
		w.set_meta("nock", 0.0)
		w.set_meta("draw", sample[2])
		e.f.mods.strength = sample[3]
		e.f.stamina = 100.0
		m.throwables._draw_bow(e, w, {"aimAt":Vector3(0, 1, 12)}, Match.TICK)
		t.check(is_equal_approx(100.0 - e.f.stamina, sample[4]), "release effort %s" % [sample])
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

func test_putting_away_or_dropping_a_drawn_bow_cannot_bank_a_shot() -> void:
	var m := _match()
	m.set_physics_process(false)
	m.mode = "campaign"
	m.evolution = true
	var e: Dictionary = _guest(m)
	var f: Fighter = e.f
	var w: Weapon = f.weapons.R
	e.inventory = {"frostArrow":1}
	f.arrow_pick = "frostArrow"
	var before := m.items.list.size()
	for action in ["stow", "drop"]:
		e.input = {"power":true, "aimAt":Vector3(0, 1, 12)}
		for step in 120:
			m.throwables.update_shooters(Match.TICK)
		t.check(f.bow_tension and w.get_meta("draw") > 0.2, "ready to loose before " + action)
		if action == "stow":
			t.check(f.stow("R"), "the bow can be put away")
		else:
			t.check(f.release("R") == w, "the bow leaves the hand")
		t.eq([w.get_meta("draw"), w.get_meta("hold_t"), w.get_meta("nock")], [0.0, 0.0, 0.0], "string slack immediately after " + action)
		t.check(not f.bow_tension and f.off_goal == null, "hands free immediately after " + action)
		if action == "stow":
			f.unstow("R")
		else:
			t.check(f.pick_up("R", w), "the same bow can be recovered")
		t.check(f.weapons.R == w, "same bow back in hand")
		e.input = {}
		m.throwables.update_shooters(Match.TICK)
		t.eq([m.items.list.size(), e.inventory.frostArrow, f.arrow_pick], [before, 1, "frostArrow"], "no automatic shot after " + action)
	e.input = {"power":true, "aimAt":Vector3(0, 1, 12)}
	for step in 120:
		m.throwables.update_shooters(Match.TICK)
	e.input.power = false
	m.throwables.update_shooters(Match.TICK)
	t.eq([m.items.list.size(), e.inventory.frostArrow], [before + 1, 0], "a fresh draw still works")
	f.stow("R")
	f.unstow("R")
	t.check(w.get_meta("nock") > 0.0, "switching items cannot skip an existing nock delay")
	m.queue_free()

func test_one_trigger_looses_one_arrow_even_with_two_saved_bows() -> void:
	var m := _match()
	m.set_physics_process(false)
	var main := Arms.buy(Arms.empty(), "bow", "", "R")
	var custom := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	var both := Arms.buy_design(main.arms, custom, "", -1, "L")
	var gear := Arms.loadout(both.arms)
	var e: Dictionary = m.spawn_fighter({"kind":"remote", "peer":77, "name":"Archer",
		"loadout":gear, "team":0, "pos":Vector3.ZERO, "yaw":0.0})
	var f: Fighter = e.f
	var right: Weapon = f.weapons.R
	var left: Weapon = f.weapons.L
	t.check(Fighter.is_bow(right) and Fighter.is_bow(left) and m._shooter_of(f) == right, "both equipped and the camera uses the right bow")
	e.inventory = {"frostArrow":2}
	f.arrow_pick = "frostArrow"
	left.set_meta("draw", 0.9)
	left.set_meta("hold_t", 1.5)
	e.input = {"power":true, "aimAt":Vector3(0.0, 1.0, 12.0)}
	for i in 300:
		m.throwables.update_shooters(Match.TICK)
	t.check(float(right.get_meta("draw")) > 0.5, "primary bow draws")
	t.eq([left.get_meta("draw"), left.get_meta("hold_t")], [0.0, 0.0], "the second bow cannot bank a shot")
	var before := m.items.list.size()
	e.input.power = false
	m.throwables.update_shooters(Match.TICK)
	t.eq([m.items.list.size() - before, e.inventory.frostArrow], [1, 1], "one release and one payment")
	t.check(f.weapons.L == left and f.weapons.R == right, "no item was removed")
	f.release("R")
	t.check(m._shooter_of(f) == left, "a lone left-hand bow becomes active")
	m.throwables.update_shooters(Match.TICK)
	t.eq(m.items.list.size(), before + 1, "changing hands cannot release stale charge")
	e.input.power = true
	for i in 300:
		m.throwables.update_shooters(Match.TICK)
	e.input.power = false
	m.throwables.update_shooters(Match.TICK)
	t.eq([m.items.list.size() - before, e.inventory.frostArrow], [2, 0], "a new left-hand draw can fire normally")
	m.queue_free()

func test_mixed_ranged_slots_do_not_both_receive_the_trigger() -> void:
	var m := _match()
	m.set_physics_process(false)
	var e: Dictionary = m.spawn_fighter({"kind":"remote", "peer":77, "name":"Archer",
		"loadout":{"main":"bow", "off":"crossbow"}, "team":0, "pos":Vector3.ZERO, "yaw":0.0})
	t.check(is_instance_valid(e.f.weapons.L), "the legacy crossbow is equipped")
	e.input = {"power":true, "offThrust":1.0, "aimAt":Vector3(0, 1.2, 12)}
	var before := m.items.list.size()
	m.throwables.update_shooters(Match.TICK)
	t.eq(m.items.list.size(), before, "the off-hand crossbow did not shoot on draw")
	e.input.offThrust = 0.0
	e.f.release("R")
	m.throwables.update_shooters(Match.TICK)
	t.eq(m.items.list.size(), before, "switching while held cannot invent a click")
	e.input.power = false
	m.throwables.update_shooters(Match.TICK)
	e.input.power = true
	m.throwables.update_shooters(Match.TICK)
	t.eq(m.items.list.size(), before + 1, "a new click fires the lone crossbow")
	m.queue_free()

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

func test_a_hard_hit_interrupts_both_players_before_release_without_spending_the_arrow() -> void:
	var m := Match.new()
	add_child(m)
	m.stage_in = false
	var forged := ForgeLib.build_from_ware("bow", ["poisonArrows"])
	m.setup({"mode":"campaign", "role":"host", "stage":1, "evolution":true, "coop":true,
		"headless":true, "seed":8, "decrees":[], "hazards":[], "loadout":{"main":"bow"},
		"peers":[{"id":77, "name":"Guest", "loadout":{"main":forged}}]})
	m.set_physics_process(false)
	var guest: Dictionary = m.entities.filter(func(e): return e.kind == "remote")[0]
	var loose := {"power":false, "aimAt":Vector3(0, 1.2, 12)}
	for e in [m.me, guest]:
		var f: Fighter = e.f
		var w: Weapon = f.weapons.R
		e.inventory = {"frostArrow":1}
		f.arrow_pick = "frostArrow"
		var count := m.items.list.size()
		w.set_meta("draw", 0.95)
		w.set_meta("hold_t", 1.5)
		f.stagger = 0.5
		m.throwables._draw_bow(e, w, loose, Match.TICK)
		t.eq([w.get_meta("draw"), w.get_meta("hold_t"), f.off_goal], [0.0, 0.0, null], "release under stagger lets the string down")
		f.stagger = 0.0
		m.throwables._draw_bow(e, w, loose, Match.TICK)
		t.eq([m.items.list.size(), e.inventory.frostArrow, f.arrow_pick], [count, 1, "frostArrow"], "no delayed shot or inventory cost")
		t.eq(float(w.get_meta("nock", 0.0)), 0.0, "no reload for a cancelled shot")
		f.arm.L.fore.flinch_t = 0.09
		m.throwables._draw_bow(e, w, {"power":true}, Match.TICK)
		t.check(float(w.get_meta("draw")) > 0.0, "a graze leaves the string under control")
		for limb in [f.arm.R.fore, f.arm.L.upper]:
			limb.flinch_t = 0.22
			w.set_meta("draw", 0.95)
			m.throwables._draw_bow(e, w, {"power":true}, Match.TICK)
			t.eq(w.get_meta("draw"), 0.0, "a solid hit to either arm breaks the draw")
			limb.flinch_t = 0.0
		for i in 320:
			m.throwables._draw_bow(e, w, {"power":true}, Match.TICK)
		m.throwables._draw_bow(e, w, loose, Match.TICK)
		t.eq([m.items.list.size(), e.inventory.frostArrow, m.items.list.back().type], [count+1, 0, "pot_arrow_ice"], "a fresh draw spends exactly one chosen arrow")
	m.queue_free()

func test_bow_control_recovers_without_precharging_on_the_ground() -> void:
	var m := _match()
	var e: Dictionary = _guest(m)
	var f: Fighter = e.f
	var w: Weapon = f.weapons.R
	for posture in ["down", "rising", "dazed", "grabbed", "held"]:
		f.state = posture if posture in ["down", "rising"] else "stand"
		f.daze_t = 0.2 if posture == "dazed" else 0.0
		f.grabbed_by = m.me.f if posture == "grabbed" else null
		if posture == "held":
			f.set_meta("beast_hold", m.me.f)
		w.set_meta("draw", 0.75)
		for i in 3:
			m.throwables._draw_bow(e, w, {"power":true}, Match.TICK)
		t.eq(float(w.get_meta("draw")), 0.0, "no draw while %s" % posture)
	f.remove_meta("beast_hold")
	f.state = "down"
	f.cord_legs = 0.0
	t.check(f.fights_down(), "the fighter can no longer stand but is conscious")
	m.throwables._draw_bow(e, w, {"power":true}, Match.TICK)
	t.check(float(w.get_meta("draw")) > 0.0, "a conscious prone fighter can still fight")
	m.queue_free()
