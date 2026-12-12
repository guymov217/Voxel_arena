extends Node
## Exercise the rendered arena even under Godot's headless driver.

const Geometry := preload("res://scripts/game/evolution_arenas.gd")
var t

func _arena(draw: bool) -> Arena:
	var arena := Arena.new()
	add_child(arena)
	arena.build("lava_cave", draw, ArenaMap.sky_of("lava_cave"))
	return arena

func test_vent_fx_follow_the_packet_clock_and_clear_on_cancellation() -> void:
	var arena := _arena(true)
	var terrain = arena.get_meta("evolution_terrain")
	var fx := arena.get_node("Map_lava_cave/LavaFX")
	var burst: Node3D = fx.get_node("Eruption")
	var rock: MultiMeshInstance3D = burst.get_node("FallingBasalt")
	var pool: MultiMeshInstance3D = burst.get_node("HotGround")
	var openings: MultiMeshInstance3D = fx.get_node("VentMouths")
	var guest := Match.new()
	guest.role = "guest"
	var packet := {"map": "lava_cave", "seq": 0, "rough": {}, "e": {}, "left": 0.0}
	t.check(not burst.visible, "the vent starts dormant")
	t.eq(burst.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "events never slide across the arena from the previous opening")
	t.eq(openings.multimesh.instance_count, Geometry.LAVA_VENTS.size(), "all scheduled openings have art")
	t.eq(pool.multimesh.mesh.size.x, Geometry.VENT_RADIUS * 2.0, "the rim has the gameplay diameter")
	var original := burst.get_children()
	for i in Geometry.LAVA_VENTS.size():
		var p: Vector2 = Geometry.LAVA_VENTS[i]
		packet.e = {"kind": "lava", "at": p, "phase": "warn"}
		packet.left = 0.85
		packet.seq += 1
		terrain.apply_packet(guest, packet, false)
		t.eq(burst.position, Vector3(p.x, 0, p.y), "warning is at the correct vent")
		var world := pool.global_transform * pool.multimesh.get_instance_transform(0)
		var size: Vector2 = pool.multimesh.mesh.size
		for axis in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var rim: Vector3 = world * (axis * Vector3(size.x, 0.0, size.y) * 0.5)
			t.check(is_equal_approx(Vector2(rim.x, rim.z).distance_to(p), Geometry.VENT_RADIUS), "world-space warning matches the hazard")
		t.check(rock.is_visible_in_tree() and rock.position.y < 9.0, "late warning already in flight")
		t.eq(terrain.surface(p), Vector2.ONE, "the warning is safe")
		var in_flight := rock.transform
		terrain.left = 0.42
		terrain._draw_step()
		t.check(rock.position.y < in_flight.origin.y and rock.basis != in_flight.basis, "rock drops and tumbles")
		packet.seq += 1
		packet.e = {}
		terrain.apply_packet(guest, packet, false)
		t.check(not burst.visible, "cancelling the warning removes the flash, rock, smoke and marker")
		packet.e = {"kind": "lava", "at": p, "phase": "active"}
		packet.left = 1.75
		packet.seq += 1
		terrain.apply_packet(guest, packet, false)
		t.check(burst.visible and not rock.visible, "late active event skips the flight")
		t.eq(pool.material_override.get_shader_parameter("age"), 0.25, "pool seeks directly to the correct age")
		t.check(is_equal_approx(terrain.surface(p).x, Geometry.MARSH_SLOW), "the lit surface slows runners")
		t.eq(terrain.surface(p + Vector2.RIGHT * (Geometry.VENT_RADIUS + 0.01)), Vector2.ONE, "outside the rim is safe")
		terrain.left = 0.0
		terrain._draw_step()
		t.check(not burst.visible, "even a guest waiting for the next packet sees the hazard expire")
	t.eq(burst.get_children(), original, "the same batches and light serve every event")
	guest.free()
	arena.free()

func test_render_profiles_have_independent_vents() -> void:
	var first := _arena(true)
	var sim := _arena(false)
	t.check(not sim.has_node("Map_lava_cave/LavaFX"), "physics-only games allocate no lava visuals")
	Save.data.settings.reduced_flashes = true
	var second := _arena(true)
	var first_fx := first.get_node("Map_lava_cave/LavaFX")
	var second_fx := second.get_node("Map_lava_cave/LavaFX")
	var active := {"kind":"lava", "at":Geometry.LAVA_VENTS[1], "phase":"active"}
	first_fx.show_event(active, 2.0)
	second_fx.show_event(active, 0.98)
	var a: OmniLight3D = first_fx.get_node("Eruption/Radiance")
	var b: OmniLight3D = second_fx.get_node("Eruption/Radiance")
	var plume_a: MultiMeshInstance3D = first_fx.get_node("Eruption/Ash")
	var plume_b: MultiMeshInstance3D = second_fx.get_node("Eruption/Ash")
	t.eq(plume_a.material_override.get_shader_parameter("age"), 0.0, "the first eruption's clock is independent")
	t.check(plume_b.material_override.get_shader_parameter("reduced"), "reduced flashes propagates to animated dust")
	second_fx.seek(2.0)
	t.check(b.light_energy < a.light_energy and not b.shadow_enabled, "reduced flash lowers the impact light")
	first.free()
	second.free()
	sim.free()
