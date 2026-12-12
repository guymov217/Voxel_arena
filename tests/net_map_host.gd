extends Node
## Two-process network test on a map, host side (`-- --probe net_map_host`, NET_MAP=temple, hippodrome, or an Evolution arena): the host names the arena in the start, plays a party bout on it with the
## arena's loose things lying about, breaks one prop outright and chips another; tests/net_map_guest.gd must then see the same arena, the same loose things, the same prop gone and
## the other one hurt, and a place of the map's under his own feet.

var m: Match
var reconnect_peer := -1
var reconnect_ok := false

func _ready() -> void:
	var port := int(OS.get_environment("NET_PORT")) if OS.get_environment("NET_PORT") != "" else 17777
	var map := OS.get_environment("NET_MAP") if OS.get_environment("NET_MAP") != "" else "temple"
	var use_evolution := ArenaMap.is_evolution(map) or OS.get_environment("NET_MAP_EVOLUTION") == "1"
	var recovering := OS.get_environment("NET_MAP_RECOVER") == "1"
	Net.dtls = OS.get_environment("NET_MAP_PLAIN") != "1"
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
	var bout_id := "map-probe/" + map
	Net.send_all("start", {"mode": "campaign", "stage": 1, "coop": true, "evolution": use_evolution, "arena": map, "sky": sky, "result_id": bout_id})
	m = Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 1, "coop": true, "evolution": use_evolution, "role": "host", "headless": true, "autopilot": true, "peers": peers, "seed": 9, "arena": map, "sky": sky, "props": true, "result_id": bout_id})
	if recovering:
		Net.peer_seat_lost.connect(m.reserve_bout_peer)
		Net.peer_left.connect(m.drop_peer)
		Net.peer_joined.connect(_rejoin)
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
		if is_instance_valid(w) and w.holder == null and w.design.has("prop") and not w.design.get("broken", false):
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
		var chip := sqrt(hp_before * 0.5 / Breakable.DAMAGE_K) if evolution_map else 40.0
		b2.struck(b2.global_position + Vector3(0, 0.8, 0), chip, Vector3(0, 0.2, 1))
	print("HOST prop ", gone_pid, " removed after ", tries, " steps: ", m.props_gone.has(gone_pid), "; prop ", hurt_pid, " hp ", snappedf(hp_before, 0.1), " -> ", snappedf(b2.hp if b2 else -1.0, 0.1), "; gone ", m.props_gone)
	for i in 120 * 2:
		await get_tree().physics_frame
	if map == "twilight_forest":
		# Wait for the reliable final pose and its navigation footprint.
		for i in 720:
			var last = m._timber_last.get(gone_pid)
			if last != null and last[3]:
				break
			await get_tree().physics_frame
	var sections := m._evolution_sections.values()
	var answer := {"map": map, "breakables": all.size(), "props": props, "gone": m.props_gone.duplicate(), "hurt": hurt_pid, "sections": sections, "recovering": recovering,
		"obstacles": ArenaMap.obstacles_of(m.arena).size(), "result_id": bout_id}
	if map == "twilight_forest":
		answer["log_pose"] = m._timber[gone_pid].log.global_transform
		answer["log_pid"] = gone_pid
	var first_peer: int = peers[0].id
	if map == "lava_cave":
		var impact := _lava_landing(first_peer)
		if impact.is_empty():
			print("HOST FAIL no lava landing on the remote fighter")
			get_tree().quit(1)
			return
		answer.merge(impact)
		# Keep the measured wound unchanged while the guest reconnects.
		# A full player snapshot, ordered before the live check, replaces
		# any stale gate status. Rejoining must use the normal spawn replay.
		m.process_mode = Node.PROCESS_MODE_DISABLED
		Net.send_to(first_peer, "snap", m.snapshot(true, 1))
	if recovering:
		var old_actor = _actor(first_peer)
		if old_actor == null:
			print("HOST FAIL no original guest body")
			get_tree().quit(1)
			return
		answer["actor"] = old_actor.id
		if map != "lava_cave":
			old_actor.f.blood = minf(old_actor.f.blood, 63.0)
			answer["blood"] = old_actor.f.blood
		Net.send_to(first_peer, "map_check_live", answer)
		var until := Time.get_ticks_msec() + 14000
		while reconnect_peer < 0 and Time.get_ticks_msec() < until:
			await get_tree().process_frame
		if not reconnect_ok or reconnect_peer == first_peer or not is_same(_actor(reconnect_peer), old_actor):
			print("HOST FAIL rejoin did not keep the original actor on the new connection")
			get_tree().quit(1)
			return
		for i in 72:
			await get_tree().physics_frame
	Net.send_all("bye", answer)
	await get_tree().create_timer(0.5).timeout
	var cover_ok: bool = all.size() >= (2 if evolution_map else 10) and m.props_gone.has(gone_pid) and b2 != null and b2.hp < hp_before
	if fixed_cover:
		cover_ok = all.is_empty() and m.props_gone.is_empty() and m._evolution_terrain != null
	var ok: bool = m._map_id == map and cover_ok and props.size() >= (4 if evolution_map else 5) and near_slot >= 2
	print("HOST ", "ok" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

# Exercise the scheduled vent and its real resolution. Read the missing
# cells from the body itself, independently of the host's replay data.
func _lava_landing(peer: int) -> Dictionary:
	var actor = _actor(peer)
	if actor == null or not is_instance_valid(actor.f):
		return {}
	var f: Fighter = actor.f
	var area = m._evolution_terrain
	m.time = 12.0
	area.advance(m, 0.0)
	if area.event.get("kind") != "lava" or area.event.get("phase") != "warn":
		return {}
	var vent: Vector2 = area.event.at
	f.teleport(Vector3(vent.x, 0, vent.y), true)
	var before := f.blood
	var intact: Dictionary = Body.snapshot(f).holes
	var duration: float = area.left
	m.time += duration
	area.advance(m, duration)
	var holes: Dictionary = Body.snapshot(f).holes
	print("HOST lava landing actor=", actor.id, " blood=", before, " -> ", f.blood, " changed parts=", holes.keys())
	if area.event.get("phase") != "active" or f.blood >= before or holes.is_empty() or holes == intact:
		return {}
	return {"actor": actor.id, "blood": snappedf(f.blood, 0.1), "lava_holes": holes}

func _rejoin(id: int, info: Dictionary) -> void:
	if not info.get("back", false):
		return
	reconnect_peer = id
	reconnect_ok = m.resume_bout_peer(id, int(info.get("seq", 0)))
	print("HOST rejoin reserved seat accepted=", reconnect_ok, " same live actor=", _actor(id) != null)

func _actor(peer: int):
	for e in m.entities:
		if e.kind == "remote" and int(e.peer) == peer:
			return e
	return null
