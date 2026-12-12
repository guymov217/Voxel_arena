extends Node
## What the campaign's gladiators come with by the bout (the owner: "the gladiators of the campaign get stronger with the stage of the campaign, not with the player's strength, in every stat"): the data
## ramps their toughness and strength; the blow, the breath, the footing and the blood are what the trainer lets a man have before that bout (Training.foe_mods), and nothing the player is.

var t

const FOUR := ["blow", "wind", "footing", "bleed"]

func _foe(stage: int, en: Dictionary, mode := "campaign") -> Dictionary:
	var m := Match.new()
	m.mode = mode
	m.stage = stage
	m.rng.seed = 5
	var spec := m.enemy_spec(en, 0, 1)
	m.free()
	return spec

func test_the_first_bouts_men_are_as_the_data_has_them() -> void:
	for st in [1, 2]:
		var mods: Dictionary = _foe(st, {"e": "murmillo"}).mods
		for k in FOUR:
			t.check(not mods.has(k), "bout %d: no %s yet (the trainer lets nobody anything before the third)" % [st, k])
		t.check(is_equal_approx(float(mods.get("strength", 0.0)), 1.1), "bout %d: the murmillo's own strength stays (x%.2f)" % [st, float(mods.get("strength", 0.0))])

func test_a_gladiator_grows_in_the_four_abilities_with_the_bout() -> void:
	var last := {"blow": 1.0, "wind": 1.0, "footing": 1.0, "bleed": 1.0}
	for st in [3, 5, 10, 16, 20, 24, 40, 64]:
		var mods: Dictionary = _foe(st, {"e": "murmillo"}).mods
		var want := Training.foe_mods(st)
		var ok := true
		for k in FOUR:
			ok = ok and is_equal_approx(float(mods.get(k, 0.0)), float(want.get(k, -1.0)))
			var up: bool = float(mods.get(k, 1.0)) <= float(last[k]) if k == "bleed" else float(mods.get(k, 1.0)) >= float(last[k])
			t.check(up, "bout %d: %s is not below the bout before's (x%.3f)" % [st, k, float(mods.get(k, 0.0))])
			last[k] = float(mods.get(k, 1.0))
		t.check(ok, "bout %d: blow x%.3f, breath x%.3f, footing x%.3f, blood x%.3f are what the trainer lets a man have by then" % [st, float(mods.get("blow", 0.0)), float(mods.get("wind", 0.0)), float(mods.get("footing", 0.0)), float(mods.get("bleed", 0.0))])
	var top: Dictionary = _foe(64, {"e": "murmillo"}).mods
	t.check(is_equal_approx(float(top.blow), 1.0 + Training.effect(30.0) / 100.0) and is_equal_approx(float(top.wind), 1.0 + Training.effect(36.0) / 100.0), "late in the campaign: the blow at Ictus 30 and the breath at Spiritus 36")
	t.check(is_equal_approx(float(top.footing), 1.0 + Training.effect(45.0) / 100.0) and is_equal_approx(float(top.bleed), 1.0 - Training.effect(45.0) / 100.0), "and the footing and the blood at 45, as far as the trainer goes")
	var bout10: Dictionary = _foe(10, {"e": "murmillo"}).mods
	t.check(is_equal_approx(float(bout10.blow), 1.0 + Training.effect(18.0) / 100.0), "the tenth bout: 18 points a man could have (x%.3f)" % float(bout10.blow))

func test_what_the_data_gives_is_left_as_it_is_and_what_a_man_has_of_his_own_is_grown_upon() -> void:
	var en := {"e": "murmillo", "gear": {"mods": {"toughness": 1.27, "strength": 1.198}}}
	var mods: Dictionary = _foe(10, en).mods
	t.check(is_equal_approx(float(mods.toughness), 1.27) and is_equal_approx(float(mods.strength), 1.198), "the bout's toughness and strength of the data: as they are")
	var berserk: Dictionary = _foe(64, {"e": "berserker"}).mods
	t.check(is_equal_approx(float(berserk.bleed), 1.3 * (1.0 - Training.effect(45.0) / 100.0)), "a berserker bleeds more than the others (x1.3) and the bout takes from that as from any man's (x%.3f)" % float(berserk.bleed))

func test_the_player_does_not_enter_into_it() -> void:
	Save.reset()
	var plain: Dictionary = _foe(20, {"e": "praetorian"}).mods
	Save.set_value("trainer", {"vis": 30, "ictus": 30, "spiritus": 36, "corium": 45, "sanguis": 45, "firmitas": 45})
	var trained: Dictionary = _foe(20, {"e": "praetorian"}).mods
	t.check(plain == trained, "a player taught everything or nothing: the same foe")
	Save.reset()

func test_bosses_giants_beasts_and_the_other_modes_are_left_alone() -> void:
	for k in FOUR:
		t.check(not _foe(20, {"e": "murmillo", "boss": true}).mods.has(k), "a boss: no %s of the bout" % k)
		# The troll has its own reduced blow, independent of the training curve.
		for stage in [1, 20, 64]:
			var mods: Dictionary = _foe(stage, {"e": "troll"}).mods
			if k == "blow":
				t.eq(mods.get(k), 0.58, "the ordinary troll keeps its authored blow at stage %d" % stage)
			else:
				t.check(not mods.has(k), "the troll receives no %s growth at stage %d" % [k, stage])
		t.check(not _foe(20, {"e": "murmillo"}, "training").mods.has(k), "in the training ground: no %s of the bout" % k)
		t.check(not _foe(20, {"e": "murmillo"}, "duel").mods.has(k), "in a duel: no %s of the bout" % k)
	t.eq(String(_foe(20, {"beast": "wolf"}).get("kind", "")), "beast", "a beast is a beast still, with no mods of the bout")
