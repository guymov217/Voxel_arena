extends Node
## Capture real Evolution gate opponents with the gameplay camera. No graphics
## overrides to the character style. Refuse a coarse fallback in review images.
const Smooth := preload("res://scripts/fighter/fine_smooth.gd")

func _ready() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out) or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	Save.reset()
	Save.new_rules(true)
	Save.data.evolution_run = 17
	Save.data.settings.quality = "high"
	Save.data.settings.killcam = false
	Save.data.settings.aa = "off"
	print("MODELS quality=high physique=", Physique.current(), " native=", Greedy.core() != null, " smooth=", Smooth.skinned())
	if Physique.current() != "human" or not Smooth.skinned():
		push_error("Detailed gladiators need the native VoxelCore extension")
		get_tree().quit(2)
		return
	RenderingServer.render_loop_enabled = false
	for stage in [25, 9]:
		if not await _play(stage, out):
			get_tree().quit(1)
			return
	get_tree().quit()

func _play(stage: int, out: String) -> bool:
	var offer: Dictionary = GateChoice.at(stage, false).back()
	var map_id := String(offer.get("arena", ""))
	if map_id != ("temple" if stage == 25 else "twilight_forest"):
		push_error("Expected the gate's Temple or Forest card")
		return false
	var m := Match.new()
	add_child(m)
	seed(17)
	m.setup({"mode": "campaign", "stage": stage, "bout": offer.bout, "arena": map_id,
		"evolution": true, "autopilot": true, "seed": 17, "decrees": [], "hazards": []})
	var player: Fighter = m.me.f
	if not _detailed(player):
		push_error("Missing fine head or body on the local fighter")
		return false
	print("MATCH stage=", stage, " bout=", offer.bout, " court=", m.arena.theme, " fine_head=true fine_torso=true")
	var shown := false
	for step in 1800:
		await get_tree().physics_frame
		if m.over or not player.alive:
			break
		var foe = m.nearest_enemy(m.me)
		if not foe or not is_instance_valid(foe.f):
			continue
		var delta: Vector3 = foe.f.torso.global_position - player.torso.global_position
		m.input.look_yaw = atan2(delta.x, delta.z)
		if m.coming > 0 or delta.length() > 2.60 or m.time < 1.0:
			continue
		print("OPPONENT ", foe.f.display_name, " t=", snappedf(m.time, 0.01), " distance=", delta.length(), " fine_torso=", not foe.f.torso.fine.is_empty())
		if not _detailed(foe.f):
			push_error("Opponent fell back to the coarse model")
			return false
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var path := out.path_join(map_id + "_match.png")
		shown = image.save_png(path) == OK
		print("SHOT ", map_id, " ", image.get_size(), " saved=", shown)
		RenderingServer.render_loop_enabled = false
		break
	m.let_go()
	m.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	return shown

func _detailed(f: Fighter) -> bool:
	for part: VoxelPart in [f.head, f.torso]:
		var view := part.fine.get("mi") as MultiMeshInstance3D
		if view == null or not view.visible or not Smooth.is_skin(view.material_override):
			return false
	return true
