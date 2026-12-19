extends Node
## The walking calculation feeds the next physics step and the next foot plant.
## Compare the actual impulse, both slips and the player's accumulated centering
## from identical inputs, without advancing the simulation between calls.

var t

func test_control_dispatch_matches_loaded_library() -> void:
	var core := Greedy.core()
	if core == null or not core.has_method("drive_api"):
		t.check(not Greedy.control_ok and not Greedy.arm_input_ok, "no incompatible native calls")
		return
	var api := int(core.drive_api())
	print("VoxelCore drive API ", api, " direct arm input=", Greedy.arm_input_ok, " ground impulse=", Greedy.control_ok)
	if api == 6:
		t.check(Greedy.control_ok and Greedy.arm_input_ok and Greedy.arm_drive_ok, "new native paths are active")
	elif api == 5:
		t.check(Greedy.arm_drive_ok and not Greedy.arm_input_ok and not Greedy.control_ok, "old native arms and scripted walking")
	else:
		t.check(not Greedy.control_ok and not Greedy.arm_input_ok, "unrecognized control API uses the fallback")

func test_ground_impulse_matches_script() -> void:
	if Greedy.core() == null or not Greedy.control_ok:
		t.check(true, "no native ground_impulse built, using the script")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 103
	var f := Fighter.new()
	add_child(f)
	for side in ["L", "R"]:
		var shin := VoxelPart.new()
		f.add_child(shin)
		f.by_name["shin" + side] = shin
		f._legs[side] = [null, shin]

	var failures := 0
	var learned := 0
	var decayed := 0
	for i in 1536:
		var yaw := Quaternion(Vector3.UP, rng.randf_range(-PI, PI))
		var center := Vector3(rng.randf_range(-6, 6), 1.2, rng.randf_range(-6, 6))
		var local := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).limit_length(1.0)
		var calm := i % 7 == 0
		var held := i % 11 == 0
		var rising := i % 17 == 0
		if rising or i % 5 == 0:
			local = Vector3.ZERO
		var travel := yaw * local
		var velocity := Vector3.ZERO if calm else Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
		f.v_smooth = travel * 6.0 if calm else velocity
		f.S = 2.4 if i % 4 == 0 else 1.0
		f.player = calm or i % 2 == 0
		f.mods.accel = rng.randf_range(0.4, 1.4)
		f.map_ground_brake = 0.3 if i % 3 == 0 else 1.0
		f.kick_timer = Fighter.KICK_TIME if i % 3 == 1 else 0.0
		f.kick_side = "R" if i % 2 == 0 else "L"
		f.kick_wind = i % 5
		f.kick_push = 0.7
		f.stomp_at = center if i % 13 == 0 else null
		f.punt_at = center if i % 29 == 0 else null
		f.stagger = 0.2 if i % 19 == 0 else 0.0
		f.shove_t = 0.2 if i % 31 == 0 else 0.0
		f.grabbed_by = self if i % 37 == 0 else null
		f.hop_phase = 0.0 if i % 4 == 0 else 0.3
		var feet := {}
		var one_leg := false
		for side in ["L", "R"]:
			var shin: VoxelPart = f.by_name["shin" + side]
			shin.severed = not calm and rng.randf() < 0.15
			one_leg = one_leg or shin.severed
			var p := center + yaw * Vector3(0.17 if side == "L" else -0.17, -1.0, rng.randf_range(-0.3, 0.3))
			if held:
				p -= travel.normalized() * rng.randf_range(0.45, 1.0)
			shin.global_transform = Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-1, 1)), p)
			var delta := 0.04 if calm else rng.randf_range(-0.6, 0.6)
			var anchor := p + yaw * Vector3(delta, -0.22, rng.randf_range(-0.1, 0.1))
			feet[side] = {"anchor": anchor, "slip": -1.0, "swing": not calm and rng.randf() < 0.4}
			if not calm and rng.randf() < 0.15:
				feet[side] = null
		var dt := 1.0 / (60.0 if i % 3 == 1 else 120.0)
		var initial := rng.randf_range(-0.15, 0.15)
		var speed := rng.randf_range(0.0, 5.0)
		var hop := rng.randf()
		var heavy := rng.randf_range(0.5, 1.0)
		var mass := rng.randf_range(50, 320)
		var moving := local.length_squared() > 0.05
		f.feet = feet.duplicate(true)
		f.center_i = initial
		Greedy.use_native = false
		var expected := f._ground_impulse(center, yaw, local, travel, velocity, speed, rising, moving, 0.85, heavy, one_leg, hop, mass, dt)
		var expected_i := f.center_i
		var expected_feet := f.feet
		if expected_i != initial:
			if expected_i == initial * exp(-3.0 * dt):
				decayed += 1
			else:
				learned += 1
		Greedy.use_native = true
		f.feet = feet
		f.center_i = initial
		var actual := f._ground_impulse(center, yaw, local, travel, velocity, speed, rising, moving, 0.85, heavy, one_leg, hop, mass, dt)
		if actual != expected or f.center_i != expected_i or f.feet != expected_feet:
			if failures < 3:
				print("ground impulse sample ", i, " expected ", expected, " got ", actual, " center equal ", f.center_i == expected_i, " feet equal ", f.feet == expected_feet)
			failures += 1
	t.eq(failures, 0, "exact movement, centering and slip across 1536 samples")
	t.check(learned > 0 and decayed > 0, "both branches of player centering were exercised")
	f.free()
