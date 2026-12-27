extends Node
## SHOT_DIR=/tmp/cuts godot --disable-render-loop --fixed-fps 60 --resolution 1280x720 -- --probe tissue_sections --keep-window
## Diagnostic cut, not a combat hit. Remove the same physical indices on both builds.
const Blows := preload("res://tests/tissue_blows.gd")
var out := OS.get_environment("SHOT_DIR")
var cam := Camera3D.new()

func _ready() -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	get_tree().paused = true
	Physique.forced = "human"
	seed(77)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("324858")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.87,.90,1.)
	env.ambient_light_energy = .72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36,65,0)
	sun.light_energy = 1.05
	add_child(sun)
	add_child(cam)
	cam.make_current()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	for name_ in ["bull", "wolf", "gorilla", "hydra", "cerberus"]:
		var b := Beast.new()
		add_child(b)
		b.build_beast(name_, Vector3.ZERO, 0., {"seed":77})
		for p in b.parts:
			p.freeze = true
		var t := b.torso
		var aim := t.global_position
		if OS.get_environment("TISSUE_WOUND") == "1":
			var start := t.alive_count
			cam.size = t.half_ext.z * 1.34
			aim += Vector3(.02, .77 * t.half_ext.y, -.055 * t.half_ext.z)
			cam.global_position = aim + Vector3(3,7,.1)
			cam.look_at(aim)
			for i in 5:
				Blows.strike(b, i)
				if i in [1,4]:
					print("BACK ", name_, " lost=", start - t.alive_count)
					await _shot("bull_blow_" + str(i + 1))
			b.free()
			break
		cam.size = maxf(t.half_ext.y * 3.2, t.half_ext.z * 1.8)
		cam.global_position = aim + Vector3(7,.12,.15)
		cam.look_at(aim)
		await _shot(name_ + "_whole")
		var n := 0
		for p: VoxelPart in b.parts:
			var drop := []
			var local := p.local_positions()
			for i in local.size():
				if (p.global_transform * local[i]).x > .00001:
					drop.append(i)
			n += p.remove_voxels(drop, false, false).size()
		print("CUT ", name_, " removed=", n)
		await _shot(name_ + "_cut")
		b.free()
	get_tree().paused = false
	get_tree().quit()

func _shot(label: String) -> void:
	for i in 3:
		await get_tree().process_frame
	RenderingServer.force_draw(true)
	var pic := get_viewport().get_texture().get_image()
	if pic.save_png(out.path_join(label + ".png")) != OK:
		push_error("Could not save " + label)
	print("SHOT ", label)
