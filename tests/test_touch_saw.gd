extends Node
## A held blade drawn across a still man's forearm again and again, as a touch, through the game's own contact code (Combat._blow: the weapon's real J, keenness and blade, then Fighter.apply_hit), not a hit
## made up for the test: the owner's first video, "with such weak blows he saws the enemy's arm off". Fourteen touches 0.4 s apart (the cooldown between a weapon and a man is 0.32 s) of a gladius at 6 m/s
## (J 13) took the forearm down to 250 of its 504 voxels and left it hanging; now it stays on him and 90% whole.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## `n` touches of a gladius' blade at `speed` m/s across the middle of a still man's right forearm: what is left of it as {alive, of, hangs, off}.
func _touches(speed: float, n: int, limit: bool) -> Dictionary:
	Fighter.saw_limit_on = limit
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": [], "headless": true, "seed": 3, "loadout": {"main": "gladius", "off": ""}})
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
	var b := part.global_transform.basis.orthonormalized()
	var face := Vector3(0, 0, 1)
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
		var along: Vector3 = b * Vector3(0, 1, 0)
		# the blade's edge (its local right) leads along the travel, its length (local up) across the arm
		var bz := travel.cross(along).normalized()
		w.global_transform = Transform3D(Basis(travel, along, bz), at - along * 0.25)
		w.linear_velocity = travel * speed
		w.angular_velocity = Vector3.ZERO
		part.hp = 1000.0
		m.combat.vel.erase(w.get_instance_id())
		m.combat._blow({"att": w, "vic": part, "J": 0.0, "rank": 2, "type": "edge", "mat": box.get("mat", "iron"), "box": box, "p": at})
		# the blade away again at once (so that nothing but this touch is one)
		w.global_position = me.torso.global_position + Vector3(0, 1.0, 0)
		w.linear_velocity = Vector3.ZERO
		await _steps(48)
		if part.severed:
			break
	var out := {"alive": part.alive_count, "of": n0, "hangs": part.hanging, "off": part.severed, "found": not box.is_empty()}
	m.queue_free()
	await _steps(2)
	Fighter.saw_limit_on = true
	return out

func test_a_gladius_touching_an_arm_again_and_again_at_a_slow_swing_does_not_saw_it() -> void:
	var r: Dictionary = await _touches(6.0, 14, true)
	t.check(r.found, "the gladius has an edge")
	t.check(not r.off and not r.hangs and int(r.alive) >= int(0.85 * int(r.of)), "fourteen touches at 6 m/s: the forearm is on him, whole but a nick (%d of %d voxels, hangs %s, off %s)" % [r.alive, r.of, str(r.hangs), str(r.off)])

func test_without_the_limit_the_same_touches_saw_it_to_a_hanging_strip() -> void:
	var r: Dictionary = await _touches(6.0, 14, false)
	t.check(r.off or r.hangs or int(r.alive) < int(0.7 * int(r.of)), "with the limit lifted the same touches take it down (%d of %d voxels, hangs %s, off %s)" % [r.alive, r.of, str(r.hangs), str(r.off)])

func test_a_slower_touch_takes_a_nick_and_no_more() -> void:
	var r: Dictionary = await _touches(4.0, 14, true)
	t.check(not r.off and not r.hangs and int(r.alive) >= int(0.85 * int(r.of)), "fourteen touches at 4 m/s (J 8): %d of %d voxels" % [r.alive, r.of])
