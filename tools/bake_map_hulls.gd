extends SceneTree
## After importing changed *_chunks.glb files, run from the project root
## godot --headless --path . --script res://tools/bake_map_hulls.gd
## These are the same convex hulls Breakable would build during a bout.

const ART := "res://art/voxel/"

func _initialize() -> void:
	var hulls := {}
	var sources := ResourceLoader.list_directory(ART)
	sources.sort()
	for file in sources:
		if not file.ends_with("_chunks.glb"):
			continue
		var scene := load(ART + file) as PackedScene
		if scene == null:
			push_error("Import " + file + " before baking.")
			quit(1)
			return
		var root := scene.instantiate()
		var model := file.trim_suffix("_chunks.glb")
		for part in root.get_children():
			if part is MeshInstance3D:
				var shape := part.mesh.create_convex_shape(true, true) as ConvexPolygonShape3D
				if shape != null:
					hulls[model + "/" + String(part.name)] = [hash(part.mesh.get_faces()), shape.points]
		root.free()
	if hulls.is_empty():
		push_error("Import the voxel models before baking.")
		quit(1)
		return
	var output := Resource.new()
	output.set_meta("hulls", hulls)
	var error := ResourceSaver.save(output, ART + "chunk_hulls.res", ResourceSaver.FLAG_COMPRESS)
	print("Baked %d chunk hulls (%s)" % [hulls.size(), error_string(error)])
	quit(error)
