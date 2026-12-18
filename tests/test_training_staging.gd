extends Node
## Match setup enters Training immediately. Only complete opponents can fight.
var t

func _training(who: String, count: int, staged := true) -> Match:
	var m := Match.new()
	m.stage_always = staged
	add_child(m)
	m.setup({"mode": "training", "headless": true, "seed": 3, "decrees": [], "hazards": [],
		"training": {"enemy": who, "count": count, "behaviour": "still", "respawn": true, "difficulty": 0.75, "weapon": "gladius"}})
	m.set_physics_process(false)
	return m

func _settle(m: Match) -> bool:
	var limit := Time.get_ticks_msec() + 20000
	while m.coming > 0 and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	return t.eq(m.coming, 0, "the queue drains")

func test_training_stages_the_pack_and_serializes_early_respawns() -> void:
	var m := _training("lion", 3)
	t.eq(m.enemies().size(), 0, "no beasts block the first frame")
	t.eq(m.coming, 3, "three lions requested")
	t.eq(m.combat.fighters.size(), 1, "only the player can be hit")
	if not await _settle(m) or not t.eq(m.enemies().size(), 3, "the whole pack arrives"):
		return
	for e in m.enemies():
		t.check(e.f.visible and e.f.process_mode == Node.PROCESS_MODE_INHERIT and e.f.torso != null, "a complete beast enters")
		t.eq(e.training, "still", "the lion stands still")
		t.eq(e.f.skill, 0.75, "selected difficulty")
	# Two deaths inside the first second must not start two builds in one frame.
	for i in 2:
		m.enemies()[i].f.die("test")
	for i in 2:
		m._check_round(0.0)
		t.eq(m.coming, 1, "one replacement at a time")
		t.eq(m.enemies().size(), 3 + i, "no synchronous replacement")
		if not await _settle(m):
			return
		var fresh: Dictionary = m.enemies().back()
		t.check(fresh.f.alive and fresh.training == "still" and fresh.f.skill == 0.75, "the new lion keeps its orders")
	m._check_round(0.0)
	t.eq(m.coming, 0, "neither corpse triggers a second replacement")

func test_training_stages_both_kinds_of_gladiator() -> void:
	for who in ["gladiator", "foe:cyclops"]:
		var m := _training(who, 1)
		t.eq(m.enemies().size(), 0, "no unfinished opponent")
		t.eq(m.coming, 1, "the opponent is on the way")
		if not await _settle(m) or not t.eq(m.enemies().size(), 1, "one sparring partner"):
			return
		var e: Dictionary = m.enemies()[0]
		t.eq(e.bot.diff, 0.75, "the slider overrides campaign difficulty")
		t.eq(e.training, "still", "training instructions applied before the first step")
		t.eq(e.f.boss_phase, 0, "the dummy does not signal boss attacks")
		m.queue_free()
		await get_tree().process_frame

func test_training_cancel_does_not_register_partial_beasts() -> void:
	var m := _training("lion", 2)
	# (Closed before the first frame: Training's start is held while its partners are built, a whole lion in a frame.)
	m.over = true
	if not await _settle(m):
		return
	await get_tree().process_frame
	t.eq(m.enemies().size(), 0, "neither lion enters a closed match")
	t.eq(m.combat.fighters.size(), 1, "no extra combatant")
	t.eq(m.get_children().filter(func(node): return node is Beast).size(), 0, "no stranded build")

func test_headless_training_stays_immediate() -> void:
	var m := _training("lion", 2, false)
	t.eq(m.coming, 0, "no deferred work in a benchmark fight")
	t.eq(m.enemies().size(), 2, "both lions ready before setup returns")
	for e in m.enemies():
		t.check(e.training == "still" and e.f.skill == 0.75, "same difficulty and behaviour")
	m.enemies()[0].f.die("test")
	m._check_round(0.0)
	t.eq(m.enemies().size(), 3, "headless beast respawns are immediate too")
	t.eq(m.enemies().back().f.skill, 0.75, "headless replacements keep selected difficulty")

func test_leave_training_while_a_monster_is_being_built() -> void:
	var m := _training("dragon", 2)
	await get_tree().process_frame
	t.check(m.coming > 0, "left while the monsters were still being built (%d to come)" % m.coming)
	m.let_go()
	for i in 30:
		await get_tree().process_frame
	t.check(not is_instance_valid(m), "leaving during a build releases the map and monsters")

func test_hunt_waits_for_the_party_and_first_wave_together() -> void:
	var m := Match.new()
	m.stage_always = true
	m.hold_always = true
	add_child(m)
	var peers := [{"id": 2, "name": "Bob", "kit": {"nailPot": 2}}, {"id": 3, "name": "Ann"}]
	m.setup({"mode": "hunt", "role": "host", "headless": true, "seed": 3, "peers": peers, "decrees": [], "hazards": []})
	var expected := 0
	for group in m.modes.hunt_wave(1):
		expected += 1 if group.get("boss", false) else int(group.n) + 1
	t.eq(m.enemies().size(), 0, "the pack does not block the first frame")
	t.eq(m.coming, peers.size() + expected, "all allies and beasts share a single queue")
	t.eq(m.start_coming, m.coming, "the room waits for the beasts too")
	t.eq(load("res://scripts/ui/menu.gd").fight_mood(m), "beast", "the hunt music excludes staged teammates")
	m.modes.check(0.01)
	t.check(m.hold and not m.over and m.modes.wave == 1, "an empty first frame is not a victory")
	if not await _settle(m):
		return
	t.check(not m.hold and m.start_coming == 0, "release after the complete party and pack")
	t.check(m.opening_foes.is_empty(), "no stale opening lineup")
	t.eq(m.humans().size(), 3, "all players admitted")
	t.eq(m.enemies().size(), expected, "party scaling preserved")
	t.eq(m.entities[1].inventory.get("nailPot"), 2, "the remote player's kit arrives before the beasts")
	for e in m.enemies():
		t.check(e.kind == "beast" and m._spawn_msg(e).kind == "beast", "each monster can be replicated")

func _den(staged: bool, arena := "colosseum") -> Match:
	var m := Match.new()
	m.stage_always = staged
	add_child(m)
	m.setup({"mode": "training", "role": "host", "training": {"enemy": "none"}, "arena": arena,
		"headless": true, "seed": 3, "decrees": ["lions"], "hazards": []})
	m.set_physics_process(false)
	return m

func _wait_den(m: Match) -> bool:
	var limit := Time.get_ticks_msec() + 20000
	while not m._den_ready and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	return t.check(m._den_ready, "the lion can be fully prepared before the decree")

func test_den_enters_on_the_same_tick_with_the_same_brain() -> void:
	var state := {}
	for staged in [false, true]:
		var m := _den(staged)
		var before := m.rng.state
		m._tick_den(0.25)
		if staged and not await _wait_den(m):
			return
		var waiting := m._den_lion
		t.check(not staged or (not waiting.visible and waiting.process_mode == Node.PROCESS_MODE_DISABLED), "no early entrance")
		t.eq(m.rng.state, before, "no match RNG consumed during preparation")
		t.check(m.coming == 0 and m.enemies().is_empty(), "a future decree cannot hold open a round")
		m.rng.randi()
		m._tick_den(4.5)
		t.eq(m.enemies().size(), 0, "no lion before the fifth second")
		m._tick_den(0.25)
		if not t.eq(m.enemies().size(), 1, "the lion arrives on time"):
			return
		var e: Dictionary = m.enemies()[0]
		t.check(not staged or (e.f == waiting and e.f.visible), "the hidden body is reused")
		var now := {"match_rng": m.rng.state, "lion_rng": e.f.rng.state, "ai": e.f.ai, "spawn": m._spawn_msg(e)}
		if staged:
			t.eq(now, state, "same seed, AI and spawn message as the direct path")
			var guest := Match.new()
			add_child(guest)
			guest.setup({"mode": "training", "role": "guest", "headless": true, "decrees": [], "hazards": []})
			guest.guest_spawn(now.spawn)
			var replica = guest.entity_by_id(e.id)
			t.check(replica != null and replica.f.species == "lion", "the client recognizes the lion")
		else:
			state = now
		m.queue_free()
		await get_tree().process_frame

func test_den_rechecks_the_gate_and_handles_a_short_deadline() -> void:
	var m := _den(true, "temple")
	m._tick_den(0.25)
	if not await _wait_den(m):
		return
	var old := m._den_lion
	var used := m.map_place("b", 0, true)
	m._tick_den(m.lion_t)
	if not t.eq(m.enemies().size(), 1, "the lion arrives despite the gate change"):
		return
	var e: Dictionary = m.enemies()[0]
	t.check(e.f != old and (e.spec.pos as Vector3).distance_to(used) > 0.5, "the occupied gate is skipped")
	await get_tree().process_frame
	t.check(not is_instance_valid(old), "the unused body is released")
	m.add_runtime_decree(Decrees.by_id("lions"))
	t.eq(m.lion_t, 1.0, "mid-fight decree has its own deadline")
	m._tick_den(0.5)
	m._tick_den(0.5)
	t.eq(m.enemies().size(), 2, "no delay even if preparation has not returned")
	await get_tree().process_frame
	await get_tree().process_frame
	t.eq(m.get_children().filter(func(c): return c is Beast).size(), 2, "no hidden duplicate")

func test_training_score_matches_the_opponents_before_and_after_entry() -> void:
	var menu := load("res://scripts/ui/menu.gd")
	for c in [["colosseum", "gladiator", "fight"], ["colosseum", "lion", "beast"], ["colosseum", "foe:cyclops", "boss"],
			["hippodrome", "gladiator", "hippodrome"], ["temple", "lion", "temple"], ["temple", "foe:giant", "boss"]]:
		var m := Match.new()
		m.stage_always = true
		add_child(m)
		m.setup({"mode": "training", "headless": true, "seed": 3, "decrees": [], "hazards": [],
			"arena": c[0], "training": {"enemy": c[1], "behaviour": "still"}})
		m.set_physics_process(false)
		t.eq(menu.fight_mood(m), c[2], "opening score for %s in %s" % [c[1], c[0]])
		if not await _settle(m):
			return
		t.eq(menu.fight_mood(m), c[2], "the score remains the same once the opponent enters")
		m.queue_free()
		await get_tree().process_frame

func test_staging_preserves_random_training_gear_and_bot_seeds() -> void:
	for decrees in [[], ["lottery"]]:
		var reference := []
		for staged in [false, true]:
			var m := Match.new()
			m.stage_always = staged
			add_child(m)
			m.setup({"mode": "training", "headless": true, "seed": 132, "decrees": decrees, "hazards": [],
				"training": {"enemy": "gladiator", "count": 3, "weapon": "random"}})
			m.set_physics_process(false)
			if not await _settle(m):
				return
			var actual := [m.rng.state]
			for e in m.enemies():
				t.check(not e.spec.has("_training_seed"), "replacement opponents get fresh seeds")
				actual.append([e.spec.loadout, e.bot.rng.seed, e.bot.diff])
			if staged:
				t.eq(actual, reference, "same random kit, AI seed and next random draw for all three partners")
			else:
				reference = actual
			m.queue_free()
			await get_tree().process_frame
