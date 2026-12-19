extends Node
## Exercise the actual host step selection with a stationary, known pose.
var t

func test_only_catalogue_weapons_become_ids() -> void:
	var worn := {"R": [0, 2], "L": [3]}
	var gear := {"main": Data.preset("gladius"), "off": Data.preset("scutum"),
		"armor": ["helmet"], "armor_wear": {"helmet": [9]}, "armor_defs": {"mine": {"voxels": [42]}}}
	var spec := {"kind": "bot", "loadout": gear, "worn": worn}
	var msg := Match._wire_spawn_spec(spec)
	t.eq(msg.loadout.main, "gladius", "main goes by catalogue key")
	t.eq(msg.loadout.off, "scutum", "off hand goes by catalogue key")
	t.check(var_to_bytes(msg).size() < var_to_bytes(spec).size()/3, "the spawn avoids the stock voxel lists")
	var copy: Dictionary = bytes_to_var(var_to_bytes(msg))
	t.eq(Match._resolve_loadout(copy.loadout), Match._resolve_loadout(gear), "both arms resolve to the same designs")
	t.eq(copy.worn, worn, "chips travel independently of the preset")
	t.eq(copy.loadout.armor_wear, gear.armor_wear, "armour wear survives")
	t.eq(copy.loadout.armor_defs, gear.armor_defs, "bench designs survive")
	msg.loadout.armor.clear()
	msg.worn.R.clear()
	t.eq(gear.armor, ["helmet"], "no shared armour list")
	t.eq(worn.R, [0, 2], "no shared wear list")
	t.check(is_same(gear.main, Data.preset("gladius")), "the host retains its design")
	var forged: Dictionary = gear.main.duplicate(true)
	forged.voxels[0][0] += 1
	var coated: Dictionary = gear.off.duplicate(true)
	coated.imbue = "fire"
	var special := {"loadout": {"main": forged, "off": coated}}
	t.eq(Match._wire_spawn_spec(special), special, "same name and size with changed voxels or a coating stays a full design")
	t.eq(Match._wire_spawn_spec(copy), copy, "sending the compact form again is safe")

func test_full_room_packs_only_sent_rows_without_losing_status() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "role": "host", "headless": true, "seed": 3})
	var foe = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {"main": Data.preset("axe")}, "team": 1, "pos": Vector3(2, 0, 2)})
	var remote = m.spawn_fighter({"kind": "remote", "peer": 2, "name": "R", "loadout": {}, "team": 0, "pos": Vector3(-2, 0, 2)})
	t.eq(m._spawn_msg(foe).loadout.main, "axe", "the live spawn uses the compact form")
	var counts := {m.me.id: 0, remote.id: 0, foe.id: 0}
	var statuses := counts.duplicate()
	for step in range(1, 41):
		m.tick = step * Match.SNAP_EVERY
		for row in m._step_snapshot(true):
			counts[row[0]] += 1
			if row[3] != null:
				statuses[row[0]] += 1
		if step == 1:
			t.check(not foe.has("snap_b") and not foe.has("st_tick"), "the skipped fighter never entered the packing loop")
	t.eq(counts, {m.me.id: 40, remote.id: 40, foe.id: 20}, "players at 40 Hz and moving foes at 20 Hz")
	t.eq(statuses, {m.me.id: 8, remote.id: 8, foe.id: 8}, "all moving fighters at 8 status updates per second")
	foe.f.boss_phase = 1
	m.snapshot(true)
	foe.f.boss_warn("stomp", 0.5)
	m.tick += 3
	m._step_snapshot(true)
	t.eq(foe.st_warn, "", "suppressed slot never consumes the warning")
	m.tick += 3
	var rows := m._step_snapshot(true)
	var warned: Array = rows.filter(func(row): return row[0] == foe.id)
	t.check(warned.size() == 1 and warned[0][3] == foe.f.status_packed(), "the very next transmitted row includes the warning")
	foe.f.state = "dead"
	m.tick += 3
	m._step_snapshot(true)
	m.tick += 3
	var deaths := m._step_snapshot(true).filter(func(row): return row[0] == foe.id)
	t.check(deaths.size() == 1 and deaths[0][3][2] == "dead", "a motionless death is sent immediately")
	m.tick += 6
	t.eq(m._step_snapshot(true).size(), 2, "a settled corpse goes quiet afterwards")
	foe.f.state = "stand"
	m._players_by_frame = true
	m.tick += 3
	var small := m._step_snapshot(false)
	t.check(small.size() == 1 and small[0][0] == foe.id, "small rooms still publish non-player rows on both slots")
	m.queue_free()
