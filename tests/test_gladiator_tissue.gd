extends Node
## Exercise the actual live sculpt, all directions of a planar cut, the
## detached face of the same cut, and the final heal. The head has its own
## skin grid and facial variants, covered in test_head_fill.
const Tissue := preload("res://scripts/fighter/cut_tissue.gd")
var t

func test_gladiator_sections_keep_their_flesh_on_the_right_piece() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var prev := Physique.forced
	for build in FineBody.BUILDS:
		Physique.forced = "human"
		var f := w.fighter(Vector3(w.fighters.size() * 2, 1, 0), 0.0, {}, {"build": build})
		Physique.forced = prev
		var sections := 0
		var count := 0
		for p: VoxelPart in f.parts:
			if p == f.head:
				continue
			var label := "%s/%s" % [build, p.part_name]
			if not t.check(p.fine.has("sculpt_tissue"), label + " has baked cut faces"):
				continue
			t.check(not p.fine.has("tissue_mi"), label + " has no extra intact draw")
			var alive := p.alive.duplicate()
			var supported := true
			var faces := 0
			for dim in 3:
				var axis: PackedInt32Array = [p.fx, p.fy, p.fz][dim]
				for side in [true, false]:
					var cut := []
					var missing := {}
					for i in axis.size():
						if (axis[i] * 2 >= p.grid[dim]) == side:
							cut.append(i)
							missing[i] = true
							p.alive[i] = 0
					Tissue.changed(p, cut)
					var surface: Dictionary = p.fine.get("tissue_open", {})
					for key in surface:
						supported = supported and p.alive[surface[key]] == 1
					var piece := Tissue.exposed(p, missing, true)
					for key in piece:
						supported = supported and missing.has(piece[key]) and not surface.has(key)
					faces += surface.size() + piece.size()
					sections += 1
					p.alive = alive.duplicate()
					Tissue.changed(p, cut)
					supported = supported and p.fine.get("tissue_open", {}).is_empty()
			t.check(supported and faces > 0, label + " only exposes supported tissue")
			count += faces
			# Exercise the real damage path independently of the plane masks.
			var data: PackedInt32Array = p.fine.tissue
			var first := -1
			for i in p.alive.size():
				for j in range(data[i], data[i+1], 2):
					if data[j+1] >> 24 >= 2:
						first = i
						break
				if first >= 0:
					break
			if not t.check(first >= 0, label + " contains exposed boundaries"):
				continue
			p.remove_voxels([first], false, false)
			t.check(not p.fine.tissue_open.is_empty(), label + " opens a wound")
			p.restore_voxels([first])
			t.check(p.alive == alive and p.fine.tissue_open.is_empty(), label + " heals cleanly")
		t.eq(sections, 54, build + " tested all nine parts")
		print("GLADIATOR ", build, " sections=", sections, " exposed=", count)
	w.queue_free()
