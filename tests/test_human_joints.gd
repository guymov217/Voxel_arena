extends Node
## Is a whole limb see-through at the joint? Probe only the fine drawing
## there. Neither its collision boxes nor deeper cells may hide a slit.
## Poses put a little slack in the physical joints as a blow might. Draw
## seating should take it up before the shader bends the skin.
var t

const R := 4
const STEP := 0.004
const WIDTH := R * 2 + 1
const FACES := [[0, 1, 3, 2], [4, 5, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5], [0, 1, 5, 4], [2, 3, 7, 6]]

func _draw(p: VoxelPart) -> Transform3D:
	var x := p.draw_turn * p.global_transform
	x.origin += p.draw_shift
	return x

# Positions as in voxel_body.gdshader, before bend_at. The actual layout
# has already uploaded and discarded its CPU corner data, so regenerate it.
func _skin(p: VoxelPart, joint: Vector3, cd: PackedFloat32Array) -> PackedVector3Array:
	var skin := PackedVector3Array()
	var xf: Array = p.fine.xf
	var ids: PackedInt32Array = p.fine.par
	var size: float = p.fine.fsz
	for i in ids.size():
		if ids[i] < 0 or not p.alive[ids[i]]:
			continue
		var o: Vector3 = (xf[i] as Transform3D).origin - joint
		if o.length_squared() > 0.17 * 0.17:
			continue
		for c in 8:
			var v := (Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1) - Vector3.ONE * 0.5) * 1.04
			if not cd.is_empty() and p.fine.na[i] > 1.5:
				var j := 32 * i + 4 * c
				v += Vector3(cd[j], cd[j + 1], cd[j + 2]) * FineBody.FineSmooth.geo
			skin.append(o + v * size)
	return skin

# Project each fine box, including its bent corners, along both X and Z
# of the joint's half rotation. For each ray remember the two sides of
# the joint that have skin. A ray through a slit will miss both.
func _probe(v: PackedVector3Array, axis: int, mask: PackedByteArray) -> void:
	var x := 2 - axis
	var lo := v[0]
	var hi := v[0]
	for i in range(1, 8):
		lo = lo.min(v[i])
		hi = hi.max(v[i])
	var side := (1 if hi[axis] >= 0 else 0) | (2 if lo[axis] <= 0 else 0)
	for y in range(maxi(-R, ceili(lo.y / STEP)), mini(R, floori(hi.y / STEP)) + 1):
		for u in range(maxi(-R, ceili(lo[x] / STEP)), mini(R, floori(hi[x] / STEP)) + 1):
			var idx := (y + R) * WIDTH + u + R
			if (mask[idx] & side) == side:
				continue
			var pt := Vector3(0.0, y * STEP, 0.0)
			pt[x] = u * STEP
			var end := pt
			pt[axis] = -0.2
			end[axis] = 0.2
			for q in FACES:
				var hit = Geometry3D.segment_intersects_triangle(pt, end, v[q[0]], v[q[1]], v[q[2]])
				if hit == null:
					hit = Geometry3D.segment_intersects_triangle(pt, end, v[q[0]], v[q[2]], v[q[3]])
				if hit != null:
					mask[idx] |= 1 if hit[axis] > 0 else 2
					if (mask[idx] & side) == side:
						break

func _cover(skin: PackedVector3Array, basis: Basis, h: float, turn: Vector4, masks: Array) -> void:
	var v := PackedVector3Array()
	v.resize(8)
	for i in skin.size():
		var p := skin[i]
		if h != 0:
			var a := smoothstep(0.0, 1.0, p.y / h * 0.5 + 0.5)
			p = (basis * p).rotated(Vector3(turn.x, turn.y, turn.z), a * turn.w)
		else:
			p = basis * p
		v[i % 8] = p
		if i % 8 == 7:
			_probe(v, 0, masks[0])
			_probe(v, 2, masks[1])

func test_arm_and_leg_seams() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var rays := 0
	var missed := 0
	var one_way := 0
	var worst := 0.0
	var original := Physique.forced
	for build in FineBody.BUILDS:
		Physique.forced = "human"
		var f := w.fighter(Vector3(0, 1.2, 0), 0.0, {}, {"skin": 0xc68e5e, "build": build})
		Physique.forced = original
		var corners := {}
		for p: VoxelPart in f.parts:
			p.freeze = true
			if p == f.head:
				continue
			var key := FineBody._layout_key(p, p.fine.d, build, "", false)
			var layout := FineBody._layout_data(p, p.fine.d, key, false)
			corners[p] = layout.get("corners", PackedFloat32Array())
			t.eq(not corners[p].is_empty(), FineBody.FineSmooth.skinned(), "corner data for %s" % p.part_name)
		for p: VoxelPart in f.parts:
			if p == f.head or p == f.torso:
				continue
			var parent: VoxelPart = p.parent_part
			var top := _skin(parent, p.pa, corners[parent])
			var base := _skin(p, p.ca, corners[p])
			var arm := p.part_name.contains("Arm") or p.part_name.begins_with("forearm")
			var sign_x := 1 if p.part_name.ends_with("L") else -1
			for angle in [0, 45, 95, 130]:
				var bend := deg_to_rad(angle) * (-1 if arm else 1)
				if parent == f.torso:
					bend = -absf(bend) * (1.0 if arm else 0.75)
				var turn := Basis(Vector3.RIGHT, bend) * Basis(Vector3.UP, sign_x * bend * 0.35)
				if parent == f.torso:
					turn = Basis(Vector3.BACK, sign_x * absf(bend) * 0.3) * turn
				p.global_transform = parent.global_transform * Transform3D(turn, p.pa - turn * p.ca + Vector3(0.01, -0.018, 0.006))
				f._seat_drawing(false)
				var a := _draw(parent)
				var b := _draw(p)
				worst = maxf(worst, (a * p.pa).distance_to(b * p.ca))
				var inv := a.basis.slerp(b.basis, 0.5).inverse()
				var h := 0.0
				if parent != f.torso and p.fine.smooth:
					h = Fighter.BEND_ELBOW if arm else Fighter.BEND_KNEE
				var pair := Fighter.bend_of(inv * a.basis, inv * b.basis, Vector3.ZERO, h)
				var masks := [PackedByteArray(), PackedByteArray()]
				for mask in masks:
					mask.resize(WIDTH * WIDTH)
				_cover(top, inv * a.basis, -h, pair[1], masks)
				_cover(base, inv * b.basis, h, pair[3], masks)
				for mask in masks:
					var holes: int = mask.count(0)
					var thin: int = mask.count(1) + mask.count(2)
					rays += mask.size()
					missed += holes
					one_way += thin
					if holes or thin:
						print("%s %s %d holes %d thin %d" % [build, p.part_name, angle, holes, thin])
		f.queue_free()
	print("Human joints: %d rays, %d through, %d one-sided, max anchor separation %.6f mm" % [rays, missed, one_way, worst * 1000])
	t.eq(rays, FineBody.BUILDS.size() * 8 * 4 * 2 * WIDTH * WIDTH, "both sides of every arm and leg, four poses, two projections")
	t.eq(missed, 0, "no ray passes through an uninjured joint")
	t.eq(one_way, 0, "the skin covers both sides of each joint")
	t.check(worst < 0.00001, "draw anchors remain coincident")
