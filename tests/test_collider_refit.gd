extends Node
## Cuts can retain their collision boxes only while the same cells block a blow.
## The comparison calls the original full fit unconditionally after each edit.

var t

class CountedPart extends VoxelPart:
	var fits := 0
	func fit_collider() -> void:
		fits += 1
		super.fit_collider()

# Two full cells separated by a cell of air, for the one-cell margin and the
# last-voxel fallback. The first eight voxels belong to the left cell.
func _part() -> CountedPart:
	var vox := []
	for cell in [0, 2]:
		for x in 2:
			for y in 2:
				for z in 2:
					vox.append([cell * 2 + x, y, z, Color.WHITE, false, 0])
	var p := CountedPart.new()
	add_child(p)
	p.setup(null, {"name":"sample", "dims":[3, 1, 1], "grid":[6, 2, 2]}, vox, 1.0, 2.0)
	return p

func _shape(p: VoxelPart) -> Array:
	var state := [p.split, p.main_shape.disabled, p.center_of_mass, p.inertia]
	for cs: CollisionShape3D in p.boxes:
		state.append([cs.position, (cs.shape as BoxShape3D).size, cs.disabled])
	return state

func _compare(p: VoxelPart, label: String) -> void:
	var got := _shape(p)
	p.fit_collider()
	t.eq(got, _shape(p), label)

func test_small_chips_keep_the_boxes_until_the_quarter_threshold() -> void:
	var p := _part()
	p.tight = true
	p.fit_collider()
	p.sleeping = true
	var bits := p.remove_voxels([0, 0, -1, 16], false, false)
	t.eq(bits.size(), 1, "duplicate and invalid chips never count")
	t.check(not p.sleeping and not p.alive[0] and p.alive_count == 15, "the cut remains visible and wakes its body")
	for i in range(1, 6):
		p.remove_voxels([i], false, false)
	t.eq(p.fits, 1, "the six chips leave a quarter and skip the merge")
	var full := _shape(p)
	p.remove_voxels([6], false, false)
	t.eq(p.fits, 2, "the seventh chip takes the cell below a quarter")
	t.check(_shape(p) != full, "a blade can enter the hole")
	p.remove_voxels(range(8, 15), false, false)
	_compare(p, "one voxel in each cell still gives a collision volume")
	p.remove_voxels([7], false, false)
	_compare(p, "losing the last voxel in the left cell changes the fallback")
	p.remove_voxels([15], false, false)
	t.check(p.boxes.is_empty(), "an empty part has no blocking boxes")
	p.restore_voxels(range(16))
	t.eq(_shape(p), full, "restoring the part also restores its shape")

func test_refit_keeps_the_mask_slabs_and_mass_in_sync() -> void:
	var p := _part()
	p.fit_collider()
	p.tight = true
	p.remove_voxels([0], false, false)
	_compare(p, "a change to the fitting mode invalidates the boxes")
	var mask := PackedByteArray([1, 0, 1])
	p.fit_to([], mask)
	mask[0] = 0
	p.remove_voxels([1], false, false)
	_compare(p, "a changed mask is honoured even after a shallow cut")
	var slabs := [AABB(-p.half_ext, p.half_ext * 2.0)]
	p.fit_to(slabs)
	slabs[0] = AABB(-p.half_ext, p.half_ext)
	p.remove_voxels([2], false, false)
	_compare(p, "a changed slab is honoured even after a shallow cut")
	p.severed = true
	p.mass *= 0.6
	p.remove_voxels([3], false, false)
	_compare(p, "a severed part's mass properties are recomputed")

func test_repeated_cuts_and_repairs_match_full_fits() -> void:
	var native := Greedy.use_native
	for use_core in [false, true]:
		Greedy.use_native = use_core
		var rng := RandomNumberGenerator.new()
		rng.seed = 521
		for tight in [false, true]:
			var p := _part()
			p.tight = tight
			for k in 100:
				if k % 11 == 0:
					var slabs := [AABB(-p.half_ext, p.half_ext * 1.5)] if k % 22 == 0 else []
					p.fit_to(slabs, PackedByteArray([1, k % 2, 1]))
				var ids := [rng.randi_range(0, 15), rng.randi_range(0, 15)]
				if k % 3 == 0:
					p.restore_voxels(ids)
				else:
					p.remove_voxels(ids, false, false)
				_compare(p, "same boxes in order after edit %d, tight %s, native %s" % [k, tight, use_core])
	Greedy.use_native = native
