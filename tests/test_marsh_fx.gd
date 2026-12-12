extends Node

const Layout := preload("res://scripts/game/evolution_arenas.gd")
const Marsh := preload("res://scripts/game/marsh_fx.gd")
var t

func test_water_matches_gameplay_and_headless_skips_all_effects() -> void:
	for draw in [false, true]:
		var arena := Arena.new()
		add_child(arena)
		arena.build("marsh", draw, ArenaMap.sky_of("marsh"))
		var map := arena.get_node("Map_marsh")
		t.eq(map.has_node("MarshFX"), draw, "the presentation is local")
		var pools := []
		for child in map.get_children():
			if child is MeshInstance3D and child.material_override is ShaderMaterial and child.material_override.shader == preload("res://shaders/marsh_water.gdshader"):
				var size: Vector2 = child.mesh.size
				var center := Vector2(child.position.x, child.position.z)
				pools.append(Rect2(center - size * 0.5, size))
		var zones := Layout.water_zones()
		t.eq(pools.size(), zones.size() if draw else 0, "one plane per movement zone")
		for i in pools.size():
			t.check(pools[i].is_equal_approx(zones[i]), "visible shore matches the surface boundary")
		if draw and DisplayServer.get_name() != "headless" and RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
		arena.queue_free()

func test_wading_and_recycling_in_training() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "arena": "marsh", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": []})
	m.set_physics_process(false)
	var terrain = m.arena.get_meta("evolution_terrain")
	var fx: Marsh = m.arena.get_node("Map_marsh/MarshFX")
	var rings: MultiMesh = fx.get_node("Ripples").multimesh
	var spray: MultiMesh = fx.get_node("Spray").multimesh
	var f: Fighter = m.me.f
	m.tick = 5
	f.on_ground = true
	f.teleport(Vector3(0, 0, Layout.DRY_Z), true)
	terrain.advance(m, 0.04)
	t.eq(rings.visible_instance_count, 0, "dry paths are quiet")
	f.teleport(Vector3.ZERO, true)
	f.on_ground = false
	terrain.advance(m, 0.04)
	t.eq(rings.visible_instance_count, 0, "airborne actors skip the water")
	f.on_ground = true
	terrain.advance(m, 0.04)
	t.eq(rings.visible_instance_count, 1, "a landing actually reaches the local effect via terrain")
	t.eq(spray.visible_instance_count, Marsh.DROPS, "one shower per landing")
	terrain.advance(m, 0.04)
	t.eq(rings.visible_instance_count, 1, "standing still does not re-trigger splashes")
	# A short step only registers after the foot actually comes down.
	var foot: VoxelPart = f.by_name.shinL
	var rest := foot.global_position.y
	foot.global_position.y += 0.48
	f.teleport(Vector3(0.4, 0, 0))
	terrain.advance(m, 0.04)
	t.eq(rings.visible_instance_count, 1, "a raised foot makes no ripple")
	foot.global_position.y = rest
	terrain.advance(m, 0.04)
	t.eq(rings.visible_instance_count, 2, "a planted foot creates its own ripple")
	# The dummy renderer discards per-instance transforms.
	if DisplayServer.get_name() != "headless":
		var mark := rings.get_instance_transform(1).origin
		var sole: Vector3 = f.soles()[0][1]
		t.check(Vector2(mark.x, mark.z).is_equal_approx(Vector2(sole.x, sole.z)), "ripple %s centered at the planted foot %s" % [mark, sole])
	for i in Marsh.CAPACITY * 2:
		f.teleport(Vector3(2 if i % 2 == 0 else -2, 0, 0), true)
		terrain.advance(m, 0.04)
	t.eq(rings.visible_instance_count, Marsh.CAPACITY, "continued movement reuses a bounded pool")
	t.eq(spray.visible_instance_count, Marsh.CAPACITY * Marsh.DROPS, "spray is bounded too")
	fx._process(1.1)
	t.eq(rings.visible_instance_count + spray.visible_instance_count, 0, "faded wakes disappear")
	t.check(not fx.is_processing(), "idle water has no CPU animation")
	if DisplayServer.get_name() != "headless" and RenderingServer.render_loop_enabled:
		await RenderingServer.frame_post_draw
	m.queue_free()
