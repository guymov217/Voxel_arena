extends Node
## Rendered host benchmark. Run with --fixed-fps 60 (two normal 120 Hz ticks per
## frame), --disable-vsync --disable-render-loop -- --probe perf_party --keep-window.
## Only the clock between actual draws is used to compute throughput.
var m: Match
var hits := 0
var out_dir := OS.get_environment("PARTY_OUT")

func pilot(e):
	if m.tick % 4 == int(e.id) % 4 or not e.has("cached8"):
		var tgt = m.nearest_enemy(e)
		var heading: float = e.f.yaw
		var cmd: Dictionary
		if tgt != null:
			var d: Vector3 = tgt.f.torso.global_position - e.f.torso.global_position
			heading = atan2(d.x, d.z)
			cmd = e.pilot8.update(1.0 / 30, tgt.f, m._world_of(e))
		else:
			heading += 0.033
			cmd = {"mx":0.3, "mz":0.35, "main":{"x":sin(m.time * 5.0 + float(e.id)), "y":0.4}}
		cmd.look = {"yaw":heading, "pitch":0.0}
		e.cached8 = cmd
	if e == m.me and m.input:
		m.input.look_yaw = float(e.cached8.look.yaw)
	return e.cached8

func _ready():
	RenderingServer.render_loop_enabled = false
	if DisplayServer.get_name() == "headless":
		push_error("perf_party needs a display and renderer")
		get_tree().quit(1)
		return
	# A window exposure or resize can force an early draw even with the loop
	# disabled. Leave the scene attached and simulated, but present no 3D
	# until all 16 are playing. Restore the viewport before any sample.
	get_viewport().disable_3d = true
	seed(317)
	Physique.forced = "human"
	Save.data.settings.physique = "human"
	Save.data.settings.quality = "high"
	Save.data.settings.aa = "msaa4"
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(4096, false)
	VoxelPart.set_ao(true)
	var peers := []
	for i in 7:
		peers.append({"id":10+i, "name":"P%d"%i, "loadout":{"main":["axe","gladius","spear","mace"][i%4], "armor":[]}})
	m = Match.new()
	m.stage_in = false
	add_child(m)
	m.setup({"mode":"endless", "role":"host", "headless":false, "seed":9, "decrees":[], "hazards":[],
		"loadout":{"main":"gladius", "off":"roundShield", "armor":[]}, "peers":peers, "endless":{"seed":11}})
	add_child(Hud.new(m))
	var en: Endless = m.modes.endless
	en.next_t = 600.0
	get_tree().paused = true
	await FineBody.prewarm_wave(m.me.f, FineBody.wave_builds())
	# Align frame-based update phases independently of worker completion.
	while Engine.get_process_frames() % 60 != 0:
		await get_tree().process_frame
	get_tree().paused = false
	for e in m.humans():
		e.pilot8 = Bot.new(e.f, 0.9, "standard", 99+int(e.id))
		e.drive = pilot
	m.combat.hit.connect(func(_h): hits += 1)
	print("PARTY ", m.humans().size(), " native=", Greedy.core()!=null, " detail=", Physique.current(),
		" ", RenderingServer.get_current_rendering_method(), " ", RenderingServer.get_video_adapter_name(),
		" viewport=", get_viewport().size, " msaa=", get_viewport().msaa_3d, " hz=", Engine.physics_ticks_per_second)
	while m.tick < 225:
		await get_tree().physics_frame
		if m.tick in [1, 10, 60, 120, 180]:
			print("SETUP tick=", m.tick, " draws=", Engine.get_frames_drawn())
	var wave := en.plan(1,8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([en.seed_base,1,"arms"])
	en.wave = 1
	var specs := []
	for i in wave.size():
		var sp: Dictionary = m.enemy_spec(wave[i], i, wave.size())
		en._arm(sp, wave[i], rng)
		specs.append(sp)
	# The staged 3 + 5 run, without the 330-tick pause for measuring the
	# smaller fight. Otherwise an early casualty can preclude 8 vs 8.
	for i in 8:
		while m.tick < [255,285,315,368,444,474,504,534][i]:
			await get_tree().physics_frame
		m.bring_in([specs[i]])
		print("REGISTER ", m.tick, " ", m.entities.size())
	m.stage_in = true
	get_viewport().disable_3d = false
	var n := int(OS.get_environment("PARTY_FRAMES"))
	if n < 1:
		n = 48
	var warm := maxi(2, int(OS.get_environment("PARTY_WARMUP")))
	print("READY ", _counts(), " hits=", hits, " warmup=", warm, " frames=", n)
	if _counts() != Vector2i(8,8) or get_viewport().get_camera_3d() == null:
		push_error("Missing fighters or camera")
		get_tree().quit(1)
		return
	RenderingServer.render_loop_enabled = true
	for i in warm:
		await RenderingServer.frame_post_draw
		print("WARMUP ", i, " tick=", m.tick, " draws=", Engine.get_frames_drawn())
	var first := get_viewport().get_texture().get_image()
	if first == null or first.is_empty() or _counts() != Vector2i(8,8) or not m.cam.is_current():
		push_error("No rendered fight after warmup")
		get_tree().quit(1)
		return
	print("START ", m.tick, " ", first.get_size(), " in_view=",
		m.entities.filter(func(e): return m.cam.is_position_in_frustum(e.f.torso.global_position)).size())
	# A software device can take seconds per frame. When explicitly asked,
	# drain every frame so an interrupted sample has an exact end time.
	var sync_each := OS.get_environment("PARTY_SYNC") == "1"
	var final: Image
	var times: Array[int] = []
	var start_tick := m.tick
	var t0 := Time.get_ticks_usec()
	var last := t0
	for i in n:
		await RenderingServer.frame_post_draw
		if _counts() != Vector2i(8,8):
			print("STOP roster changed at tick ", m.tick, " after ", i, " full frames")
			if not sync_each or i == 0:
				push_error("Shorten PARTY_FRAMES to keep all 16 fighters alive")
				get_tree().quit(1)
				return
			break
		if sync_each:
			final = get_viewport().get_texture().get_image()
		var now := Time.get_ticks_usec()
		times.append(now - last)
		last = now
		print("FRAME ", i, " tick=", m.tick, " us=", times.back(), " alive=", _counts(), " hits=", hits,
			" calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if not sync_each:
		final = get_viewport().get_texture().get_image()
	var elapsed := last - t0 if sync_each else Time.get_ticks_usec() - t0
	var completed := times.size()
	var ticks := m.tick - start_tick
	if completed < n:
		ticks -= 2
	RenderingServer.render_loop_enabled = false
	times[-1] += elapsed - (last - t0)
	times.sort()
	if ticks != 2 * completed or RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME) == 0:
		push_error("Expected 2 physics ticks per rendered frame. Check the command and display.")
		get_tree().quit(1)
		return
	print("RESULT frames=", completed, " ticks=", ticks, " sync_each=", sync_each, " elapsed_us=", elapsed,
		" FPS=", 1e6*completed/elapsed, " ms=", elapsed/(1000.0*completed), " p95_ms=", times[ceili(completed*0.95)-1]/1000.0,
		" worst_ms=", times.back()/1000.0, " over16.67ms=", times.filter(func(t): return t>16667).size())
	if not out_dir.is_empty():
		first.save_png(out_dir.path_join("first.png"))
		final.save_png(out_dir.path_join("last.png"))
	var positions := []
	for e in m.entities:
		positions.append([e.id,e.f.state,e.f.blood,Match.pack_parts(e.f.parts)])
	print("SIGNATURE ", hash(positions))
	get_tree().quit()

func _counts() -> Vector2i:
	return Vector2i(m.humans().filter(func(e):return e.f.alive and e.has("drive")).size(),
		m.enemies().filter(func(e):return e.f.alive).size())
