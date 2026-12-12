extends Node
## Two-process network test on a map, host side (`-- --probe net_map_host`, NET_MAP=temple, hippodrome, or an Evolution arena): the host names the arena in the start, plays a party bout on it with the
## arena's loose things lying about, breaks one prop outright and chips another; tests/net_map_guest.gd must then see the same arena, the same loose things, the same prop gone and
## the other one hurt, and a place of the map's under his own feet.

var m: Match

func _ready() -> void:
	var port := int(OS.get_environment("NET_PORT")) if OS.get_environment("NET_PORT") != "" else 17777
	var map := OS.get_environment("NET_MAP") if OS.get_environment("NET_MAP") != "" else "temple"
	print("HOST listen ", await Net.host_enet(port))
	Net.my_name = "Host"
	var t0 := Time.get_ticks_msec()
	while Net.peers.is_empty() and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	print("HOST peers ", Net.peers.size())
	if Net.peers.is_empty():
		get_tree().quit(1)
		return
	await get_tree().create_timer(1.0).timeout   # (the guest's hello and his gladiator)
	var peers := []
	for id in Net.peers:
		peers.append({"id": id, "name": Net.peers[id].name, "loadout": {"main": "gladius"}})
	var sky := ArenaMap.sky_of(map)
	Net.send_all("start", {"mode": "campaign", "stage": 1, "coop": true, "evolution": ArenaMap.is_evolution(map), "arena": map, "sky": sky})
	m = Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 1, "coop": true, "evolution": ArenaMap.is_evolution(map), "role": "host", "headless": true, "autopilot": true, "peers": peers, "seed": 9, "arena": map, "sky": sky, "props": true})
	# Where the two stand as the bout opens: his place and the guest's, both the map's own (side a).
	for i in 24:
		await get_tree().physics_frame
	var slots := ArenaMap.spawn_list(map, "a")
	var near_slot := 0
	var mine := ""
	for e in m.entities:
		if e.kind == "remote" or e.kind == "player" or e == m.me:
			var p: Vector3 = e.f.torso.global_position
			var best := 99.0
			for s in slots:
				best = minf(best, Vector2(p.x - s.x, p.z - s.z).length())
			mine += " %s(%.1f,%.1f: %.2f m off a place)" % [e.kind, p.x, p.z, best]
			if best < 1.2:
				near_slot += 1
	print("HOST at the gate", mine)
	for i in 120 * 2:
		await get_tree().physics_frame
	# (By name: a plank is the game's own preset on a guest, and the same to look at, hold and swing as the host's, which is told by the kind only to bots.)
	var props: Array = []
	for w in m.combat.loose_weapons:
		if is_instance_valid(w) and w.holder == null:
			props.append(String(w.design.get("name", "")))
	props.sort()
	var all := ArenaMap.breakables_of(m.arena)
	var evolution_map := ArenaMap.is_evolution(map)
	if evolution_map:
		m.time = maxf(m.time, 5.1)
	print("HOST map ", m._map_id, " breakables ", all.size(), " loose things ", props.size(), " ", props)
	# One prop struck till it goes, one chipped: the guests are told each blow (Match._on_prop_hit).
	var gone_pid := -1
	var hurt_pid := -1
	for k in all.size():
		var b := ArenaMap.breakable(m.arena, k)
		if b == null:
			continue
		if gone_pid < 0:
			gone_pid = k
		elif hurt_pid < 0:
			hurt_pid = k
			break
	var fixed_cover := map in ["marsh", "lava_cave", "frozen_lake"]
	var b1 := ArenaMap.breakable(m.arena, gone_pid) if gone_pid >= 0 else null
	var tries := 0
	while is_instance_valid(b1) and not b1.broken and tries < 240:
		b1.struck(b1.global_position + Vector3(0, 0.8, 0), 260.0, Vector3(1, 0.2, 0))
		await get_tree().physics_frame
		tries += 1
	var b2 := ArenaMap.breakable(m.arena, hurt_pid) if hurt_pid >= 0 else null
	var hp_before := b2.hp if b2 else 0.0
	if b2:
		# A tree has less than half the integrity of a stone column.
		var chip := minf(40.0, sqrt(hp_before * 0.5 / Breakable.DAMAGE_K))
		b2.struck(b2.global_position + Vector3(0, 0.8, 0), chip, Vector3(0, 0.2, 1))
	print("HOST prop ", gone_pid, " removed after ", tries, " steps: ", m.props_gone.has(gone_pid), "; prop ", hurt_pid, " hp ", snappedf(hp_before, 0.1), " -> ", snappedf(b2.hp if b2 else -1.0, 0.1), "; gone ", m.props_gone)
	for i in 120 * 2:
		await get_tree().physics_frame
	Net.send_all("bye", {"map": map, "breakables": all.size(), "props": props, "gone": m.props_gone.duplicate(), "hurt": hurt_pid})
	await get_tree().create_timer(0.5).timeout
	var cover_ok: bool = all.size() >= (2 if evolution_map else 10) and m.props_gone.has(gone_pid) and b2 != null and b2.hp < hp_before
	if fixed_cover:
		cover_ok = all.is_empty() and m.props_gone.is_empty() and m._evolution_terrain != null
	var ok: bool = m._map_id == map and cover_ok and props.size() >= (4 if evolution_map else 5) and near_slot >= 2
	print("HOST ", "ok" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
