extends Node
## No character is hollow (user, #445: "no part of the gorilla may be hollow, neither inside nor outside"; the giant after an anvil: "why is he hollow inside?"; "do not stop until you have made sure no
## character in the game is hollow inside like this"). Two ways a body was an empty shell:
##
## 1. SKIN OVER NOTHING. A creature is drawn by its sculpt (tools/beast_sculpts.py) and struck and cut by its voxels, and where the sculpt drew a body the voxels did not fill, the skin was a shell with
##    no flesh under it: a gorilla's trunk was drawn 16 to 50 cm beyond its flesh over half its skin, a wolf's, a hyena's, a goat's a fifth: a blade went through into the air, a wound bared a void with
##    the hide hanging over it. tools/grow_beasts.py gave every part the flesh its sculpt draws a body over (inside the part's own box; the new voxels are appended, every index stays); what stands
##    beyond the boxes (a mane, a hump, plumes) is skin, and let. Here: every species standing, the share of its skin cells that lie farther than HOLLOW voxels from every living voxel of it.
## 2. A CAVITY AS BLACK AS A VOID. What a wound bares is lit from within (the shader's bare_glow), and was not enough: a crater in a giant, and in a gorilla, read as a black hole from a few metres (their
##    organs are dark, the clotted lips of the cut darker, and bare_glow lit flesh and bone only, 0.35 of their colour; the arena's tone mapping takes an emission of 0.24 to 44 of 255). Here what can be
##    told with no screen: the numbers, the shader's rule (every kind but the glowing eye; a floor under the darkest organ), and how bright the darkest thing a wound can bare then is. (The pixels of a
##    real crater, rendered, were measured by hand: README, "Nothing hollow".)

var t

const HOLLOW := 2.0          # voxels from the nearest living voxel's middle: a skin cell's own voxel is within one; fur and a hide's thickness within two
## Species whose skin stands further out (fur, mane, humps, plumes beyond the voxel boxes, where no flesh can lie): the share of their cells farther than HOLLOW voxels that is let. The rest: 1.5% (a python's coil and the tip of its tail are 1.1%).
const STANDING_OUT := {"lion": 0.06, "nemean": 0.06, "tiger": 0.045, "crocodile": 0.07, "dragon": 0.05, "ostrich": 0.06, "goat": 0.045, "gorilla": 0.045, "manticore": 0.045, "chimera": 0.045, "scorpion": 0.04, "basilisk": 0.035, "phoenix": 0.18}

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

func _beast(species: String):
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0.1, -40.0))
	m.me.drive = func(_e): return {}
	var eb = m.spawn_beast({"beast": species, "team": 2, "pos": Vector3(0, 0.1, 6), "yaw": PI})
	eb.erase("bot")
	eb.drive = func(_e): return {}
	await _steps(3)
	return [m, eb.f]

func test_every_creature_is_flesh_under_its_skin() -> void:
	var names := []
	for sp in Data.beasts:
		names.append(String(sp))
	names.sort()
	var report := []
	for sp in names:
		var r = await _beast(sp)
		var res := _far(r[1], HOLLOW)
		var share := float(res[0]) / maxf(1.0, float(res[1]))
		var cap: float = float(STANDING_OUT.get(sp, 0.015))
		t.check(share <= cap, "%s: %.1f%% of its %d skin cells lie farther than %.0f voxels from its flesh (at most %.1f%%)" % [sp, 100.0 * share, res[1], HOLLOW, 100.0 * cap])
		report.append("%s %.1f" % [sp, 100.0 * share])
		r[0].queue_free()
		await get_tree().process_frame
	print("   skin farther than %.0f voxels from flesh, %%: %s" % [HOLLOW, ", ".join(PackedStringArray(report))])

func test_a_gorilla_is_not_a_shell() -> void:
	# the owner's own words: no part of the gorilla; its trunk the worst of all (it was 62% of its skin, over half of it 2.5 to 8 voxels from the flesh)
	var r = await _beast("gorilla")
	var gor: Fighter = r[1]
	var res := _far(gor, 1.5)
	t.check(float(res[0]) / maxf(1.0, float(res[1])) <= 0.09, "the gorilla: at most 9%% of its skin farther than 1.5 voxels from its flesh (%d of %d; 33%% before)" % [res[0], res[1]])
	# its flesh as the sculpt's body: the trunk has over 10,000 voxels now (6,034 before), its arms and legs their share
	t.check(gor.torso.fx.size() >= 9500, "the gorilla's trunk has the flesh its body is drawn with (%d voxels, 6034 before)" % gor.torso.fx.size())
	t.check(gor.torso.alive_count == gor.torso.fx.size(), "and it is whole at the start")
	r[0].queue_free()
	await get_tree().process_frame

func test_no_voxel_of_a_creature_is_moved_by_the_growth() -> void:
	# the new voxels are appended after what a part had: every index a scar or a wound message holds stands. The gorilla's first voxels are the ones the file began with.
	var body: Dictionary = {}
	for d in Data.beasts.gorilla.parts:
		if d.name == "beastBody":
			body = d
	t.check(not body.is_empty() and (body.voxels as Array).size() >= 9500, "the gorilla's trunk in the data has its grown voxels")
	var first: Array = (body.voxels as Array)[0]
	t.check(int(first[0]) == 2 and int(first[1]) == 14 and int(first[2]) == 16, "the first voxel of the trunk is where it was (2, 14, 16): %s" % str(first.slice(0, 3)))

## The rule of the body shader a wound's drawing is lit by.
func _shader() -> String:
	return FileAccess.get_file_as_string("res://shaders/voxel_body.gdshader")

func test_what_a_wound_bares_is_never_a_black_hole() -> void:
	t.check(FineBody.CRATER_GLOW >= 0.9, "a crater gives off at least 0.9 of what it bares (%.2f; 0.35 for a man, 0.8 for a beast, before)" % FineBody.CRATER_GLOW)
	t.check(FineBody.CRATER_VOXELS <= 80, "a wound is a crater from 80 voxels bared at the most (%d; 150 for a man before)" % FineBody.CRATER_VOXELS)
	var src := _shader()
	t.check(src.contains("if (bare_glow > 0.0 && k != 12)"), "the shader lights what a wound bares whatever its kind (the glowing eye, 12, has its own light)")
	var rx := RegEx.new()
	rx.compile("const vec3 BARE_FLOOR = vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\)")
	var fm := rx.search(src)
	t.check(fm != null, "the shader has a floor under what a wound gives off (BARE_FLOOR)")
	if fm == null:
		return
	var floor_rgb := Color(float(fm.get_string(1)), float(fm.get_string(2)), float(fm.get_string(3)))
	t.check(floor_rgb.r >= 0.45, "the floor is at least 0.45 of red, linear (%.2f): an emission of 0.24 showed as 44 of 255 in the arena's tone mapping" % floor_rgb.r)
	# the darkest thing a wound can bare, an organ (a liver 0.37, 0.10, 0.07 in sRGB): what it gives off in a crater and in the shade of any beast's small wound
	var darkest := 1.0
	for id in Anatomy.INFO:
		var col := Color.hex(int(Anatomy.INFO[id].color) << 8 | 0xff).srgb_to_linear()
		darkest = minf(darkest, maxf(col.r, floor_rgb.r))
	t.check(darkest * FineBody.CRATER_GLOW >= 0.45, "the darkest organ in a crater gives off %.2f of red (at least 0.45)" % (darkest * FineBody.CRATER_GLOW))
	t.check(darkest * FineBody.BARE_GLOW >= 0.2, "and in a small wound of a beast %.2f (at least 0.2)" % (darkest * FineBody.BARE_GLOW))
