extends Node
## The helmets at the smith as a smith makes them (user: "the helmets in the smith's shop look
## bad, the Iron Jaw especially"). Drawing only: the plates, what they stop and what they weigh are
## the pieces' own. The iron jaw a guard strapped on, not a grey muzzle; the helmets' edges rolled;
## the leather cap sewn of panels; a crest laid whole, its plume only where it has one.

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _man(w: TestWorld, armor: Array, at := Vector3(0, 1.2, 0)) -> Fighter:
	Physique.forced = "human"
	var f := w.fighter(at, 0.0, {"armor": armor}, {"skin": 0xc68e5e})
	Physique.forced = ""
	for p in f.parts:
		p.freeze = true
	return f

func _piece(p: VoxelPart, id: String) -> Dictionary:
	for ad in p.get_meta("armor", []):
		if String(ad.id) == id:
			return ad
	return {}

## Each voxel of a piece's shell where it lies on the head (the head's frame), and its kind.
func _voxels(h: VoxelPart, ad: Dictionary) -> Array:
	var out := []
	var rel: Array = ad.shell.rel
	var plate_of: PackedInt32Array = ad.shell.plate
	var xk: PackedByteArray = ad.shell.xk
	for s in rel.size():
		var pc := int(plate_of[s])
		var q := (Physique.plate_xf(h, ad.cells[pc], ad.pts[pc] as Vector3, String(ad.id)) * (rel[s] as Transform3D)).origin
		out.append([q, int(xk[s]), pc])
	return out

func _kinds(vox: Array) -> Dictionary:
	var k := {}
	for v in vox:
		k[int(v[1])] = int(k.get(int(v[1]), 0)) + 1
	return k

func test_the_iron_jaw_is_a_guard_strapped_on() -> void:
	var w := _world()
	var f := _man(w, ["ironJaw"])
	var h: VoxelPart = f.head
	var ad := _piece(h, "ironJaw")
	if not t.check(ad.has("shell"), "the jaw guard drawn as a shell on the new head"):
		return
	var vox := _voxels(h, ad)
	var k := _kinds(vox)
	t.check(int(k.get(FineArmor.SLOT, 0)) >= 8, "slots over his mouth to breathe by (%d)" % int(k.get(FineArmor.SLOT, 0)))
	t.check(int(k.get(FineArmor.TRIM, 0)) >= 20, "its top edge rolled and edged in brass (%d)" % int(k.get(FineArmor.TRIM, 0)))
	t.check(int(k.get(FineArmor.RIVET, 0)) >= 2, "a rivet at each end, where it is hinged (%d)" % int(k.get(FineArmor.RIVET, 0)))
	t.check(int(k.get(FineArmor.STRAP, 0)) >= 30, "a strap round the back of his head (%d)" % int(k.get(FineArmor.STRAP, 0)))
	var wc: Vector3 = h.fine.wc
	var eyes: Array = h.fine.eyes
	var eye_lo := minf((eyes[0] as AABB).position.y, (eyes[1] as AABB).position.y)
	var high := 0
	var slot_l := 0
	var slot_r := 0
	var strap_l := 0
	var strap_r := 0
	var strap_front := 0
	var rivets := []
	for v in vox:
		var q: Vector3 = v[0]
		if q.y > eye_lo:
			high += 1
		match int(v[1]):
			FineArmor.SLOT:
				if q.z < wc.z:
					slot_l = -1000   # (a slot behind his face)
				if q.x < 0.0:
					slot_l += 1
				else:
					slot_r += 1
			FineArmor.STRAP:
				if q.z > wc.z + 0.03:
					strap_front += 1
				if q.x < 0.0:
					strap_l += 1
				else:
					strap_r += 1
			FineArmor.RIVET:
				rivets.append(q)
	t.eq(high, 0, "nothing of it up at his eyes")
	t.check(slot_l > 0 and slot_l == slot_r, "the slots in front of his mouth, as many either side (%d, %d)" % [slot_l, slot_r])
	t.check(strap_front == 0 and absf(strap_l - strap_r) <= maxi(2, (strap_l + strap_r) / 10), "the strap behind its ends, the same either side (%d, %d; %d in front)" % [strap_l, strap_r, strap_front])
	var sides := {}
	for q: Vector3 in rivets:
		sides[signf(q.x)] = true
	t.check(sides.has(1.0) and sides.has(-1.0), "a rivet at either end")
	# A plate knocked off: its own voxels gone (its share of the strap too), the rest still on him.
	var of: Dictionary = ad.shell.of
	var ci: int = int(of.keys()[0])
	f._knock_plate(h, ad, ci, Vector3.FORWARD, 30.0)
	var now: Dictionary = ad.shell.now
	t.check((now[ci] as Transform3D).basis.get_scale().length() < 0.0001, "a plate knocked off takes its voxels (%d)" % (of[ci] as Array).size())

## Worn with a helmet, the guard's strap runs under where the helmet ends: no voxel of one where one
## of the other is drawn (two drawn in one place flicker).
func test_the_jaw_and_a_helmet_do_not_lie_in_one_place() -> void:
	var w := _world()
	for helm in ["helmet", "skullPlate"]:
		var f := _man(w, ["ironJaw", helm], Vector3(4.0 if helm == "helmet" else 8.0, 1.2, 0))
		var h: VoxelPart = f.head
		var jaw := _piece(h, "ironJaw")
		var top := _piece(h, helm)
		if not t.check(jaw.has("shell") and top.has("shell"), "%s: both drawn as shells" % helm):
			continue
		# (A voxel of the shells' lattice: a third of a voxel of his body, half as big again.)
		var half := h.vf * h.part_scale / 3.0 * 1.5 * 0.5
		var tops := PackedVector3Array()
		for v in _voxels(h, top):
			tops.append(v[0])
		var both := 0
		for v in _voxels(h, jaw):
			for q in tops:
				if (v[0] as Vector3).distance_to(q) < half:
					both += 1
					break
		t.eq(both, 0, "%s: no voxel of the jaw guard where the helmet is drawn" % helm)

func test_the_helmets_edges_are_rolled_and_the_cap_sewn() -> void:
	var w := _world()
	var x := 0.0
	for id in ["helmet", "goldHelmet", "leatherCap", "murmilloHelm"]:
		var f := _man(w, [id], Vector3(x, 1.2, 0))
		x += 4.0
		var h: VoxelPart = f.head
		var ad := _piece(h, id)
		if not t.check(ad.has("shell"), "%s drawn as a shell" % id):
			continue
		var k := _kinds(_voxels(h, ad))
		match id:
			"helmet", "goldHelmet":
				t.check(int(k.get(FineArmor.BAND, 0)) >= 20, "%s: its edge rolled over (%d)" % [id, int(k.get(FineArmor.BAND, 0))])
				t.check(int(k.get(FineArmor.CREST, 0)) > 4 and int(k.get(FineArmor.PLUME, 0)) > 20, "%s: a crest with its plume laid whole (%d, %d)" % [id, int(k.get(FineArmor.CREST, 0)), int(k.get(FineArmor.PLUME, 0))])
			"leatherCap":
				t.check(int(k.get(FineArmor.BAND, 0)) >= 20, "the cap's edge rolled (%d)" % int(k.get(FineArmor.BAND, 0)))
				t.check(int(k.get(FineArmor.SEAM, 0)) >= 10, "the cap sewn of panels, its seams over the crown (%d)" % int(k.get(FineArmor.SEAM, 0)))
			"murmilloHelm":
				t.check(int(k.get(FineArmor.CREST, 0)) > 10, "the murmillo's tall crest (%d)" % int(k.get(FineArmor.CREST, 0)))
				t.eq(int(k.get(FineArmor.PLUME, 0)), 0, "of iron only: no plume where the helm has none")
				t.eq(int(k.get(FineArmor.BAND, 0)), 0, "and no rolled edge round the holes of its grille")
