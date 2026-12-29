extends Node
## Isolated menu captures. Set SHOT_DIR and run -- --probe training_portraits.
const Menu := preload("res://scripts/ui/menu.gd")

func _ready() -> void:
	var output := OS.get_environment("SHOT_DIR")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(output)
	Save.reset()
	seed(317)
	Save.data.settings.physique = "human"
	Loc.apply("en")
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.backdrop_off = false
	var choices := OS.get_environment("FOES")
	if choices.is_empty():
		choices = "foe:medusa,foe:talos,foe:titan,gladiator,bull,dragon,none"
	menu.training.merge({"enemy": choices.get_slice(",",0), "my_main": OS.get_environment("GEAR") if OS.has_environment("GEAR") else "executionerAxe", "my_off": "none", "armor": ["greaves", "cuisses"], "arena": "colosseum"}, true)
	menu.show_screen("training")
	var page = menu.panel.find_child("TrainingScreen", true, false)
	var duel = page.duel
	for key in choices.split(","):
		var pick: OptionButton = page.find_child("Pick_enemy", true, false)
		var title: String
		if Data.beasts.has(key):
			title = String(Data.beasts[key].name).trim_prefix("The ")
		elif key.begins_with("foe:"):
			title = Data.campaign.enemies[key.trim_prefix("foe:")].label
		else:
			title = "Nobody" if key == "none" else "Gladiator"
		for i in pick.item_count:
			if pick.get_item_text(i) == title:
				pick.select(i)
				pick.item_selected.emit(i)
				break
		if menu.training.enemy != key:
			push_error("Missing opponent " + key)
			get_tree().quit(1)
			return
		var start := Engine.get_physics_frames()
		if key == "foe:talos" and OS.has_environment("CAPTURE_CHANGE"):
			await _capture(output, "first_frame", 1)
		var ready_pose := false
		for i in 4000:
			await get_tree().physics_frame
			if i % 2 == 0:
				OS.delay_msec(2)
			if duel.actors[0] and duel.actors[0].is_visible_in_tree() and (key == "none" or duel.panels[1].is_visible_in_tree()):
				ready_pose = true
				break
		if not ready_pose:
			push_error("No pose for " + key)
			get_tree().quit(1)
			return
		print("POSE ", key, " ticks=", Engine.get_physics_frames() - start)
		if OS.has_environment("COURT"):
			page._choose(page.arenas.find(OS.get_environment("COURT")))
		await _capture(output, key.trim_prefix("foe:"))
	get_tree().quit()

func _capture(output: String, key: String, frames := 3) -> void:
	RenderingServer.render_loop_enabled = true
	for i in frames:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var result := img.save_jpg(output.path_join(key + ".jpg"), 0.94)
	print("SHOT ", key, " ", img.get_size(), " ", result)
	RenderingServer.render_loop_enabled = false
