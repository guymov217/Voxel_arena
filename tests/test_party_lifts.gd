extends Node
## A competitive round never offers or accepts rescue, even for two teammates
## or when an old client sends the held button in its input packet.

var t

func _room(mode: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": mode, "stage": 1, "role": "host", "headless": true, "seed": 9,
		"peers": [{"id": 7, "name": "Friend", "loadout": {"main": "axe"}}],
		"teams": {1: 0, 7: 0}, "decrees": [], "hazards": []})
	return m

func test_competitive_fatal_blow_does_not_wait_for_rescue() -> void:
	for mode in ["pvp", "teams"]:
		var m := _room(mode)
		var other: Dictionary = m.humans()[1]
		t.eq(other.team == m.me.team, mode == "teams", "%s: correct opponents or teammates" % mode)
		m.me.f.die("wounds")
		t.check(not m.me.f.alive and m.me.f.dying == 0.0 and not m.me.f.spared, "%s: fatal hit resolves immediately" % mode)
		m.queue_free()
		await get_tree().physics_frame

func test_no_competitive_prompt_or_lift_even_with_a_stale_dying_state() -> void:
	var m := _room("teams")
	var hud := Hud.new(m)
	var helper: Dictionary = m.me
	var fallen: Dictionary = m.humans()[1]
	fallen.f.teleport(helper.f.torso.global_position + Vector3.RIGHT * 0.8)
	fallen.f.dying = 6.0
	for mode in ["duel", "bo3", "ffa", "pvp", "teams", "king", "tourney", "hill", "lastLimb", "forgefight"]:
		m.mode = mode
		for role in ["host", "guest"]:
			m.role = role
			t.check(m.dying_friend_of(helper) == null, "%s/%s: no selectable rescue" % [mode, role])
			var prompt := hud._prompt_for(helper.f)
			t.check(prompt.is_empty() or not prompt[0].has("revive"), "%s/%s: no B prompt" % [mode, role])
			t.check(hud._prompt_for(fallen.f).is_empty(), "%s/%s: no promise of rescue" % [mode, role])
		m.role = "host"
		helper.input = {"revive": true}
		m._lift_tick(Fighter.LIFT_T + 0.1)
		t.eq(fallen.f.dying, 6.0, "%s: the host cannot lift a fallen player" % mode)
	# A packed command from an older client keeps all other buttons.
	var old := PlayerInput.unpack(PlayerInput.pack({"revive": true, "kick": true, "grip": true}))
	t.check(old.revive, "legacy packet carries the held button")
	var received := m._fair_input(fallen, old)
	t.check(not received.revive and received.kick and received.grip, "host filters only rescue")
	m.probe_input = {"revive": true, "grip": true}
	for role in ["host", "guest"]:
		m.role = role
		var inp := m._player_input(helper.f, 1.0 / 120.0)
		t.check(not inp.revive and inp.grip, "%s: held rescue ignored before prediction" % role)
	hud.free()
	m.queue_free()

func test_cooperative_lifts_require_a_teammate_and_work_for_a_guest() -> void:
	var m := _room("campaign")
	var hud := Hud.new(m)
	var helper: Dictionary = m.humans()[1]
	var f: Fighter = m.me.f
	helper.f.teleport(f.torso.global_position + Vector3.RIGHT * 0.8)
	f.die("wounds")
	t.check(f.alive and f.dying > 0.0, "cooperative lethal wound allows rescue")
	for mode in ["campaign", "coop", "hunt", "endless"]:
		m.mode = mode
		m.role = "guest"
		t.check(m.dying_friend_of(helper) == m.me, "%s: friend can be selected" % mode)
		t.eq(hud._prompt_for(helper.f)[0], ["revive"], "%s: rescue key remains visible" % mode)
		t.check(not hud._prompt_for(f).is_empty(), "%s: fallen player sees time left" % mode)
	m.mode = "campaign"
	m.role = "host"
	helper.team = 1
	t.check(not m._may_spare(f, "wounds") and m.dying_friend_of(helper) == null, "opponents can never rescue one another")
	helper.team = m.me.team
	helper.input = m._fair_input(helper, PlayerInput.unpack(PlayerInput.pack({"revive": true})))
	m._lift_tick(Fighter.LIFT_T + 0.1)
	t.check(f.alive and f.dying == 0.0 and f.lifts == 1, "host accepts a cooperative player's rescue input")
	hud.free()
	m.queue_free()
