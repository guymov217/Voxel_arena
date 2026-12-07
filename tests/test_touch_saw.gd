extends Node
## A held blade drawn across a still man's forearm again and again, as a touch, through the game's own contact code (Combat._blow: the weapon's real J, keenness and blade, then Fighter.apply_hit), not a hit
## made up for the test: the owner's first video, "with such weak blows he saws the enemy's arm off". The blade lies across the arm, as a chop makes it, and touches it with the middle of its keen run.
## A gladius at 4 m/s (J 8) left the forearm hanging in six touches: the slot a weak blow may leave is a share of the limb's thickness now (Fighter.SAW_THICK), and not so many blade-widths as a forearm
## is thick. And the greatsword's (the owner: "when I tap gently with the greatsword his hand can be cut off within three hits", and "the fix must hold for every weapon"): the same slow stroke of the hand
## gave it 4 to 7 times a gladius' J (its far end twice as fast on the longer lever, its weight on top); a held edge's blow is held to what the hand that draws it puts in (Combat.EDGE_HAND_J,
## EDGE_HAND_V), the same for every weapon.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## `n` touches of a `weapon`'s blade at `speed` m/s across the middle of a still man's right forearm: what is left of it as {alive, of, hangs, off}.
func _touches(speed: float, n: int, limit: bool, weapon := "gladius", cap := true) -> Dictionary:
	seed(1)
	Fighter.saw_limit_on = limit
	Combat.hand_cap_on = cap
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": [], "headless": true, "seed": 3, "loadout": {"main": weapon, "off": ""}})
	var me: Fighter = m.me.f
	me.teleport(Vector3(14, 0.02, 14))
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(-6.0, 0.1, -6.0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	var v: Fighter = e.f
	await _steps(30)
	var w: Weapon = me.weapons.R
	var part: VoxelPart = v.by_name["forearmR"]
	var n0 := part.alive_count
	var box := {}
	for oid in w.get_shape_owners():
		var node = w.shape_owner_get_owner(oid)
		if node and node.has_meta("box") and (node.get_meta("box") as Dictionary).get("type", "") == "edge":
			box = node.get_meta("box")
			break
	# the middle of the blade's keen run (local): the touch is made with that part of it
	var cen := Vector3.ZERO
	var ne := 0
	for vx in w.vox:
		if vx[4] == "edge":
			cen += Vector3(float(vx[0]), float(vx[1]), float(vx[2])) * w.vs
			ne += 1
	if ne > 0:
		cen /= float(ne)
	var b := part.global_transform.basis.orthonormalized()
	var face := Vector3(0, 0, 1)
	var first_j := 0.0
	for k in n:
		var best := -INF
		var at_l := face * part.half_ext
		var lps := part.local_positions()
		var vs: float = part.vf * part.part_scale
		for i in lps.size():
			if part.alive[i] != 1:
				continue
			var q: Vector3 = lps[i]
			if absf(q.x) < vs * 0.6 and absf(q.y) < part.half_ext.y * 0.2 and q.z > best:
				best = q.z
				at_l = q
		var at: Vector3 = part.global_transform * at_l
		var travel: Vector3 = b * -face
		# the blade's edge (its local right) leads along the travel, its length (local up) across the arm (the arm hangs: across is level, and across the travel)
		var along: Vector3 = Vector3.UP.cross(travel).normalized()
		var bz := travel.cross(along).normalized()
		var wb := Basis(travel, along, bz)
		w.global_transform = Transform3D(wb, at - wb * cen)
		w.linear_velocity = travel * speed
		w.angular_velocity = Vector3.ZERO
		part.hp = 1000.0
		m.combat.vel.erase(w.get_instance_id())
		var r: Dictionary = m.combat._blow({"att": w, "vic": part, "J": 0.0, "rank": 2, "type": "edge", "mat": box.get("mat", "iron"), "box": box, "p": at})
		if k == 0:
			first_j = float(r.get("J", 0.0))
		# the blade away again at once (so that nothing but this touch is one)
		w.global_position = me.torso.global_position + Vector3(0, 1.0, 0)
		w.linear_velocity = Vector3.ZERO
		await _steps(48)
		if part.severed:
			break
	var out := {"alive": part.alive_count, "of": n0, "hangs": part.hanging, "off": part.severed, "found": not box.is_empty(), "J": first_j, "m_eff": 0.3 + 1.15 * pow(maxf(0.05, w.mass), 0.6)}
	m.queue_free()
	await _steps(2)
	Fighter.saw_limit_on = true
	Combat.hand_cap_on = true
	return out

func test_a_gladius_touching_an_arm_again_and_again_at_a_slow_swing_does_not_saw_it() -> void:
	for speed in [4.0, 6.0]:
		var r: Dictionary = await _touches(speed, 14, true)
		t.check(r.found, "the gladius has an edge")
		t.check(not r.off and not r.hangs and int(r.alive) >= int(0.8 * int(r.of)), "fourteen touches at %.0f m/s: the forearm is on him, whole but a gash (%d of %d voxels, hangs %s, off %s)" % [speed, r.alive, r.of, str(r.hangs), str(r.off)])

func test_without_the_limit_the_same_touches_saw_it_to_a_hanging_strip() -> void:
	var r: Dictionary = await _touches(6.0, 14, false)
	t.check(r.off or r.hangs or int(r.alive) < int(0.7 * int(r.of)), "with the limit lifted the same touches take it down (%d of %d voxels, hangs %s, off %s)" % [r.alive, r.of, str(r.hangs), str(r.off)])

## (The owner's three taps, and twice that, at the hand's speeds of a knock, a firm one and the touch's last: the weapon's weight makes no more of a touch than a gladius' is made. Nine touches in one place do leave
## a flap of the forearm hanging by what is left, as nine strokes of a saw would.)
func test_a_greatsword_tapped_gently_does_not_take_a_forearm_off() -> void:
	for tap in [[3.0, 6], [4.0, 6], [4.4, 4]]:
		var speed: float = tap[0]
		var n: int = tap[1]
		var r: Dictionary = await _touches(speed, n, true, "zweihander")
		t.check(r.found and not r.off and not r.hangs and int(r.alive) >= int(0.75 * int(r.of)), "greatsword, %d touches at %.1f m/s: the forearm is on him and whole but for a gash (%d of %d voxels, hangs %s, off %s)" % [n, speed, r.alive, r.of, str(r.hangs), str(r.off)])

func test_without_the_hand_s_limit_the_greatsword_s_taps_take_it_down() -> void:
	var r: Dictionary = await _touches(5.0, 14, true, "zweihander", false)
	t.check(r.off or r.hangs or int(r.alive) < int(0.7 * int(r.of)), "with the hand's limit lifted fourteen touches at 5 m/s take the forearm down (%d of %d voxels, hangs %s, off %s)" % [r.alive, r.of, str(r.hangs), str(r.off)])

func test_a_real_swing_of_the_greatsword_still_takes_the_forearm() -> void:
	var r: Dictionary = await _touches(14.0, 6, true, "zweihander")
	t.check(r.off or r.hangs or int(r.alive) < int(0.5 * int(r.of)), "six blows at 14 m/s take it off or down to a strip (%d of %d voxels, hangs %s, off %s)" % [r.alive, r.of, str(r.hangs), str(r.off)])

## The same rule for every weapon: the first touch of each at the hand's speed 3, 5 and 14 m/s: never more than EDGE_HAND_J * (hand / EDGE_HAND_V)^2, and the heavy and the long ones not far over a gladius' at the
## same hand (they were four to seven times); a full swing is not held (the cap is over the J of the most a weapon lands).
func test_every_edge_is_held_to_what_the_hand_puts_into_it() -> void:
	var table := {}
	for weapon in ["gladius", "longsword", "axe", "falx", "executionerAxe", "zweihander"]:
		var row := []
		for speed in [3.0, 5.0, 14.0]:
			var r: Dictionary = await _touches(speed, 1, true, weapon)
			var cap: float = Combat.EDGE_HAND_J * pow(speed / Combat.EDGE_HAND_V, 2.0) * float(r.m_eff) / Combat.EDGE_HAND_M
			row.append(float(r.J))
			# (what the cap holds is the blow before the trainer's, the strength's and the two hands' share of it: a fifth more behind a haft held in both, Combat.TWO_HAND_BLOW)
			t.check(float(r.J) <= cap * Combat.TWO_HAND_BLOW + 0.01, "%s at %.0f m/s: J %.1f, not over the hand's %.1f (and the two hands' fifth)" % [weapon, speed, float(r.J), cap])
		table[weapon] = row
	var gl: Array = table["gladius"]
	for weapon in ["longsword", "falx", "executionerAxe", "zweihander"]:
		var row: Array = table[weapon]
		t.check(float(row[1]) <= 3.0 * maxf(float(gl[1]), 6.0), "%s at 5 m/s of the hand lands %.1f, a gladius %.1f: not many times over it" % [weapon, float(row[1]), float(gl[1])])
		t.check(float(row[2]) >= 30.0, "%s at 14 m/s of the hand is not held: J %.1f" % [weapon, float(row[2])])
	print("   J at 3, 5, 14 m/s of the hand: ", str(table))
