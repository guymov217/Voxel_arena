extends Node
## The gorilla is not a shell (user, #445: "no part of the gorilla may be hollow, neither inside nor outside... and not from below"). It was drawn by its sculpt (tools/beast_sculpts.py) and struck and cut
## by its voxels (data/beasts.json), and where the sculpt drew a body the voxels did not fill, the skin was a shell with no flesh under it: its trunk 16 to 50 cm beyond its flesh over half its skin, its rump,
## its belly, the tops of its shoulders: a blade went through into the air, a wound bared a void with the hide hanging over it. tools/grow_beasts.py gave every part of it the flesh its sculpt draws a body
## over (inside the part's own box; the new voxels are appended after the old, so every index stays), and its shoulders' caps, that stood four and five voxels over the arms' boxes where no voxel can lie,
## are drawn a hand lower (tools/beast_sculpts.py gorilla()). Here: its skin standing, the share of its cells that lie farther than NEAR voxels from every living voxel of it, and the grown flesh in the data.

var t

const NEAR := 2.5            # voxels from the nearest living voxel's middle (a cell's own voxel is within one; the hide and the fur within two)
const SHARE_NEAR := 0.008    # of the skin cells farther than NEAR voxels (0.43% when this was made)
const SHARE_TWO := 0.02      # farther than 2 voxels (26% of them before the growth)
const SHARE_SOLID := 0.055   # farther than 1.5 voxels (the hide and the fur: 4.0% when this was made)

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## [the number of `c`'s skin cells that lie farther than `hollow` voxels from any living voxel of any part of it, the number of cells].
func _far(c: Fighter, hollow: float) -> Array:
	var parts: Array = []
	for p in c.parts:
		if p is VoxelPart and not (p as VoxelPart).severed and not (p as VoxelPart).missing:
			parts.append(p)
	var h := 1.0
	for p: VoxelPart in parts:
		h = minf(h, p.vf * p.part_scale)
	var grid := {}
	for p: VoxelPart in parts:
		var lps := p.local_positions()
		for j in lps.size():
			if p.alive[j] == 1:
				var w: Vector3 = p.global_transform * lps[j]
				var k := Vector3i(floori(w.x / h), floori(w.y / h), floori(w.z / h))
				if not grid.has(k):
					grid[k] = []
				(grid[k] as Array).append(w)
	var tot := 0
	var far := 0
	for p: VoxelPart in parts:
		var fa: Dictionary = p.fine
		if not (fa.has("xf") and fa.has("par")):
			continue
		var vox: float = p.vf * p.part_scale
		var par: PackedInt32Array = fa.par
		var xfs: Array = fa.xf
		var reach := int(ceil(hollow * vox / h)) + 1
		for s in par.size():
			var j := par[s]
			if j < 0 or p.alive[j] == 0:
				continue
			var w: Vector3 = p.global_transform * (xfs[s] as Transform3D).origin
			var k0 := Vector3i(floori(w.x / h), floori(w.y / h), floori(w.z / h))
			var best := INF
			for dx in range(-reach, reach + 1):
				for dy in range(-reach, reach + 1):
					for dz in range(-reach, reach + 1):
						var kk := Vector3i(k0.x + dx, k0.y + dy, k0.z + dz)
						if grid.has(kk):
							for q: Vector3 in grid[kk]:
								best = minf(best, q.distance_to(w))
			tot += 1
			if best / vox > hollow:
				far += 1
	return [far, tot]

func _gorilla():
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0.1, -40.0))
	m.me.drive = func(_e): return {}
	var eb = m.spawn_beast({"beast": "gorilla", "team": 2, "pos": Vector3(0, 0.1, 6), "yaw": PI})
	eb.erase("bot")
	eb.drive = func(_e): return {}
	await _steps(3)
	return [m, eb.f]

func test_the_gorillas_skin_is_over_flesh() -> void:
	var r = await _gorilla()
	var res := _far(r[1], NEAR)
	var res2 := _far(r[1], 1.5)
	var share := float(res[0]) / maxf(1.0, float(res[1]))
	var share2 := float(res2[0]) / maxf(1.0, float(res2[1]))
	var res3 := _far(r[1], 2.0)
	var share3 := float(res3[0]) / maxf(1.0, float(res3[1]))
	t.check(share <= SHARE_NEAR, "the gorilla: %.2f%% of its %d skin cells lie farther than %.1f voxels from its flesh (at most %.1f%%)" % [100.0 * share, res[1], NEAR, 100.0 * SHARE_NEAR])
	t.check(share3 <= SHARE_TWO, "and %.2f%% farther than 2 voxels (at most %.1f%%; 26%% before)" % [100.0 * share3, 100.0 * SHARE_TWO])
	t.check(share2 <= SHARE_SOLID, "and %.2f%% farther than 1.5 voxels (at most %.1f%%)" % [100.0 * share2, 100.0 * SHARE_SOLID])
	print("   gorilla skin farther than %.1f voxels from flesh: %.2f%%, than 2: %.2f%%, than 1.5: %.2f%%" % [NEAR, 100.0 * share, 100.0 * share3, 100.0 * share2])
	r[0].queue_free()
	await get_tree().process_frame

func test_a_gorilla_is_not_a_shell() -> void:
	var r = await _gorilla()
	var gor: Fighter = r[1]
	# its flesh as the sculpt's body: the trunk has over 10,000 voxels now (6,034 before), its arms and legs their share
	t.check(gor.torso.fx.size() >= 9500, "the gorilla's trunk has the flesh its body is drawn with (%d voxels, 6034 before)" % gor.torso.fx.size())
	t.check(gor.torso.alive_count == gor.torso.fx.size(), "and it is whole at the start")
	r[0].queue_free()
	await get_tree().process_frame

func test_no_voxel_of_the_gorilla_is_moved_by_the_growth() -> void:
	# the new voxels are appended after what a part had: every index a scar or a wound message holds stands. The trunk's first voxel is the one the file began with.
	var body: Dictionary = {}
	for d in Data.beasts.gorilla.parts:
		if d.name == "beastBody":
			body = d
	t.check(not body.is_empty() and (body.voxels as Array).size() >= 9500, "the gorilla's trunk in the data has its grown voxels")
	var first: Array = (body.voxels as Array)[0]
	t.check(int(first[0]) == 2 and int(first[1]) == 14 and int(first[2]) == 16, "the first voxel of the trunk is where it was (2, 14, 16): %s" % str(first.slice(0, 3)))
