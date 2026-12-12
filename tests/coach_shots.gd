extends Node
## Campaign reward and collection captures for checking the menu at UI scale.
## Launch with --probe coach_shots and SHOT_DIR in an isolated user-data profile.
const Skills := preload("res://scripts/game/evolution_skills.gd")
var out: String
var menu

func _ready() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	Save.reset()
	menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.data.evolution = true
	Save.data.evolution_run = 17
	var state := Skills.award({}, 17, 1, 8, "lion", "a".repeat(32))
	state.pending[0].offer = ["pressure", "reset_stance", "precision"]
	Save.data.evo_skills = state
	menu.show_screen("evo_skills")
	await _capture("reward")
	menu.panel.find_child("CoachPreference", true, false).pressed.emit()
	await _capture("preference")
	state.ranks = {"cover": 1, "pressure": 1, "brace": 2}
	state.equipped = ["cover"]
	state.pending[0].offer = ["pressure", "brace", "silver"]
	Save.data.evo_skills = state
	menu.show_screen("evo_skills")
	await _capture("swap")
	menu.panel.find_child("CoachCollection", true, false).pressed.emit()
	await _capture("collection")
	state.pending[0].offer = ["brace", "shield_breath", "read_signs"]
	state.ranks.clear()
	state.equipped.clear()
	Save.data.evo_skills = state
	get_tree().root.content_scale_size = Vector2i(1067, 600)
	await get_tree().process_frame
	menu.show_screen("evo_skills")
	await _capture("compact")
	get_tree().quit()

func _capture(file: String) -> void:
	RenderingServer.render_loop_enabled = false
	for i in 24:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var pic := get_viewport().get_texture().get_image()
	print("Capture ", file, " ", pic.get_size(), " ", pic.save_png(out.path_join(file + ".png")))
	for node in menu.panel.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and (node.name.begins_with("Reward") or node.name == "CoachScroll" or node.has_meta("leave")):
			print("  ", node.name, " ", node.get_global_rect())
