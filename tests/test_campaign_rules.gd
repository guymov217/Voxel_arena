extends Node
## What the trainer's teaching counts for, and where (the owner: "valid only in the campaign modes, in multiplayer and alone; in the other modes the player feels the weight limit all the same, but his stats
## are the most there are, the most the trainer teaches"). In the campaign's own fights, alone and in a party, a man is what the trainer made of him. In every other mode nothing is bought, and every
## player has each ability at its limit, Valour with them (the most a man can be). The weight a weapon asks of an arm (Fighter.carry_share) is held against the strength a man has in every mode.

var t

func _menu() -> Node:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	return menu

func _steps(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func test_only_the_campaign_counts_what_the_trainer_taught() -> void:
	t.check(Training.campaign_rules("campaign", false), "the campaign's fights are the campaign's")
	t.check(Training.campaign_rules("yard", false), "and the yard they are fought from")
	t.check(not Training.campaign_rules("yard", true), "but not the yard of a friends' Arena room")
	for mode in ["duel", "bo3", "ffa", "pvp", "hunt", "teams", "king", "tourney", "hill", "lastLimb", "forgefight", "endless", "training", "circus"]:
		t.check(not Training.campaign_rules(mode, false) and not Training.campaign_rules(mode, true), "%s is not the campaign's" % mode)

func test_outside_the_campaign_every_ability_is_at_its_limit() -> void:
	var top := Training.max_mods()
	var valour := 1.0 + float(Training.ABILITIES.virtus.max) / 100.0   # (Valour adds its per cent to every ability, on top of them)
	t.check(is_equal_approx(float(top.strength), (1.0 + Training.effect(30.0) / 100.0) * valour), "strength at Vis 30 and Valour 10: x%.3f" % float(top.strength))
	t.check(is_equal_approx(float(top.blow), (1.0 + Training.effect(30.0) / 100.0) * valour), "the blow at Ictus 30: x%.3f" % float(top.blow))
	t.check(is_equal_approx(float(top.wind), (1.0 + Training.effect(36.0) / 100.0) * valour), "the breath at Spiritus 36: x%.3f" % float(top.wind))
	t.check(is_equal_approx(float(top.toughness), (1.0 + Training.effect(45.0) / 100.0) * valour) and is_equal_approx(float(top.footing), (1.0 + Training.effect(45.0) / 100.0) * valour), "the hide and the footing at 45: x%.3f" % float(top.toughness))
	t.check(is_equal_approx(float(top.bleed), (1.0 - Training.effect(45.0) / 100.0) * (1.0 - float(Training.ABILITIES.virtus.max) / 100.0)), "and the blood clots: x%.3f" % float(top.bleed))
	t.check(Training.max_stats().get("virtus", 0) == Training.ABILITIES.virtus.max, "Valour is among them, on top of the other six")
	for id in Training.ORDER:
		t.check(Training.max_stats().get(id, 0) == Training.ABILITIES[id].max, "%s at its limit" % id)
	t.check(float(top.strength) > 1.0 + Training.effect(30.0) / 100.0, "so the most a man can be is more than the trainer alone makes of him")
	var taught := {"vis": 9}
	t.check(is_equal_approx(float(Training.mods_for("campaign", false, taught).strength), 1.0 + Training.effect(9.0) / 100.0), "in the campaign he is what he was taught (Vis 9)")
	t.check(Training.mods_for("ffa", false, taught) == top and Training.mods_for("duel", false, {}) == top, "and in any other fight what he was taught does not matter: he has all of it")

func test_the_fights_of_the_menu_follow_it() -> void:
	Save.reset()
	var menu := _menu()
	await _steps(2)
	Save.set_value("trainer", {"vis": 9})
	var top := Training.max_mods()
	# a duel of its own (no campaign): every ability at its limit, whatever he was taught
	menu.start({"mode": "duel", "decrees": [], "hazards": [], "headless": true})
	await _steps(2)
	var f: Fighter = menu.match_.me.f
	var got := [float(f.mods.get("strength", 0.0)), float(f.mods.get("blow", 0.0)), float(f.mods.get("wind", 0.0)), float(f.mods.get("toughness", 0.0)), float(f.mods.get("footing", 0.0))]
	t.check(is_equal_approx(got[0], float(top.strength)) and is_equal_approx(got[1], float(top.blow)) and is_equal_approx(got[2], float(top.wind)) and is_equal_approx(got[3], float(top.toughness)) and is_equal_approx(got[4], float(top.footing)), "a duel: his strength x%.2f, blow x%.2f, breath x%.2f, hide x%.2f, footing x%.2f are the trainer's most, whatever he was taught" % got)
	menu._end_match()
	# the friends' Arena room: the same
	menu._box_on()
	menu.start({"mode": "ffa", "decrees": [], "hazards": [], "headless": true})
	await _steps(2)
	var g: Fighter = menu.match_.me.f
	t.check(is_equal_approx(float(g.mods.get("strength", 0.0)), float(top.strength)) and is_equal_approx(float(g.mods.get("blow", 0.0)), float(top.blow)), "the friends' room: all of it too (x%.2f)" % float(g.mods.get("strength", 0.0)))
	menu._end_match()
	menu._box_off()
	# the campaign: only what he was taught
	menu.start({"mode": "campaign", "stage": 1, "headless": true})
	await _steps(2)
	var c: Fighter = menu.match_.me.f
	t.check(is_equal_approx(float(c.mods.get("strength", 0.0)), 1.0 + Training.effect(9.0) / 100.0), "the campaign: only what he was taught (x%.2f)" % float(c.mods.get("strength", 0.0)))
	t.check(not c.mods.has("blow"), "and none of what he was not")
	menu._end_match()
	menu.queue_free()
	Save.reset()

## The weight a weapon asks of an arm is held against the strength a man has, in every mode: at the trainer's limit a war hammer is a little too much for the arm, for an untrained man more.
func test_a_war_hammer_is_held_against_the_strength_in_every_mode() -> void:
	var shares := {}
	for run in [["duel", "top"], ["duel", "plain"], ["training", "top"], ["training", "plain"]]:
		var m := Match.new()
		add_child(m)
		var opts := {"mode": run[0], "headless": true, "seed": 1, "decrees": [], "hazards": [], "loadout": {"main": "warhammer", "off": ""}}
		if run[0] == "training":
			opts["training"] = {"enemy": "none"}
		if run[1] == "top":
			opts["mods"] = Training.max_mods()
		m.setup(opts)
		for i in 10:
			await get_tree().physics_frame
		var f: Fighter = m.me.f
		shares["%s %s" % [run[0], run[1]]] = f.carry_share(f.weapons[f.two_side])
		m.queue_free()
		await get_tree().process_frame
	for mode in ["duel", "training"]:
		var top: float = shares["%s top" % mode]
		var plain: float = shares["%s plain" % mode]
		t.check(top < 1.0 and top > 0.7 and plain < 0.7 and top > plain, "%s: the war hammer keeps %.2f of the arm at the trainer's limit and %.2f of an untrained man's" % [mode, top, plain])

func _man(m: Match, who: String):
	for e in m.entities:
		if String(e.spec.get("name", "")) == who:
			return e.f
	return null

## The mods the host made of each man (the menu: Training.mods_for) are on the men he builds, a friend's too: in a duel built by Modes, in the yard and for one who comes into the yard late.
func test_every_man_of_a_room_is_built_with_the_mods_the_host_made_of_him() -> void:
	for mode in ["duel", "yard"]:
		var m := Match.new()
		add_child(m)
		m.setup({"mode": mode, "role": "host", "headless": true, "seed": 3, "decrees": [], "hazards": [], "name": "Ann", "loadout": {"main": "gladius", "off": ""}, "mods": {"strength": 1.25},
			"peers": [{"id": 2, "name": "Bob", "loadout": {"main": "axe"}, "mods": {"strength": 1.4, "blow": 1.2}}]})
		await _steps(4)
		var ann = _man(m, "Ann")
		var bob = _man(m, "Bob")
		t.check(ann != null and bob != null, "%s: both men are in" % mode)
		if ann == null or bob == null:
			m.queue_free()
			continue
		t.check(is_equal_approx(float(ann.mods.get("strength", 0.0)), 1.25), "%s: Ann has what the menu gave her (x%.2f)" % [mode, float(ann.mods.get("strength", 0.0))])
		t.check(is_equal_approx(float(bob.mods.get("strength", 0.0)), 1.4) and is_equal_approx(float(bob.mods.get("blow", 0.0)), 1.2), "%s: and the friend what the host made of him (x%.2f, blow x%.2f)" % [mode, float(bob.mods.get("strength", 0.0)), float(bob.mods.get("blow", 0.0))])
		if mode == "yard":
			await m.add_peer(3, {"name": "Cid", "loadout": {"main": "axe"}, "mods": {"strength": 1.3}})
			await _steps(4)
			var cid = _man(m, "Cid")
			t.check(cid != null and is_equal_approx(float(cid.mods.get("strength", 0.0)), 1.3), "one who came in late is what the host made of him too")
		m.queue_free()
		await _steps(2)
