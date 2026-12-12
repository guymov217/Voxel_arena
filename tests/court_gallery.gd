extends Node3D
## Matched views of the actual arenas. Launch with tools/court_gallery.sh,
## which isolates the profile and provides an empty output directory.

func _ready() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out) or DisplayServer.get_name() == "headless":
		push_error("Use tools/court_gallery.sh with a display or Xvfb")
		get_tree().quit(2)
		return
	var ids := ["colosseum", "temple"] + ArenaMap.EVOLUTION_MAPS
	if OS.has_environment("COURT_ONLY"):
		var selection := Array(OS.get_environment("COURT_ONLY").split(",", false))
		if selection.is_empty() or not selection.all(func(id): return ids.has(id)):
			push_error("Unknown court selection")
			get_tree().quit(2)
			return
		ids = selection
	Save.data.settings.quality = "low"
	Save.data.settings.aa = "off"
	var camera := Camera3D.new()
	add_child(camera)
	camera.far = 180.0
	camera.make_current()
	for id: String in ids:
		var arena := Arena.new()
		add_child(arena)
		arena.build(id, true, ArenaMap.sky_of(id))
		var h := ArenaMap.half_of(id)
		camera.fov = 63.0
		camera.position = Vector3(h.x * 0.67, h.y * 0.92 + 2.3, h.y * 0.67)
		camera.look_at(Vector3(-h.x * 0.07, 0.4, -h.y * 0.08), Vector3.UP)
		if not await _capture(out.path_join(id + ".png")):
			return
		camera.fov = CameraRig.FOV
		camera.position = Vector3(-h.x * 0.70, 2.35, h.y * 0.38)
		camera.look_at(Vector3(h.x * 0.55, 1.87, -h.y * 0.24), Vector3.UP)
		if not await _capture(out.path_join(id + "_inside.png")):
			return
		print("COURT ", id, " cover=", ArenaMap.obstacles_of(arena).size(), " saved both views")
		arena.queue_free()
		await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()

func _capture(path: String) -> bool:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		push_error("Could not save " + path + " (" + error_string(err) + ")")
		get_tree().quit(1)
	return err == OK
