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

func _wrong_layers(p: VoxelPart) -> int:
	var wrong_layer := 0
	# The sculpt owns the skin and the geometry. Only the material
	# under it changes where the grid specifies bone or an organ.
	for i in p.fx.size():
		var raw: int = p.fine.sub[(p.fx[i] * p.grid.y + p.fy[i]) * p.grid.z + p.fz[i]]
		var drawn: int = p.fine.code[i]
		if raw == drawn and not p.bone[i] and p.organ[i] == Anatomy.NONE:
			continue
		for sub in 8:
			var layer := (raw >> (sub * 2)) & 3
			if layer == 2 and (p.bone[i] or p.organ[i] != Anatomy.NONE):
				layer = 3
			if layer != ((drawn >> (sub * 2)) & 3):
				wrong_layer += 1
	return wrong_layer

func _cut_samples(p: VoxelPart) -> Array:
	var data: PackedInt32Array = p.fine.tissue
	var sides := [{}, {}]
	for i in p.alive.size():
		for j in range(data[i], data[i + 1], 2):
			var packed := data[j + 1]
			var owner := i if packed < 0 else data[j]
			if p.bone[owner] or p.organ[owner] != Anatomy.NONE or p.kinds[owner] == 6:
				var k := ~packed if packed < 0 else packed
				if k >> 24 > 0:
					sides[int(packed < 0)][k] = owner
	return sides

# Check the material the renderer receives, including both sides of a cut.
# A valid organ ID in the damage grid alone cannot catch a generic red filler.
func test_cut_materials_follow_the_gladiators_anatomy() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var prev := Physique.forced
	for build in FineBody.BUILDS:
		Physique.forced = "human"
		var gear := {"armor": ["nose_roman"]} if build == "brute" else {}
		var f := w.fighter(Vector3(w.fighters.size() * 2, 1, 0), 0.0, gear, {"build": build})
		Physique.forced = prev
		var wrong_layer := 0
		var wrong_fill := 0
		var examined := 0
		var seen := {}
		for p: VoxelPart in f.parts:
			if p != f.head:
				wrong_layer += _wrong_layers(p)
			var sides := _cut_samples(p)
			for side in 2:
				var cells: Dictionary = sides[side]
				var buf := PackedFloat32Array()
				Tissue._write(p, cells, buf, side == 1)
				var pos := 0
				for k: int in cells:
					var i: int = cells[k]
					var sub := (k & 1) | ((k >> 7) & 2) | ((k >> 14) & 4)
					var col := Color(buf[pos+12], buf[pos+13], buf[pos+14])
					var expected := FineBody.wound_color(p, i, sub, 3)
					# A tooth can have the same surface colour as a bone.
					var kind := 6 if p.bone[i] else 9
					var wet := FineBody.WET_BONE if p.bone[i] else float(FineBody.WET[3])
					var material_ok := buf[pos+16] == VoxelPart.kind_data(kind).r and is_equal_approx(buf[pos+17], -wet)
					if not material_ok or ((p.bone[i] or p.organ[i] != Anatomy.NONE) and not col.is_equal_approx(expected)):
						wrong_fill += 1
					seen[Vector2i(side, p.organ[i])] = true
					examined += 1
					pos += 20
		t.eq(wrong_layer, 0, build + " retains skin, fat and underlying anatomy")
		t.eq(wrong_fill, 0, build + " extra cells match the tissue they belong to")
		for side in 2:
			for organ in [Anatomy.BRAIN, Anatomy.SKULL, Anatomy.LUNG_L, Anatomy.RIBS]:
				t.check(seen.has(Vector2i(side, organ)), build + " exercised " + Anatomy.organ_name(organ))
		print("MATERIALS ", build, " checked=", examined, " wrong_fill=", wrong_fill, " wrong_layer=", wrong_layer)
	w.queue_free()
