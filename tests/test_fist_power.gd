extends Node
## A fist's blow is felt (it knocks, rocks, stuns and bleeds) but it does not dig: the crater a jab leaves in the flesh is the size of the fist, a few voxels, where it took 25 voxels out of a man a punch and
## 59 out of his trunk at the most (the owner: "the fists are far too strong, they take pieces off an opponent really easily"). Measured over six bare-handed bouts at a man who stood and took it: 25.8 voxels a
## punch before, 1.2 now, and he was dead in 14 to 44 punches, as he was in 17 to 27. A giant's fist is as big as he is and digs as it did; a weapon's blow is as it was, and so is a kick's (the owner spoke of the fists, and the kicks have their own tests).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _victim() -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true, "seed": 5})
	m.me.f.teleport(Vector3(0, 0, -8))
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	return [m, e.f]

## One blow on the front of `p`: {voxels it took out, the harm it did}.
func _blow(v: Fighter, p: VoxelPart, h: Dictionary) -> Dictionary:
	p.hp = 1000.0
	var gt := p.global_transform
	var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
	var hit := {"type": "blunt", "heavy": 0.0, "point": gt * Vector3(0, 0, p.half_ext.z), "dir": -bz, "wsz": 1.0}
	hit.merge(h, true)
	var res: Dictionary = v.apply_hit(p, hit)
	var n := 0
	for rm in res.get("removed", []):
		if rm is Dictionary and rm.get("indices") != null:
			n += (rm.indices as Array).size()
	return {"voxels": n, "dmg": float(res.get("dmg", 0.0))}

func test_a_jab_leaves_the_mark_of_a_fist_and_not_a_hole() -> void:
	var r := _victim()
	var m: Match = r[0]
	var v: Fighter = r[1]
	await _steps(30)
	var worst := 0
	var harm := 0.0
	for k in 6:
		var b := _blow(v, v.torso, {"impulse": 30.0, "hardness": 0.3, "unarmed": true, "punch": true})
		worst = maxi(worst, int(b.voxels))
		harm += float(b.dmg)
		await _steps(2)
	t.check(worst <= 10, "six jabs at the full of a fist's strength take out %d voxels at the most from a trunk in one" % worst)
	t.check(harm / 6.0 > 15.0, "and each still does its harm (%.0f a jab): it is felt" % (harm / 6.0))
	Fighter.fist_crater_on = false
	var before := 0
	for k in 3:
		before = maxi(before, int(_blow(v, v.by_name["thighL"], {"impulse": 30.0, "hardness": 0.3, "unarmed": true, "punch": true}).voxels))
		await _steps(2)
	Fighter.fist_crater_on = true
	t.check(before >= 20, "(the same jab dug %d from a thigh before the crater was held to a fist's)" % before)
	m.queue_free()
	await _steps(4)

func test_every_part_takes_a_fist_as_a_bruise() -> void:
	var tot := 0
	var n := 0
	var worst := ""
	for pn in ["head", "upperArmR", "forearmR", "upperArmL", "thighR", "thighL", "torso"]:
		var r := _victim()   # (a man of his own for each part: four blows at his head would floor him, and the rest would be at a man on the sand)
		var m: Match = r[0]
		var v: Fighter = r[1]
		await _steps(30)
		var p: VoxelPart = v.by_name[pn]
		var row := []
		for k in 3:
			var b := _blow(v, p, {"impulse": 26.0, "hardness": 0.3, "unarmed": true, "punch": true})
			tot += int(b.voxels)
			row.append(int(b.voxels))
			n += 1
			await _steps(2)
		if int(row.max()) > 16:
			worst += " %s %s" % [pn, str(row)]
		m.queue_free()
		await _steps(4)
	t.check(worst == "" and float(tot) / float(n) <= 4.0, "21 punches at the head, the arms, the thighs and the trunk take %.1f voxels a punch, none of them over 16 (%s)" % [float(tot) / float(n), worst])

func test_a_giants_fist_and_a_weapons_blow_are_as_they_were() -> void:
	var pairs := []
	for on in [true, false]:
		var row := {}
		for kind in ["giant", "mace"]:
			seed(11)
			var r := _victim()
			var m: Match = r[0]
			var v: Fighter = r[1]
			await _steps(30)
			Fighter.fist_crater_on = on
			var h := {"impulse": 30.0, "hardness": 0.3, "unarmed": true, "punch": true, "wsz": 1.4} if kind == "giant" else {"impulse": 30.0, "hardness": 0.85, "weapon": true, "mass": 2.5, "wsz": 1.0}
			row[kind] = int(_blow(v, v.torso, h).voxels)
			Fighter.fist_crater_on = true
			m.queue_free()
			await _steps(4)
		pairs.append(row)
	t.check(int(pairs[0].giant) == int(pairs[1].giant) and int(pairs[0].giant) > 0, "a giant's fist takes the same with the rule on and off (%d, %d)" % [pairs[0].giant, pairs[1].giant])
	t.check(int(pairs[0].mace) == int(pairs[1].mace), "and so does a mace's blow (%d, %d)" % [pairs[0].mace, pairs[1].mace])

func test_a_kick_digs_as_it_did() -> void:
	var r := _victim()
	var m: Match = r[0]
	var v: Fighter = r[1]
	await _steps(30)
	var most := 0
	for k in 3:
		most = maxi(most, int(_blow(v, v.by_name["thighL"], {"impulse": 30.0, "hardness": 0.3, "unarmed": true}).voxels))   # (a foot: unarmed, and no punch)
		await _steps(2)
	t.check(most >= 20, "a kick of the fist's own strength still takes %d voxels from a thigh: only a punch is held to a fist's crater" % most)
	m.queue_free()
	await _steps(4)
