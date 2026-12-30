extends Node
## Compare the opening projection with the live court even in headless CI.
const Duel := preload("res://scripts/ui/training_duel.gd")
var t

func test_preview_uses_display_pixels_without_upscaling_small_windows() -> void:
	var canvas := Duel.Stage.CANVAS
	for factor in [0.8,1.0,1.2,1.6]:
		t.eq(Duel.Stage.raster_size(canvas, Vector2.ONE * factor), Vector2i(canvas * factor), "1:1 at " + str(factor))
	t.eq(Duel.Stage.raster_size(Vector2(2560,1080), Vector2.ONE), Vector2i(2560,1080), "ultrawide")
	t.eq(Duel.Stage.raster_size(canvas, Vector2.ONE * 2.4), Vector2i(2560,1440), "limit 4K without distortion")

func test_preview_courts_do_not_start_a_match() -> void:
	var screen := Duel.Stage.new()
	add_child(screen)
	var previous := Arena.map_id
	var sound = Arena._murmur_of
	for id in ArenaMap.training_choices():
		screen.select(id)
		var arena := screen.arena
		t.eq(arena.theme, id, "selected scenery")
		t.check(arena.env != null and arena.sun != null and arena.get_child_count() > 2, id + " lit geometry")
		if id in ["marsh", "frozen_lake"]:
			var cast: Vector2 = Duel.COURTS[id][3]
			var rays := -arena.sun.global_basis.z
			for factor in [0.4, 1.0, 2.5]:
				var view := Duel.Stage._view(Vector3.UP, factor, PackedVector3Array())
				t.check(cast.x * rays.dot(view.basis.x) > 0.0, id + " preview and live shadows fall to the same side")
		t.check(not arena.can_process(), id + " no match callbacks")
		t.eq(Arena.map_id, previous, id + " no change to match limits")
		t.check(is_same(sound, Arena._murmur_of), id + " no crowd audio takeover")
		screen.select(id)
		t.check(screen.arena == arena, id + " unchanged selection reuses geometry")
	screen.queue_free()
	await get_tree().process_frame

func test_live_camera_and_switches() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	var duel := Duel.new()
	duel.motion_enabled = true
	duel.stage = Duel.Stage.new()
	add_child(duel)
	duel.light("colosseum")
	menu.training.merge({"my_main":"gladius", "my_off":"roundShield", "armor":["greaves","cuisses"]}, true)
	var court: Arena
	var hero: Fighter
	for who in ["rat", "gladiator", "goat", "dragon", "elephant", "foe:minotaur"]:
		menu.training.enemy = who
		duel.show_pair(menu)
		t.check(not duel.actors[1] and duel.panels[1].visible, who + " immediate replacement")
		var opening_view := duel.stage.home
		var opening_span := duel.stage.span
		var opening_offset := duel.stage.offset
		if hero:
			_check_opening(duel, who)
		var until := Time.get_ticks_msec() + 20000
		while not (duel.motions[0] and duel.motions[1] and duel.stage.arena) and Time.get_ticks_msec() < until:
			await get_tree().process_frame
			OS.delay_msec(2)
		if not t.check(duel.motions[0] != null and duel.motions[1] != null, who + " assembled"):
			break
		if hero:
			t.check(duel.stage.home.is_equal_approx(opening_view), who + " same camera at handoff")
			t.check(is_equal_approx(duel.stage.span, opening_span), who + " same scale at handoff")
			t.check(duel.stage.offset.is_equal_approx(opening_offset), who + " same crop at handoff")
		else:
			hero = duel.actors[0]
			court = duel.stage.arena
		t.check(duel.stage.arena == court and duel.actors[0] == hero, who + " resident court and player")
		t.check(duel.stage.home.origin.y < 1.0, who + " low viewpoint")
		# Manual ticks below do not present a frame. Simulate completion
		# of the one GPU copy, which correctly holds its initial pose.
		if duel.stage._blend:
			duel.stage._capture_frame -= 1
		var stable := duel.stage.lens.transform
		for tick in 24:
			var previous := duel._exchange
			duel._process(0.016 if tick % 2 else 0.01733333)
			t.check(duel._exchange > previous, who + " fresh pose at 60 Hz with jitter")
		t.eq(duel.stage.lens.transform, stable, who + " stationary background")
		for slot in 2:
			var farthest := 0.0
			for point in Duel.Stage.bounds(duel.actors[slot]):
				farthest = maxf(farthest, -(stable.affine_inverse() * point).z)
			t.check(farthest < duel.stage._focus_end, who + " sharp through both rigs and weapons")
			t.check(not duel.panels[slot].visible and not duel._cast[slot].visible, "no portrait over the live stage")
			t.check(duel.actors[slot].get_viewport() == duel.stage.world, "shared world")
			t.check(duel.views[slot].render_target_update_mode == SubViewport.UPDATE_DISABLED, "no duplicate draws")
		for canvas in [Vector2(1600,900), Vector2(2100,900), Vector2(1600,1200)]:
			duel.stage.arrange(canvas)
			var safe := Rect2(Vector2(520 + (canvas.x - 1600) / 2, 8), Vector2(1076,668))
			for actor in duel.actors:
				var fits := true
				for point in duel.stage.bounds(actor):
					var px: Vector2 = duel.stage.lens.unproject_position(point) * canvas / Vector2(duel.stage.world.size)
					if not safe.has_point(px):
						fits = false
						break
				t.check(fits, who + " above map rail " + str(canvas))
	duel.covered = true
	var time := duel.stage.clock
	await get_tree().process_frame
	t.eq(duel.stage.clock,time,"no camera work behind a drawer")
	duel.covered = false
	menu.training.enemy = "none"
	duel.show_pair(menu)
	t.check(not duel.actors[1] and not duel.panels[1].visible, "solo")
	duel.queue_free()
	menu.queue_free()
	await get_tree().process_frame

# Compare the actual viewport projections of opposite corners. A fixed-size
# portrait or a second zoom when the rig settles should fail this check.
func _check_opening(duel: Duel, who: String) -> void:
	var shot := duel._shot
	if not t.check(not shot.is_empty(), who + " opening camera stored"):
		return
	var preview := duel.panels[1]
	var stage := duel.stage
	var field: Rect2 = shot.field
	var camera := duel.cameras[1]
	camera.transform = shot.view
	camera.set_frustum(Duel.Stage.portrait_height(field, preview.size) * Duel.Stage.NEAR,
		field.get_center() * Duel.Stage.NEAR, Duel.Stage.NEAR, 92)
	t.check(duel._cast[1].scale == preview.scale, who + " shadow uses the same scale")
	for canvas in [Vector2(1600,900), Vector2(2100,900), Vector2(1600,1200)]:
		stage.arrange(canvas)
		for corner in [field.position, field.end]:
			var point: Vector3 = shot.view * (Vector3(corner.x, corner.y, -1) * 5.0)
			var early := preview.position + camera.unproject_position(point) * preview.scale
			var live: Vector2 = stage.position + stage.lens.unproject_position(point) * canvas / Vector2(stage.world.size)
			t.check(early.distance_to(live) < 1.0, "%s %s projection: %s vs %s" % [who, canvas, early, live])

func test_light_transition_is_one_shot_and_interruptible() -> void:
	var stage := Duel.Stage.new()
	add_child(stage)
	stage.arena = Arena.new()
	stage.world.add_child(stage.arena)
	var shadow := TextureRect.new()
	var actor := TextureRect.new()
	add_child(shadow)
	add_child(actor)
	var rendering := RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = true
	stage.capture_opening(shadow, actor)
	if t.check(stage._blend != null, "opening held for just this opponent"):
		var plate: SubViewport = stage._blend.get_child(0)
		t.check(plate.disable_3d and plate.get_child_count() == 3, "one image of court, shadow and figure")
		t.eq(plate.render_target_update_mode, SubViewport.UPDATE_ONCE, "no ongoing second draw")
		t.eq(stage.light_weight(0.01), 0.0, "no shadow change on the capture frame")
		stage._capture_frame -= 1
		var prior := 0.0
		for i in 8:
			var w := stage.light_weight(1.0 / 30.0)
			t.check(w >= prior and w - prior < 0.25, "gradual light change")
			prior = w
		t.check(prior == 1.0 and not stage._blend, "only live stage remains")
		stage.capture_opening(shadow, actor)
		stage.cancel_blend()
		t.check(not stage._blend and stage.light_weight(0.0) == 1.0, "another choice clears the previous image immediately")
		stage.capture_opening(shadow, actor)
		stage.arrange(Vector2(1800, 900))
		t.check(not stage._blend, "resize discards the old frame")
	RenderingServer.render_loop_enabled = rendering
	actor.queue_free()
	shadow.queue_free()
	stage.queue_free()
	await get_tree().process_frame
