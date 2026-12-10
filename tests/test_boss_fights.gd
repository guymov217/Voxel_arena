extends Node
## A boss is in the fight till he dies (the owner: "a special case is the boss fights only: if the giant or the bosses are disabled and cannot walk, the fight goes on until the boss dies").
## Any other man lying on the sand unable to stand, or with nothing left to hurt anyone with, is counted beaten after a few seconds and the bout goes on without him (Match._unfit, tests/
## test_giants.gd); a boss of a boss bout (the ladder's `boss`: the Cyclops, Polyphemus, the Titan, the beasts) is not, whatever has been done to him: only his death ends it, and a statue is
## out of it as any man is.

var t

func _bout() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 1, "headless": true, "seed": 5})
	for e in m.enemies():
		e.f.die("wounds")
	m.me.drive = func(_e): return {}
	return m

## A giant let in at the far end of the sand, bare-handed, his legs gone: down, unable to stand, and nothing in his hands to hurt anyone with.
func _cripple(m: Match, boss: bool) -> Dictionary:
	var spec: Dictionary = m.enemy_spec({"e": "cyclops"}, 0, 1)
	spec.pos = Vector3(0, 0.1, 9.0)
	spec.yaw = PI
	spec.boss = boss
	var ge = m.spawn_fighter(spec)
	for i in 30:
		m.me.f.blood = 100.0
		await get_tree().physics_frame
	var g: Fighter = ge.f
	for side in ["R", "L"]:
		var w = g.release(side)
		if w != null:
			m.combat.loose_weapons.erase(w)
			w.queue_free()
	g.cord_legs = 0.0
	g.fall(60.0, true)
	return ge

func test_a_boss_who_cannot_stand_is_in_the_fight_till_he_dies() -> void:
	for boss in [false, true]:
		var m := _bout()
		var ge: Dictionary = await _cripple(m, boss)
		var g: Fighter = ge.f
		t.check(bool(ge.get("boss", false)) == boss, "%s: the entry says what he is" % ["a boss" if boss else "a giant of no boss bout"])
		var out_at := -1.0
		for i in 120 * 24:
			m.me.f.blood = 100.0
			g.blood = maxf(g.blood, 60.0)
			await get_tree().physics_frame
			if out_at < 0.0 and (ge.get("beaten", false) or m.over):
				out_at = i / 120.0
		t.check(g.alive and not g.can_stand() and m._spent(g, ge), "%s: he lives, cannot stand and has nothing to hurt with (state %s)" % ["boss" if boss else "giant", g.state])
		if boss:
			t.check(out_at < 0.0 and not m.over and not ge.get("beaten", false), "a boss: twenty-four seconds of it and the fight is still on (out at %.1f s, over %s)" % [out_at, m.over])
			t.check(m._boss_fights_on(ge) and float(ge.get("unfit_t", 0.0)) < 1.0 and not m._unfit(ge, 0.0), "and nothing counts him down (unfit %.1f)" % float(ge.get("unfit_t", 0.0)))
			# His death ends it: the round is called over him and he is held down.
			g.die("wounds")
			for i in 120 * 3:
				m.me.f.blood = 100.0
				await get_tree().physics_frame
			t.check(ge.get("beaten", false) or m.over or m.between > 0.0, "dead, the round is called (beaten %s, over %s, between %.1f)" % [str(ge.get("beaten", false)), m.over, m.between])
		else:
			t.check(out_at > 0.0 and out_at < 12.0, "a giant of no boss bout: counted beaten within the count, as before (%.1f s)" % out_at)
		m.queue_free()
		await get_tree().physics_frame

## A boss that is only a boss while he lives: a statue is out of the fight, and one flagged a boss who is dead is no part of it.
func test_a_statue_or_a_dead_boss_is_out_of_it() -> void:
	var m := _bout()
	var ge: Dictionary = await _cripple(m, true)
	t.check(m._boss_fights_on(ge), "a boss lying crippled is in the fight")
	Stone.petrify(ge.f, "torso", -1, null, true)
	t.check(not m._boss_fights_on(ge) and m._unfit(ge, 0.1), "turned to stone he is out of it")
	Stone.release_all(ge.f)
	ge.f.die("wounds")
	t.check(not m._boss_fights_on(ge), "dead he is out of it")
	m.queue_free()
	await get_tree().physics_frame

## A beast boss is a boss as a man is: a lion of the ladder's boss bouts.
func test_a_beast_boss_is_a_boss() -> void:
	var m := _bout()
	var b = m.spawn_beast({"beast": "lion", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 9.0), "yaw": PI, "boss": true})
	var c = m.spawn_beast({"beast": "lion", "team": Match.ENEMY_TEAM, "pos": Vector3(4, 0.1, 9.0), "yaw": PI})
	for i in 30:
		await get_tree().physics_frame
	t.check(m._boss_fights_on(b) and not m._boss_fights_on(c), "the boss lion is in the fight on any account, the other is a beast like any")
	m.queue_free()
	await get_tree().physics_frame

## A man down on the sand who still lands blows, or whom a foe keeps striking (a boar that knocks him down again the second he is up), is in the fight: neither count runs
## (user: he lost a bout to a boar, "None of you can stand", while he still struck it). Lying there unharried and striking nothing, he is out of it as before.
func test_a_man_down_who_still_fights_is_not_counted_out() -> void:
	var m := _bout()
	await get_tree().physics_frame
	var e: Dictionary = m.me
	var f: Fighter = e.f
	f.fall(60.0, true)
	t.check(f.state != "stand", "he is down (%s)" % f.state)
	var dt := 0.1
	var ticks := int((Match.DOWN_OUT + Match.UNFIT_OUT + 2.0) / dt)
	for mode_ in ["landing blows", "struck", "neither"]:
		e.down_t = 0.0
		e.unfit_t = 0.0
		f.remove_meta("landed_at")
		m.last_hit_of.erase(f)
		var out := false
		for i in ticks:
			if mode_ == "landing blows":
				f.set_meta("landed_at", m.time)
			elif mode_ == "struck":
				m.last_hit_of[f] = {"at": m.time}
			out = m._unfit(e, dt) or out
		if mode_ == "neither":
			t.check(out, "lying there, striking nothing and struck by nothing, he is out of it after %.0f s" % Match.DOWN_OUT)
		else:
			t.check(not out and float(e.down_t) < 0.5, "%s from the sand, he is still in the fight (down %.1f s)" % [mode_, float(e.down_t)])
	m.queue_free()
	await get_tree().physics_frame

## A boss tires (user: the Big Lion never stopped attacking): after Beast.BOSS_WIND lunges it backs off and stands Beast.BOSS_REST seconds, lunging at nobody, then comes on again.
## A lion of no boss bout fights as it did.
func test_a_boss_beast_tires_and_gives_him_an_opening() -> void:
	for boss in [true, false]:
		var m := _bout()
		var be = m.spawn_beast({"beast": "lion", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 6.0), "yaw": PI, "boss": boss, "scale": 2.0 if boss else 1.0})
		var b: Beast = be.f
		var rests := 0
		var lunges_in_rest := 0
		var was := ""
		var toil_at := 0
		for i in 120 * 30:
			m.me.f.blood = 100.0
			await get_tree().physics_frame
			var mode_ := String(b.ai.get("mode", ""))
			if mode_ == "rest" and was != "rest":
				rests += 1
				toil_at = int(b.ai.get("toil", 0))
			if mode_ == "rest" and int(b.ai.get("toil", 0)) > toil_at:
				lunges_in_rest += 1
			was = mode_
		if boss:
			t.check(rests >= 1 and lunges_in_rest == 0, "the boss lion stops to rest between its attacks (%d rests, %d lunges in them)" % [rests, lunges_in_rest])
		else:
			t.check(rests == 0, "a lion of no boss bout never does (%d)" % rests)
		m.queue_free()
		await get_tree().physics_frame
