extends Node
## Keep the real drawn trunk alive during the fall, even when hazards are
## forbidden, then retain shallow debris when the original collision is gone.
var t

func _grove(role := "local") -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "role":role, "arena":"twilight_forest", "seed": 11,
		"decrees":[], "hazards":[], "training":{"enemy":"none", "respawn":false}})
	m.set_physics_process(false)
	m.set_process(false)
	return m

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _remains(holder: Node3D, pid: int) -> void:
	var stump := holder.get_node_or_null("FallRemains_%d" % pid)
	if t.check(is_instance_valid(stump), "a cut base stays after the impact"):
		var chips := stump.get_node("Splinters") as MultiMeshInstance3D
		t.check(chips.is_visible_in_tree() and chips.multimesh.instance_count > 12, "the stump and bark chips are drawn")
		t.check(stump.find_children("*", "CollisionObject3D", true, false).is_empty(), "no invisible obstacles")

func test_opening_hit_animates_locally_and_on_the_guest_without_a_new_hazard() -> void:
	var m := _grove()
	var guest := _grove("guest")
	var prop := ArenaMap.breakable(m.arena, 0)
	var original := prop.visual
	var copy := ArenaMap.breakable(guest.arena, 0).visual
	var holder := prop.get_parent()
	var before := m._map_obs.size()
	m.time = 1.0
	prop.struck(prop.global_position + Vector3.UP, 140.0, Vector3.RIGHT)
	guest.guest_message("mapb", {"k":"section", "map":"twilight_forest", "row":prop.map_state()})
	t.check(m._evolution_terrain.event.is_empty(), "the opening seconds still have no hazardous fall")
	await _frames(53)
	t.eq(m._map_obs.size(), before - 1, "the original blocker was released")
	for tree in [original, copy]:
		if t.check(is_instance_valid(tree), "tree was detached, not deleted by the hit"):
			t.check(tree.is_visible_in_tree() and absf(tree.rotation.x) > 0.2, "the trunk is toppling")
	await _frames(260)
	t.check(not is_instance_valid(original) and not is_instance_valid(copy), "both trees have settled")
	_remains(holder, 0)
	_remains(guest._evolution_terrain.holder, 0)
	m.queue_free()
	guest.queue_free()
	await _frames(2)

func test_warned_tree_follows_the_lane_and_late_join_only_sees_debris() -> void:
	var m := _grove()
	m.time = 7.0
	var area = m._evolution_terrain
	var prop := ArenaMap.breakable(m.arena, 0)
	var art := prop.visual
	var base := prop.global_position
	prop.struck(base + Vector3.UP, 140.0, Vector3.RIGHT)
	t.eq(area.event.get("phase"), "warn", "warning and collision precede the fall")
	area.advance(m, 1.1)
	t.check(not prop.broken and art.is_visible_in_tree() and art.rotation.length() > 0.05, "a visible lean during warning")
	area.advance(m, 0.11)
	area.advance(m, 0.35)
	t.eq(area.event.get("phase"), "active", "fall in progress")
	var target: Vector2 = (area.event.to - area.event.at).normalized()
	var up := art.global_basis.y
	t.check(Vector2(up.x, up.z).dot(target) > 0.5 and up.y > 0.0, "the tree rotates into the actual marked lane")
	var row := prop.map_state()
	area.advance(m, 0.15)
	t.check(art.global_basis.y.y < 0.01 and art.is_visible_in_tree(), "the fallen tree is visible on the ground")
	var guest := _grove("guest")
	var copy := ArenaMap.breakable(guest.arena, 0).visual
	guest.guest_message("mapb_all", {"map":"twilight_forest", "sections":[row], "terrain":area.packet()})
	await _frames(3)
	t.check(not is_instance_valid(copy), "a late join does not replay a past impact")
	_remains(guest._evolution_terrain.holder, 0)
	_remains(area.holder, 0)
	m.queue_free()
	guest.queue_free()
	await _frames(2)
