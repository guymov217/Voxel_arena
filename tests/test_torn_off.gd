extends Node
## A limb with next to nothing left of it comes off (the owner: "the thunder pot never manages to sever a limb: make sure every pot can sever a limb when it destroys the voxels of that part"; and the gorilla
## a hammer beat to a lattice that stayed on). A pot set off at a forearm took four fifths of its voxels and the forearm hung there on the rest; a part with TORN_LEFT of its voxels or fewer left comes
## off whole now, whatever took the rest (Fighter._torn_off): a blow, a blast, fire or acid.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": [], "headless": true, "seed": 5})
	m.me.f.teleport(Vector3(14, 0, 14))
	return m

var _men := 0
func _man(m: Match) -> Fighter:
	_men += 1
	var e = m.spawn_fighter({"kind": "bot", "name": "V%d" % _men, "loadout": {}, "team": 1, "pos": Vector3(-8.0 + float(_men % 6) * 3.0, 0.1, -8.0 + float(_men / 6) * 3.0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

## A thunder pot set off `off` metres from the surface of a man's `part_name`, on the side away from his body: the part afterwards.
func _pot(part_name: String, off: float) -> Dictionary:
	var m := _match()
	var f := _man(m)
	await _steps(40)
	var part: VoxelPart = f.by_name[part_name]
	var n0 := part.alive_count
	var side := part.global_position - f.torso.global_position
	side.y = 0.0
	side = side.normalized() if side.length() > 0.05 else Vector3(1, 0, 0)
	var p := part.global_position + side * (maxf(part.half_ext.x, part.half_ext.z) + off)
	m.throwables.explode("pot_thunder", p, null, side, f, part, 1.0, false)
	await _steps(10)
	var out := {"of": n0, "left": part.alive_count, "off": part.severed, "hangs": part.hanging}
	m.queue_free()
	await _steps(2)
	return out

func test_a_thunder_pot_beside_a_forearm_takes_the_forearm() -> void:
	var r: Dictionary = await _pot("forearmR", 0.05)
	t.check(int(r.left) <= int(0.3 * int(r.of)), "a thunder pot at a hand's breadth leaves little of the forearm (%d of %d voxels)" % [r.left, r.of])
	t.check(r.off and not r.hangs, "and what is left does not hang there: the forearm is off (%s)" % str(r.off))

func test_a_thunder_pot_takes_a_shin_and_a_thigh_as_well_when_it_takes_most_of_them() -> void:
	for n in ["shinR", "thighR", "upperArmR"]:
		var r: Dictionary = await _pot(n, 0.0)
		t.check(r.off or int(r.left) > int(0.3 * int(r.of)), "%s: either off, or more than %.0f%% of it left (%d of %d, off %s)" % [n, 100.0 * 0.3, r.left, r.of, str(r.off)])

func test_a_pot_farther_off_hurts_but_leaves_the_limb() -> void:
	var r: Dictionary = await _pot("forearmR", 0.3)
	t.check(not r.off and int(r.left) > int(0.7 * int(r.of)), "at three hands' breadth the forearm is on him and most of it (%d of %d)" % [r.left, r.of])

func test_a_limb_eaten_to_shreds_by_acid_or_fire_comes_off() -> void:
	var m := _match()
	var f := _man(m)
	await _steps(30)
	var part: VoxelPart = f.by_name["shinL"]
	var n0 := part.alive_count
	# eaten down to a fifth of it, by whatever it was, with no blow to look at it
	var idx := []
	var keep := int(0.2 * n0)
	for i in part.alive.size():
		if part.alive[i] == 1:
			if keep > 0:
				keep -= 1
			else:
				idx.append(i)
	part.remove_voxels(idx, false)
	t.check(not part.severed and part.alive_count < int(0.3 * n0), "the shin is a fifth of itself (%d of %d) and still on" % [part.alive_count, n0])
	f._joints_seen = -1
	f._joints_t = 0.0
	f._check_joints(0.5)
	t.check(part.severed, "and the next look at his joints sees it off")
	m.queue_free()

func test_a_part_with_more_than_a_third_left_stays_and_the_trunk_and_head_are_no_limbs() -> void:
	var m := _match()
	var f := _man(m)
	await _steps(30)
	var part: VoxelPart = f.by_name["forearmL"]
	var n0 := part.alive_count
	var idx := []
	var gone := int(0.6 * n0)
	for i in part.alive.size():
		if part.alive[i] == 1 and gone > 0:
			idx.append(i)
			gone -= 1
	part.remove_voxels(idx, false)
	f._joints_seen = -1
	f._joints_t = 0.0
	f._check_joints(0.5)
	t.check(not part.severed, "a forearm with 40% left is on him still (%d of %d)" % [part.alive_count, n0])
	t.check(not f._torn_off(f.torso) and not f._torn_off(f.head), "the trunk and the head are not limbs to be torn off")
	m.queue_free()

func test_the_rule_can_be_lifted() -> void:
	var m := _match()
	var f := _man(m)
	await _steps(30)
	var part: VoxelPart = f.by_name["forearmL"]
	var idx := []
	var gone := int(0.9 * part.alive_count)
	for i in part.alive.size():
		if part.alive[i] == 1 and gone > 0:
			idx.append(i)
			gone -= 1
	part.remove_voxels(idx, false)
	Fighter.torn_off_on = false
	var off_when_lifted := f._torn_off(part)
	Fighter.torn_off_on = true
	t.check(not off_when_lifted and f._torn_off(part), "a forearm with a tenth left is torn off by the rule and left alone without it")
	m.queue_free()

## A hammer's blows into the same place of a gorilla's hind leg (a crater the size a great head leaves), each on what the last left: the leg is a lattice, and does not hang on.
func test_a_gorillas_leg_beaten_to_a_lattice_comes_off() -> void:
	var m := _match()
	var e = m.spawn_beast({"beast": "gorilla", "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": 0.0})
	var b: Beast = e.f
	await _steps(120)
	var part: VoxelPart = b.by_name["legBL"]
	var n0 := part.alive_count
	var blows := 0
	for k in 8:
		if part.severed:
			break
		part.hp = 1000000.0
		var gt := part.global_transform
		var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
		var lps = part.local_positions()
		var vs: float = part.vf * part.part_scale
		var best := -INF
		var at_l := Vector3(0, 0, part.half_ext.z)
		for i in lps.size():
			if part.alive[i] != 1:
				continue
			var q: Vector3 = lps[i]
			if absf(q.x) <= vs * 1.1 and absf(q.y) <= vs * 1.1 and q.z > best:
				best = q.z
				at_l = q
		b.apply_hit(part, {"impulse": 70.0, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": gt * at_l, "dir": -bz, "weapon": true, "wsz": 4.0})
		blows += 1
		await _steps(3)
	t.check(part.severed, "a hind leg beaten to %d of its %d voxels in %d blows is off" % [part.alive_count, n0, blows])
	t.check(part.severed or part.alive_count > int(0.3 * n0), "never left on, hanging, with under a third of it")
	m.queue_free()
