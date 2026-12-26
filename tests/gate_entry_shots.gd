extends Node
## --fixed-fps 60 -- --probe gate_entry_shots --keep-window [--film] [--party]
## Set SHOT_DIR and use an isolated XDG_DATA_HOME. The four-person fixture
## runs the real host match with a local roster, without a network connection.
const Menu := preload("res://scripts/ui/menu.gd")
var out := OS.get_environment("SHOT_DIR")
var menu: Menu
var capture_failed := false
const STILLS := [63, 88, 108, 135, 157, 189]

func _ready() -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	Save.reset()
	Loc.apply("en")
	Save.data.settings.quality = "low"
	Save.data.settings.aa = "off"
	Save.data.settings.physique = "human"
	Save.data.evolution = true
	Save.data.evolution_run = 17
	Save.data.stage = 9
	Save.data.armor_worn = ["helmet","lorica","greaves"]
	Save.data.arms = {"main":Data.preset("gladius"),"off":Data.preset("roundShield")}
	menu = Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	var film := OS.get_cmdline_user_args().has("--film")
	if film:
		for key in ["step_stone", "step_sand"]:
			Sfx.Score.render(key).save_to_wav(out.path_join(key + ".wav"))
		Sfx._make("portcullis").save_to_wav(out.path_join("gate.wav"))
		Sfx._make("murmur").save_to_wav(out.path_join("crowd.wav"))
	var group := OS.get_cmdline_user_args().has("--party")
	var stage := maxi(1, int(OS.get_environment("GATE_STAGE")))
	if film:
		Sfx._make("thump").save_to_wav(out.path_join("thump.wav"))
		var opening: Dictionary = Ladder.bout(stage).foes[0]
		var key := "call_" + str(opening.get("e", opening.get("beast", "")))
		if key in Sfx.Score.bank():
			Sfx.Score.render(key).save_to_wav(out.path_join(key + ".wav"))
	var opts := {"mode":"campaign", "stage":stage,"bout":stage,"evolution":true,"arena":"colosseum","sky":"noon","seed":32,"hazards":[],"decrees":[]}
	var m: Match
	var veil: StartVeil
	if group:
		m = Match.new()
		add_child(m)
		m.hold_always = true
		m.entry_enabled = true
		opts.merge({
			"role":"host", "coop":true,
			"loadout":{"armor":["helmet","lorica","greaves"],"main":"gladius","off":"roundShield"},
			"peers":[
				{"id":2,"name":"Brutus","loadout":{"armor":["manica","greaves"],"main":"axe","off":"roundShield"}},
				{"id":3,"name":"Titus","loadout":{"armor":["helmet","manica"],"main":"gladius"}},
				{"id":4,"name":"Juno","loadout":{"armor":["lorica"],"main":"gladius"}}
			]
		})
		m.setup(opts)
		veil = StartVeil.new(m)
		add_child(veil)
		menu.hide()
	else:
		menu.start(opts)
		m = menu.match_
		veil = menu.world_root.get_node_or_null("StartVeil") as StartVeil
	print("ENTRY ",m.entry_enabled, " hold=",m.hold, " cover=",is_instance_valid(veil)," arena=",m.arena.theme)
	if not is_instance_valid(veil):
		get_tree().quit(3)
		return
	var frames := 0
	var tick := 0
	var saw_entry := false
	var prefix := ("squad" if group else "solo") + str(stage) + "_"
	RenderingServer.render_loop_enabled = false
	for i in 600:
		await get_tree().process_frame
		if m.hold and m.time>0.0:
			push_error("Clock advanced during setup")
			break
		if m.entry_time < 0. and m.hold:
			continue
		if m.entry_time > .1 and is_instance_valid(veil) and is_instance_valid(veil.entrance):
			saw_entry = veil.entrance.current and m.arena.gates[-1].rotation.y > 0.
		var movie_frame := film and tick % 3 == 0
		if tick in STILLS or movie_frame:
			RenderingServer.force_draw(true)
		if tick in STILLS:
			_shot(prefix + "-%03d" % tick)
			print("SHOT ", tick, " time=", m.entry_time)
		if movie_frame:
			_shot(prefix + "%03d" % frames, true)
			frames += 1
		tick+=1
		if tick > 193:
			break
	print("ENTRY DONE ",m.hold_stats," cover=",is_instance_valid(veil)," game time=",m.time," fighters=",m.entities.size()," frames=",frames)
	var passed := saw_entry and not capture_failed and not m.hold and not is_instance_valid(veil) and m.time > 0.
	passed = passed and m.humans().size() == (4 if group else 1) and m.cam.current
	for enemy in m.enemies():
		passed = passed and enemy.f.visible
	if not group:
		menu._end_match()
	else:
		m.queue_free()
	for i in 12:
		await get_tree().process_frame
	get_tree().quit(0 if passed else 5)

func _shot(label: String, small := false) -> void:
	var pic := get_viewport().get_texture().get_image()
	var path := out.path_join(label)
	var err := pic.save_jpg(path+".jpg",.94) if small else pic.save_png(path+".png")
	if err != OK:
		capture_failed = true
		push_error("Capture failed " + label)
