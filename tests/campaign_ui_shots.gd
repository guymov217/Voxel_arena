extends Node
## Render UI for layout checks with the costly live preview actors hidden.
## Use an isolated XDG_DATA_HOME. No campaign is played or saved.
const Menu := preload("res://scripts/ui/menu.gd")
const Skills := preload("res://scripts/game/evolution_skills.gd")
var out := ""

func _ready() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	Save.reset()
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.show_screen("campaign_mode")
	await _capture("rules")
	Save.data.evolution = true
	Save.data.evolution_run = 17
	Save.data.evo_skills = Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	menu.show_screen("evo_skills")
	await _capture("coach")
	menu.panel.hide()
	for st in [49, 64]:
		var g := GateScreen.open(menu, GateChoice.at(st, false), st, 1, {"previews": false})
		await _capture("gate_%d" % st)
		g.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func _capture(file: String) -> void:
	RenderingServer.render_loop_enabled = false
	for i in 120:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var pic := get_viewport().get_texture().get_image()
	print(file, " ", pic.get_size(), " ", pic.save_png(out.path_join(file + ".png")))
