extends Node
## Exercise the live camera even in headless CI. The portrait baker has a
## separate pair of orthographic cameras and must not supply these bounds.
const Duel := preload("res://scripts/ui/training_duel.gd")
var t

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
	for who in ["rat","gladiator","foe:minotaur","dragon"]:
		menu.training.enemy = who
		duel.show_pair(menu)
		t.check(not duel.actors[1] and duel.panels[1].visible, who + " immediate replacement")
		var until := Time.get_ticks_msec() + 20000
		while not (duel.motions[0] and duel.motions[1] and duel.stage.arena) and Time.get_ticks_msec() < until:
			await get_tree().process_frame
			OS.delay_msec(2)
		if not t.check(duel.motions[0] != null and duel.motions[1] != null, who + " assembled"):
			break
		if not hero:
			hero = duel.actors[0]
			court = duel.stage.arena
		t.check(duel.stage.arena == court and duel.actors[0] == hero, who + " resident court and player")
		t.check(duel.stage.home.origin.y < 1.0, who + " low viewpoint")
		for slot in 2:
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
