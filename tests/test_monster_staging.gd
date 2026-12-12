extends Node
## Regression coverage for first-use worker data, direct builds and repeat spawns.
const Art := preload("res://scripts/fighter/model_art.gd")
var t

func _fresh(species: String) -> void:
	# Rebuild both paths independently so they cannot pass by sharing a bad entry.
	var kin := String(Data.beasts[species].get("as", species))
	Beast._listed_beasts.erase("%s|%s" % [species, str(Anatomy.gore() == "reduced")])
	for kind in [species, kin]:
		FineBody._beasts.erase(kind)
		for cache in [FineBody._parsed, FineBody._layouts, Art._details]:
			for key in cache.keys():
				if String(key).begins_with("beast:" + kind + "|"):
					cache.erase(key)

func _actor() -> Beast:
	var b := Beast.new()
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.visible = false
	add_child(b)
	return b

func _colliders(p: VoxelPart) -> Array:
	var boxes := []
	for child in p.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			boxes.append([child.position, child.shape.size, child.disabled])
	return boxes

func _same(a: Beast, b: Beast) -> void:
	t.eq(a.parts.size(), b.parts.size(), a.species + " part count")
	t.check(a.ai == b.ai and a.organ_total == b.organ_total, "same initial AI and organs")
	for p: VoxelPart in a.parts:
		var q: VoxelPart = b.by_name[p.part_name]
		var label := a.species + " " + String(p.part_name)
		t.check(p.global_transform == q.global_transform and p.mass == q.mass and (p.joint == null) == (q.joint == null), label + " pose, mass and joints")
		t.check(p.fit_mask == q.fit_mask and _colliders(p) == _colliders(q), label + " collision volumes")
		for prop in ["fx", "fy", "fz", "cellmap", "alive", "colors", "bone", "kinds", "organ", "ao", "jaw_slot"]:
			t.check(p.get(prop) == q.get(prop), label + " " + prop)
		for prop in ["body", "cells", "own", "par", "code", "shade", "na", "xf", "sub", "smooth", "jaw_corners"]:
			t.check(p.fine.get(prop) == q.fine.get(prop), label + " fine " + prop)

func test_cold_monsters_match_direct_builds_and_keep_wounds_private() -> void:
	var style := Physique.forced
	for pair in [["dragon", "human"], ["nemean", "human"], ["hydra", "strong"]]:
		var species := String(pair[0])
		Physique.forced = pair[1]
		_fresh(species)
		var direct := _actor()
		direct.build_beast(species, Vector3.ZERO, 0.0, {"seed": 11})
		_fresh(species)
		var staged := _actor()
		await staged.build_beast(species, Vector3.ZERO, 0.0, {"staged": true, "seed": 11})
		_same(direct, staged)
		t.check(staged.torso.fine.has("body") == (pair[1] == "human"), "requested drawing is ready")
		staged.torso.remove_voxels([0], false)
		t.check(staged.torso.alive[0] == 0 and direct.torso.alive[0] == 1, "the first wound belongs to one actor")
		var repeat := _actor()
		await repeat.build_beast(species, Vector3.ZERO, 0.0, {"staged": true, "seed": 11})
		_same(direct, repeat)
		direct.free()
		staged.free()
		repeat.free()
	Physique.forced = style

func test_leaving_during_first_sculpt_does_not_publish_a_partial_beast() -> void:
	var style := Physique.forced
	Physique.forced = "human"
	_fresh("elephant")
	var gone := _actor()
	gone.build_beast("elephant", Vector3.ZERO, 0.0, {"staged": true})
	await get_tree().process_frame
	gone.free()
	var retry := _actor()
	await retry.build_beast("elephant", Vector3.ZERO, 0.0, {"staged": true})
	t.check(not is_instance_valid(gone), "the abandoned build stays gone")
	t.check(retry.parts.size() == Data.beasts.elephant.parts.size() and not retry.ai.is_empty(), "a new build completes")
	t.check(retry.torso.fine.has("body") and retry.head.fine.has("body"), "the cache contains complete drawings")
	Physique.forced = style

func test_shutdown_drains_the_job_before_the_next_frame() -> void:
	var gate := Semaphore.new()
	FineBody.run_cpu(get_tree(), gate.wait)
	t.check(not FineBody._jobs.is_empty(), "the worker is waiting for its data")
	t.check(get_tree().root.tree_exiting.is_connected(FineBody._drain_jobs), "shutdown joins outstanding jobs")
	gate.post()
	FineBody._drain_jobs()
	t.check(FineBody._jobs.is_empty(), "shutdown needs no process_frame callback")
	await get_tree().process_frame
	t.check(FineBody._jobs.is_empty(), "the normal callback skips the joined task")
