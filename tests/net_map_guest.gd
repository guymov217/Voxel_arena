extends Node
## Two-process network test on a MAP, guest side (see net_map_host.gd): he joins, is told the arena in the start and builds it as the menu does (the name made safe, the sky that goes
## with it), is told the loose things and the blows on the props as the menu passes them on, and says what he sees when the host says goodbye.

var m: Match
var snaps := 0
var first_at := Vector3.ZERO
var first_ok := false
var starts := 0
var catchup := false
var live_ok := false
var original_actor := -1

func _ready() -> void:
	var port := int(OS.get_environment("NET_PORT")) if OS.get_environment("NET_PORT") != "" else 17777
	Net.dtls = OS.get_environment("NET_MAP_PLAIN") != "1"
	Net.my_name = "Guest"
	Net.my_loadout = {"main": "gladius"}
	Net.my_body = Body.empty()
	Net.room_kind_known.connect(func(_kind): Net.push_me())
	print("GUEST join ", await Net.join_enet("127.0.0.1", port))
	Net.message.connect(_on)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await get_tree().physics_frame
	print("GUEST timeout")
	get_tree().quit(1)

func _on(type: String, data, _from: int) -> void:
	match type:
		"start":
			if is_instance_valid(m):
				m.queue_free()
			starts += 1
			m = Match.new()
			add_child(m)
			m.stage_always = true
			var arena_id := ArenaMap.clean_choice(data.get("arena"))
			m.setup({"mode": data.mode, "stage": data.stage, "evolution": data.get("evolution") == true, "coop": bool(data.get("coop", false)), "role": "guest", "headless": true, "autopilot": true, "sky": ArenaMap.sky_of(arena_id, Arena.clean_sky(data.get("sky"))), "arena": arena_id, "result_id": data.get("result_id", "")})
			Net.push_me()
		"spawn":
			if m:
				m.guest_spawn(data)
		"snap":
			snaps += 1
			if m:
				m.apply_snapshot(data)
				# (Where he stands in the first moments: the map's own place for him.)
				if starts == 1 and not first_ok and m.me and is_instance_valid(m.me.f):
					first_at = m.me.f.torso.global_position
					var best := 99.0
					for s in ArenaMap.spawn_list(m._map_id, "a"):
						best = minf(best, Vector2(first_at.x - s.x, first_at.z - s.z).length())
					first_ok = best < 1.2
					print("GUEST at the gate (%.1f, %.1f): %.2f m off a place of the map's" % [first_at.x, first_at.z, best])
		"vox":
			if m:
				m.guest_vox(data)
		"mapb_all":
			if m:
				catchup = true
				m.guest_message(type, data)
		"isnap", "zone", "spot", "feed", "mind", "wloose", "wspawn", "wpick", "lsnap", "fx", "guts", "gutp", "kc", "kcr", "yard_next", "gate_picks", "teams", "bone", "held", "fstat", "board", "assembled", "go", "mapb":
			if m:
				m.guest_message(type, data)
		"map_check_live":
			original_actor = int(m.me.id) if m and m.me else -1
			live_ok = original_actor == int(data.get("actor", -2)) and _matches(data)
			print("GUEST before reconnect exact map state=", live_ok)
			Net._on_server_disconnected.call_deferred()  # a dropped transport, without an intentional goodbye
		"bye":
			var ok := _matches(data) and first_ok
			if data.get("recovering", false):
				var same_actor: bool = m.me != null and int(m.me.id) == original_actor
				var same_vitality: bool = same_actor and m.me.f.blood <= float(data.get("blood", 0.0)) + 1.0
				print("GUEST after reconnect starts=", starts, " catchup=", catchup, " same actor=", same_actor, " no heal=", same_vitality)
				ok = ok and live_ok and starts == 2 and catchup and same_actor and same_vitality
			print("GUEST ", "ok" if ok else "FAIL")
			get_tree().quit(0 if ok else 1)

func _matches(data: Dictionary) -> bool:
	if not is_instance_valid(m):
		return false
	var props: Array = []
	for w in m.combat.loose_weapons:
		if is_instance_valid(w) and w.holder == null and w.design.has("prop") and not w.design.get("broken", false):
			props.append(String(w.design.get("name", "")))
	props.sort()
	var all := ArenaMap.breakables_of(m.arena)
	var gone_ok := true
	for pid in data.get("gone", []):
		if ArenaMap.breakable(m.arena, int(pid)) != null:
			gone_ok = false
	var hurt := ArenaMap.breakable(m.arena, int(data.hurt)) if int(data.get("hurt", -1)) >= 0 else null
	var hurt_ok: bool = hurt != null and hurt.hp < hurt.hp_max
	var exact := true
	for row in data.get("sections", []):
		var cover := ArenaMap.breakable(m.arena, int(row[0]))
		if (cover == null and row[3] != 2) or (cover != null and cover.map_state() != row):
			exact = false
	if m._map_id == "twilight_forest":
		var last = m._timber_last.get(data.get("log_pid"))
		var settled: bool = last != null and last[3] and last[2].is_equal_approx(data.log_pose)
		print("GUEST final log pose and settled flag match=", settled)
		exact = exact and settled
	if m._map_id == "lava_cave":
		if m.me == null or m.me.id != data.get("actor") or not is_instance_valid(m.me.f):
			return false
		var holes: Dictionary = Body.snapshot(m.me.f).holes
		var same_cells: bool = not holes.is_empty() and holes == data.get("lava_holes")
		var same_blood := is_equal_approx(m.me.f.blood, float(data.get("blood", -1.0)))
		print("GUEST lava start=", starts, " blood=", m.me.f.blood, " same blood=", same_blood,
			" exact voxel indices=", same_cells, " parts=", holes.keys())
		exact = exact and same_cells and same_blood
	print("GUEST map ", m._map_id, " breakables ", all.size(), " loose things ", props, "; gone=", gone_ok, " hurt=", hurt_ok, " exact=", exact)
	var cover_ok: bool = gone_ok and hurt_ok and (data.get("gone", []) as Array).size() >= 1
	if m._map_id in ["marsh", "lava_cave", "frozen_lake"]:
		cover_ok = all.is_empty() and data.gone.is_empty() and m._evolution_terrain != null
	return m._map_id == data.get("map", "") and m.result_id == data.get("result_id") and all.size() == int(data.get("breakables", -1)) and props == data.get("props", []) and cover_ok and exact and ArenaMap.obstacles_of(m.arena).size() == int(data.get("obstacles", -1))
