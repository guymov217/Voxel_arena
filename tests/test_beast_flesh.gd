extends Node
## A grown creature is not a shell (user, #445: "no part of a creature may be hollow, neither inside nor outside"). It is drawn by its sculpt (tools/beast_sculpts.py) and struck and cut by its voxels
## (data/beasts.json); where the sculpt drew a body the voxels did not fill, the skin was a shell with no flesh under it, and a wound bared a void with the hide hanging over it. tools/grow_beasts.py gives a
## creature the flesh its sculpt draws a body over (inside each part's own box; the new voxels are appended after the old, so every index stays). The creatures grown so far are in SPECIES, one at a time,
## each looked at walking, biting and turned before it was added (the gorilla has its own, test_gorilla_flesh.gd). Here: its skin standing, the share of its cells that lie farther than NEAR, 2 and 1.5 voxels
## from every living voxel of it, the grown flesh in the data, and the old voxels where they were.

var t

const NEAR := 2.5   # voxels from the nearest living voxel's middle (a cell's own voxel is within one; the hide and the fur within two)
## The most the share of the skin cells farther than 2.5, 2 and 1.5 voxels from the flesh may be, the fewest voxels the trunk and the head have, and the trunk's first voxel as the file began with it.
## (What is left over is hair that stands out of every part's box, where no voxel can lie: the lion's mane, 3.9% / 4.6% / 5.3% when this was made; 6.7% / 10.0% / 17.0% before the growth.)
const SPECIES := {
	"lion": {"near": 0.045, "two": 0.055, "solid": 0.065, "trunk_min": 12000, "head_min": 5400, "first": [0, 0, 4]},
}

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


func _creature(sp: String):
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0.1, -40.0))
	m.me.drive = func(_e): return {}
	var eb = m.spawn_beast({"beast": sp, "team": 2, "pos": Vector3(0, 0.1, 6), "yaw": PI})
	eb.erase("bot")
	eb.drive = func(_e): return {}
	await _steps(3)
	return [m, eb.f]

func _part(sp: String, name: String) -> Dictionary:
	for d in Data.beasts[sp].parts:
		if d.name == name:
			return d
	return {}

func test_a_grown_creatures_skin_is_over_flesh() -> void:
	for sp in SPECIES:
		var lim: Dictionary = SPECIES[sp]
		var r = await _creature(sp)
		var a := _far(r[1], NEAR)
		var b := _far(r[1], 2.0)
		var c := _far(r[1], 1.5)
		var s1 := float(a[0]) / maxf(1.0, float(a[1]))
		var s2 := float(b[0]) / maxf(1.0, float(b[1]))
		var s3 := float(c[0]) / maxf(1.0, float(c[1]))
		t.check(s1 <= float(lim.near), "the %s: %.2f%% of its %d skin cells lie farther than %.1f voxels from its flesh (at most %.1f%%)" % [sp, 100.0 * s1, a[1], NEAR, 100.0 * float(lim.near)])
		t.check(s2 <= float(lim.two), "and %.2f%% farther than 2 voxels (at most %.1f%%)" % [100.0 * s2, 100.0 * float(lim.two)])
		t.check(s3 <= float(lim.solid), "and %.2f%% farther than 1.5 voxels (at most %.1f%%)" % [100.0 * s3, 100.0 * float(lim.solid)])
		print("   %s skin farther than %.1f voxels from flesh: %.2f%%, than 2: %.2f%%, than 1.5: %.2f%%" % [sp, NEAR, 100.0 * s1, 100.0 * s2, 100.0 * s3])
		r[0].queue_free()
		await get_tree().process_frame

func test_a_grown_creature_is_not_a_shell() -> void:
	for sp in SPECIES:
		var lim: Dictionary = SPECIES[sp]
		var r = await _creature(sp)
		var cr: Fighter = r[1]
		t.check(cr.torso.fx.size() >= int(lim.trunk_min), "the %s's trunk has the flesh its body is drawn with (%d voxels, at least %d)" % [sp, cr.torso.fx.size(), int(lim.trunk_min)])
		t.check(cr.torso.alive_count == cr.torso.fx.size(), "and it is whole at the start")
		t.check(cr.head.fx.size() >= int(lim.head_min), "the %s's head too (%d voxels, at least %d)" % [sp, cr.head.fx.size(), int(lim.head_min)])
		r[0].queue_free()
		await get_tree().process_frame

func test_no_voxel_of_a_grown_creature_is_moved_by_the_growth() -> void:
	# the new voxels are appended after what a part had: every index a scar or a wound message holds stands. The trunk's first voxel is the one the file began with.
	for sp in SPECIES:
		var lim: Dictionary = SPECIES[sp]
		var body := _part(sp, "beastBody")
		t.check(not body.is_empty() and (body.voxels as Array).size() >= int(lim.trunk_min), "the %s's trunk in the data has its grown voxels" % sp)
		var first: Array = (body.voxels as Array)[0]
		var want: Array = lim.first
		t.check(int(first[0]) == int(want[0]) and int(first[1]) == int(want[1]) and int(first[2]) == int(want[2]), "the first voxel of its trunk is where it was %s: %s" % [str(want), str(first.slice(0, 3))])
