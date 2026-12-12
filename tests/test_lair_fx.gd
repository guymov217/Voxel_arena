extends Node

const Lair := preload("res://scripts/game/lair_fx.gd")
var t

func test_lair_effects_dress_only_the_visual_keep() -> void:
	var sim := Arena.new()
	add_child(sim)
	sim.build("dragon_lair", false, ArenaMap.sky_of("dragon_lair"))
	t.check(not sim.has_node("Map_dragon_lair/LairFX"), "physics-only keep has no fire or dust")
	Save.data.settings.quality = "high"
	var keep := Arena.new()
	add_child(keep)
	keep.build("dragon_lair", true, ArenaMap.sky_of("dragon_lair"))
	t.eq(ArenaMap.obstacles_of(keep), ArenaMap.obstacles_of(sim), "the open landing ground is unchanged")
	var fx := keep.get_node("Map_dragon_lair/LairFX")
	t.eq(fx.find_children("*", "MultiMeshInstance3D", true, false).size(), 3, "fire, wind and talons are batched")
	t.eq(fx.find_children("*", "CollisionObject3D", true, false).size(), 0, "scorches are cosmetic")
	var lights := fx.find_children("*", "OmniLight3D", true, false)
	t.eq(lights.size(), Lair.BREACHES.size(), "each burning parapet lights its stonework")
	for light: OmniLight3D in lights:
		t.check(not light.shadow_enabled and light.position.y > 3.0, "no shadow passes or flame sources in the fighting area")
	sim.free()
	keep.free()

func test_lair_low_quality_and_reduced_flashes() -> void:
	var root := Node3D.new()
	add_child(root)
	Lair.install(root)
	t.eq(root.get_child_count(), 0, "other themes receive no parapet effect")
	var holder := Node3D.new()
	holder.name = "Map_dragon_lair"
	root.add_child(holder)
	Save.data.settings.quality = "low"
	Save.data.settings.reduced_flashes = true
	Lair.install(root)
	Lair.install(root)
	t.eq(holder.get_child_count(), 1, "redressing the same keep never doubles the fire")
	var fx := holder.get_node("LairFX")
	t.eq(fx.find_children("*", "OmniLight3D", true, false).size(), 0, "low tier avoids extra lights")
	var fire: MultiMeshInstance3D = fx.get_node("ParapetFires")
	t.check(fire.material_override.get_shader_parameter("reduced"), "reduced flashes dims the fire")
	t.check(fire.multimesh.instance_count <= 150, "the low tier caps airborne voxels")
	root.free()
