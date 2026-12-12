extends Node3D
## Photograph the actual arenas for the gate. Keep a clear foreground for the
## live fighters, and reserve the top of the frame for the arena name.
const SHOTS := {
	"twilight_forest": [Vector3(-2.6, 1.58, -1.3), Vector3(13, 1.54, -3.4), 51.0],
	"temple": [Vector3(7.1, 1.68, -5.7), Vector3(1.7, 1.69, 7.6), 54.0],
	"marsh": [Vector3(1.8, 1.65, 2.2), Vector3(16.2, 1.25, 4.2), 46.0],
	"frozen_lake": [Vector3(0.4, 1.62, 1.3), Vector3(15, 1.36, 6.4), 47.0],
	"dragon_lair": [Vector3(4.0, 1.73, -1.8), Vector3(22.8, 2.1, -1.5), 47.0],
	"lava_cave": [Vector3(2.6, 1.76, -3.3), Vector3(4.0, 2.1, 12.8), 51.0],
	"ruined_temple": [Vector3(-11.9, 1.4, 4.94), Vector3(9.35, 1.25, -3.15), 49.0],
}

func _ready() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out) or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	var ids := SHOTS.keys()
	if OS.has_environment("COURT_ONLY"):
		ids = Array(OS.get_environment("COURT_ONLY").split(",", false))
		if ids.is_empty() or not ids.all(func(id): return SHOTS.has(id)):
			get_tree().quit(2)
			return
	Save.data.settings.quality = "low"
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	for id: String in ids:
		var arena := Arena.new()
		add_child(arena)
		arena.build(id, true, ArenaMap.sky_of(id))
		var shot: Array = SHOTS[id]
		camera.fov = shot[2]
		camera.position = shot[0]
		camera.look_at(shot[1], Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		if picture.save_jpg(out.path_join(id + ".jpg"), 0.95) != OK:
			get_tree().quit(1)
			return
		print("COURT ", id, " backdrop ", picture.get_size())
		arena.queue_free()
		await get_tree().process_frame
	get_tree().quit()
