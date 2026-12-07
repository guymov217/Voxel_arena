extends Node
## A Cyclops has the one great eye in the middle of his brow, and the two a man has are closed over with skin (MonsterLook.paint_face). A hard blow on the face knocks an eye out of its socket (Fighter._pop_eyes),
## and it looked for the man's two wherever the giant's head was struck: the owner, "two eyes fell off the Cyclops when I hit not in the eye": eyeballs flew out of the skin over the places a man's eyes are. Now it is
## the one great eye a blow can knock out of him, and none from the skin beside it; a man's two are as they were.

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

func _giant(m: Match, kind: String) -> Fighter:
	var e = m.spawn_fighter(m.enemy_spec({"e": kind, "boss": true}, 0, 1))
	e.erase("bot")
	e.drive = func(_e): return {}
	e.f.teleport(Vector3(0, 0.1, 0))
	return e.f

func _man(m: Match) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(-8, 0.1, -8), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

## The eyeballs lying about the match (each is told by its meta: the engine renames a second one of the same name).
func _balls(m: Match) -> int:
	var n := 0
	for b in m.find_children("*", "RigidBody3D", true, false):
		if b.has_meta("eyeball"):
			n += 1
	return n

## Where (head-local) the middle of the voxels of the eye `side` is.
func _centre(head: VoxelPart, side: String) -> Vector3:
	var ev := Body.eye_voxels(head, side)
	var c := Vector3.ZERO
	for i in ev:
		c += head.local_of(i)
	return c / maxf(1.0, float(ev.size()))

## A blow of J 95 (the most, a sure knock) at `side`'s place on the face: what `_pop_eyes` made of it, and how many eyeballs are on the sand.
func _knock(f: Fighter, m: Match, side: String) -> Dictionary:
	return _knock_at(f, m, _centre(f.head, side))

func _knock_at(f: Fighter, m: Match, lp: Vector3) -> Dictionary:
	var res := {"removed": []}
	var before := _balls(m)
	f._pop_eyes(lp, 95.0, res)
	return {"out": String(res.get("eye_out", "")), "balls": _balls(m) - before}

func test_a_cyclops_has_his_one_great_eye_found_in_the_middle_and_none_where_a_mans_are() -> void:
	var m := _match()
	for kind in ["cyclops", "giant"]:
		var f := _giant(m, kind)
		await _steps(30)
		t.check(String(f.mods.get("look", "")) == "cyclops", "%s is drawn with the one eye (look %s)" % [kind, str(f.mods.get("look", ""))])
		var great := Body.eye_voxels(f.head, "C")
		var mans := Body.eye_voxels(f.head, "R").size() + Body.eye_voxels(f.head, "L").size()
		t.check(great.size() >= 8 and mans >= 4, "%s: the great eye is %d voxels of his face, the man's two %d" % [kind, great.size(), mans])
		var c := _centre(f.head, "C")
		var r := _centre(f.head, "R")
		var l := _centre(f.head, "L")
		t.check(absf(c.x) < 0.5 * absf(r.x - l.x) and r.x != l.x, "and it is in the middle between the places of a man's two (x %.2f between %.2f and %.2f)" % [c.x, r.x, l.x])
	m.queue_free()

func test_a_blow_beside_the_great_eye_knocks_out_no_eye() -> void:
	var m := _match()
	for kind in ["cyclops", "giant"]:
		var f := _giant(m, kind)
		await _steps(20)
		var cell := f.head.vf * f.head.part_scale * float(Data.body_res)
		# the temple on either side of the great eye, the brow over it and the jaw under it, two cells and more of his face from it
		for where in [["the right temple", Vector3(-2.2, 0, 0)], ["the left temple", Vector3(2.2, 0, 0)], ["the brow", Vector3(0, 2.2, 0)], ["the jaw", Vector3(0, -3.0, 0)]]:
			var k := _knock_at(f, m, _centre(f.head, "C") + (where[1] as Vector3) * cell)
			t.check(k.out == "" and not f.head.has_meta("eye_out_R") and not f.head.has_meta("eye_out_L") and not f.head.has_meta("eye_out_C") and k.balls == 0, "%s: a hard blow on %s knocks nothing out of him (out '%s', %d eyeballs)" % [kind, where[0], k.out, k.balls])
		# and where a man's two are, the skin over them: no man's eye comes out of it, whatever else the blow does
		for side in ["R", "L"]:
			var k2 := _knock(f, m, side)
			t.check(k2.out != "R" and k2.out != "L" and not f.head.has_meta("eye_out_R") and not f.head.has_meta("eye_out_L"), "%s: a hard blow where a man's %s eye is takes no man's eye out of the skin (out '%s')" % [kind, side, k2.out])
	m.queue_free()

func test_a_hard_blow_at_the_great_eye_knocks_it_out_and_only_it() -> void:
	var m := _match()
	var f := _giant(m, "cyclops")
	await _steps(30)
	var live0 := 0
	for i in Body.eye_voxels(f.head, "C"):
		if f.head.alive[i]:
			live0 += 1
	var k := _knock(f, m, "C")
	var live1 := 0
	for i in Body.eye_voxels(f.head, "C"):
		if f.head.alive[i]:
			live1 += 1
	t.check(k.out == "C" and f.head.has_meta("eye_out_C"), "a hard blow at the great eye knocks it out (out '%s')" % k.out)
	t.check(k.balls == 1, "one eyeball flies out of him, not two (%d)" % k.balls)
	t.check(live0 > 0 and live1 == 0, "the voxels of the eye are gone from the face (%d before, %d after)" % [live0, live1])
	t.check(not f.head.has_meta("eye_out_R") and not f.head.has_meta("eye_out_L"), "and no man's eye is knocked out with it")
	# a gentle blow does not
	var g := _giant(m, "cyclops")
	await _steps(20)
	var res := {"removed": []}
	g._pop_eyes(_centre(g.head, "C"), 5.0, res)
	t.check(not res.has("eye_out") and not g.head.has_meta("eye_out_C"), "a touch of J 5 does not")
	m.queue_free()

func test_a_mans_two_eyes_are_as_they_were() -> void:
	var m := _match()
	for side in ["R", "L"]:
		var f := _man(m)
		await _steps(20)
		var k := _knock(f, m, side)
		t.check(k.out == side and f.head.has_meta("eye_out_" + side) and k.balls >= 1, "a man's %s eye is knocked out by a hard blow on it (out '%s', meta %s, %d eyeballs)" % [side, k.out, str(f.head.has_meta("eye_out_" + side)), k.balls])
		t.check(not f.head.has_meta("eye_out_C"), "and he has no great eye to lose")
	m.queue_free()
