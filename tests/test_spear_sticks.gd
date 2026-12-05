extends Node
## A spear thrown at a man or a beast goes into him, and cuts the wound where it sits (user, #441: when spears are thrown you can see the spear is not really stuck in the opponent at the
## point he was hit, a little in the air; then: make sure it also goes in and still destroys voxels). It was stopped by the box round the part it struck, at his skin or short of it (a bull's
## head box stands a hand's breadth off its flesh), and set a hand's width on from there along whatever way it went after the knock: 0 to 8 cm of its head in a man a quarter of a metre deep,
## the rest of the head standing on him, or none of it in a beast, hanging in the air in front of him, with a wound cut in nothing. Now its tip goes 60% of the way through him on its line
## (Weapon._bury; short of his spine, which a deeper one cut), joined to the part that is, and the wound is cut where it sits.

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _step(w: Node, n: int) -> void:
	for i in n:
		if w is TestWorld:
			for f in w.fighters:
				f.control(1.0 / 120.0, {})
		await get_tree().physics_frame

## Whether the part has a voxel (living or cut out) round that point, as near as the middle of the next cell, where the part is drawn (VoxelPart.drawn_at: a man's shin is drawn slimmer than the block
## of voxels it is made of, a creature's hull stands out of the body its sculpt draws; what stands out is no flesh a spear is in, as it is seen).
func _solid(part: VoxelPart, lps: PackedVector3Array, inv: Transform3D, p: Vector3, voxel: float) -> bool:
	var l := inv * p
	for i in lps.size():
		if lps[i].distance_to(l) < 0.87 * voxel and part.drawn_at(lps[i]):
			return true
	return false

## How far, from the tip of the spear back along its shaft, it is in the part, and how much of the part there is on ahead of the tip: [in, ahead], metres. (The part as it was made, the
## wound too: the spear sits in the wound, and what it sits in is flesh.)
func _depth(wp: Weapon, part: VoxelPart) -> Array:
	var v := part.vf * part.part_scale
	var lps := part.local_positions()
	var inv := part.global_transform.affine_inverse()
	var ax := (wp.global_transform.basis * Vector3(0, 1, 0)).normalized()
	var tip := wp.tip_world()
	var inside := 0.0
	while inside < 1.0 and _solid(part, lps, inv, tip - ax * (inside + 0.5 * v), v):
		inside += 0.5 * v
	var ahead := 0.0
	while ahead < 1.0 and _solid(part, lps, inv, tip + ax * (ahead + 0.5 * v), v):
		ahead += 0.5 * v
	return [inside, ahead]

## What the spear took of him as it went in, from the takings of voxels his parts made, in the order they were made (the first is the blow's, the rest the wound's): the voxels of
## each, and how far from the tip, along the shaft, the voxels of the wound nearest it were (0: at the tip; negative: that far behind it).
func _took(wp: Weapon, events: Array) -> Dictionary:
	var ax := (wp.global_transform.basis * Vector3(0, 1, 0)).normalized()
	var tip := wp.tip_world()
	var wound := 0
	var near := -INF
	for k in range(1, events.size()):
		wound += int(events[k].n)
		for p in events[k].at:
			near = maxf(near, ((p as Vector3) - tip).dot(ax))
	return {"blow": int(events[0].n) if not events.is_empty() else 0, "wound": wound, "near": near}

## Throws a spear from the thrower's place at a part of the man, and goes on till it sticks in him. A throw is the same every time (the scatter of it is seeded).
func _throw_at(part_name: String, kind := "spear") -> Dictionary:
	var w := _world()
	var a := w.fighter(Vector3(0, 0, 0), 0.0, {"main": kind}, {"name": "A", "slot": 0})
	var b := w.fighter(Vector3(0, 0, 4.0), PI, {}, {"name": "B", "slot": 1})
	await _step(w, 90)
	var events := []
	b.voxels_lost.connect(func(_f, _pi, idx, out): events.append({"n": idx.size(), "at": out.map(func(o): return o.p)}))
	var part: VoxelPart = b.by_name.get(part_name, b.torso)
	seed(7)
	var wp: Weapon = a.throw_weapon("R", part.global_position, 1.0)
	var n := 0
	while n < 240 and wp.stuck == null:
		await _step(w, 1)
		n += 1
	var out := {"world": w, "wp": wp, "stuck": wp.stuck != null, "events": events}
	if wp.stuck != null:
		var sp: VoxelPart = wp.stuck.part
		var d := _depth(wp, sp)
		out.part = sp
		out.inside = d[0]
		out.ahead = d[1]
		out.took = _took(wp, events)
	return out

func test_a_thrown_spear_is_in_the_man_not_on_him() -> void:
	var report := []
	for aim in ["torso", "head", "thighR", "shinL"]:
		var r: Dictionary = await _throw_at(aim)
		t.check(r.stuck, "%s: the spear sticks in him" % aim)
		if r.stuck:
			report.append("%s: %.0f cm in, %.0f cm of him on ahead of it" % [aim, r.inside * 100.0, r.ahead * 100.0])
			t.check(r.inside >= 0.10, "%s: its tip is 10 cm or more into him (%.0f cm; it was 6 to 10)" % [aim, r.inside * 100.0])
			t.check(r.inside >= 0.5 * (r.inside + r.ahead), "%s: and over half way through him, its head in him (%.0f%%; it was 21 to 36%%)" % [aim, 100.0 * r.inside / (r.inside + r.ahead)])
			t.check(r.ahead >= 0.04, "%s: and not out of the far side of him (%.0f cm of him ahead of the tip)" % [aim, r.ahead * 100.0])
		(r.world as Node).queue_free()
	print("   ", "; ".join(report))

func test_and_it_still_destroys_his_voxels_where_it_sits() -> void:
	# (The blow takes its voxels at the skin, and the wound the flesh where the spear sits: the voxels it is in, all the way in to the tip.)
	var report := []
	for aim in ["torso", "head", "thighR", "shinL"]:
		var r: Dictionary = await _throw_at(aim)
		t.check(r.stuck, "%s: the spear sticks in him" % aim)
		if r.stuck:
			var took: Dictionary = r.took
			report.append("%s: %d by the blow, %d by the wound, the nearest of them %.0f cm from the tip" % [aim, took.blow, took.wound, -float(took.near) * 100.0])
			t.check(took.blow + took.wound >= 30, "%s: it takes voxels of him (%d)" % [aim, took.blow + took.wound])
			# (A shin is drawn slimmer than the block of voxels it is made of and struck where it is drawn: the blow lands deeper in it, 105 voxels for 84, and clears what the spear's head would cut.)
			var wound_min := 1 if aim == "shinL" else 4
			t.check(took.wound >= wound_min, "%s: the spear cuts its own wound in him (%d voxels, %d or more; it was 3, 3, 3 and none)" % [aim, took.wound, wound_min])
			t.check(took.near >= -0.05, "%s: right down to its tip, it is not in flesh it has not cut (the nearest cut voxel is %.0f cm behind it)" % [aim, -float(took.near) * 100.0])
		(r.world as Node).queue_free()
	print("   ", "; ".join(report))

func test_it_stays_where_it_went_in() -> void:
	# (Welded to the part, as it always was: a second later the tip has not moved off him, nor out of him.)
	var r: Dictionary = await _throw_at("torso")
	t.check(r.stuck, "the spear sticks in him")
	if r.stuck:
		var wp: Weapon = r.wp
		var sp: VoxelPart = r.part
		var lp0: Vector3 = sp.global_transform.affine_inverse() * wp.tip_world()
		await _step(r.world, 150)
		var moved := (sp.global_transform.affine_inverse() * wp.tip_world()).distance_to(lp0)
		var d := _depth(wp, sp)
		t.check(wp.stuck != null and moved < 0.03, "still in him, the tip %.1f cm from where it went in" % (moved * 100.0))
		t.check(d[0] >= 0.10, "and as deep as it was (%.0f cm)" % (d[0] * 100.0))
	(r.world as Node).queue_free()

func test_with_no_way_in_known_it_stays_where_the_physics_left_it() -> void:
	# (A sword or an axe turns end over end and has no shaft to go in along: the way the blow came is what it goes in by; without that, nothing is added to the hand's width it always went in.)
	for kind in ["gladius", "axe"]:
		var w := _world()
		var a := w.fighter(Vector3(0, 0, 0), 0.0, {"main": kind}, {"name": "A", "slot": 0})
		var b := w.fighter(Vector3(0, 0, 4.0), PI, {}, {"name": "B", "slot": 1})
		await _step(w, 90)
		var wp: Weapon = a.throw_weapon("R", b.torso.global_position, 1.0)
		t.check(not wp.point_first(), "%s does not fly point first" % kind)
		var at := wp.global_position
		t.check(wp._bury(b, b.torso, b.torso.global_position, Vector3.ZERO, 35.0, 0.8) == null and wp.global_position == at, "%s: with no way in known it is not driven on" % kind)
		w.queue_free()

## A spear thrown at a part of a bull that stands still with its flank or its face to the thrower: [the part it sticks in, how far it is in it, how far the part goes on ahead of the tip, what it took].
func _bull_throw(yaw: float, aim: String) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "seed": 3, "loadout": {"main": "spear", "off": ""}})
	var me: Fighter = m.me.f
	me.teleport(Vector3(0, 0.1, -6.0))
	m.me.drive = func(_e): return {}
	var eb = m.spawn_beast({"beast": "bull", "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": yaw})
	eb.training = "still"
	var bull: Beast = eb.f
	for i in 150:
		await get_tree().physics_frame
	var events := []
	bull.voxels_lost.connect(func(_f, _pi, idx, out): events.append({"n": idx.size(), "at": out.map(func(o): return o.p)}))
	seed(7)
	var wp: Weapon = me.throw_weapon("R", bull.by_name[aim].global_position, 1.0)
	var n := 0
	while n < 300 and wp.stuck == null:
		await get_tree().physics_frame
		n += 1
	var out := {"m": m, "stuck": wp.stuck != null}
	if wp.stuck != null:
		var sp: VoxelPart = wp.stuck.part
		var d := _depth(wp, sp)
		out.part = sp
		out.inside = d[0]
		out.ahead = d[1]
		out.took = _took(wp, events)
	return out

func test_a_thrown_spear_is_in_the_flesh_of_a_bull_not_in_the_air_before_it() -> void:
	# (The box round a bull's head stood a hand's breadth off its flesh: the spear stopped there, hanging 8 to 11 cm from the beast with a wound cut in nothing. The bull's flank, to the thrower.)
	var r: Dictionary = await _bull_throw(PI * 0.5, "beastBody")
	t.check(r.stuck, "the spear sticks in the bull")
	if r.stuck:
		var took: Dictionary = r.took
		print("   the bull's flank: in %s, %.0f cm in, %.0f cm of it ahead of the tip; %d voxels by the blow, %d by the wound" % [(r.part as VoxelPart).part_name, r.inside * 100.0, r.ahead * 100.0, took.blow, took.wound])
		t.check(r.inside >= 0.15, "its tip is in the flesh of the part it is joined to, 15 cm or more (%.0f cm; it hung off it)" % (r.inside * 100.0))
		t.check(took.wound >= 4, "and it cut its wound where it sits (%d voxels; it cut none)" % took.wound)
	(r.m as Node).queue_free()
	await get_tree().process_frame

func test_a_thrown_spear_is_in_the_flesh_of_a_bulls_head_where_it_is_drawn() -> void:
	# (Its face to the thrower, aimed at the head: the head's box stood a hand's breadth off its flesh before it was cut to what the sculpt draws, and the spear that landed on the head was 7 cm in it,
	# 7 cm of the head on ahead of the tip, with a wound cut in nothing. The spear goes the share of the way through what is drawn that its throw gives it, Weapon.bury_share: about half.)
	var r: Dictionary = await _bull_throw(PI, "beastHead")
	t.check(r.stuck, "the spear sticks in the bull's head")
	if r.stuck:
		var took: Dictionary = r.took
		print("   the bull's face: in %s, %.0f cm in, %.0f cm of it ahead of the tip; %d voxels by the blow, %d by the wound" % [(r.part as VoxelPart).part_name, r.inside * 100.0, r.ahead * 100.0, took.blow, took.wound])
		t.check(r.inside >= 0.04, "its tip is in the flesh of the part it is joined to, 4 cm or more (%.0f cm)" % (r.inside * 100.0))
		t.check(r.inside >= 0.35 * (r.inside + r.ahead), "and over a third of the way through it (%.0f%%)" % (100.0 * r.inside / maxf(0.001, r.inside + r.ahead)))
		t.check(took.blow + took.wound >= 8, "it takes flesh where it sits (%d voxels)" % (took.blow + took.wound))
	(r.m as Node).queue_free()
	await get_tree().process_frame
