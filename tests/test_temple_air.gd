extends Node
var t

func test_temple_accents_use_existing_fire_positions_without_more_lights_or_bodies() -> void:
	for id in ["temple", "ruined_temple"]:
		for draw in [true, false]:
			var a := Arena.new()
			add_child(a)
			a.build(id, draw, "evening")
			var fx := a.get_node_or_null("TempleAir")
			if not draw:
				t.check(fx == null, "no smoke or flame batches in simulation")
				a.queue_free()
				continue
			if not t.check(is_instance_valid(fx), "temple has a visual accent layer"):
				return
			t.check(fx.find_children("*", "CollisionObject3D", true, false).is_empty(), "art cannot change collision")
			t.check(fx.find_children("*", "Light3D", true, false).is_empty(), "existing light balance stays intact")
			t.check(a.torches.size() >= 8, "fire locations available")
			for title in ["Hearth", "Incense"]:
				var batch: MultiMeshInstance3D = fx.get_node(title)
				t.check(batch.multimesh.instance_count % a.torches.size() == 0, "each fire gets the same budget")
				t.eq(batch.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no particle shadows")
			if id == "ruined_temple":
				var dust := fx.get_node("MarbleDust") as MultiMeshInstance3D
				t.check(not dust.visible, "no false warning at rest")
				fx.impact(Vector2(-3.1, 1.2), Vector2(-3.1, 5.45), 0.38)
				t.check(dust.visible and dust.position.is_equal_approx(Vector3(-3.1, 0, 1.2)), "dust follows the actual collapse")
				t.check((dust.material_override.get_shader_parameter("axis") as Vector2).is_equal_approx(Vector2(0, 4.25)), "same direction as the column")
				for i in 140:
					await get_tree().physics_frame
				t.check(not dust.visible, "dust clears again")
			else:
				t.check(not fx.has_node("MarbleDust"), "no falling column cue in the original court")
			a.queue_free()
			await get_tree().process_frame
