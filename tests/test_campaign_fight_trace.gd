extends Node
## The journey's fight ledger: it says what took each fighter's blood and it only watches.

const Ledger := preload("res://tools/campaign_fight_trace.gd")
var t

func _steps(n: int, ledger = null) -> void:
	for i in n:
		await get_tree().physics_frame
		if ledger != null:
			ledger.sample()

func _ring() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true, "seed": 5})
	return m

func test_blood_is_split_by_what_took_it() -> void:
	seed(21)
	var m := _ring()
	m.me.f.teleport(Vector3(0, 0, -12))   # (the player of a training bout is healed as he goes)
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	var man: Fighter = e.f
	await _steps(30)
	var ledger := Ledger.new(m)
	await _steps(2, ledger)
	Fire.add_spot(man.torso, "fire", 1.0)
	await _steps(60, ledger)
	var row: Dictionary = ledger.finish("timeout").foes[0]
	t.check(absf(row.fire - 0.6 * 0.5) < 0.05, "half a second of one burning part costs 0.3 blood (%.2f)" % row.fire)
	t.eq(row.pool, 0.0, "no pool under him")
	t.check(row.burning_s > 0.4, "time alight (%.2f)" % row.burning_s)
	t.eq(row.hits, 0, "a burn is not a hit")
	ledger = Ledger.new(m)
	await _steps(1, ledger)
	for x in range(-6, 7):
		for z in range(-6, 7):
			m.throwables.add_liquid("fire", man.torso.global_position * Vector3(1, 0, 1) + Vector3(x, 0, z) * Throwables.CELL, 0.6)
	await _steps(110, ledger)
	row = ledger.finish("timeout").foes[0]
	t.check(row.pool >= 0.8 - 0.001, "the pool is counted by its own ticks (%.2f)" % row.pool)
	t.check(row.fire > 0.0, "and the flames that caught on him by theirs (%.2f)" % row.fire)
	m.queue_free()

func test_a_boss_row_tells_a_warning_from_a_hit() -> void:
	var m := _ring()
	m.mode = "campaign"
	m.evolution = true
	var b: Beast = m.spawn_beast(m.enemy_spec({"beast": "dragon", "boss": true}, 0, 1)).f
	b.set_physics_process(false)
	var ledger := Ledger.new(m)
	b.boss_warn("breath", 0.5)
	await _steps(2, ledger)
	var part: VoxelPart = m.me.f.torso
	ledger._hit({"kind":"hit", "char":m.me.f, "part":part, "attacker":b, "bite":true, "res":{"dmg":12.0}})
	ledger._hit({"kind":"hit", "char":m.me.f, "part":part, "attacker":b, "bite":true, "res":{"dmg":0.0, "blocked":true}})
	var row := ledger.finish("timeout")
	t.eq(row.boss.warnings, {"breath":1}, "one announced breath")
	t.eq(row.boss.hits, 1, "one contact did harm, the blocked one is no hit")
	t.eq(row.boss.dealt, 12.0, "damage dealt")
	t.eq(row.seats[0].by, {"bite":12.0}, "by the jaws")
	t.eq(row.seats[0].parts, {"torso":12.0}, "on the trunk")
	m.queue_free()

func test_the_ledger_draws_nothing_from_chance() -> void:
	var m := _ring()
	await _steps(10)
	seed(77)
	var plain := [randi(), randi()]
	seed(77)
	var ledger := Ledger.new(m)
	ledger.sample()
	ledger.sample()
	ledger.finish("timeout")
	t.eq([randi(), randi()], plain, "the shared dice are where they were")
	m.queue_free()
