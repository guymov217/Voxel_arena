extends Node
## A beast cut open is full of flesh (user, #443: the gorilla "is partly hollow, not full of bones, muscle and organs", the boar's flank "a red and black cavity"). The flesh was there: a cut into a gorilla's shoulder
## bared muscle in fibres, ivory bone and organs, and 98% of what a cut bares is drawn; but in the shade of the cavity's own rim it gave off 0.22 of its own colour and read as black. It gives off 0.5 now (FineBody.
## BARE_GLOW), and a wound that has bared 60 voxels, a dozen blows' or three of a zweihander's, is a deep cavity and gives off 0.8 (CRATER_VOXELS_BEAST, CRATER_GLOW_BEAST; seen with the sun off: the muscle, the bone and the
## organs of the same cut at 0.22, 0.5 and 0.9). Measured here, what can be measured with no screen: each species' trunk cut five times on its flank, then the voxels of the trunk with a dead one beside them (open on the
## wound) against those the look draws as bared. Not all of them are: the sculpt of a boar, a bear, an elephant (14 to 28% of their trunks, 35 to 48% of their heads) leaves out voxels of the hull that no skin is
## drawn over, along the flank; a cut that bares them draws nothing there. Drawn as flesh they stood out of the hide as slabs (tried and taken back): their sculpts are for another day (README, "A beast cut open").

var t

func _cut(species: String) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false, "immortal": true}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "", "off": ""}})
	var eb = m.spawn_beast({"beast": species, "team": 2, "pos": Vector3(0, 0.1, 8), "yaw": PI})
	eb.erase("bot")
	eb.drive = func(_e): return {}
	var b: Beast = eb.f
	for i in 150:
		await get_tree().physics_frame
	var torso: VoxelPart = b.torso
	var code: PackedInt32Array = torso.fine.code
	var lps := torso.local_positions()
	var he: Vector3 = torso.half_ext
	# where the sculpt leaves the flank undrawn: the median height and length of the undrawn voxels of the +x half, found on the look as it was made (before the buried ones were drawn as flesh: a voxel with no
	# cells over it, whichever its code now)
	var ys := []
	var zs := []
	for i in lps.size():
		if (torso.fine.of as Dictionary).get(i, []).is_empty() and lps[i].x > 0.35 * he.x and torso.alive[i] == 1:
			ys.append(lps[i].y)
			zs.append(lps[i].z)
	var out := {"species": species, "none": ys.size()}
	if ys.size() < 10:
		m.queue_free()
		await get_tree().process_frame
		out["open"] = 0
		out["drawn"] = 0
		return out
	ys.sort()
	zs.sort()
	var at_l := Vector3(0.95 * he.x, float(ys[ys.size() / 2]), float(zs[zs.size() / 2]))
	var tb := torso.global_transform.basis.orthonormalized()
	var at: Vector3 = torso.global_transform * at_l
	for k in 5:
		var dirw: Vector3 = (tb * Vector3(-1.0, -0.2, 0.0)).normalized()
		var hit := {"impulse": 110.0 + 10.0 * k, "type": "edge", "hardness": 0.9, "sharpness": 0.7, "point": at, "dir": dirw, "axis": (tb * Vector3(0, 1, 0)).normalized(), "edge": dirw, "heavy": 1.0, "wsz": 1.0, "weapon": true, "mass": 2.4, "blade": Vector3(0.02, 0.06, 1.0)}
		torso.hp = 100000.0
		b.apply_hit(torso, hit)
		for i in 10:
			await get_tree().physics_frame
	for i in 30:
		await get_tree().physics_frame
	var n_open := 0
	var n_drawn := 0
	for i in torso.fx.size():
		if torso.alive[i] == 0:
			continue
		var is_open := false
		for dd in VoxelPart.AO_FACES:
			var q: Vector3i = Vector3i(torso.fx[i], torso.fy[i], torso.fz[i]) + (dd[0] as Vector3i)
			var kq := torso._cell(q.x, q.y, q.z)
			if kq >= 0 and torso.alive[kq] == 0:
				is_open = true
				break
		if is_open:
			n_open += 1
			if (torso.fine.wound as Dictionary).has(i):
				n_drawn += 1
	out["open"] = n_open
	out["drawn"] = n_drawn
	out["lost"] = torso.fx.size() - torso.alive_count
	m.queue_free()
	await get_tree().process_frame
	return out

func test_the_flesh_a_cut_bares_in_a_beast_is_drawn() -> void:
	var worst := 1.0
	var worst_nm := ""
	var tot_open := 0
	var tot_drawn := 0
	for nm in ["gorilla", "lion", "bull", "rhino", "boar", "bear", "elephant", "mammoth"]:
		var r: Dictionary = await _cut(nm)
		if int(r.open) == 0:
			print("   %-9s: %d voxels with no cells over them on the flank, nothing to cut there" % [nm, r.none])
			continue
		var share := float(r.drawn) / float(r.open)
		print("   %-9s: %d voxels lost, %d bared by the cut, %d of them drawn (%.0f%%)" % [nm, r.get("lost", 0), r.open, r.drawn, 100.0 * share])
		tot_open += int(r.open)
		tot_drawn += int(r.drawn)
		if share < worst:
			worst = share
			worst_nm = nm
		if ["gorilla", "lion", "bull", "rhino"].has(nm):
			t.check(share >= 0.9, "%s: at least 90%% of what the cut bares is drawn (%d of %d)" % [nm, r.drawn, r.open])
		else:
			t.check(share >= 0.7, "%s: the sculpt leaves out some of its flank, but 70%% of what the cut bares is drawn (%d of %d)" % [nm, r.drawn, r.open])
	t.check(tot_open > 600, "enough was cut to count (%d voxels bared in all)" % tot_open)

func test_a_beasts_bared_flesh_shows_in_the_shade() -> void:
	t.check(FineBody.BARE_GLOW >= 0.45, "what a beast's wound bares gives off at least 0.45 of its own colour in the shade of the wound (%.2f)" % FineBody.BARE_GLOW)
	t.check(FineBody.CRATER_GLOW >= 0.75, "and a deep cavity at least 0.75 (%.2f), a man's and a giant's as a beast's" % FineBody.CRATER_GLOW)
	t.check(FineBody.CRATER_VOXELS <= 80, "a wound is a deep cavity from 80 voxels bared at the most (%d), a man's as a beast's" % FineBody.CRATER_VOXELS)
