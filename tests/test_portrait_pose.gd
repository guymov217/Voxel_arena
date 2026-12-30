extends Node
## The editor mannequin and the title champion should stand on the sand
## from their first drawing, keeping their joints and grips as they move.
var t

func _pose(p: VoxelPart) -> Transform3D:
	var xf := p.draw_turn * p.global_transform
	xf.origin += p.draw_shift
	return xf

func test_idle_draws_through_the_rig_without_moving_it() -> void:
	var stage := Match.new()
	add_child(stage)
	for editor in [true, false]:
		var kit := {"main": "" if editor else "gladius", "armor": ["hair_crop", "cape"] if editor else ["helmet", "lorica", "manica"]}
		var man := stage.add_hero(Vector3(1, 0, -3), 0.7, kit, Color.RED, null, editor)
		t.check(man.torso.freeze and not man.torso.collision_layer, "the preview has no physical contacts")
		var body := man.torso.global_transform
		var soles := {}
		var drift := 0.0
		var gaps := 0.0
		var turn := 0.0
		var rise := 0.0
		man.draw_now()
		var start := _pose(man.head)
		for i in 180:
			man._seat_drawing(false, 1.0 / 24.0)
			var head := _pose(man.head)
			turn = maxf(turn, head.basis.z.angle_to(start.basis.z))
			rise = maxf(rise, absf(head.origin.y - start.origin.y))
			for part: VoxelPart in man.parts:
				if part.parent_part:
					var anchor := _pose(part.parent_part) * part.pa
					gaps = maxf(gaps, anchor.distance_to(_pose(part) * part.ca))
				if part.part_name.begins_with("shin"):
					var sole := _pose(part) * (Vector3.DOWN * 4.0 * Fighter.V)
					if i == 0:
						soles[part] = sole
					drift = maxf(drift, maxf(absf(sole.y), sole.distance_to(soles[part])))
			if not editor:
				var w: Weapon = man.weapons.R
				var grip := w.draw_turn * w.global_transform * w.grip_main + w.draw_shift
				gaps = maxf(gaps, grip.distance_to(_pose(man.arm.R.fore) * man.hand_point))
		t.check(turn > 0.15 and rise > 0.003, "the idle breathes and looks aside")
		t.check(gaps < 0.0001, "grips and joints remain attached (%.6f m)" % gaps)
		t.check(drift < 0.0001, "planted soles (%.6f m)" % drift)
		t.check(man.torso.global_transform == body, "the drawing never moves the body")
