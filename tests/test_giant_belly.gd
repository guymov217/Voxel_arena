extends Node
## A giant's belly is struck where it is drawn (user, #443: "the giants' belly is not hit like the other parts of the giant"). A giant is struck by the boxes of the build he was first sculpted in (FineBody.fit_giant),
## and his skin has been sculpted anew since, smooth: a paunch stands out of those boxes, in front of them and below them, a hand's breadth at a man's size and a third of a metre on the great ones, so a blade
## sank into it and struck nothing. A man's skin that stands out of his colliders is covered by shells (FineBody.shells_make); a giant's is now too.
## Measured with rays at the front of each giant's torso over its lower three quarters (a belly's height, from the middle of its width on either side), each as long as the giant is tall: where the drawing
## starts along it (the first fine cell of the part still drawn) against where the physics first reports a hit on him. The gap is how deep a weapon would sink into the drawn body before it struck, in cm at a
## man's size (divided by the giant's scale).

var t

func _belly(nm: String) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	var spec = m.enemy_spec({"e": nm, "boss": true}, 0, 1)
	spec.pos = Vector3(0, 0.1, 8)
	spec.yaw = PI
	var e = m.spawn_fighter(spec)
	e.erase("bot")
	e.drive = func(_e): return {}
	var c: Fighter = e.f
	for i in 150:
		await get_tree().physics_frame
	var p: VoxelPart = c.torso
	var fa: Dictionary = p.fine
	var out := {"rays": 0, "missed": 0, "deep": 0, "gaps": [], "shapes": p.skin_shapes.size(), "S": c.S}
	if fa.is_empty() or not fa.has("xf"):
		m.queue_free()
		await get_tree().process_frame
		return out
	var par: PackedInt32Array = fa.par
	var xfs: Array = fa.xf
	var gone: Dictionary = fa.get("gone", {})
	var fsz: float = float(fa.get("fsz", p.vf * p.part_scale * 0.5))
	var drawn := {}
	var lo_y := INF
	var hi_y := -INF
	for s in par.size():
		var j := par[s]
		if j < 0 or p.alive[j] == 0 or gone.has(s):
			continue
		var w: Vector3 = p.global_transform * (xfs[s] as Transform3D).origin
		drawn[Vector3i(floori(w.x / fsz), floori(w.y / fsz), floori(w.z / fsz))] = true
		lo_y = minf(lo_y, w.y)
		hi_y = maxf(hi_y, w.y)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var centre: Vector3 = p.global_position
	var fw := Vector3(sin(c.yaw), 0, cos(c.yaw))
	var rt := Vector3.UP.cross(fw).normalized()
	for yi in 6:
		var y := lerpf(lo_y, hi_y, (yi + 0.5) / 9.0)
		for si in range(1, 6):
			var off: float = (si - 3) * 0.12 * c.S
			var from: Vector3 = Vector3(centre.x, y, centre.z) + fw * (3.0 * c.S) + rt * off
			var to: Vector3 = from - fw * (6.0 * c.S)
			var step := fsz * 0.25
			var n := int((to - from).length() / step)
			var d_draw := -1.0
			for k in n:
				var q: Vector3 = from + (to - from).normalized() * (k * step)
				if drawn.has(Vector3i(floori(q.x / fsz), floori(q.y / fsz), floori(q.z / fsz))):
					d_draw = k * step
					break
			if d_draw < 0.0:
				continue
			out.rays += 1
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_BODY))
			if hit.is_empty() or not (hit.collider is VoxelPart) or (hit.collider as VoxelPart).fighter != c:
				out.missed += 1
				continue
			var gap: float = ((hit.position as Vector3).distance_to(from) - d_draw) / c.S
			(out.gaps as Array).append(gap)
			if gap > 0.06:
				out.deep += 1
	m.queue_free()
	await get_tree().process_frame
	return out

func test_a_giants_belly_is_struck_where_it_is_drawn() -> void:
	var worst_p90 := 0.0
	var deep_all := 0
	var rays_all := 0
	var missed_all := 0
	for nm in ["giant", "cyclops", "minotaur", "titan", "talos", "troll"]:
		var r: Dictionary = await _belly(nm)
		var gaps: Array = r.gaps
		gaps.sort()
		var p90: float = gaps[int(gaps.size() * 0.9)] if gaps.size() > 0 else 0.0
		var share := 100.0 * float(r.deep) / maxf(1.0, float(gaps.size()))
		print("   %-9s S %.1f: %d rays through the drawing, %d struck nothing, gap at the 90th %.1f cm, %.0f%% sink more than 6 cm (%d skin shapes on the trunk)" % [nm, r.S, r.rays, r.missed, p90 * 100.0, share, r.shapes])
		t.check(r.rays >= 12, "%s: the rays met the drawn belly (%d)" % [nm, r.rays])
		t.check(p90 <= 0.03, "%s: nine rays in ten sink no more than 3 cm (man's size) into the drawn belly before they strike (%.1f cm)" % [nm, p90 * 100.0])
		t.check(share <= 8.0, "%s: no more than 8%% of the rays sink more than 6 cm (%.0f%%)" % [nm, share])
		worst_p90 = maxf(worst_p90, p90)
		deep_all += int(r.deep)
		rays_all += int(r.rays)
		missed_all += int(r.missed)
	t.check(float(missed_all) <= 0.15 * float(rays_all), "all told, no more than a seventh of the rays that meet the drawn belly strike nothing (%d of %d)" % [missed_all, rays_all])
