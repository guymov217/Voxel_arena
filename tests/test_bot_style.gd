extends Node
## A bot reads the way he fights off the weapon in his hand, and reads it again when that weapon is gone (the owner: the game crashed "in the middle of the forge": `Bot.update: Invalid access to
## property or key 'reach' on a base object of type 'Nil'`). The spear he had read his style off was freed (thrown and swept off the sand, broken up); a freed object compares equal to the empty
## hand, so `w != style_w` was false for a man with nothing in it, the spear's style stayed, and the reach of the spear was read off nothing.

var t

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.state = "dead"
	return m

func _bot(m: Match, pos: Vector3, yaw: float, lo: Dictionary, team: int) -> Dictionary:
	return m.spawn_fighter({"kind": "bot", "name": "B%d" % team, "loadout": lo, "team": team, "pos": pos, "yaw": yaw, "diff": 0.7})

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func test_a_spear_freed_under_a_bot_does_not_leave_him_fighting_with_its_reach() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), 0.0, {"main": "spear", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 3), PI, {"main": "gladius", "off": ""}, 0)
	await _steps(30)
	var b: Bot = e.bot
	var inp = b.update(1.0 / 120.0, foe.f, m._world_of(e))
	t.check(inp is Dictionary and b.style == "spear", "a man with a spear fights in the spear's style (%s)" % b.style)
	# the spear goes: let go of, and freed (as a thrown one is when it is swept up, or one broken up)
	var spear: Weapon = e.f.weapons.R
	t.check(spear != null and e.f.release("R") == spear, "the spear is out of his hand")
	Combat.current.loose_weapons.erase(spear)
	for body in spear.bodies():
		if is_instance_valid(body):
			body.free()
	t.check(not is_instance_valid(spear), "and freed")
	t.check(e.f.weapons.R == null, "his hand is empty")
	inp = b.update(1.0 / 120.0, foe.f, m._world_of(e))
	t.check(inp is Dictionary, "the bot went on thinking (the turn of his mind did not fail on a spear that was not there)")
	t.check(b.style == "fists", "and fights as a man with his fists now (%s)" % b.style)
	t.check(b.style_w == null, "the freed spear is not what he remembers his style by")
	m.queue_free()

func test_a_spear_let_go_of_and_lying_far_off_is_left_the_same_way() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), 0.0, {"main": "spear", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 3), PI, {"main": "gladius", "off": ""}, 0)
	await _steps(30)
	var b: Bot = e.bot
	b.update(1.0 / 120.0, foe.f, m._world_of(e))
	t.check(b.style == "spear", "a spear in hand")
	var spear: Weapon = e.f.release("R")
	t.check(spear != null and is_instance_valid(spear), "let go of, lying there")
	# (lying nearer than the other man, he would go and take it up: his style stays the spear's till he has it)
	var inp = b.update(1.0 / 120.0, foe.f, m._world_of(e))
	t.check(inp is Dictionary and inp.has("faceAt"), "a spear near him: he turns to go for it")
	spear.global_position = Vector3(30.0, 0.3, 0.0)
	await _steps(2)
	inp = b.update(1.0 / 120.0, foe.f, m._world_of(e))
	t.check(inp is Dictionary and b.style == "fists", "a spear far off the sand: he fights with his fists (%s)" % b.style)
	m.queue_free()
