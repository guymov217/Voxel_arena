extends Node
## Compare the first announced brace with ordinary movement at 120 Hz.
## Run with --headless --fixed-fps 120 -- --probe shove_response.
## Set SHOVE_ARMOURED=1 to repeat the sprint with campaign gear.
## Each row tests one starting geometry. These are not independent players.
const FOES := ["cyclops", "giant", "minotaur", "talos", "titan", "troll"]
const MOVES := {"back": Vector2(0, -1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}
const DELAYS := [1, 24, 36] # earliest next input, 200 ms, 300 ms
const HZ := 120
var armoured := OS.get_environment("SHOVE_ARMOURED") == "1"

func _ready() -> void:
	if Engine.physics_ticks_per_second != HZ:
		push_error("Set physics to 120 Hz and run with --fixed-fps 120")
		get_tree().quit(2)
		return
	Combat.canonical = true
	var no_shove := 0
	var incomplete := 0
	var refused := 0
	var other := 0
	for foe in FOES:
		for approach in (["sprint"] if armoured else ["close", "still", "walk", "sprint"]):
			for move in ["continue", "back", "left", "right"]:
				for ticks in ([0] if move == "continue" else DELAYS):
					var row := await _encounter(foe, approach, move, ticks)
					print("SHOVE_RESPONSE ", JSON.stringify(row))
					# Walking in can draw a different attack. It is not an evasion.
					if row.cue < 0 and row.release < 0:
						no_shove += 1
						if approach == "sprint":
							incomplete += 1
					elif row.cue < 0 or row.release < 0 or (move != "continue" and row.input - row.cue != ticks):
						incomplete += 1
					elif not row.executed:
						refused += 1
						incomplete += 1
					elif not row.knocked_down and not row.escaped:
						other += 1
	print("SHOVE_SUMMARY no_shove=", no_shove, " refused=", refused, " other=", other, " incomplete=", incomplete)
	get_tree().quit(0 if incomplete == 0 else 1)

func _encounter(foe: String, approach: String, move: String, delay: int) -> Dictionary:
	var _old := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	seed(5)
	var m := Match.new()
	add_child(m)
	var kit := {"main": "gladius", "off": ""}
	if armoured:
		kit = {"main": "gladius", "off": "roundShield", "armor": ["helmet", "manica", "greaves"]}
	m.setup({"mode": "training", "headless": true, "training": {"enemy": "foe:" + foe,
		"difficulty": 0.5, "respawn": false, "immortal": false}, "seed": 5, "decrees": [], "hazards": [],
		"loadout": kit})
	var enemy: Dictionary = m.enemies()[0]
	var g: Fighter = enemy.f
	var h: Fighter = m.me.f
	# The unarmed colossus starts a stomp instead of a shove at the ordinary distance.
	var run_in := approach in ["walk", "sprint"]
	var gap := (0.72 if run_in else 0.60) if foe != "giant" else (0.40 if run_in else 0.38)
	if approach == "close":
		gap = 0.30
	g.teleport(Vector3(0, 0.1, gap * g.S))
	h.teleport(Vector3(0, 0.1, 0))
	g.yaw = PI
	var row := {"foe": foe, "armoured": armoured, "approach": approach, "distance_m": gap * g.S,
		"move": move, "delay_ticks": delay, "tick": 0, "cue": -1, "input": -1, "release": -1,
		"knocked_down": false, "executed": false, "escaped": false, "opening_s": 0.0, "state": ""}
	m.social.clinch_floor.connect(func(attacker, target):
		if attacker == g and target == h:
			row.knocked_down = true)
	# Preserve momentum. Once set up, all movement is normal input, with no
	# teleport, direct velocity edits, steering assistance or time dilation.
	m.me.drive = func(_e):
		row.tick += 1
		var axes := Vector2(0, 1) if run_in else Vector2.ZERO
		if move != "continue" and row.cue >= 0 and row.tick - row.cue >= delay:
			if row.input < 0:
				row.input = row.tick
			axes = MOVES[move]
		return {"look": {"yaw": 0.0, "pitch": 0.0}, "mx": axes.x, "mz": axes.y, "sprint": approach == "sprint"}
	for _step in 2 * HZ:
		await get_tree().physics_frame
		var inp: Dictionary = enemy.get("input", {})
		if g.boss_warn_kind == "shove" and row.cue < 0:
			row.cue = row.tick
		if inp.get("clinch", false) and inp.get("shove", false):
			row.release = row.tick
			row.opening_s = g.boss_open_t
			row.state = h.state
			row.executed = g.shove_t > 0.0
			row.escaped = row.executed and not row.knocked_down and h.state == "stand" and g.boss_open_t > 0.0
			break
	m.queue_free()
	await get_tree().process_frame
	return row
