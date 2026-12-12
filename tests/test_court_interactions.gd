extends Node
## Exercise the real training builds, including visuals even on a dummy renderer.
## Check what stays under the crosshair, the world's collision layer and the
## obstacle array used by bots independently of the breakable's own flags.

const COUNTS := {"temple": 25, "hippodrome": 16, "twilight_forest": 2, "ruined_temple": 3, "dragon_lair": 2}
var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _drawn(root: Node) -> bool:
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		return false
	if root is MeshInstance3D and root.mesh != null and root.is_visible_in_tree():
		return root.mesh.get_surface_count() > 0
	if root is MultiMeshInstance3D and root.multimesh != null and root.is_visible_in_tree():
		var mm: MultiMesh = root.multimesh
		return mm.mesh != null and mm.instance_count > 0 and mm.visible_instance_count != 0
	for child in root.get_children():
		if _drawn(child):
			return true
	return false

func _floor_ray(m: Match, p: Vector3) -> Dictionary:
	# Start above the Temple's 16 m colossi. Rays starting inside a
	# collider omit it, making a prop buried in the plinth appear clear.
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 20, p.z), Vector3(p.x, -0.1, p.z), VoxelPart.LAYER_WORLD)
	return m.arena.get_world_3d().direct_space_state.intersect_ray(ray)

func _loose(m: Match, id: String) -> void:
	var want := MapProps.places(id)
	var placed := m.combat.loose_weapons.filter(func(w): return is_instance_valid(w) and w.design.has("prop"))
	t.eq(placed.size(), want.size(), id + " retains every loose prop")
	for i in mini(placed.size(), want.size()):
		var w: Weapon = placed[i]
		var context := "%s %s #%d" % [id, want[i].kind, i]
		t.eq(w.design.prop, want[i].kind, context + " correct model")
		if not t.check(_drawn(w.vis), context + " has visible voxels"):
			continue
		var p := w.global_position
		t.check(Vector2(p.x - want[i].pos.x, p.z - want[i].pos.z).length() < 1.6, context + " stays near its spot")
		# A grip can sit well above ground. Use the lowest occupied voxel,
		# taking account of the orientation in which the prop came to rest.
		var low := INF
		for j in w.vox.size():
			if w.alive[j]:
				var v: Array = w.vox[j]
				var point := w.to_global(Vector3(v[0], v[1], v[2]) * w.vs)
				low = minf(low, point.y - 0.5 * w.vs)
		t.check(low > -0.10 and low < 0.11, "%s rests on the floor (base %.3f m)" % [context, low])
		t.check(w.vis.global_position.distance_to(p) < 0.15, context + " drawing follows its body")

func _fixed(m: Match, id: String) -> void:
	for entry in ArenaMap.Evolution.preview_cover(id):
		if entry.breakable:
			continue
		var center: Vector2 = entry.box.get_center()
		var context := "%s fixed cover %s" % [id, center]
		var hit := _floor_ray(m, Vector3(center.x, 0, center.y))
		t.check(hit.get("position", Vector3.ZERO).y > 0.2, context + " is solid")
		# In the old temple this vertical ray meets the shared overhead lintel.
		if id != "ruined_temple":
			t.check(_drawn(hit.get("collider")), context + " has matching scenery")

func _exercise(m: Match, id: String, b: Breakable) -> void:
	var pid := b.pid
	var holder := b.get_parent()
	var at := b.global_position
	var mark := b.foot
	var bot_count := m._map_obs.size()
	var falling := b.has_meta("map_fall")
	var rock := b.has_meta("map_rock")
	var context := "%s #%d %s" % [id, pid, b.model if b.model != "" else b.kind]
	var tag := "FallRemains_%d" % pid
	var hit := _floor_ray(m, at)
	t.eq(hit.get("collider"), b, context + " has a real world collider")
	t.check(m._map_obs.has(mark) and _drawn(b.visual), context + " has art and bot cover")
	var contact := at + Vector3.UP * 0.7
	var before := b.hp
	t.check(not b.struck(contact, 5.0, Vector3.RIGHT) and b.hp == before, context + " ignores a tap")
	t.check(b.struck(contact, 48.0 if rock else 10.0, Vector3.RIGHT), context + " accepts a chip")
	await _steps(2)
	if not t.check(is_instance_valid(b) and not b.broken and b.hp > 0 and b.hp < before, context + " survives a chip"):
		return
	t.check(_drawn(b) and m._map_obs.has(mark), context + " damaged cover still exists")
	t.check(b.collision_layer & VoxelPart.LAYER_WORLD != 0, context + " still collides")
	if rock:
		var lower := _floor_ray(m, at)
		t.check(lower.get("collider") == b and lower.position.y < hit.position.y, context + " loses only the top")
		t.check(_drawn(b.visual.get_node_or_null("RockChips")), context + " sheds visible gravel")
		await _steps(46)
		t.check(not b.visual.get_node("RockCap").visible and _drawn(b.visual.get_node("RockBase")), context + " base remains")
		b.struck(contact, 48.0, Vector3.RIGHT)
		await _steps(46)
		var base := _floor_ray(m, at)
		t.check(base.get("collider") == b and base.position.y < lower.position.y, context + " base has its own reduced collision")
		t.check(not b.visual.get_node("RockMiddle").visible and _drawn(b.visual.get_node("RockBase")), context + " loses the middle band")
	# The first marked tree/column has room for a warned fall. Hit the
	# other during the protected opening to exercise an immediate crumble.
	m.time = 6.0 if pid != 1 else 1.0
	var pieces := Breakable.pieces.duplicate()
	t.check(b.struck(contact, 140.0, Vector3.RIGHT), context + " accepts the final hit")
	if falling and pid != 1:
		var terrain = m._evolution_terrain
		t.eq(terrain.event.get("phase"), "warn", context + " warns before falling")
		if terrain.event.get("phase") == "warn":
			terrain.advance(m, terrain.left * 0.5)
			t.check(_drawn(b) and _floor_ray(m, at).get("collider") == b and m._map_obs.has(mark), context + " stays solid through the warning")
			terrain.advance(m, terrain.left + 0.01)
			terrain.advance(m, 0.25)
			terrain.advance(m, 0.30)
	elif falling:
		t.check(b.broken, context + " clears immediately without a warning")
	await _steps(4)
	t.check(ArenaMap.breakable(m.arena, pid) == null and not is_instance_valid(b), context + " is removed")
	t.eq(m.props_gone.count(pid), 1, context + " single removal in match state")
	var ray := _floor_ray(m, at)
	if id == "twilight_forest":
		var tree := holder.get_node(tag)
		t.check(not m._map_obs.has(mark) and m._map_obs.size() >= bot_count, context + " replaces the original footprint with the stump")
		t.check(ray.get("collider") == tree.get_node("Root") and ray.position.y < 1.1, context + " the remaining wood is solid and short")
		t.check(_drawn(tree.get_node("Root")) and _drawn(tree.get_node("FallenTrunk")), context + " visible stump and falling crown")
		return
	t.check(not m._map_obs.has(mark) and m._map_obs.size() == bot_count - 1, context + " clears exactly its own bot footprint")
	t.check(ray.get("collider") == m.arena.get_node("Ground"), context + " leaves no phantom collider")
	if falling or rock:
		var remains := holder.get_node_or_null(tag)
		t.check(_drawn(remains), context + " leaves visible remains")
		if remains:
			t.check(remains.global_position.distance_to(at) < 0.1, context + " debris sits at the base")
			t.check(remains.find_children("*", "CollisionObject3D", true, false).is_empty(), context + " remains do not block the lane")
	else:
		var released := 0
		for piece in Breakable.pieces:
			if not pieces.has(piece) and _drawn(piece):
				released += 1
		t.check(released > 1, context + " releases visible rubble")

func test_drawn_courts_keep_props_and_clear_destroyed_cover() -> void:
	for id: String in ArenaMap.training_choices() + ["ruined_temple"]:
		var m := Match.new()
		add_child(m)
		m.setup({"mode": "training", "arena": id, "props": true, "seed": 5, "headless": false,
			"training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": []})
		m.set_physics_process(false)
		m.set_process(false)
		await _steps(130)
		_loose(m, id)
		_fixed(m, id)
		var all := ArenaMap.breakables_of(m.arena)
		t.eq(all.size(), COUNTS.get(id, 0), id + " expected breakables")
		for prop in all:
			if t.check(is_instance_valid(prop), id + " prop present before hit"):
				await _exercise(m, id, prop)
		if ArenaMap.is_evolution(id) and not all.is_empty():
			# Check again after the original art has cleared, so a transient
			# dust burst or a still-falling object cannot satisfy this test.
			await _steps(310)
			var holder: Node = m._evolution_terrain.holder
			for pid in all.size():
				var name_ := "Root/Stump/Timber" if id == "twilight_forest" else "Rubble"
				var debris := holder.get_node_or_null("FallRemains_%d/%s" % [pid, name_]) as MultiMeshInstance3D
				t.check(_drawn(debris) and debris.multimesh.instance_count > 8, "%s #%d keeps persistent visible debris" % [id, pid])
		_fixed(m, id)
		print("COURT %s: %d loose props, %d breakables" % [id, MapProps.places(id).size(), all.size()])
		m.queue_free()
		await _steps(3)
