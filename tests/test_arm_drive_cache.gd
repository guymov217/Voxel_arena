extends Node
## A limb can change between two drives in the same physics tick. Compare the
## control path against the uncached formula, including the native drive inputs.

var t

func _check_drive(f: Fighter, side: String, label: String) -> void:
	var upper: VoxelPart = f.arm[side].upper
	var fore: VoxelPart = f.arm[side].fore
	var expected := pow(minf(upper.function(), fore.function()), 0.6) * f.cord_arms
	var attached := not (upper.severed or fore.severed or upper.hanging or fore.hanging or upper.fractured or fore.fractured)
	var frozen := upper.frozen_until > 0.0 or fore.frozen_until > 0.0
	t.eq(f.arm_func(side), expected, label + " before drive")
	f._arm_f[2] = -1.0
	f._drive_arm(side, {}, true, false, 1.0, 1.0, f.torso.global_position, PD.quat_of(f.torso), Quaternion(Vector3.UP, f.yaw), 1.0 / 120.0)
	t.eq(f.arm_func(side), expected, label + " after drive")
	t.eq((f._drive_l_at if side == "L" else f._drive_r_at) == f.fn_ver, attached and not frozen, label + " cache validity")
	if not attached:
		t.eq(f._arm_f[2], -1.0, label + " cannot swing")
	elif Greedy.arm_drive_ok and Greedy.nc != null:
		t.eq(f._arm_f[2], expected * f.arm_burden(side), label + " muscle force")
		t.eq(f._arm_f[9], f.arm_str(f.weapons[side]), label + " effective strength")
		t.eq(f._arm_f[3], -1.0 if frozen else f._arm_f[2], label + " frost guard")

func test_arm_drive_tracks_damage_and_load_within_one_tick() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "decrees": [], "hazards": [],
			"loadout": {"main": "gladius", "off": "scutum"}})
	for i in 30:
		await get_tree().physics_frame
	var f: Fighter = m.me.f
	var fore: VoxelPart = f.arm.R.fore
	_check_drive(f, "R", "sound")
	fore.hp = 74.0
	_check_drive(f, "R", "injured")
	_check_drive(f, "L", "uninjured shield arm")
	f.cord_arms = 0.56
	f.mods.strength = 0.12
	_check_drive(f, "R", "changed spine and weapon burden")
	fore.alive_count -= 12
	_check_drive(f, "R", "voxels lost")
	fore.frozen_until = VoxelPart.clock() + 10.0
	_check_drive(f, "R", "frozen")
	fore.frozen_until = 0.0
	fore.fracture = 1
	_check_drive(f, "R", "thawed with crack")
	for field in ["fractured", "hanging", "severed"]:
		fore.set(field, true)
		_check_drive(f, "R", field)
		fore.set(field, false)
		_check_drive(f, "R", "recovered from " + field)
	m.queue_free()
