extends Node
## What a crushing blow is made of (the owner: "should the hit count by where it lands against the centre of mass?"): the mass that meets the touch, not all of the weapon's (Combat.strike_mass), for the
## blunt touches of a held weapon. The same weapon at the same speed lands harder where its weight is; a weapon with its weight at the far end is a trade (a harder blow at its head, a slower swing) and
## no longer only a loss; with `Combat.strike_mass_on` false the blow is as it was, the same wherever it lands.

var t

func _spine(where: String, n: int) -> Dictionary:
	var d: Dictionary = Data.preset("gladius").duplicate(true)
	var cells := []
	for i in d.voxels.size():
		var v = d.voxels[i]
		if v[3] == "steel" and v[4] == "blunt" and int(v[1]) >= 6:
			cells.append(i)
	cells.sort_custom(func(a, b): return d.voxels[a][1] < d.voxels[b][1])
	var pick: Array = cells.slice(0, n) if where == "near" else cells.slice(cells.size() - n, cells.size())
	for i in pick:
		d.voxels[i][3] = "lead"
	d.erase("stats")
	return d

## A man holding `main`, and one who stands still for him to strike: [match, weapon, the other's torso].
func _pair(main) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 1, "decrees": [], "hazards": [], "loadout": {"main": main, "off": ""}})
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(6, 0, 6), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	for i in 20:
		await get_tree().physics_frame
	var f: Fighter = m.me.f
	var w: Weapon = f.weapons[f.two_side] if f.two_handed else f.weapons.R
	return [m, w, e.f.by_name.torso]

## The direction a swing of it would strike in: across its length.
func _across(w: Weapon) -> Vector3:
	var axis: Vector3 = PD.quat_of(w) * Vector3.UP
	var n := axis.cross(Vector3(1, 0, 0))
	if n.length() < 0.2:
		n = axis.cross(Vector3(0, 0, 1))
	return n.normalized()

## The blow Combat makes of `w` (held by a man who stands still) touching `vic` at `p`, the weapon going `speed` across its length: its J.
func _j(m: Match, w: Weapon, vic: VoxelPart, p: Vector3, speed: float) -> float:
	m.combat.cool.clear()
	# (Each touch on a man who is not already moving off from the last, and a man who is not himself moving: the touch is the weapon's alone.)
	vic.linear_velocity = Vector3.ZERO
	vic.angular_velocity = Vector3.ZERO
	m.me.f.torso.linear_velocity = Vector3.ZERO
	m.me.f.torso.angular_velocity = Vector3.ZERO
	var n := _across(w)
	w.linear_velocity = n * speed
	w.angular_velocity = Vector3.ZERO
	# (Combat reads the speeds the last step had, `vel`: the weapon is going `speed` across its length, the man who holds it and the man he strikes are still.)
	var still := [Vector3.ZERO, Vector3.ZERO]
	m.combat.vel[w.get_instance_id()] = [n * speed, Vector3.ZERO]
	m.combat.vel[vic.get_instance_id()] = still
	m.combat.vel[m.me.f.torso.get_instance_id()] = still
	var g := {"att": w, "vic": vic, "J": 0.0, "rank": 0, "type": "blunt", "mat": "steel", "box": {}, "p": p}
	var h: Dictionary = m.combat._blow(g)
	return float(h.get("J", 0.0)) if not h.is_empty() else 0.0

func _at(w: Weapon, along: float) -> Vector3:
	return w.global_transform * w.center_of_mass + (PD.quat_of(w) * Vector3.UP) * along

func test_all_of_the_weight_meets_a_touch_at_the_centre_and_less_the_farther_from_it() -> void:
	var r: Array = await _pair("mace")
	var m = r[0]
	var w: Weapon = r[1]
	var n := _across(w)
	var at_com := Combat.strike_mass(w, w.global_transform * w.center_of_mass, n)
	t.check(absf(at_com - w.mass) < 0.001, "at the centre of mass the whole weapon meets it (%.3f of %.3f kg)" % [at_com, w.mass])
	var last := at_com
	var falling := true
	var shares := []
	for dist in [0.05, 0.1, 0.2, 0.3, 0.4]:
		var ms := Combat.strike_mass(w, _at(w, dist), n)
		falling = falling and ms < last
		last = ms
		shares.append(snappedf(ms / w.mass, 0.01))
	t.check(falling, "and less and less of it farther along its length (%s of the weight at 5, 10, 20, 30, 40 cm)" % str(shares))
	m.queue_free()

func test_the_same_weapon_at_the_same_speed_lands_harder_where_its_weight_is() -> void:
	var r: Array = await _pair("mace")
	var m = r[0]
	var w: Weapon = r[1]
	var vic: VoxelPart = r[2]
	var head := _j(m, w, vic, w.global_transform * w.center_of_mass, 10.0)
	var haft := _j(m, w, vic, _at(w, -0.35), 10.0)
	Combat.strike_mass_on = false
	var head_old := _j(m, w, vic, w.global_transform * w.center_of_mass, 10.0)
	var haft_old := _j(m, w, vic, _at(w, -0.35), 10.0)
	Combat.strike_mass_on = true
	t.check(head > 0.0 and haft > 0.0 and head > 1.3 * haft, "a mace at 10 m/s: %.1f at its head, %.1f at the haft's end" % [head, haft])
	t.check(absf(head_old - haft_old) < 0.01 and head_old > 0.0, "the trial off, it is as it was: the same wherever it lands (%.2f and %.2f)" % [head_old, haft_old])
	m.queue_free()

func _tip_blow(main) -> Array:
	var r: Array = await _pair(main)
	var w: Weapon = r[1]
	var tip := w.global_transform * Vector3(0, float(w.reach) * 0.95, 0)
	var on := _j(r[0], w, r[2], tip, 10.0)
	Combat.strike_mass_on = false
	var off := _j(r[0], w, r[2], tip, 10.0)
	Combat.strike_mass_on = true
	var out := [on, off, float(w.mass), float(w.stats.get("inertia", 0.0))]
	r[0].queue_free()
	await get_tree().process_frame
	return out

func test_a_weapon_with_its_weight_at_the_far_end_hits_harder_there_and_swings_slower() -> void:
	var near: Array = await _tip_blow(_spine("near", 7))
	var far: Array = await _tip_blow(_spine("far", 7))
	t.check(absf(near[2] - far[2]) < 0.01, "the same weight (%.2f and %.2f kg), the lead at the hand's end and at the far end" % [near[2], far[2]])
	t.check(near[0] > 0.0 and far[0] > 1.2 * near[0], "at the tip, at 10 m/s: %.1f for the weight at the far end, %.1f for the weight at the hand" % [far[0], near[0]])
	t.check(far[3] > 1.3 * near[3], "and it is harder to turn (inertia about the hand %.2f against %.2f): the trade the balance is" % [far[3], near[3]])
	t.check(near[1] > 0.0 and absf(near[1] - far[1]) < 0.05 * near[1], "as it was, the weight's place made no difference to the blow at the same speed (%.1f and %.1f)" % [far[1], near[1]])
