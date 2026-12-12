extends Node
## How many fighters this computer can host (`--headless --fixed-fps 120 -- --probe host_bench`,
## or tools/host_bench.bat): the host's game runs every fighter's physics, so whether a room is
## smooth is whether its step stays inside 1/120 s. Fights of 2, 4, 6 and 8 fighters (the sand
## holds eight at most, FightOpts.MAX_FIGHTERS; half men, half the campaign's men and beasts
## against them) are run as fast as the machine goes, and each says the time of a step and what
## that means for a room. No network, no players needed.

const BUDGET_MS := 1000.0 / 120.0
const SIZES := [2, 4, 6, 8]
const SECONDS := 6.0
const Fixture := preload("res://tests/arena_bench_fixture.gd")

var report := PackedStringArray()

## Said on the screen and kept for host_check.txt (a Godot with no console shows nothing of it while it runs: tools/host_bench.bat shows the file).
func _say(text: String) -> void:
	print(text)
	report.append(text)

func _ready() -> void:
	var scenario := Fixture.scenario(ArenaMap.COLOSSEUM)
	if scenario.has("error"):
		push_error(String(scenario.error))
		get_tree().quit(2)
		return
	var rows := []
	_say("WRECKSMITH host check: %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()])
	_say("SCENARIO arena=%s collapse=%s" % [scenario.arena, scenario.collapse])
	for n in SIZES:
		var ms := await _bout(n, scenario)
		if ms < 0.0:
			get_tree().quit(2)
			return
		rows.append([n, ms])
		_say("  %2d fighters: %5.1f ms a step (budget %.1f ms) -> %s" % [n, ms, BUDGET_MS, _verdict(ms)])
	var best := 0
	for r in rows:
		if float(r[1]) <= BUDGET_MS * 0.85:
			best = int(r[0])
	_say("")
	if best == 0:
		_say("RESULT this computer is too slow to host even 2 fighters smoothly")
	elif best >= SIZES[-1]:
		_say("RESULT this computer hosts a full room: %d fighters on the sand at once, smoothly" % best)
	else:
		_say("RESULT this computer hosts up to about %d fighters smoothly (a full room is %d)" % [best, SIZES[-1]])
	_say("       a guest's computer does far less (it only draws what the host sends)")
	var f := FileAccess.open(ProjectSettings.globalize_path("res://") + "host_check.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(report) + "\n")
		f.close()
	get_tree().quit()

func _verdict(ms: float) -> String:
	if ms <= BUDGET_MS * 0.85:
		return "smooth"
	if ms <= BUDGET_MS * 1.1:
		return "at the limit (a heavy moment slows it)"
	return "too slow: the game would run at %d%% speed" % roundi(100.0 * BUDGET_MS / ms)

func _bout(n: int, scenario: Dictionary) -> float:
	var m := Match.new()
	add_child(m)
	var arena_id: String = scenario.arena
	var training := arena_id != "yard"
	m.setup({"mode": "training" if training else "yard", "training": {"enemy": "none"}, "arena": arena_id if training else ArenaMap.COLOSSEUM, "headless": true, "seed": 7, "decrees": [], "hazards": []})
	for e in m.entities.duplicate():
		if e.kind == "npc":
			m._remove_entity(e)
	m.me.f.teleport(m.fit_place(Vector3(0, 0, -14)))
	var foes := ["recruit", "shieldbearer", "brute", "murmillo"]
	var beasts := ["wolf", "lion", "bear", "boar"]
	var weapons := ["gladius", "axe", "mace", "spear"]
	# Both samples of a fall-capable arena use the same lineup clear of its first marked prop.
	var side := 6.0 if arena_id in ["ruined_temple", "twilight_forest"] else 0.0
	for i in n:
		var a := TAU * i / n
		var pos := m.fit_place(Vector3(sin(a) * 5.0, 0.1, cos(a) * 5.0 + side), 1.1 if i % 4 == 3 else 0.8)
		if i % 2 == 0:
			var e = m.spawn_fighter({"kind": "bot", "name": "P%d" % i, "loadout": {"main": weapons[i % 4], "off": "roundShield" if i % 4 == 0 else ""}, "team": 0, "pos": pos, "yaw": a + PI, "diff": 0.8})
		elif i % 4 == 1:
			var spec: Dictionary = m.enemy_spec({"e": foes[(i / 4) % foes.size()]}, 0, 1)
			spec.pos = pos
			spec.yaw = a + PI
			m.spawn_fighter(spec)
		else:
			m.spawn_beast({"beast": beasts[(i / 4) % beasts.size()], "team": Match.ENEMY_TEAM, "pos": pos, "yaw": a + PI})
	for k in 120:
		await get_tree().physics_frame
	var pid := -1
	if scenario.collapse:
		pid = Fixture.strike(m)
		if pid < 0:
			push_error("COLLAPSE failed to start a warned fall in %s with %d fighters" % [arena_id, n])
			m.queue_free()
			return -1.0
	var t0 := Time.get_ticks_usec()
	var previous := t0
	var peak_ms := 0.0
	var saw_fall := false
	var steps := int(SECONDS * 120.0)
	for k in steps:
		await get_tree().physics_frame
		if scenario.collapse:
			saw_fall = saw_fall or Fixture.falling(m, pid)
			var now := Time.get_ticks_usec()
			peak_ms = maxf(peak_ms, (now - previous) / 1000.0)
			previous = now
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / steps
	if scenario.collapse:
		if not saw_fall or ArenaMap.breakable(m.arena, pid) != null:
			push_error("COLLAPSE did not finish in %s with %d fighters" % [arena_id, n])
			m.queue_free()
			return -1.0
		_say("COLLAPSE fighters=%d prop=%d removed=true peak_step=%.2f ms" % [n, pid, peak_ms])
	m.queue_free()
	for k in 10:
		await get_tree().physics_frame
	return ms
