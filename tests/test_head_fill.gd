extends Node
## Independently flood the actual playable face and retained anatomical voxels.
## An interior point needs a drawing only if removal of its neighbour can
## uncover it. Check every such face in both directions, then cut and heal.
var t
const Tissue := preload("res://scripts/fighter/cut_tissue.gd")
const DIRS := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]

func _audit(h: VoxelPart, label: String) -> void:
	var owner := {}
	var aligned := true
	var scale3 := Vector3(1.06, 1.04, 1.04) * float(h.fine.hs)
	var pivot: Vector3 = h.fine.pivot
	for i in h.alive.size():
		if h.fine.hid[i]:
			continue
		var base := Vector3i(h.fx[i], h.fy[i], h.fz[i]) * 3
		var xf := h.drawn_xf(i)
		var centre := h.local_of(i) * scale3 + pivot * (1.0 - float(h.fine.hs))
		aligned = aligned and xf.origin.distance_to(centre) < 0.00001 and xf.basis.get_scale().is_equal_approx(scale3)
		for x in 3:
			for y in 3:
				for z in 3:
					owner[base + Vector3i(x, y, z)] = i
	t.check(aligned, label + " skull and brain align to the skin lattice")
	for s in h.fine.cells.size():
		var c: Array = h.fine.cells[s]
		if int(c[3]) != FineHead.HAIR:
			owner[Vector3i(c[0], c[1], c[2])] = h.fine.par[s]
	# Leave padding for the tip of the nose beyond the damage grid.
	var low := -Vector3i.ONE * 2
	var high := h.grid * 3 + Vector3i.ONE * 2
	var outside := {low: true}
	var queue: Array[Vector3i] = [low]
	while not queue.is_empty():
		var cell: Vector3i = queue.pop_back()
		for step: Vector3i in DIRS:
			var q := cell + step
			if q != q.clamp(low, high) or outside.has(q) or owner.has(q):
				continue
			outside[q] = true
			queue.append(q)
	var fill: Array[Vector3i] = []
	for x in range(low.x, high.x):
		for y in range(low.y, high.y):
			for z in range(low.z, high.z):
				var q := Vector3i(x, y, z)
				if owner.has(q) or outside.has(q):
					continue
				var a := (q / 3).clamp(Vector3i.ZERO, h.grid - Vector3i.ONE)
				owner[q] = h._cell(a.x, a.y, a.z)
				fill.append(q)
	var data: PackedInt32Array = h.fine.tissue
	var links := {}
	var reverse := {}
	for i in h.alive.size():
		for j in range(data[i], data[i + 1], 2):
			var k := data[j + 1]
			if k < 0:
				reverse[Vector3i(data[j], i, ~k)] = true
			elif k >> 24 > 0:
				links[Vector3i(i, data[j], k)] = true
	var expected := {}
	for q in fill:
		var a := q + Vector3i.ONE * 64
		var k := a.x | (a.y << 8) | (a.z << 16) | (3 << 24)
		for step: Vector3i in DIRS:
			var other: int = owner[q + step]
			if other != owner[q]:
				expected[Vector3i(other, owner[q], k)] = true
	t.check(not expected.is_empty() and links == expected and reverse == expected, label + " all potential cut faces and detached backs covered")
	print("HEAD_FILL ", label, " interior=", owner.size(), " added=", fill.size(), " cut_links=", expected.size())

func test_all_playable_faces_have_tissue_under_the_skin() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var noses := ["", "nose_straight", "nose_roman", "nose_broken", "nose_small"]
	var styles := [""] + FineHead.STYLES
	var saved := Physique.forced
	for i in styles.size():
		var nose: String = noses[i % noses.size()]
		var pieces := [] if i == 0 else [styles[i], "beard_short"]
		if nose != "":
			pieces.append(nose)
		Physique.forced = "human"
		var f := w.fighter(Vector3(i * 2, 1, 0), 0.0, {"armor": pieces}, {"build": FineBody.BUILDS[i % 3]})
		Physique.forced = saved
		var h := f.head
		var label := "%s/%s" % [nose, styles[i]]
		t.eq(h.fine.look.style, styles[i], label + " hairstyle")
		t.check(nose == "" or nose in h.fine.look.ids, label + " nose")
		if not t.check(h.fine.has("tissue") and not h.fine.has("tissue_mi"), label + " cut map and no intact draw cost"):
			continue
		_audit(h, label)
		var saved_alive := h.alive.duplicate()
		for axis in [h.fx, h.fy, h.fz]:
			var cut := []
			var end := int(Array(axis).max())
			for j in axis.size():
				if axis[j] > end / 2:
					cut.append(j)
			var removed := h.remove_voxels(cut, false, false)
			var open: Dictionary = h.fine.tissue_open
			# The normal headless path skips GPU buffers. Check the live
			# writer separately for position and scale against the face.
			var buf := PackedFloat32Array()
			Tissue._write(h, open, buf, false)
			var slot := 0
			var fit := true
			var scale3 := Vector3(1.06, 1.04, 1.04) * float(h.fine.hs)
			for k: int in open:
				var at := Vector3(k & 255, (k >> 8) & 255, (k >> 16) & 255) - Vector3.ONE * 64.0
				var local := ((at + Vector3.ONE * 0.5) / 3.0 - Vector3(h.grid) * 0.5) * h.vf * h.part_scale
				var want: Vector3 = local * scale3 + h.fine.pivot * (1.0 - float(h.fine.hs))
				var origin := Vector3(buf[slot+3], buf[slot+7], buf[slot+11])
				var size := Vector3(buf[slot], buf[slot+5], buf[slot+10])
				fit = fit and origin.distance_to(want) < 0.00001 and size.is_equal_approx(scale3)
				slot += 20
			t.check(fit and slot == buf.size(), label + " exact wound cell positions and size")
			t.check(not open.is_empty() and open.values().all(func(j): return h.alive[j] == 1), label + " only live tissue on the cut")
			t.check(not h.piece_cells(removed).is_empty(), label + " detached piece")
			h.restore_voxels(cut)
			t.check(h.fine.tissue_open.is_empty() and h.alive == saved_alive, label + " healed cleanly")
	w.queue_free()
