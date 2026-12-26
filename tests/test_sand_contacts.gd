extends Node
## Exercise the draw-only contact path even on CI without a GL display.
var t

func test_compatibility_pool_and_expiry() -> void:
	var fx := Fx.new()
	add_child(fx)
	fx.quality = "high"
	fx._flat_prints = true
	fx.sand_floor = false
	fx.footprint("footL", Vector3.ZERO, 0.0, 1.)
	t.check(fx._print_batches.is_empty(), "no floating prints over stone or water")
	fx.sand_floor = true
	fx.quality = "low"
	fx.footprint("footL", Vector3.ZERO, 0.0, 1.)
	t.check(fx._print_batches.is_empty(), "lowest quality skips footprints")
	fx.quality = "high"
	var total := 0
	for kind in Fx.PRINT_CAP:
		var cap: int = Fx.PRINT_CAP[kind]
		total += cap
		for i in cap + 1:
			fx.footprint(kind, Vector3(i,0,1), 0.0, 1.)
		var mesh: MultiMesh = fx._print_batches[kind].mesh
		t.eq(mesh.visible_instance_count, cap, "reuses the oldest %s" % kind)
		t.eq(fx._print_batches[kind].next, 1, "wrapped once")
	t.eq(total, Fx.MAX_PRINTS, "same overall limit as projected marks")
	fx._fade_flat_prints(Fx.PRINT_LIFE + 1.)
	for pool in fx._print_batches.values():
		t.eq(pool.mesh.visible_instance_count, 0, "batch hidden once prints fade")
	fx.footprint("footR", Vector3.ZERO, 0.0, 1.)
	t.eq(fx._print_batches.footR.mesh.visible_instance_count, 1, "restarts at the first slot")
	fx.clear()
	t.eq(fx._print_batches.footR.mesh.visible_instance_count, 0, "nothing carries into a rematch")
	fx.free()

func test_moving_soles_only_stamp_on_contact() -> void:
	var fx := Fx.new()
	add_child(fx)
	fx.quality = "high"
	fx._flat_prints = true
	var f := Fighter.new()
	add_child(f)
	f.torso = VoxelPart.new()
	f.add_child(f.torso)
	var shin := VoxelPart.new()
	f.add_child(shin)
	f.by_name.shinL = shin
	shin.position = Vector3.UP * (4.0 * Fighter.V)
	t.check(not fx.sand_step(f), "standing still leaves no streak")
	f.torso.linear_velocity = Vector3.FORWARD * 2.
	t.check(fx.sand_step(f) and fx._print_batches.has("footL"), "a moving left foot touched down")
	t.check(not fx.sand_step(f), "holding contact is not another step")
	shin.position += Vector3(0,.20,1.)
	t.check(not fx.sand_step(f), "foot in the air")
	shin.position.y = 4.0 * Fighter.V
	shin.prosthetic = "peg"
	t.check(fx.sand_step(f) and fx._print_batches.has("peg"), "a peg makes a round mark")
	shin.position.z += 1.
	shin.missing = true
	t.check(not fx.sand_step(f), "missing legs leave no print")
	f.free()
	fx.free()
