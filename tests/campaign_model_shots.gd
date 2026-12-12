extends Node3D
## A/B stills of the exact same actor, pose and lighting.
## `SHOT_DIR=/path godot --path . -- --probe campaign_model_shots`
## Optional ONLY=nemean,talos; CLASSIC=1 for the old renderer, MOTION=1 for a Nemean bout.

const TestScene := preload("res://tests/world.gd")
const BeastActor := preload("res://scripts/beast/beast.gd")
const Gladiator := preload("res://scripts/fighter/fighter.gd")
const Pose := preload("res://scripts/game/boss_pose.gd")
const Smooth := preload("res://scripts/fighter/fine_smooth.gd")

var _cam: Camera3D
var _world: TestWorld
var _out: String

func _ready() -> void:
	_out = OS.get_environment("SHOT_DIR")
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("campaign_model_shots needs SHOT_DIR and a display")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.render_loop_enabled = false
	_world = TestScene.new()
	add_child(_world)
	var on_sand := OS.get_environment("ON_SAND") == "1"
	if on_sand:
		Save.data.settings.quality = "medium"
		_world.arena.build("colosseum", true)
		_cam = Camera3D.new()
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		add_child(_cam)
		_cam.make_current()
	else:
		_world.ready_arena()
		_stage()
	var only := OS.get_environment("ONLY")
	var kinds := "lion,nemean,talos" if only.is_empty() else only
	Physique.forced = "strong" if OS.get_environment("CLASSIC") == "1" else "human"
	if OS.get_environment("MOTION") == "1":
		var complete := await _motion()
		get_tree().quit(0 if complete else 1)
		return
	for kind in kinds.split(","):
		Save.data.settings["campaignModelArt"] = false
		var actor = _actor(kind)
		var heel := Vector3.ZERO
		if kind == "talos":
			var shin: VoxelPart = actor.by_name.shinR
			var nail := MonsterLook.plug_cells(shin)
			var local := Vector3.ZERO
			for index: int in nail:
				local += shin.local_positions()[index]
			heel = shin.global_transform * (local / maxf(1, nail.size()))
		var bounds := AABB(actor.torso.global_position, Vector3.ZERO)
		for p: VoxelPart in actor.parts:
			bounds = bounds.merge(AABB(p.global_position - p.half_ext, p.half_ext * 2.0))
		var at := bounds.get_center()
		var size := maxf(bounds.size.y, maxf(bounds.size.x, bounds.size.z) * 0.7) * 1.35
		var poses := {
			"front": [at, Vector3(0.0, 0.12, 1.0), size],
			"side": [at, Vector3(1.0, 0.09, 0.0), size],
			"rear": [at, Vector3(0.55, 0.10, -1.0), size]
		}
		if kind == "talos":
			poses["heel"] = [heel, Vector3(0.25, 0.12, -1.0), actor.S * 0.60]
		else:
			poses["head"] = [actor.head.global_position, Vector3(0.30, 0.14, 1.0), actor.head.half_ext.length() * 2.4]
		if on_sand:
			poses = {"arena": [at, Vector3(0.75, 0.18, 0.66), size * 0.83]}
		for art in ([false] if kind == "lion" else [false, true]):
			if art:
				Save.data.settings["campaignModelArt"] = true
				Physique.restyle_all(actor)
				await get_tree().process_frame
			for angle in poses:
				var pose: Array = poses[angle]
				await _snap("%s_%s_%s.png" % [kind, "revised" if art else "original", angle], pose[0], pose[1], pose[2])
		actor.free()
		await get_tree().process_frame
	get_tree().quit()

func _motion() -> bool:
	Save.data.settings["campaignModelArt"] = true
	Save.data.settings.quality = "high"
	var beast: Beast = _actor("nemean")
	print("MODEL MOTION quality=high physique=", Physique.current(), " native=", Greedy.core() != null,
		" smooth=", Smooth.skinned(), " fine_torso=", not beast.torso.fine.is_empty())
	beast.boss = true
	beast.boss_phase = 1
	beast.boss_key = "nemean"
	for p: VoxelPart in beast.parts:
		p.freeze = false
	var target: Fighter = _world.fighter(Vector3(0, 0.1, 5.0), PI, {"main": "", "off": "", "armor": []})
	for p: VoxelPart in target.parts:
		p.freeze = true
	beast.target = target
	_world.combat.fighters.append(beast)
	var stride := false
	var warning := false
	var strike := false
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in 600:
		await get_tree().physics_frame
		# TestWorld has no Match to advance the warning clock before control.
		beast.boss_step(dt)
		beast.control(dt)
		if not stride and i >= 65:
			if not await _motion_snap(beast, "nemean_stride.png"):
				return false
			stride = true
		# Sample the middle of the tell and a charge in motion, after release.
		if not warning and beast.boss_warn_t > 0.0 and beast.boss_warn_t <= beast.boss_warn_len * 0.5:
			if not await _motion_snap(beast, "nemean_windup.png"):
				return false
			warning = true
		var charging: bool = beast.ai.mode == "charge" and beast.torso.linear_velocity.length() > 2.0
		if warning and not strike and beast.boss_warn_t <= 0.0 and (charging or not beast.strikes.is_empty()):
			if not await _motion_snap(beast, "nemean_attack.png"):
				return false
			strike = true
		if stride and warning and strike:
			break
	print("MODEL MOTION stride=", stride, " windup=", warning, " strike=", strike)
	return stride and warning and strike

func _motion_snap(beast: Beast, file: String) -> bool:
	beast.draw_now()
	if beast.boss_warn_t > 0.0:
		Pose.signal_pose(beast, 1.0 - beast.boss_warn_t / beast.boss_warn_len, 1.0 / Engine.physics_ticks_per_second)
	print("MODEL FRAME ", file, " time=", beast.time, " mode=", beast.ai.mode, " warning=", beast.boss_warn_t)
	var at := beast.torso.global_position.lerp(beast.head.global_position, 0.12)
	var front := beast.torso.global_basis.z.normalized()
	var side := beast.torso.global_basis.x.normalized()
	get_tree().paused = true
	var saved := await _snap(file, at, side + front * 0.45 + Vector3.UP * 0.12, 2.3 * beast.S)
	get_tree().paused = false
	return saved

func _actor(kind: String):
	var actor = Gladiator.new() if kind == "talos" else BeastActor.new()
	_world.add_child(actor)
	if kind == "talos":
		actor.build(Vector3.UP * 0.01, 0.0, {"main": "", "off": "", "armor": []},
			{"name": "Talos", "skin": MonsterLook.SKIN.talos, "mods": Data.enemy_type("talos").mods.merged({"look": "talos"}, true)})
	else:
		actor.build_beast(kind, Vector3.UP * 0.01, 0.0, {"seed": 13})
	for p: VoxelPart in actor.parts:
		p.freeze = true
		p.draw_now()
	return actor

func _stage() -> void:
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("303138")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("d9e5ff")
	sky.environment.ambient_light_energy = 0.75
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43.0, -33.0, 0.0)
	sun.light_color = Color("fff2dc")
	sun.light_energy = 1.24
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30.0, 149.0, 0.0)
	fill.light_energy = 0.78
	add_child(fill)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(_cam)
	_cam.make_current()

func _snap(file: String, at: Vector3, view: Vector3, size: float) -> bool:
	_cam.size = size
	_cam.position = at + view.normalized() * maxf(3.5, size * 2.0)
	_cam.look_at(at)
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(_out.path_join(file))
	print("MODEL SHOT ", file, " ", error_string(result))
	RenderingServer.render_loop_enabled = false
	return result == OK
