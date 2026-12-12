extends Node
## Paired fights using the actual campaign roster, 120 Hz world and the player's bot,
## independent of the host's save. One JSON record per fight. See campaign_agent.md.
const STYLES := {
	"novice": [0.25, "standard"], "aggressive": [0.85, "berserker"],
	"guard": [0.85, "turtle"], "fast": [0.85, "duelist"], "standard": [0.9, "standard"]
}
const HZ := 120

func _list(key: String, fallback: String) -> Array:
	return Array((OS.get_environment(key) if OS.has_environment(key) else fallback).split(",", false))

func _ready() -> void:
	var styles := _list("PILOTS", "novice,aggressive,guard,fast")
	var fights := _list("BOUTS", "29,37,43")
	var rules := _list("RULES", "classic,evolution")
	if fights == ["bosses"]:
		fights = range(4, 65, 4)
	var seconds := int(OS.get_environment("LIMIT_SECONDS")) if OS.has_environment("LIMIT_SECONDS") else 150
	var first := int(OS.get_environment("FIRST_SEED")) if OS.has_environment("FIRST_SEED") else 1
	var count := int(OS.get_environment("SEEDS")) if OS.has_environment("SEEDS") else 1
	if Engine.physics_ticks_per_second != HZ or seconds < 1 or min(first, count) < 1 or styles.is_empty() or fights.is_empty() or rules.is_empty() or not styles.all(func(p): return STYLES.has(p)) or not fights.all(func(b): return int(b) in range(1, 65)) or not rules.all(func(r): return r in ["classic", "evolution"]):
		push_error("Invalid campaign pilot configuration")
		get_tree().quit(2)
		return
	Fighter.stance_default_word = "light"
	Combat.canonical = true
	for sd in range(first, first + count):
		for id in fights:
			for pilot in styles:
				for rule in rules:
					var result := await _play(int(id), pilot, sd, seconds, rule)
					print("CAMPAIGN_AGENT ", JSON.stringify(result))
	get_tree().quit()

func _play(id: int, pilot: String, sd: int, seconds: int, rule: String) -> Dictionary:
	# Keep the old scenario alive until the viewport has detached.
	var _old := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	seed(sd)
	var m := Match.new()
	add_child(m)
	var position := id
	if id % 4 == 0 and id < 60 and sd % 2 == 0:
		position = id - 4 if id % 8 == 0 else id + 4
	var opts := {"mode": "campaign", "stage": position, "bout": id, "lap": 1, "seed": sd, "headless": true,
		"autopilot": true, "decrees": [], "hazards": [], "evolution": rule == "evolution",
		"loadout": {"main": "gladius", "off": "roundShield", "armor": ["helmet", "manica", "greaves"]}}
	if OS.has_environment("COURT"):
		opts.arena = OS.get_environment("COURT")
	m.setup(opts)
	var hero: Fighter = m.me.f
	m.me.bot = Bot.new(hero, STYLES[pilot][0], STYLES[pilot][1], 99)
	var row := {"seed": sd, "stage": position, "bout": id, "pilot": pilot, "rules": rule,
		"result": "timeout", "cause": "", "first_damage": -1, "dealt": 0, "taken": 0, "longest_down": 0,
		"arrivals": [], "limit": seconds, "arena": m.arena.theme}
	m.finished.connect(func(r): row.result = "win" if r.won else "loss")
	hero.died.connect(func(_f, cause): row.cause = cause)
	m.combat.hit.connect(func(h):
		if not h.get("res") is Dictionary or float(h.res.get("dmg", 0)) <= 0.0:
			return
		if h.get("char") == hero:
			row.taken += 1
		elif h.get("attacker") == hero:
			row.dealt += 1
		else:
			return
		if row.first_damage < 0:
			row.first_damage = snappedf(m.time, 0.01))
	var critic = preload("res://tools/combat_critic.gd").new() if OS.get_environment("VA_COMBAT_CRITIC") == "1" else null
	var previous := m.late_wave.size()
	var ticks := 0
	var down := 0
	var able := 0
	var off_feet := 0
	var impaired := {"legs": 0, "blood": 0, "concussion": 0, "can_stand": 0}
	row.longest_able = 0
	row.longest_off_feet = 0
	while ticks < HZ * seconds and not m.over:
		await get_tree().physics_frame
		ticks += 1
		if critic != null:
			critic.sample(m, hero, ticks)
		down = down + 1 if hero.state == "down" else 0
		row.longest_down = maxi(down, row.longest_down)
		able = able + 1 if down > 0 and hero.can_stand() else 0
		off_feet = off_feet + 1 if hero.state in ["down", "rising"] else 0
		row.longest_able = maxi(able, row.longest_able)
		row.longest_off_feet = maxi(off_feet, row.longest_off_feet)
		if down > 0:
			if able > 0:
				impaired.can_stand += 1
			elif hero.blood <= 14.0:
				impaired.blood += 1
			elif hero.concussion >= 0.85 and not hero.enraged:
				impaired.concussion += 1
			else:
				impaired.legs += 1
		while previous > m.late_wave.size():
			row.arrivals.append(snappedf(m.time, 0.01))
			previous -= 1
	for key in ["longest_down", "longest_able", "longest_off_feet"]:
		row[key] = snappedf(float(row[key]) / HZ, 0.01)
	row.down_ticks = impaired
	row.seconds = snappedf(m.time, 0.01)
	row.player_vitality = snappedf(hero.vitality(), 0.001)
	if m.over and row.result == "timeout":
		row.result = "unresolved"
	if critic != null:
		critic.report(row)
	m.queue_free()
	await get_tree().process_frame
	return row
