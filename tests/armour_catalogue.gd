extends Node
## Regenerate the stock-only sheets with the game renderer. From the project root
## godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- --probe armour_catalogue --keep-window
## Reimport the four PNGs after regeneration. Never map cells by translated name.
const Catalogue = preload("res://scripts/ui/armour_preview.gd")
var studio: Thumbs
var stage: SubViewport

func _ready() -> void:
	RenderingServer.render_loop_enabled = true
	Save.reset()
	stage = SubViewport.new()
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	studio = Thumbs.new()
	add_child(studio)
	var dir := ProjectSettings.globalize_path(Catalogue.DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	for look in FineBody.BUILDS + ["strong"]:
		Physique.forced = "strong" if look == "strong" else "human"
		var f := Fighter.new()
		stage.add_child(f)
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.build(Vector3.ZERO, 0.0, {"main": "", "off": "", "armor": []}, {"name": "Catalogue", "build": look})
		for part in f.parts:
			part.freeze = true
			part.collision_layer = 0
			part.collision_mask = 0
		var rows := ceili(float(Catalogue.IDS.size()) / Catalogue.COLUMNS)
		var sheet := Image.create(Catalogue.COLUMNS * Catalogue.SIZE, rows * Catalogue.SIZE, false, Image.FORMAT_RGBA8)
		for i in Catalogue.IDS.size():
			var id: String = Catalogue.IDS[i]
			f.set_armor_pieces([id])
			var model := _piece(f, id)
			if model.get_child_count() == 0:
				push_error("Empty model " + id)
				get_tree().quit(1)
				return
			# The shared studio lights and frames the exact mesh as a transparent object.
			await studio._make({"key": id, "build": func(): return model, "rects": []})
			var img: Image = Thumbs.cache[id].get_image()
			img.convert(Image.FORMAT_RGBA8)
			if img.get_size() != Vector2i.ONE * Catalogue.SIZE or not img.get_used_rect().has_area() or Thumbs._touches_edge(img):
				push_error("Empty or clipped " + id)
				get_tree().quit(1)
				return
			var cell := Vector2i(i % Catalogue.COLUMNS, floori(float(i) / Catalogue.COLUMNS))
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), cell * Catalogue.SIZE)
		f.free()
		if sheet.save_png(dir.path_join(look + ".png")) != OK:
			get_tree().quit(1)
			return
		print("Armour catalogue ", look, " ", Catalogue.IDS.size(), " pieces")
	get_tree().quit()

## Only the selected shell, across all parts. Combat boxes include culling
## margins, so frame the actual transformed voxels of the fitted mesh.
static func _piece(f: Fighter, id: String) -> Node3D:
	var model := Node3D.new()
	for part in f.parts:
		for ad in part.get_meta("armor", []):
			if ad.id != id:
				continue
			var source: MultiMeshInstance3D = ad.shell.mi if ad.has("shell") else ad.node
			var piece := MultiMeshInstance3D.new()
			piece.multimesh = source.multimesh
			var box := AABB()
			var voxel := piece.multimesh.mesh.get_aabb()
			for i in piece.multimesh.instance_count:
				var tile: AABB = piece.multimesh.get_instance_transform(i) * voxel
				box = tile if i == 0 else box.merge(tile)
			piece.custom_aabb = box
			piece.transform = part.transform
			model.add_child(piece)
	return model
