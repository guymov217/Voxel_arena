extends Node
## Exercise the same map builds and event packets that a viewing guest receives.

const Wilderness := preload("res://scripts/game/wilderness_fx.gd")
const Geometry := preload("res://scripts/game/evolution_arenas.gd")
var t

func _arena(id: String, draw := true) -> Arena:
	var a := Arena.new()
	add_child(a)
	a.build(id, draw, ArenaMap.sky_of(id))
	return a

func test_no_weather_batches_in_physics_only_matches() -> void:
	for id in ["twilight_forest", "frozen_lake"]:
		var a := _arena(id, false)
		Wilderness.install(a)
		t.check(not a.has_node("Map_%s/WildernessFX" % id), "no hidden particles on the host")
		a.free()

func test_ice_follows_host_clock_survives_join_and_clears_cancelled_cracks() -> void:
	var a := _arena("frozen_lake")
	var area = a.get_meta("evolution_terrain")
	var fx := a.get_node("Map_frozen_lake/WildernessFX")
	var guest := Match.new()
	guest.role = "guest"
	var original := fx.get_children()
	var packet := {"map": "frozen_lake", "seq": 0, "e": {}, "rough": {}, "left": 0.0}
	t.check(fx.get_node("Snow").visible, "a single running snow field")
	t.check(fx.find_children("*", "CollisionObject3D", true, false).is_empty(), "cosmetic frost cannot change movement")
	for i in Geometry.ICE_STRIPS.size():
		var p: Vector2 = Geometry.ICE_STRIPS[i].get_center()
		var patch: MeshInstance3D = fx.get_node("Fracture%d" % i)
		var chips: MultiMeshInstance3D = fx.get_node("IceChips%d" % i)
		var mat := patch.material_override as ShaderMaterial
		t.check(not patch.visible and not chips.visible, "untouched ice")
		packet.e = {"kind": "ice", "phase": "warn", "strip": i, "at": p}
		packet.seq += 1
		packet.left = 0.75
		area.apply_packet(guest, packet, false)
		t.check(patch.is_visible_in_tree() and not mat.get_shader_parameter("settled"), "late warning visible without grip")
		t.eq(mat.get_shader_parameter("progress"), 0.5, "crack growth starts at the packet time")
		t.eq(Vector2(patch.position.x, patch.position.z), p, "frost centre matches the runner's strip")
		t.check(is_equal_approx(patch.scale.x, area.ICE_RADIUS), "art radius matches gameplay")
		t.check(area.surface(p).y < 1.0, "warning ice is slippery")
		area.left = 0.0
		area._draw_step()
		t.check(not patch.visible, "expired warning is hidden while awaiting confirmation")
		packet.seq += 1
		packet.e = {}
		packet.left = 0.0
		area.apply_packet(guest, packet, false)
		t.check(not patch.visible and not chips.visible, "cancelled cracks produce no chips or rough patch")
		var live := i == 1
		if live:
			packet.seq += 1
			packet.e = {"kind": "ice", "phase": "warn", "strip": i, "at": p}
			packet.left = 0.15
			area.apply_packet(guest, packet, false)
		packet.seq += 1
		packet.e = {}
		packet.left = 0.0
		packet.rough[i] = p
		area.apply_packet(guest, packet, live)
		t.check(patch.visible and mat.get_shader_parameter("settled"), "both a live confirmation and a snapshot restore the fractured grip patch")
		t.eq(chips.visible, live, "only a live fracture throws chips")
		t.eq(area.surface(p), Vector2.ONE, "the illustrated patch has traction")
		t.check(area.surface(p + Vector2.RIGHT * (area.ICE_RADIUS + 0.02)).y < 1.0, "the adjacent surface stays slippery")
	t.check(fx.get_node("Fracture0").visible and fx.get_node("Fracture1").visible, "both patches persist")
	Wilderness.install(a)
	t.eq(fx.get_children(), original, "no allocation on subsequent events or reinstallation")
	guest.free()
	a.free()

func test_tree_crown_sheds_only_on_real_motion_and_litter_at_contact() -> void:
	var a := _arena("twilight_forest")
	var fx = a.get_node("Map_twilight_forest/WildernessFX")
	var original: Array = fx.get_children()
	t.check(fx.get_node("WindLeaves").visible and not fx.is_processing(), "ambient wind is entirely shader-driven")
	for i in Geometry.FOREST_MARKED.size():
		var prop := ArenaMap.breakable(a, i)
		var tree = prop.timber
		var canopy: MultiMeshInstance3D = fx.get_node("Canopy%d" % i)
		var litter: MultiMeshInstance3D = fx.get_node("Litter%d" % i)
		var point := prop.global_position + Vector3.UP
		prop.struck(point, 14.0, Vector3.RIGHT)
		t.check(not canopy.visible and not litter.visible and not fx.is_processing(), "loose wood alone never shakes the whole canopy")
		prop.struck(point, 140.0, Vector3.RIGHT)
		var shaft: RigidBody3D = tree.log
		t.check(is_instance_valid(shaft) and fx.is_processing(), "the actual detached shaft wakes the effect")
		# Seek the real shaft through three poses without depending on draw rate.
		shaft.freeze = true
		fx._process(0.01)
		t.check(not canopy.visible and not litter.visible, "upright crown")
		shaft.rotation.z = -0.98
		fx._process(0.01)
		t.check(canopy.visible and not litter.visible, "falling crown sheds its own leaves")
		t.check(canopy.global_position.distance_to(shaft.get_node("Crown").global_position) < 0.8, "emission follows the crown")
		shaft.rotation.z = -PI * 0.5
		shaft.position.y = 0.45
		fx._process(0.01)
		t.check(litter.visible and not fx.is_processing(), "litter lifts near ground, monitoring stops")
		t.check(litter.position.y < 0.1, "litter is kicked up at floor level")
	t.eq(fx.get_children(), original, "both trees used their preallocated batches")
	a.free()
