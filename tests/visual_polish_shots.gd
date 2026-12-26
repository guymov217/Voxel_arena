extends Node
## SHOT_DIR=/tmp/shots godot --resolution 1280x720 --fixed-fps 60 --disable-render-loop \
##   -- --probe visual_polish_shots --keep-window
## Freeze the real entry animation at the same stride for lighting comparisons.
const MARK := Vector3(3.25, 0, -1.25)
var out := OS.get_environment("SHOT_DIR")
var cam := Camera3D.new()
var failed := false

func _ready() -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true
	seed(317)
	Loc.apply("en")
	Physique.forced = "human"
	Save.data.settings.physique = "human"
	Save.data.settings.quality = "high"
	Save.data.settings.aa = "msaa4"
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(4096, false)
	VoxelPart.set_ao(true)
	var m := Match.new()
	m.stage_in = false
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none"}, "seed":32,
		"sky":"noon", "arena":"colosseum", "hazards":[], "decrees":[],
		"loadout":{"main":"gladius", "off":"roundShield", "armor":["helmet","lorica","greaves","manica"]}})
	var other = m.spawn_fighter({"kind":"bot", "name":"Titus", "team":1, "skin":0xc68e5e,
		"pos":Vector3(.76,0,-.2), "yaw":.22,
		"loadout":{"main":"axe","armor":["hair_crop","manica","greaves"]}})
	add_child(cam)
	cam.make_current()
	get_tree().paused = true
	await get_tree().process_frame
	StartVeil.Entrance._stride(m.me.f, MARK + Vector3(-.68,0,0), .35, .18)
	StartVeil.Entrance._stride(other.f, MARK + Vector3(.76,0,-.2), .22, .94)
	m.fx.footprint("drag", MARK + Vector3(.05,0,1.1), -.94, 1., 2.3)
	m.fx.footprint("footL", MARK + Vector3(-.24,0,.39), .36, 1.)
	m.fx.footprint("footR", MARK + Vector3(-.19,0,.93), .36, 1.)
	get_viewport().disable_3d = false
	await _shot("hero", Vector3(.96,1.04,3.12), Vector3(0,.94,0), 40., true)
	await _shot("armour", Vector3(-.15,1.49,1.28), Vector3(-.64,1.39,.1), 46.)
	await _shot("portrait", Vector3(1.22,1.60,.92), Vector3(.77,1.52,-.10), 36.)
	await _shot("sand", Vector3(.27,.64,2.24), Vector3(-.12,.14,.53), 38.)
	m.queue_free()
	cam.queue_free()
	get_tree().paused = false
	for i in 6:
		await get_tree().process_frame
	get_tree().quit(1 if failed else 0)

func _shot(key: String, eye: Vector3, target: Vector3, fov: float, warm := false) -> void:
	cam.fov = fov
	cam.global_position = MARK + eye
	cam.look_at(MARK + target)
	cam.reset_physics_interpolation()
	# Let SceneTree flush the camera and all queued visual transforms.
	for i in 3:
		await get_tree().process_frame
	print("VIEW ", key, " ", get_viewport().get_camera_3d().global_position)
	if not cam.is_current():
		failed = true
	if warm:
		RenderingServer.force_draw(true)
	RenderingServer.force_draw(true)
	var err := get_viewport().get_texture().get_image().save_png(out.path_join(key + ".png"))
	if err != OK:
		failed = true
	print("SHOT ", key, " ", error_string(err))
