extends Node
## Trace the arguments passed to real arm drives. A sword always drives in
## the yard, while the other hand can rest. Both must resume on the first
## combat step, including the correct elapsed time for collision avoidance.

var t

class TracedFighter extends Fighter:
	var drives := []

	func _arms_still() -> bool:
		return true

	func _arms_unordered(_inp: Dictionary, _live: bool) -> bool:
		return true

	func _drive_arm(side: String, inp: Dictionary, live: bool, power: bool, stam_f: float, blood_f: float, t_pos: Vector3, t_rot: Quaternion, yaw_q: Quaternion, dt: float, keep_dt := -1.0) -> void:
		drives.append([side, dt, keep_dt])
		super._drive_arm(side, inp, live, power, stam_f, blood_f, t_pos, t_rot, yaw_q, dt, keep_dt)

func test_yard_to_combat_preserves_each_hand_elapsed_time() -> void:
	var world := TestWorld.new()
	add_child(world)
	world.ready_arena()
	var f := TracedFighter.new()
	world.add_child(f)
	f.build(Vector3.ZERO, 0.0, {"main": "gladius", "off": "scutum"})
	var lod := Fighter.arm_lod_on
	Fighter.arm_lod_on = true
	f.arm_lod_ok = true
	f._arm_quiet = Fighter.ARM_QUIET_STEPS
	f._arm_turn = f.get_instance_id() & 1
	var yard_dt := 1.0 / 120.0
	var combat_dt := 1.0 / 90.0
	var both := yard_dt + combat_dt
	f.control(yard_dt, {})
	t.eq(f.drives, [["R", yard_dt, -1.0]], "yard sword drives while shield rests")
	f.drives.clear()
	f.arm_lod_ok = false
	f.control(combat_dt, {})
	t.eq(f.drives, [["R", combat_dt, both], ["L", both, both]], "combat consumes the pending times once")
	f.drives.clear()
	f.control(yard_dt, {})
	t.eq(f.drives, [["R", yard_dt, yard_dt], ["L", yard_dt, yard_dt]], "next step has no deferred work")
	Fighter.arm_lod_on = lod

func test_default_marks_are_independent_and_follow_grip() -> void:
	var f := Fighter.new()
	add_child(f)
	var mark := {"x": -0.75, "y": 0.45}
	f.two_side = "L"
	t.eq(f._input_mark({"main": mark}, "L"), mark, "left-hand grip uses main input")
	var missing := f._input_mark({}, "R")
	missing.x = 9.0
	t.eq(f._input_mark({}, "R"), {"x": 0.1, "y": 0.1}, "right-hand default is fresh")
	t.eq(f._input_mark({}, "L"), {"x": -0.35, "y": 0.1}, "left-hand default is independent")
