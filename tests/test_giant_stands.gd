extends Node
## A giant who stands where he is put stays there (user, #443: "the giants tend to walk to the left even when they stand in place, just as the gladiators did"). The rule that keeps a player's man where he stands
## (Fighter.IDLE_AFTER: a man over 0.25 m/s is a man who walks, and a walk once begun goes on of itself, a heavy man's sway is enough to start it) was a human's alone, and a bot's giant that was told to wait, the Cyclops
## the worst, walked off to his left for good: 8.7 m in 20 s, 11 steps, with the man far off. A giant of myth, bot or not, has the rule now (Match sets `idle_ok` for him); with a foe within IDLE_FOE the fight's own
## dynamics are as they were. Measured here: each giant told to stand (the training dummy's `still`), the man 60 m off, after six seconds to settle, for fifteen.

var t

func _drift(nm: String, secs: float) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:" + nm, "respawn": false, "immortal": true, "behaviour": "still"}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "", "off": ""}})
	m.me.f.teleport(Vector3(0, 0.1, -60.0))
	m.me.drive = func(_e): return {}
	var c: Fighter = m.enemies()[0].f
	for i in 360:
		await get_tree().physics_frame
	var p0: Vector3 = c.torso.global_position
	var yaw0 := c.yaw
	var steps := 0
	var was := {"L": false, "R": false}
	for i in int(secs * 120):
		await get_tree().physics_frame
		for sd in ["L", "R"]:
			var ft = c.feet[sd]
			var sw: bool = ft != null and ft.swing
			if sw and not was[sd]:
				steps += 1
			was[sd] = sw
	var d: Vector3 = c.torso.global_position - p0
	var loc: Vector3 = Quaternion(Vector3.UP, yaw0).inverse() * d
	var out := {"moved": Vector2(d.x, d.z).length(), "left": loc.x, "steps": steps, "state": c.state, "S": c.S}
	m.queue_free()
	await get_tree().process_frame
	return out

func test_a_giant_told_to_stand_stands_where_he_is() -> void:
	for nm in ["giant", "cyclops", "minotaur", "titan", "talos", "troll"]:
		var r: Dictionary = await _drift(nm, 15.0)
		print("   %-9s S %.1f: moved %.2f m in 15 s (left %+.2f), %d steps" % [nm, r.S, r.moved, r.left, r.steps])
		t.check(r.state == "stand", "%s: still on his feet" % nm)
		t.check(r.moved < 0.3, "%s: he stands where he is put (moved %.2f m in fifteen seconds, %d steps)" % [nm, r.moved, r.steps])
