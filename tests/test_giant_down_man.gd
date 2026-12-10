extends Node
## Giants against a man lying on the sand, and how long a giant keeps his feet (the owner's #137: "when a player lies on the floor the giants have a hard time attacking him, mostly the giant without a
## weapon"; and "the giants are hurt and fall off their legs far too easily").
##
## The blow: an armed giant stood a metre off a man lying there and brought his weapon's head down two metres past him; he now stands where his blows have been bringing the head down to the sand
## (Bot.down_reach, learnt from each blow). The foot: a giant's stamp looked down one line only (the leg's), and a man lying a hand off it was never stamped on (Fighter._stomp_spot, STOMP_WIDE); and a
## giant stamps between his blows whenever a man lies under his foot (Bot, GIANT_STAMP_RATE).
## The legs: a giant went down at a man's blood (14) and legs; he stands now until his blood is nearly out (Fighter.GIANT_STAND_BLOOD) and on legs a man would fall on.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false, "immortal": false}, "headless": true, "decrees": [], "hazards": [], "seed": 3, "loadout": {"main": "", "off": ""}})
	return m

func _count(f: Fighter) -> int:
	var n := 0
	for p in f.parts:
		n += p.alive_count
	return n

## A giant (its own bot) for `secs` seconds over the player lying still on the sand, kept alive: the voxels it takes of him.
func _over_man_down(kind: String, secs: float) -> int:
	seed(3)
	var m := _match()
	var me: Fighter = m.me.f
	m.me.drive = func(_e): return {}
	me.teleport(Vector3(0, 0.1, 0))
	var spec: Dictionary = m.enemy_spec({"e": kind, "boss": true}, 0, 1)
	spec.pos = Vector3(0, 0.1, 4.0)
	spec.yaw = PI
	m.spawn_fighter(spec)
	await _steps(30)
	me.fall(600.0, true)
	var n0 := _count(me)
	for k in int(secs * 120.0):
		me.blood = maxf(me.blood, 60.0)
		me.alive = true
		me.down_timer = maxf(me.down_timer, 5.0)
		await get_tree().physics_frame
	var lost := n0 - _count(me)
	m.queue_free()
	await _steps(4)
	return lost

func test_an_armed_giant_brings_his_blows_down_on_a_man_lying_there() -> void:
	var lost := await _over_man_down("cyclops", 20.0)
	t.check(lost > 300, "the Cyclops takes more than 300 voxels of a man lying still in twenty seconds (%d; it was a hundred in thirty)" % lost)

func test_the_giant_without_a_weapon_stamps_on_a_man_lying_there() -> void:
	var lost := await _over_man_down("giant", 20.0)
	t.check(lost > 60, "Polyphemus, bare-handed, takes more than 60 voxels of a man lying still in twenty seconds (%d; it was 41 in thirty)" % lost)

func test_a_giant_stands_on_blood_a_man_falls_on() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(30, 0, 30))
	var g = m.spawn_fighter(m.enemy_spec({"e": "cyclops", "boss": true}, 0, 1))
	g.erase("bot")
	g.drive = func(_e): return {}
	g.f.teleport(Vector3(0, 0.1, 0))
	var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(4, 0.1, 0), "yaw": PI})
	v.erase("bot")
	v.drive = func(_e): return {}
	await _steps(120)
	for b in [10.0, 6.0]:
		g.f.blood = b
		v.f.blood = b
		t.check(g.f.can_stand() and not v.f.can_stand(), "at blood %.0f the giant can stand (%s), the man cannot (%s)" % [b, str(g.f.can_stand()), str(v.f.can_stand())])
	g.f.blood = Fighter.GIANT_STAND_BLOOD - 1.0
	t.check(not g.f.can_stand(), "but with his blood nearly out the giant goes down too")
	m.queue_free()
	await _steps(4)
