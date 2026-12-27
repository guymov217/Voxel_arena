extends Node
## Compare three perpendicular section planes and their complements. Simulate
## normal cuts and repair using the same fine update path as combat.
var t
const Tissue := preload("res://scripts/fighter/cut_tissue.gd")

func _audit(f: Fighter, model: String) -> void:
	var total := 0
	var count := 0
	var sections := 0
	var visible := 0
	var before := Match.pack_parts(f.parts)
	for p: VoxelPart in f.parts:
		total += 1
		var key := model
		if model == "nemean" and not p.fine.get("d", {}).has("art_variant"):
			key = "lion"
		if not Tissue._library.get(key, {}).has(p.part_name):
			continue
		var label := "%s/%s" % [model, p.part_name]
		t.check(p.fine.has("tissue"), label + " uses its baked tissue")
		if not p.fine.has("tissue"):
			continue
		count += 1
		var data: PackedInt32Array = p.fine.tissue
		var n := p.alive.size()
		var ok := data.size() == data[n] and data[0] == n + 1
		var first := -1
		for i in n:
			ok = ok and data[i] <= data[i+1] and (data[i+1]-data[i]) % 2 == 0
			for j in range(data[i], data[i+1], 2):
				var target := data[j]
				ok = ok and target >= 0 and target < n and target != i
				if data[j+1] >= (2 << 24) and first < 0:
					first = i
		t.check(ok, label + " tissue references valid damage indices")
		if first < 0:
			continue
		var alive := p.alive.duplicate()
		for axis in [p.fx, p.fy, p.fz]:
			var cut := []
			var mid := (int(Array(axis).max()) + int(Array(axis).min())) / 2
			for i in n:
				if axis[i] > mid:
					cut.append(i)
					p.alive[i] = 0
			Tissue.changed(p, cut)
			var open: Dictionary = p.fine.get("tissue_open", {})
			var intact := true
			for k in open:
				intact = intact and p.alive[open[k]] == 1
			t.check(intact, label + " removed cells never remain in midair")
			visible += open.size()
			sections += 1
			p.alive = alive.duplicate()
			Tissue.changed(p, cut)
			t.check(p.fine.get("tissue_open", {}).is_empty(), label + " healed cut")
		# A single genuine voxel removal must expose new material, and
		# removing the owner as well must retire it. Exercise the reverse
		# links used for detached pieces and then put the voxels back.
		p.remove_voxels([first], false, false)
		var cells: Dictionary = p.fine.tissue_open
		t.check(not cells.is_empty(), label + " first removal opens tissue")
		var k0 := -1
		for k: int in cells:
			if k >> 24 >= 2:
				k0 = k
				break
		if k0 < 0:
			t.check(false, label + " missing exposed tissue")
			p.restore_voxels([first])
			continue
		var target: int = cells[k0]
		t.check(Tissue.exposed(p, {target:true}, true).has(k0), label + " material stays on its detached piece")
		p.remove_voxels([target], false, false)
		t.check(not p.fine.tissue_open.has(k0), label + " deeper cuts remove tissue")
		p.restore_voxels([target, first])
		t.check(p.alive == alive and p.fine.tissue_open.is_empty(), label + " restores correctly")
	t.check(before == Match.pack_parts(f.parts), "unchanged poses " + model)
	t.check(count > 0 and visible > 0, "sections expose tissue in " + model)
	print("TISSUE ",model," parts=",total," patched=",count," cuts=",sections," visible=",visible)

func test_all_sculpts() -> void:
	var was := Physique.forced
	Physique.forced = "human"
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none"}, "headless":true, "seed":9, "decrees":[], "hazards":[]})
	for model in Data.beasts:
		var e = m.spawn_beast({"beast": model,"team":2,"pos":Vector3(0,.1,8),"yaw":PI})
		_audit(e.f, model)
		m._remove_entity(e)
		await get_tree().process_frame
	for id in ["cyclops","giant","minotaur","troll","titan","medusa","talos"]:
		var e = m.spawn_fighter(m.enemy_spec({"e":id,"boss":true}, 0, 1))
		_audit(e.f, "polyphemus" if id == "giant" else id)
		m._remove_entity(e)
		await get_tree().process_frame
	Physique.forced = was
	m.queue_free()
