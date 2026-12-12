extends Node
## Exercise the art path even with Godot's dummy renderer. No menu or save required.

const Landscape := preload("res://scripts/game/court_wilderness.gd")
const Stars := "res://art/sky/night_stars.jpg"
var t

func _settle() -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while VoxelArt._loading != "" or Landscape._task != -1:
		if Time.get_ticks_msec() >= deadline:
			t.check(false, "the preview jobs finish")
			return
		await get_tree().process_frame

func test_switching_and_cancelling_preview() -> void:
	var count := get_child_count()
	var templates := VoxelArt._templates.size()
	ArenaMap.prefetch("temple")
	ArenaMap.prefetch("hippodrome")
	ArenaMap.prefetch("frozen_lake")
	ArenaMap.prefetch("marsh")
	await _settle()
	t.eq(get_child_count(), count, "a preview has no scene instances")
	t.eq(VoxelArt._templates.size(), templates, "no templates are instantiated by the loader")
	t.check(Landscape._banks.has("marsh"), "latest court wins")
	t.check(not VoxelArt._preview.has(VoxelArt.DIR + "temple_floor.glb"), "discarded unneeded temple")
	if Arena.imported(Stars):
		t.check(VoxelArt._preview.get(Stars) is Texture2D, "selected resource ready")
		t.check(Arena.load_texture(Stars) == VoxelArt._preview[Stars], "the arena reuses the prefetch")
	ArenaMap.prefetch("twilight_forest")
	ArenaMap.prefetch("colosseum")
	ArenaMap.prefetch("")
	await _settle()
	t.check(VoxelArt._preview.is_empty(), "abandoned preview releases its imports")
	t.check(not get_tree().process_frame.is_connected(Landscape._poll), "no polling after cancellation")

func test_enter_immediately_then_reenter() -> void:
	var id := "twilight_forest"
	var spec: Dictionary = ArenaMap.Evolution.MAPS[id]
	ArenaMap.prefetch(id)
	var first := Node3D.new()
	var next := Node3D.new()
	add_child(first)
	add_child(next)
	Landscape.build(first, spec, id)
	Landscape.build(next, spec, id)
	var first_mesh: MeshInstance3D = first.get_node("WildernessScenery/ContinuousVoxelBanks")
	var next_mesh: MeshInstance3D = next.get_node("WildernessScenery/ContinuousVoxelBanks")
	t.check(first_mesh != next_mesh and first_mesh.mesh == next_mesh.mesh, "same bank mesh, fresh instances")
	for holder in [first, next]:
		ArenaMap.Evolution._tree(holder, 5.6, spec, true, 10)
	var tree: MultiMeshInstance3D = first.get_node("TrunkAndCanopy")
	var other: MultiMeshInstance3D = next.get_node("TrunkAndCanopy")
	tree.visible = false
	t.check(other.visible and tree.multimesh == other.multimesh, "falling trees keep separate state")
	first.free()
	next.free()
	ArenaMap.prefetch("")
	await _settle()

func test_baked_shape_and_changed_mesh_fallback() -> void:
	var model := "low_wall"
	var pieces := VoxelArt.make(model + "_chunks")
	var part := pieces.get_child(0) as MeshInstance3D
	var actual := Breakable._shape_of(part, model) as ConvexPolygonShape3D
	var entry: Array = Breakable._hulls[model + "/" + String(part.name)]
	t.eq(entry[0], hash(part.mesh.get_faces()), "the bake matches this model")
	t.check(actual.points == entry[1], "the baked hull is used intact")
	var expected := part.mesh.create_convex_shape(true, true) as ConvexPolygonShape3D
	t.check(actual.points == expected.points, "matches the original hull")
	part.mesh = BoxMesh.new()
	var rebuilt := Breakable._shape_of(part, model) as ConvexPolygonShape3D
	var box := part.mesh.create_convex_shape(true, true) as ConvexPolygonShape3D
	t.check(rebuilt.points == box.points and rebuilt.points != actual.points, "a changed mesh rebuilds its own shape")
	pieces.free()

func test_dragon_lair_reuses_static_ridges() -> void:
	var scenery := preload("res://scripts/game/court_caldera.gd")
	var first := Node3D.new()
	var again := Node3D.new()
	for holder in [first, again]:
		scenery.build(holder, ArenaMap.Evolution.MAPS.dragon_lair, "dragon_lair")
	var ridge: MeshInstance3D = first.get_node("WeatheredRidgelines")
	var other: MeshInstance3D = again.get_node("WeatheredRidgelines")
	t.check(ridge != other and ridge.mesh != null and ridge.mesh == other.mesh, "one skyline mesh across return visits")
	t.check(ridge.material_override == other.material_override, "one ridge shader")
	first.free()
	again.free()
