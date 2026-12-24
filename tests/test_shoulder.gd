extends Node
## No arm is put out of its shoulder: whatever a man winds up with, and however he is whirled round with it, the upper arm never points back
## behind him further than a shoulder goes (user: with a big heavy weapon, the arm bent round behind the gladiator's back as he wound up).

var t

const GIVE := 0.12   # how far past the stop (Fighter.shoulder_back, a sine) an arm flung at it may be seen for a moment

## A man alone with these in his hands, driven by `drive` (called with the seconds since he stood ready): the furthest past
## the shoulder's stop either upper arm pointed (below nought: short of it), where, and how fast the winding elbow still moved on his body over the last second.
func _worst(lo: Dictionary, seconds: float, drive: Callable) -> Dictionary:
	seed(3)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": lo})
	var f: Fighter = m.me.f
	var now := [-0.5]
	m.me.drive = func(_e): return drive.call(maxf(0.0, now[0]))
	var r := {"back": -1.0, "where": "", "shake": 0.0, "held": true}
	var was := {}
	while now[0] < seconds:
		await get_tree().physics_frame
		now[0] += 1.0 / 120.0
		f.stamina = 100.0
		if f.state != "stand":
			r.held = false
			break
		for sd in ["R", "L"]:
			var up: VoxelPart = f.arm[sd].upper
			var inv: Transform3D = f.torso.global_transform.affine_inverse()
			var u: Vector3 = f.torso.global_transform.basis.orthonormalized().inverse() * (up.global_transform.basis.orthonormalized() * Vector3.DOWN)
			var past := -u.z - Fighter.shoulder_back(u, sd)
			if u.z < 0.0 and f.weapons[sd] != null and past > r.back:
				r.back = past
				r.where = "%s arm at %.2f s" % [sd, now[0]]
			var el: Vector3 = inv * (up.global_transform * f.arm[sd].fore.pa)
			if now[0] > seconds - 1.0 and was.has(sd):
				r[sd] = float(r.get(sd, 0.0)) + el.distance_to(was[sd])
			was[sd] = el
	r.shake = maxf(float(r.get("R", 0.0)), float(r.get("L", 0.0)))
	m.queue_free()
	await get_tree().process_frame
	return r

func test_a_throw_drawn_back_keeps_the_arm_in_its_shoulder() -> void:
	for id in ["warhammer", "zweihander", "executionerAxe", "gladius", "spear"]:
		var r: Dictionary = await _worst({"main": id, "off": "", "armor": []}, 2.5, func(s): return {"main": {"x": 0.2, "y": 0.1}, "off": {"x": -0.35, "y": 0.1}, "charging": minf(1.0, s), "look": {"yaw": 0.0, "pitch": 0.0}})
		t.check(r.held and r.back < GIVE, "%s drawn back to be thrown: the upper arm no further back than a shoulder goes (%.2f past its stop, %s)" % [id, r.back, r.where])
		t.check(r.shake < 0.3, "%s held drawn back: the arm is still (its elbow went %.2f m in the last second)" % [id, r.shake])

func test_a_quick_turn_does_not_whip_the_arm_round_behind_him() -> void:
	for id in ["warhammer", "executionerAxe", "longsword"]:
		var r: Dictionary = await _worst({"main": id, "off": "roundShield", "armor": []}, 2.5, func(s):
			var w: float = s * TAU * 0.6
			return {"main": {"x": 1.8 * signf(sin(w + 1.0)), "y": 0.8}, "off": {"x": -0.35, "y": 0.1}, "power": true, "look": {"yaw": 2.6 * signf(sin(w)), "pitch": 0.0}})
		t.check(r.held and r.back < GIVE, "%s swung as he spins round: the upper arm no further back than a shoulder goes (%.2f past its stop, %s)" % [id, r.back, r.where])

## Whether the forearm lies across behind the trunk, from the hips to the shoulders.
func _across_the_back(f: Fighter, sd: String) -> bool:
	var inv: Transform3D = f.torso.global_transform.affine_inverse()
	var e: Vector3 = f.torso.half_ext
	var el: Vector3 = inv * (f.arm[sd].upper.global_transform * f.arm[sd].fore.pa)
	var ha: Vector3 = inv * f.hand_world(sd)
	for k in 9:
		var l: Vector3 = el.lerp(ha, k / 8.0)
		if l.z < -0.5 * e.z and absf(l.x) < e.x and absf(l.y) < e.y + 0.1 * f.S:
			return true
	return false

## The free arm laid across the small of the back, its hand by the far hip, as it stood in the owner's video.
func _lay_behind(f: Fighter, sd: String) -> void:
	var up: VoxelPart = f.arm[sd].upper
	var fo: VoxelPart = f.arm[sd].fore
	var m := 1.0 if sd == "L" else -1.0
	var el := Vector3(0.08 * m, 0.0, -0.24)
	var ha := Vector3(-0.27 * m, -0.05, -0.2)
	for i in 3:
		var bt: Transform3D = f.torso.global_transform.orthonormalized()
		var y := (up.pa - el).normalized()
		var fy := (el - ha).normalized()
		var z := ((ha - el) - y * (ha - el).dot(y)).normalized()
		var x := y.cross(z)
		var ub := Basis(x, y, z)
		var fb := Basis(x, fy, x.cross(fy))
		up.global_transform = bt * Transform3D(ub, up.pa - ub * up.ca)
		fo.global_transform = bt * Transform3D(fb, el - fb * fo.ca)
		for p in [up, fo]:
			p.linear_velocity = f.torso.linear_velocity
			p.angular_velocity = Vector3.ZERO
		await get_tree().physics_frame

## (User, video 1912: a sword in the right hand, the left arm folded behind the back to the far hip, for seconds on end.)
func test_the_free_hand_never_goes_after_the_haft_behind_the_back() -> void:
	for id in ["zweihander", "longsword"]:
		for left in [false, true]:
			for mark in [Vector2(-1.6, 0.0), Vector2(1.6, 0.3), Vector2(2.0, 0.8), Vector2(2.0, -1.4)]:
				seed(3)
				var m := Match.new()
				add_child(m)
				m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": id, "off": "", "armor": []}})
				var f: Fighter = m.me.f
				var x: float = -mark.x if left else mark.x
				m.me.drive = func(_e): return {"main": {"x": x, "y": mark.y}, "off": {"x": -0.35, "y": 0.1}, "look": {"yaw": 0.0, "pitch": 0.0}}
				for i in 60:
					await get_tree().physics_frame
				if left and f.two_side == "R":
					f.swap_hands()
				for i in 60:
					await get_tree().physics_frame
				if f.two_handed:
					f.toggle_grip()
				f.toggle_grip()
				var free := f.two_off()
				await _lay_behind(f, free)
				var last := 0.0
				for i in 180:
					await get_tree().physics_frame
					if _across_the_back(f, free):
						last = (i + 1) / 120.0
				t.check(f.state == "stand" and last < 0.5, "%s in the %s hand at %s, the other hand meant for the haft: out from behind the back at once (behind it until %.2f s)" % [id, f.two_side, mark, last])
				m.queue_free()
				await get_tree().process_frame
