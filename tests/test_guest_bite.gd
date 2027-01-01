extends Node
## Cerberus and loose shields arrive in separate packets. Exercise the same
## release, packet and interpolation paths used by a second machine.

var t

func _room(role: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "role": role,
			"headless": true, "seed": 3, "loadout": {"main": "gladius", "off": "roundShield"}})
	return m

func _row(m: Match, w: Weapon) -> Array:
	var row := [41, 2.0, 1.2, 0.5, 0.0, 0.707, 0.0, 0.707]
	m._append_shield_bite(row, w)
	return bytes_to_var(var_to_bytes(row))

func test_guest_board_follows_a_shaking_head_between_snapshots() -> void:
	var m := _room("local")
	var e = m.spawn_beast({"kind": "beast", "beast": "cerberus", "team": 1, "pos": Vector3(0, 0.1, 3), "yaw": PI})
	var h: VoxelPart = e.f.heads[1]
	var w: Weapon = m.me.f.weapons.L
	var at := Combat.Mouth.mouth(h)
	w.global_position = at
	e.f.strikes[h] = 0.3
	Combat.Mouth.block(w, h, at, m.combat.time)
	if not t.check(Combat.Mouth.give(m.combat, m.me.f, "L"), "host gives the shield"):
		m.queue_free()
		return
	var bite: Dictionary = m.combat.mouthfuls[0]
	var first := _row(m, w)
	var initial := h.to_local(w.to_global(bite.lp))
	bite.t = 0.5
	bite.second = e.f.heads[2]
	var row := _row(m, w)
	var g := _room("guest")
	g.guest_spawn(m._spawn_msg(m.me))
	g.guest_spawn(m._spawn_msg(e))
	g.guest_message("wloose", {"id": m.me.id, "w": 41, "side": "L"})
	var board: Weapon = g.loose_ids[41]
	var gh: VoxelPart = g.entity_by_id(e.id).f.heads[1]
	var other: VoxelPart = g.entity_by_id(e.id).f.heads[2]
	g.guest_message("lsnap", {"w": [first]})
	g._draw_guest_bites()
	t.check(gh.to_local(board.to_global(bite.lp)).distance_to(initial) < 0.002, "closure starts on the actual contact")
	g.guest_message("lsnap", {"w": [row]})
	g._puppet_to(gh, Transform3D(Basis(Vector3.RIGHT, 0.8), gh.global_position + Vector3.UP))
	for i in 3:
		g.time += 1.0 / 120.0
		g._drive_puppets()
		g._draw_guest_bites()
		t.check(gh.to_global(bite.tooth).distance_to(board.to_global(bite.lp)) < 0.002, "within 2 mm at every interpolated pose")
	t.check(board.freeze and board.holder == null and g.combat.mouthfuls.is_empty(), "no guest forces or ownership")
	t.check(gh.has_meta(Combat.Mouth.CHEW) and other.has_meta(Combat.Mouth.CHEW), "the correct two heads chew")
	var ordinary := row.slice(0, 8)
	g.guest_message("lsnap", {"w": [ordinary]})
	t.check(not gh.has_meta(Combat.Mouth.CHEW) and not other.has_meta(Combat.Mouth.CHEW) and board.bite_hold.is_empty(), "normal packet releases both heads")
	for bad in [null, [], PackedInt32Array([1]), PackedInt32Array([e.id, 9, -1, 500, 0, 0, 0, 0, 0, 0]), PackedInt32Array([e.id, 1, -1, 500, 0, 0, 0, 90000, 0, 0])]:
		g.guest_message("lsnap", {"w": [ordinary + [bad]]})
		t.check(g._guest_bites.is_empty(), "bad optional data never attaches a shield")
	g.guest_message("lsnap", {"w": [row]})
	g._draw_guest_bites()
	g.time += 0.26
	g._draw_guest_bites()
	t.check(not gh.has_meta(Combat.Mouth.CHEW) and board.bite_hold.is_empty(), "lost final packet times out")
	g.guest_message("lsnap", {"w": [row]})
	g._draw_guest_bites()
	g.guest_message("wpick", {"id": m.me.id, "w": 41, "side": "L"})
	t.check(not gh.has_meta(Combat.Mouth.CHEW) and board.bite_hold.is_empty() and board.holder != null, "pickup detaches immediately")
	var rows := []
	for i in 60:
		rows.append(row)
	for packet in Match.lsnap_messages(rows, []):
		t.check(var_to_bytes(packet).size() < 1392, "bite rows share the usual MTU budget")
	m.queue_free()
	g.queue_free()
