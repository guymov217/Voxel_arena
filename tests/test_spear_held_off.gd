extends Node
## A spear aimed at a creature is held off by its body, not let through it (user, #443: "the spear went through the wild boar", and through the basilisk "even if I only aim the spear at it").
## The release that frees a blade stuck in a head (Fighter._free_wedged: it was pressed on a part for half a second while the hand's mark lay behind the hand) took a creature's push on the aimed
## spear for a blade stuck in it, and gave the spear a way through the creature's body to its hilt. It lets a weapon through a creature's part only while the weapon is in the part's flesh now
## (Fighter._blade_in_flesh, the flesh as it is drawn, VoxelPart.drawn_at). A man's, and a giant's, release is as it was: asked for every body (user, #444) it moved an axe pressed on a head onto his
## arm and trunk (tests/test_arms) and a lead axe's swing nearer a wooden one's (tests/test_heft), a melee of men changed: the owner's to say. Two halves: where a spear is, against what the rule says
## (a spear through a boar's body, a man's trunk, a giant's, one lying beside it, one with its point at the skin), and a man who holds a spear level and keeps facing a creature that comes on at him
## (no thrust, no swing): the spear may be let through a part only when some of it is in that part.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## The spear laid with its point at `tip`, its shaft running back along `-dir` (the weapon's own axis is its y).
func _lay(w: Weapon, tip: Vector3, dir: Vector3) -> void:
	var d := dir.normalized()
	w.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d)), tip - d * w.reach)
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO

func _setup() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false, "immortal": true}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "spear", "off": ""}})
	m.me.drive = func(_e): return {}
	return m

## Where the line from `from` along `dir` first meets the part's flesh (as how far along it), marching in 1 cm steps; INF if it never does within `far` m.
func _skin(p: VoxelPart, from: Vector3, dir: Vector3, far: float) -> float:
	var inv := p.global_transform.affine_inverse()
	var d := dir.normalized()
	var x := 0.0
	while x <= far:
		if p.in_hull(inv * (from + d * x)):
			return x
		x += 0.01
	return INF

func _in_a_part(m: Match, c, label: String, from_side: Vector3, part: VoxelPart, deep: float) -> void:
	var w: Weapon = m.me.f.weapons.R
	var mid: Vector3 = part.global_position
	var he: Vector3 = part.half_ext
	var reach_out := maxf(he.x, maxf(he.y, he.z)) + 0.6
	var from: Vector3 = mid + from_side * reach_out
	var skin := _skin(part, from, -from_side, 2.0 * reach_out)
	t.check(skin < INF, "%s: the line in from its side meets flesh" % label)
	if skin == INF:
		return
	var at_skin: Vector3 = from - from_side * skin
	# its point at the skin, the shaft out in the air behind it: pressed on the creature, not in it
	_lay(w, at_skin, -from_side)
	t.check(not Fighter._blade_in_flesh(w, part), "%s: a spear with its point at the skin, pressed on it, is not in the flesh (it was let through the body from there)" % label)
	# the point a hand and more in
	_lay(w, at_skin - from_side * deep, -from_side)
	t.check(Fighter._blade_in_flesh(w, part), "%s: a spear driven %.0f cm into the flesh is" % [label, deep * 100.0])
	# the same spear a hand clear of the skin, lying along it
	var along: Vector3 = from_side.cross(Vector3.UP).normalized()
	_lay(w, at_skin + from_side * 0.15 + along * 0.5, -along)
	t.check(not Fighter._blade_in_flesh(w, part), "%s: a spear lying along it a hand off the skin is not" % label)

func test_a_spear_driven_into_a_beast_is_in_its_flesh_one_at_its_skin_or_beside_it_is_not() -> void:
	var m := _setup()
	var boar = m.spawn_beast({"beast": "boar", "team": 2, "pos": Vector3(0, 0.1, 6), "yaw": PI})
	boar.erase("bot")
	boar.drive = func(_e): return {}
	var bull = m.spawn_beast({"beast": "bull", "team": 2, "pos": Vector3(4, 0.1, 6), "yaw": PI})
	bull.erase("bot")
	bull.drive = func(_e): return {}
	await _steps(150)
	for e in [["boar", boar.f], ["bull", bull.f]]:
		var c: Beast = e[1]
		var body: VoxelPart = c.torso
		_in_a_part(m, c, "%s's body, from its right" % e[0], body.global_transform.basis.x.normalized(), body, 0.25)
	m.queue_free()
	await get_tree().process_frame

func test_a_spear_driven_into_a_mans_head_is_in_it_and_one_beside_it_is_not() -> void:
	var m := _setup()
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 2, "pos": Vector3(0, 0.1, 6), "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	await _steps(150)
	var head: VoxelPart = e.f.head
	_in_a_part(m, e.f, "a man's head, from his right", head.global_transform.basis.x.normalized(), head, 0.09)
	m.queue_free()
	await get_tree().process_frame

func test_a_spear_driven_into_a_mans_or_a_giants_trunk_is_in_it_and_one_at_his_skin_is_not() -> void:
	var m := _setup()
	var spec = m.enemy_spec({"e": "recruit"}, 0, 1)
	spec.pos = Vector3(0, 0.1, 6)
	spec.yaw = PI
	var man = m.spawn_fighter(spec)
	var gspec = m.enemy_spec({"e": "giant", "boss": true}, 0, 1)
	gspec.pos = Vector3(8, 0.1, 6)
	gspec.yaw = PI
	var giant = m.spawn_fighter(gspec)
	for e in [man, giant]:
		e.erase("bot")
		e.drive = func(_e): return {}
	await _steps(150)
	for e in [["a man's trunk, from his right", man.f, 0.15], ["a giant's trunk, from his right", giant.f, 0.4]]:
		var body: VoxelPart = e[1].torso
		_in_a_part(m, e[1], e[0], body.global_transform.basis.x.normalized(), body, float(e[2]))
	m.queue_free()
	await get_tree().process_frame

## How many points of the spear (every 5 cm from the grip to the point) lie in the part's flesh, a channel's space as well.
func _in_part(w: Weapon, p: VoxelPart) -> int:
	var a := w.grip_world()
	var tip := w.global_position + PD.quat_of(w) * Vector3(0, w.reach, 0)
	var inv := p.global_transform.affine_inverse()
	var n := maxi(2, int((tip - a).length() / 0.05))
	var got := 0
	for i in n + 1:
		if p.in_hull(inv * a.lerp(tip, float(i) / n)):
			got += 1
	return got

## A man holds a spear level at a creature that attacks him and keeps facing it; for `secs` it comes on at the spear. Returns the spear's let-throughs (Fighter.unwedge entries that appeared) that
## were made with none of the spear in the part, and how many there were altogether.
func _charged(species: String, sd: int, secs: float) -> Dictionary:
	seed(sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": species, "respawn": false, "behaviour": "fights", "immortal": true, "weapon": "fists", "difficulty": 0.8}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "spear", "off": ""}})
	var f: Fighter = m.me.f
	var c = m.enemies()[0].f
	var st := {"yaw": 0.0}
	m.me.drive = func(_e):
		var to: Vector3 = c.torso.global_position - f.torso.global_position
		st.yaw += clampf(wrapf(atan2(to.x, to.z) - st.yaw, -PI, PI), -0.01, 0.01)
		return {"main": {"x": 0.0, "y": 0.1}, "look": {"yaw": st.yaw, "pitch": 0.0}}
	var seen := {}
	var empty := 0
	var all := 0
	var touched := 0
	for i in int(secs * 120):
		await get_tree().physics_frame
		var w: Weapon = f.weapons.R
		if w == null:
			continue
		if w.get_colliding_bodies().size() > 0:
			touched += 1
		for u in f.unwedge:
			var key := "%d:%d" % [(u[0] as Object).get_instance_id(), (u[1] as Object).get_instance_id()]
			if seen.has(key) or not (u[1] is VoxelPart):
				continue
			seen[key] = true
			all += 1
			if _in_part(w, u[1] as VoxelPart) < 2:
				empty += 1
	m.queue_free()
	await get_tree().process_frame
	return {"empty": empty, "all": all, "touched": touched}

func test_a_spear_aimed_at_a_creature_that_comes_on_is_let_through_its_body_only_where_it_is_in_it() -> void:
	var runs := [["boar", 1], ["boar", 2], ["boar", 3], ["boar", 4], ["bull", 1], ["bull", 2], ["bear", 1]]
	var empty := 0
	var all := 0
	var touched := 0
	for r in runs:
		var res: Dictionary = await _charged(r[0], int(r[1]), 8.0)
		empty += int(res.empty)
		all += int(res.all)
		touched += int(res.touched)
		print("   ", r[0], " ", r[1], ": the spear touched it for ", res.touched, " steps, let through ", res.all, " parts, ", res.empty, " of them with none of the spear in them")
	t.check(touched > 200, "the creatures came on at the spear and touched it (%d steps in all)" % touched)
	t.check(empty == 0, "the spear was let through a part of a creature with none of it in the part %d times in %d runs (before the fix, most of them: the spear, pressed on the skin, went through the body)" % [empty, runs.size()])
