extends Node
## The Hippodrome's horses gallop as the team goes (user: improve the horses' animation): each a horse of jointed pieces (Hazards.horse_rig) moved by
## the stride (Hazards.gallop), not four still frames shown in turn. Smooth through the stride and round it again; a hoof on the sand stays where it
## landed while the team runs over it, and none goes into the sand.

var t

func _rig(coat := "bay") -> Dictionary:
	var hold := Node3D.new()
	add_child(hold)
	return Hazards.horse_rig(hold, coat)

## A hoof's bottom where the horse stands (its hold's frame).
func _hoof(r: Dictionary, j: int) -> Vector3:
	var knee: Node3D = r.legs[j][1]
	var hold: Node3D = (r.root as Node3D).get_parent()
	return hold.global_transform.affine_inverse() * (knee.global_transform * Vector3(0.0, -Hazards.HORSE_SHANK - 0.055, 0.02))

func _angles(r: Dictionary) -> PackedFloat32Array:
	var a := PackedFloat32Array([(r.body as Node3D).rotation.x, (r.body as Node3D).position.y, (r.head as Node3D).rotation.x])
	for leg in r.legs:
		a.append((leg[0] as Node3D).rotation.x)
		a.append((leg[1] as Node3D).rotation.x)
	return a

func test_every_horse_is_put_together_from_its_pieces() -> void:
	for coat in Hazards.COATS:
		var r := _rig(coat)
		if not t.check(not r.is_empty(), "%s: a horse" % coat):
			continue
		var meshes := (r.root as Node).find_children("*", "MeshInstance3D", true, false).size()
		t.check(meshes >= 10, "%s: its body, its head and two pieces of each leg (%d meshes)" % [coat, meshes])
		t.eq((r.legs as Array).size(), 4, "%s: four legs" % coat)

func test_the_gallop_is_smooth_and_goes_round() -> void:
	var r := _rig()
	var n := 240
	Hazards.gallop(r, 0.0)
	var first := _angles(r)
	var last := first
	var worst := 0.0
	for i in range(1, n + 1):
		Hazards.gallop(r, float(i) / float(n))
		var now := _angles(r)
		for k in now.size():
			worst = maxf(worst, absf(now[k] - last[k]))
		last = now
	t.check(worst < 0.12, "no joint jumps from one moment of the stride to the next (at most %.3f rad in 1/%d of it)" % [worst, n])
	var back := 0.0
	for k in last.size():
		back = maxf(back, absf(last[k] - first[k]))
	t.check(back < 0.001, "and the stride comes round to where it began (%.4f)" % back)

func test_a_hoof_on_the_sand_stays_where_it_landed() -> void:
	var r := _rig()
	var n := 400
	var slide := 0.0
	var deepest := 0.0
	var off := 0.0
	var on_sand := 0
	for j in 4:
		var landed := INF
		for i in n:
			var p := float(i) / float(n)
			Hazards.gallop(r, p)
			var at := _hoof(r, j)
			deepest = minf(deepest, at.y)
			if fposmod(p - float(Hazards.GALLOP_LEGS[j]), 1.0) >= Hazards.GALLOP_ON * 0.98:
				landed = INF
				continue
			# (Where it is on the sand: the team has gone its share of the stride since.)
			var ground_z := at.z + p * Hazards.GALLOP_STRIDE
			if landed == INF:
				landed = ground_z
			slide = maxf(slide, absf(ground_z - landed))
			off = maxf(off, at.y)
			on_sand += 1
	print("gallop: a hoof on the sand slides %.3f m at most, is %.3f m over it at most, goes %.3f m into it at most" % [slide, off, -deepest])
	t.check(on_sand > n * 4 / 5, "each hoof is on the sand a share of the stride (%d of %d)" % [on_sand, n * 4])
	t.check(off < 0.05, "on the sand while it bears him (%.3f m over it at most)" % off)
	t.check(slide < 0.05, "and staying where it landed while the team runs over it (slides %.3f m at most)" % slide)
	t.check(deepest > -0.04, "no hoof goes into the sand (%.3f)" % deepest)
