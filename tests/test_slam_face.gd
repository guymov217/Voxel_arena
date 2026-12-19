extends Node
## A giant's slam does not dig into the middle of a man's trunk (the owner, a regular fight: "he grabbed me and threw me, and it made a hole in my belly and killed me with a blow"): the blow of the
## hand smashing a man into the sand went in at the middle of his trunk, where a landing's does not (Social.landing_point: the face of the part, as the thrown man's landing and the ape's beating on
## the sand do), and dug the liver, the stomach and the lungs out with it, a crater in the belly that bled a man in full health dead within five seconds of the one slam, every time (the giant, four
## of four). Now the blow is a landing's: a heavy one (about a third of his life), and he lives.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## The giant `foe_name` takes the man standing before him and slams him (the bot's own hold, kept to the one move). Returns {slammed, alive, vit, lost, dead_at}.
const SLAM_SETTLE := 0.6

func _slam(foe_name: String, sd: int, face_on: bool) -> Dictionary:
	Social.slam_face_on = face_on
	seed(300 + sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": sd, "decrees": [], "hazards": []})
	m.me.f.state = "dead"
	var ve: Dictionary = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "diff": 0.7})
	ve.erase("bot")
	ve.drive = func(_e): return {}
	var v: Fighter = ve.f
	var spec: Dictionary = m.enemy_spec({"e": foe_name}, 0, 1)
	spec.pos = Vector3(0, 0.1, 1.8)
	spec.yaw = PI
	var fe: Dictionary = m.spawn_fighter(spec)
	var foe: Fighter = fe.f
	var b: Bot = fe.bot
	await _steps(60)
	var r := {"slammed": false, "alive": true, "vit": 1.0, "lost": 0, "dead_at": -1.0}
	var torso0 := v.torso.alive_count
	m.combat.hit.connect(func(h):
		if h.get("char") == v and h.get("part") == v.torso and h.get("attacker") == foe and float(h.get("J", 0.0)) >= 36.0 and String(h.get("type", "")) == "blunt":
			r.slammed = true)
	b.grab_cool = 0.0
	b.grab_reach = Bot.GRAB_REACH
	var slam_at := -1
	for i in 9 * 120:
		await get_tree().physics_frame
		# What the slam did, and only that: once its blows are in (SLAM_SETTLE after the man meets the sand) the giant is held
		# where he is, so the blows he would go on to strike (a fist to the head, a kick, another grab) are not counted as
		# the slam's. The man's own bleeding from it goes on to the end and is counted.
		if r.slammed and slam_at < 0:
			slam_at = i
		if slam_at >= 0 and i == slam_at + int(SLAM_SETTLE * 120.0):
			fe.erase("bot")
			fe.drive = func(_e): return {}
		if fe.has("bot") and foe.holding != null:
			b.hold_move = "slam"
		elif not r.slammed and b.grab_reach <= 0.0 and i % 120 == 0:
			b.grab_cool = 0.0
			b.grab_reach = Bot.GRAB_REACH
		r.vit = minf(float(r.vit), v.vitality())
		if not v.alive:
			r.alive = false
			r.dead_at = i / 120.0
			break
	r.lost = torso0 - v.torso.alive_count
	m.queue_free()
	await _steps(4)
	Social.slam_face_on = true
	return r

func test_a_giants_slam_leaves_a_man_in_full_health_alive() -> void:
	for sd in [1, 2]:
		var r: Dictionary = await _slam("giant", sd, true)
		t.check(r.slammed, "the giant takes the man and slams him (seed %d)" % sd)
		t.check(r.alive, "he lives through it (seed %d, his life at the lowest %.2f)" % [sd, r.vit])
		t.check(float(r.vit) > 0.3 and float(r.vit) < 0.9, "the slam is a heavy blow and no more: his life falls to %.2f (seed %d)" % [r.vit, sd])
		t.check(int(r.lost) < 120, "no crater through the belly: %d voxels of the trunk lost (seed %d)" % [r.lost, sd])

func test_the_old_slam_into_the_middle_of_the_trunk_killed_him() -> void:
	var r: Dictionary = await _slam("giant", 1, false)
	t.check(r.slammed, "the giant slams him")
	t.check((not r.alive) or int(r.lost) >= 120, "the blow at the middle of the trunk (switched back) bled him dead or dug the belly out: %s, %d voxels lost" % ["dead at %.1f s" % r.dead_at if not r.alive else "alive", r.lost])
