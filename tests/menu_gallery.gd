extends Node
## Generate review shots from real controls (SHOT_DIR required, isolated
## probe save). -- --probe menu_gallery. ONLY can list screens comma-separated.
const Menu = preload("res://scripts/ui/menu.gd")
var still := OS.get_environment("MENU_STILL")
var output := OS.get_environment("SHOT_DIR")
var menu: Menu

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if output.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(output)
	Save.reset()
	seed(317)
	Save.data.settings.quality = "low"
	Save.data.settings.aa = "off"
	Save.data.settings.physique = "human"
	Save.data.name = "Dimkel"
	Save.data.stage = 13
	Save.data.coins = 250
	Save.data.evolution = true
	Save.data.campaign_mode = "legionary"
	Loc.apply("en")
	menu = Menu.new()
	menu.backdrop_off = not still.is_empty() or not OS.get_environment("NO_FIGHT").is_empty()
	if not still.is_empty():
		var arena := TextureRect.new()
		arena.texture = ImageTexture.create_from_image(Image.load_from_file(still))
		arena.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(arena)
		get_viewport().disable_3d = true
	add_child(menu)
	for i in 12 if menu.backdrop_off else 95:
		await get_tree().process_frame
	var pages := ["campaign_mode", "fights", "mp", "options", "graphics", "access", "sound", "bindings", "controls", "credits", "fight_setup", "endless", "training_armour", "training_designs", "pause", "missions", "trophies", "market", "trainer", "physician", "yard"]
	if OS.get_environment("ONLY") != "":
		pages = Array(OS.get_environment("ONLY").split(","))
	for page in pages:
		match page:
			"graphics", "access", "sound", "bindings", "options":
				menu.options_tab = {"bindings":"controls","options":"game"}.get(page, page)
				menu.show_screen("options")
			"pause":
				menu.hide()
				menu._toggle_pause()
			"missions", "trophies", "market", "trainer", "physician", "yard":
				if not menu.in_yard():
					if menu.backdrop_off:
						menu.match_ = Match.new()
						menu.match_.mode = "yard"
						menu.world_root.add_child(menu.match_)
						menu.match_.process_mode = Node.PROCESS_MODE_DISABLED
					else:
						menu.enter_yard()
						for i in 95:
							await get_tree().process_frame
				menu.show_screen(page)
			"fight_setup":
				menu.fight_pick = "bo3"
				menu.show_screen(page)
			_:
				menu.show_screen(page)
		if not still.is_empty():
			menu.bg.visible = false
		for i in 18 if menu.backdrop_off else 145:
			await get_tree().process_frame
		if page == "physician":
			# The physician dresses the fighter over several frames.
			for i in 1200:
				var stages := menu.find_children("*", "ArmourStage", true, false)
				if not stages.is_empty() and is_instance_valid(stages[0].man):
					break
				await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		if page in ["market", "trainer", "physician", "yard"]:
			await RenderingServer.frame_post_draw
		var result := get_viewport().get_texture().get_image().save_png(output.path_join(page + ".png"))
		RenderingServer.render_loop_enabled = false
		print("SAVED ", page, " ", menu.panel.get_global_rect(), " ", result)
		if page == "pause":
			menu._toggle_pause()
			menu.show()
	if menu.match_ and not menu.backdrop_off:
		menu._end_match()
	menu._backdrop_off()
	get_tree().quit()
