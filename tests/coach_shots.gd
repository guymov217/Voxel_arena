extends Node
## --probe coach_shots --keep-window with SHOT_DIR in an isolated save.
## Capture actual selections in the live yard, including a full loadout.
const Skills := preload("res://scripts/game/evolution_skills.gd")
const Menu := preload("res://scripts/ui/menu.gd")
var out := OS.get_environment("SHOT_DIR")
var menu: Menu

func _ready() -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(out)
	Save.reset()
	seed(317)
	Loc.apply("en")
	Save.data.settings.quality = "low"
	Save.data.settings.aa = "off"
	Save.data.settings.physique = "human"
	Save.data.evolution = true
	Save.data.evolution_run = 17
	Save.data.stage = 9
	Save.data.arms = {"main": Data.preset("gladius"), "off": Data.preset("roundShield")}
	menu = Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	var state := Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	state.pending[0].offer = ["shield_breath", "momentum", "approach"]
	state = Skills.choose(state, 17, state.pending[0].id, "shield_breath")
	state = Skills.set_style(state, 17, "berserker")
	state = Skills.award(state, 17, 1, 8, "lion", "a".repeat(32))
	state.pending[0].offer = ["pressure", "precision", "reset_stance"]
	Save.data.evo_skills = state
	menu.enter_yard()
	for i in 500:
		await get_tree().process_frame
		if not menu.match_.hold and not menu.world_root.has_node("StartVeil"):
			break
	print("YARD ", menu.match_.mode, " shield=", Menu.EvolutionCoach._has_shield(menu))
	menu._open_evo_coach()
	if OS.get_cmdline_user_args().has("--families"):
		for i in 18:
			await get_tree().process_frame
	else:
		await _capture("reward")
	# Actual button input, not a second fixture for the learned state.
	await _click("RewardConfirm")
	print("After choice: ", Save.data.evo_skills.equipped)
	await _click("Family_duelist")
	print("After switching: ", Save.data.evo_skills.style)
	if Save.data.evo_skills.style != "duelist":
		get_tree().quit(1)
		return
	await _click("Family_berserker")
	print("After selecting: ", Save.data.evo_skills.style)
	if Save.data.evo_skills.style != "berserker" or Save.data.evo_skills.equipped != ["shield_breath","pressure"]:
		get_tree().quit(1)
		return
	await _capture("tree")
	await _click("Family_berserker")
	print("Cleared: ", Save.data.evo_skills.style.is_empty(), " equipped=", Save.data.evo_skills.equipped)
	if not Save.data.evo_skills.style.is_empty() or Save.data.evo_skills.equipped != ["shield_breath","pressure"]:
		get_tree().quit(1)
		return
	await _capture("clear")
	if OS.get_cmdline_user_args().has("--families"):
		menu._end_match()
		get_tree().quit()
		return
	await _click("SkillAction")
	print("In reserve: ", Save.data.evo_skills.equipped)
	await _click("SkillAction")
	await _click("Skill_reset_stance")
	print("Locked button: ", menu.panel.find_child("Skill_reset_stance", true, false).button_pressed)
	state = Skills.award(Save.data.evo_skills, 17, 1, 12, "elephant", "a".repeat(32))
	state.pending[0].offer = ["resolve", "spacing", "read_signs"]
	Save.data.evo_skills = state
	get_tree().root.content_scale_size = Vector2i(1067, 600)
	menu.show_screen("evo_skills")
	await _capture("compact")
	menu._end_match()
	get_tree().quit()

func _click(id: String) -> void:
	var b := menu.panel.find_child(id, true, false) as Button
	if not b or not b.is_visible_in_tree():
		push_error("Button is missing: " + id)
		return
	var where := b.get_global_rect().get_center()
	print("Click ", id, " ", where, " ", b.text)
	var motion := InputEventMouseMotion.new()
	motion.position = where
	motion.global_position = where
	get_viewport().push_input(motion, true)
	await get_tree().process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = where
		event.global_position = where
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	for frame in 4:
		await get_tree().process_frame

func _capture(file: String) -> void:
	# Move off the clicked header to inspect its actual saved state.
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(24, 24)
	motion.global_position = motion.position
	get_viewport().push_input(motion, true)
	for i in 18:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var pic := get_viewport().get_texture().get_image()
	print("Capture ", file, " ", pic.get_size(), " ", pic.save_png(out.path_join(file + ".png")))
