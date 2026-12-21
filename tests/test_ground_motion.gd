extends Node
## A real player command through Match and Fighter, including 120 Hz arm control.
var t

func test_crawl_stab_crawl() -> void:
	var m := Match.new()
	add_child(m)
	m.stage_in = false
	m.setup({"mode":"campaign", "stage":1, "evolution":true, "headless":true, "seed":8,
		"loadout":{"main":"gladius", "off":"scutum"}, "decrees":[], "hazards":[]})
	var f: Fighter = m.me.f
	f.cord_legs = 0.0
	f.state = "down"
	m.probe_input = {"mz":1.0}
	for i in range(120):
		await get_tree().physics_frame
	t.check(f.fights_down() and f.crawling, "initial forward crawl")
	var thrust_frames := 0
	var crawl_frames := 0
	m.probe_input = {"mz":1.0,"thrust":1.0,"main":{"x":0.2,"y":0.2},"power":true}
	for i in range(60):
		await get_tree().physics_frame
		thrust_frames += int(f.thrust_amt.R > 0.5)
		crawl_frames += int(f.crawling)
	m.probe_input = {"mz":1.0}
	var resumes := 0
	for i in range(30):
		await get_tree().physics_frame
		resumes += int(f.crawling)
	print("GROUND_MOTION ", JSON.stringify({"drive":thrust_frames,"crawl":crawl_frames,"resume":resumes}))
	t.check(thrust_frames >= 55 and crawl_frames <= 5, "weapon arm drives instead of pulling on the ground")
	t.check(f.fights_down() and resumes >= 25, "movement returns as soon as the thrust ends")
	m.queue_free()

func test_bow_distance_with_a_grounded_player() -> void:
	var m := Match.new()
	add_child(m)
	m.stage_in = false
	m.setup({"mode":"training","training":{"enemy":"none","respawn":false},"headless":true,"seed":51,
		"loadout":{"main":"gladius","off":"scutum"}, "decrees":[], "hazards":[]})
	m.mode = "campaign"
	m.stage = 43
	m.evolution = true
	m.me.f.teleport(Vector3(0,0.1,0))
	m.me.f.cord_legs = 0.0
	m.me.f.state = "down"
	var bows := []
	for x in [-3.0,3.0]:
		var spec := m.enemy_spec({"e":"sagittarius"}, 0, 1)
		spec.tactical_kind = "sagittarius"
		spec.pos = Vector3(x,0.1,5)
		spec.yaw = PI
		bows.append(m.spawn_fighter(spec))
	var shortest := INF
	var first := -1
	var close := 0
	var pair := 0
	var kicks := 0
	var withdrew := false
	m.probe_input = {"mz":0.6}
	for i in range(1440):
		await get_tree().physics_frame
		if m.over or not m.me.f.alive:
			break
		var count := 0
		for e in bows:
			var d: Vector3 = e.f.torso.global_position - m.me.f.torso.global_position
			var dist := Vector2(d.x,d.z).length()
			shortest = minf(shortest,dist)
			if dist < 1.6:
				count += 1
			if e.get("input",{}).get("kick",false):
				kicks += 1
		if count > 0:
			close += 1
			if first < 0:
				first = i
		elif kicks > 0:
			withdrew = true
		pair += int(count > 1)
	print("GROUND_BOW ",JSON.stringify({"nearest":shortest,"first_tick":first,"close_ticks":close,"both":pair,"kicks":kicks,"withdrew":withdrew}))
	t.check(first >= 720 and close > 0 and pair == 0, "one opportunity to counter after sustained exposure")
	t.check(kicks == 1 and withdrew, "one visible kick attempt followed by a withdrawal")
	m.queue_free()
