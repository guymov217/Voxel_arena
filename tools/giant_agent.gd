extends Node
## Mortal, reproducible boss trials. See tools/giant_agent.md for definitions.
const FOES := ["cyclops", "giant", "troll", "minotaur", "titan", "talos"]
const HZ := 120
const LIMIT := 150

func _ready() -> void:
	var first := int(OS.get_environment("FIRST_SEED")) if OS.has_environment("FIRST_SEED") else 1
	var count := int(OS.get_environment("SEEDS")) if OS.has_environment("SEEDS") else 20
	var foes := Array(OS.get_environment("FOES").split(",")) if OS.has_environment("FOES") else FOES
	if count < 1 or first < 1 or Engine.physics_ticks_per_second != HZ or not foes.all(func(f): return f in FOES):
		push_error("Use 120 Hz, positive FIRST_SEED/SEEDS and comma-separated FOES from " + str(FOES))
		get_tree().quit(2)
		return
	Fighter.stance_default_word = "light"
	Combat.canonical = true
	for sd in range(first, first + count):
		for foe in foes:
			var row: Dictionary = await bout(foe, sd)
			print("GIANT_AGENT ", JSON.stringify(row))
	get_tree().quit()

func body(f: Fighter) -> int:
	var blocks := 0
	for p in f.parts:
		if not p.severed:
			blocks += p.alive_count
	return blocks

func _fresh_world() -> void:
	# Keep the old scenario alive until the viewport has detached from it.
	# Releasing it in the setter triggers a renderer error on Godot 4.7.2.
	var _previous := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()

func bout(foe: String, sd: int) -> Dictionary:
	_fresh_world()
	seed(sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:" + foe, "immortal": false, "respawn": false, "difficulty": 0.8},
		"autopilot": true, "autopilot_diff": 0.9, "headless": true, "seed": sd, "decrees": [], "hazards": [],
		"loadout": {"main": "gladius", "off": "roundShield", "armor": ["helmet", "manica", "greaves"]}})
	var hero: Fighter = m.me.f
	var enemy: Dictionary = m.enemies()[0]
	var g: Fighter = enemy.f
	var ai: Bot = enemy.bot
	var start := body(g)
	var row := {"foe": foe, "seed": sd, "hero_death": "", "giant_death": ""}
	hero.died.connect(func(_f, cause): row.hero_death = cause)
	g.died.connect(func(_f, cause): row.giant_death = cause)
	var down := 0
	var longest := 0
	var mobile_down := 0
	var stuck := 0
	var idle := 0
	var idle_total := 0
	var idle_max := 0
	var in_range := 0
	var lowest := g.stamina
	var ticks := 0
	var detailed := OS.get_environment("GIANT_RECOVERY") == "1"
	var previous_state := hero.state
	var off_feet := 0
	var longest_off := 0
	if detailed:
		row.merge({"able": 0, "blood": 0, "concussion": 0, "legs": 0, "rising": 0, "interruptions": 0, "stood": 0})
	while ticks < HZ * LIMIT and hero.alive and g.alive and not m.over:
		await get_tree().physics_frame
		ticks += 1
		lowest = minf(lowest, g.stamina)
		down = down + 1 if hero.state == "down" else 0
		longest = maxi(longest, down)
		mobile_down = mobile_down + 1 if down > 0 and hero.can_stand() else 0
		stuck = maxi(stuck, mobile_down)
		if detailed:
			# One reason per tick. A low blood level can coexist with an injured leg.
			if down > 0:
				if mobile_down > 0:
					row.able += 1
				elif hero.blood <= 14.0:
					row.blood += 1
				elif hero.concussion >= 0.85 and not hero.enraged:
					row.concussion += 1
				else:
					row.legs += 1
			if hero.state == "rising":
				row.rising += 1
			if previous_state == "rising":
				if hero.state == "down":
					row.interruptions += 1
				elif hero.state == "stand":
					row.stood += 1
			previous_state = hero.state
			off_feet = off_feet + 1 if down > 0 or hero.state == "rising" else 0
			longest_off = maxi(longest_off, off_feet)
		var gap := hero.torso.global_position - g.torso.global_position
		gap.y = 0
		var near := g.state == "stand" and gap.length() <= 1.5 * g.S
		var active := ai.state == "attack" or ai.cmove != "" or ai.grab_reach > 0 or g.holding != null or g.shove_t > 0 or g.kick_timer > 0
		if near:
			in_range += 1
		idle = idle + 1 if near and not active else 0
		if idle > HZ:
			idle_total += 1
		idle_max = maxi(idle_max, idle)
	if detailed:
		row.off_max = float(longest_off) / HZ
	row.result = "draw" if hero.alive == g.alive else ("win" if hero.alive else "loss")
	row.seconds = m.time
	row.ticks = ticks
	row.body_pct = 100.0 * (start - body(g)) / start
	row.min_stamina = lowest
	row.down_max = float(longest) / HZ
	row.recoverable_max = float(stuck) / HZ
	row.idle_max = float(idle_max) / HZ
	row.idle_ticks = idle_total
	row.near_ticks = in_range
	m.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	return row
