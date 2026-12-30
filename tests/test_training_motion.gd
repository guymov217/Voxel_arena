extends Node

const Duel := preload("res://scripts/ui/training_duel.gd")
var t

func _settle(duel: Duel) -> bool:
	# Allow worker-built meshes real CPU time even with an uncapped test loop.
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if duel.motions[0] and duel.motions[1]:
			return true
		OS.delay_msec(1)
	return false

func test_swap_while_posing_and_respond_without_moving_physics() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	var duel := Duel.new()
	duel.motion_enabled = true
	add_child(duel)
	menu.training.merge({"enemy":"foe:titan", "my_main":"executionerAxe", "my_off":"none", "armor":[]}, true)
	duel.show_pair(menu)
	for i in 20:
		await get_tree().process_frame
	var hero := duel.actors[0]
	for who in ["dragon", "none", "foe:medusa"]:
		menu.training.enemy = who
		duel.show_pair(menu)
		t.check(duel.actors[1] == null and duel.motions[1] == null, "immediate retirement " + who)
		t.check(duel.panels[1].visible == (who != "none") and duel.panels[1].self_modulate.a == 1, "no ghost " + who)
		if who == "dragon":
			for i in 19:
				await get_tree().process_frame
	var ready := await _settle(duel)
	if t.check(ready, "both actors ready after a cancelled build"):
		t.check(duel.actors[0] == hero and duel.actors[1].mods.get("look") == "medusa", "correct pair")
		t.check(not duel.is_physics_processing(), "posed actors no longer simulate")
		var body := Match.pack_parts(hero.parts)
		var rival := Match.pack_parts(duel.actors[1].parts)
		var head := hero.head.draw_turn
		var shin: VoxelPart = hero.by_name.shinL
		var knee := shin.draw_turn
		var anchor := shin.global_transform * (Vector3.DOWN * 4.0 * Fighter.V * hero.S)
		var foot := knee * anchor
		var arm: Transform3D = hero.arm.R.fore.draw_turn
		var opponent := duel.actors[1].head.draw_turn
		for i in 100:
			await get_tree().process_frame
		t.check(not hero.head.draw_turn.is_equal_approx(head) and not hero.arm.R.fore.draw_turn.is_equal_approx(arm), "player moves chest and guard")
		t.check(not duel.actors[1].head.draw_turn.is_equal_approx(opponent), "opponent moves")
		t.check(not shin.draw_turn.is_equal_approx(knee), "knees bend during the exchange")
		t.check((shin.draw_turn * anchor).distance_to(foot) < 0.0001, "sole stays planted")
		t.check(body == Match.pack_parts(hero.parts) and rival == Match.pack_parts(duel.actors[1].parts), "no simulation drift")
		duel.covered = true
		var elapsed: float = duel.motions[0].time
		for i in 10:
			await get_tree().process_frame
		t.eq(duel.motions[0].time, elapsed, "no extra redraws under overlays")
		duel.covered = false
	for who in ["bull", "hydra", "dragon", "gorilla", "basilisk", "bear"]:
		menu.training.enemy = who
		duel.show_pair(menu)
		t.check(duel.panels[1].texture == duel._portraits[duel._portrait_path], who + " first frame")
		if t.check(await _settle(duel), who + " live"):
			var animal := duel.actors[1]
			var previous := animal.head.draw_turn
			for i in 80:
				await get_tree().process_frame
			t.check(animal.head.draw_turn.is_finite() and not previous.is_equal_approx(animal.head.draw_turn), who + " articulated")
			if who == "bear":
				var motion := duel.motions[1]
				motion.opening(Duel.Motion.STEPS)
				t.check(animal.head.jaw_angle > 0.08, "bear opens its jaw")
				for box in animal.head.jaw_pivot.get_children() + animal.head.jaw_mouth.get_children():
					if box is MeshInstance3D and box.mesh is BoxMesh:
						t.check(not box.visible, "no detached tooth boxes")
				t.check(animal.head.can_bite(), "visual changes preserve the bite")
	menu.training.enemy = "none"
	duel.show_pair(menu)
	t.check(not duel.panels[1].visible and not duel.shadows[1].visible, "no residual enemy")
	duel.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_shield_and_chain_follow_the_guard() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	var duel := Duel.new()
	duel.motion_enabled = true
	add_child(duel)
	menu.training.merge({"enemy":"gladiator", "my_main":"flail", "my_off":"roundShield", "armor":[]}, true)
	duel.show_pair(menu)
	if t.check(await _settle(duel), "guard ready"):
		var hero := duel.actors[0]
		var flail: Weapon = hero.weapons.R
		var shield: Weapon = hero.weapons.L
		if t.check(flail.chain_head != null and shield != null, "chain and shield equipped"):
			var link: MeshInstance3D = flail.chain_links[0].get_child(1)
			var hanging := flail.vis.global_transform.affine_inverse() * link.global_transform
			var base := shield.vis.global_transform
			var link_start := link.global_transform
			for i in 25:
				duel.motions[0].advance(1.0/30, 0, 1, 0)
			t.check(not link_start.is_equal_approx(link.global_transform), "chain moved")
			t.check((flail.vis.global_transform * hanging).is_equal_approx(link.global_transform), "chain stays attached")
			t.check(shield.vis.global_position.y > base.origin.y, "shield comes up")
	duel.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_every_foe_moves_on_the_first_animation_tick() -> void:
	var duel := Duel.new()
	duel.motion_enabled = true
	duel.stage = Duel.Stage.new()
	add_child(duel)
	var roster := ["gladiator"]
	for key in Data.campaign.enemies:
		roster.append("foe:" + key)
	roster.append_array(Data.beasts.keys())
	var old := Physique.forced
	for style in Physique.OFFERED:
		Physique.forced = style
		for who in roster:
			var label: String = style + " " + who
			duel._show_opponent(who)
			t.check(duel._shot.has("view") and duel._shot.has("field") and duel._shot.has("ground"), label + " perspective stored")
			t.check(duel.stage.span > 0 and duel.stage.home.is_finite(), label + " finite opening")
			var still := duel.panels[1].texture
			t.eq(duel._opening.size(), Duel.Motion.STEPS, label + " guard available")
			t.eq(duel._decoded.size(), 0, label + " releases previous frames")
			duel._process(1.0 / 120.0)
			var moving := duel.panels[1].texture
			t.check(moving != null and moving != still, label + " moves immediately")
			t.check(duel.actors[1] == null, label + " independent of spawn time")
			t.check(duel._cast[1].texture == moving, label + " shadow follows the new pose")
			duel._process(1.0 / 120.0)
			t.eq(duel.panels[1].texture, moving, label + " no backwards flicker")
			duel._process(1.0 / 20.0)
			t.check(duel.panels[1].texture != moving, label + " advances while browsing")
	Physique.forced = old
	duel._show_opponent("none")
	t.check(not duel._cast[1].visible and duel._cast[1].texture == null, "no shadow for solo")
	t.check(duel._shot.is_empty(), "solo releases the opening camera")
	t.check(duel._opening.is_empty() and duel._decoded.is_empty(), "no residual animation")
	duel.queue_free()
	await get_tree().process_frame

func test_opening_cache_evicts_together_and_ignores_retired_poses() -> void:
	var duel := Duel.new()
	duel.motion_enabled = true
	add_child(duel)
	duel.set_process(false) # Advance only the browsing ticks, without starting a rig.
	var panel := duel.panels[1]
	var recent := []
	for who in ["rat", "dragon", "gladiator", "foe:titan"]:
		duel._show_opponent(who)
		recent.append(duel._portrait_path)
		duel._process(1.0 / 120.0)
	var first := duel._first_steps.get(recent[0]) as Texture2D
	var clip := duel._clips.get(recent[0]) as Resource
	duel._show_opponent("rat")
	duel._process(1.0 / 120.0)
	t.check(first != null and panel.texture == first, "returning to a recent opponent reuses the moving frame")
	t.check(clip != null and duel._clips.get(recent[0]) == clip, "compressed opening retained")
	duel._show_opponent("goat")
	duel._process(1.0 / 120.0)
	for cache in [duel._portraits, duel._clips, duel._first_steps]:
		t.eq(cache.size(), Duel.CACHE_SIZE, "each browsing cache is bounded")
		t.check(cache.has(recent[0]) and not cache.has(recent[1]) and cache.has(duel._portrait_path),
			"revisiting the rat evicts the dragon instead")
	# Let any in-flight next pose finish after we have returned to solo.
	duel._show_opponent("none")
	var deadline := Time.get_ticks_msec() + 10000
	while duel._decoding and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		OS.delay_msec(1)
	t.check(not duel._decoding and duel._decoded.is_empty(), "no retired pose entered the current clip")
	t.check(panel.texture == null and duel._cast[1].texture == null, "no old fighter or shadow reappeared")
	duel.queue_free()
	await get_tree().process_frame

func test_stepping_through_roster_prepares_only_the_next_neighbor() -> void:
	var duel := Duel.new()
	duel.motion_enabled = true
	duel.roster = ["rat", "dragon", "goat", "bull"]
	add_child(duel)
	duel.set_process(false)
	duel._show_opponent("dragon")
	duel._process(1.0 / 60.0)
	for direction in [1,-1]:
		var deadline := Time.get_ticks_msec() + 10000
		while duel._prefetching and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
			OS.delay_msec(1)
		var who := "goat" if direction == 1 else "bull"
		var path := Duel.portrait_path(who, Physique.current())
		t.eq(duel._ahead.get("path"), path, "neighbor follows browsing direction")
		if direction == 1:
			duel._show_opponent(who)
			t.check(duel._first_steps.has(path) and duel._ahead.is_empty(), "consume prepared neighbor")
			duel._show_opponent("dragon")
			duel._show_opponent("rat")
			duel._process(1.0 / 60.0)
	duel._show_opponent("none")
	t.check(duel._ahead.is_empty(), "solo releases lookahead")
	duel.queue_free()
	await get_tree().process_frame

func test_exchange_has_distinct_probes_and_a_delayed_guard() -> void:
	t.check(Duel._signal(1, 0.84) > 0.99, "opponent leads")
	t.check(Duel._signal(0, 0.84) == 0.0, "opposite side does not attack in sync")
	t.check(Duel._signal(1, 0.60 - 0.18) == 0.0, "guard follows the windup")
	t.check(Duel._signal(1, 5.7) < Duel._signal(1, 0.84), "second threat is a shorter probe")
	t.check(Duel._signal(0, 7.34) > 0.99, "player counters")
