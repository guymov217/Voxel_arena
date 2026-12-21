extends "res://tests/net_gate.gd"
## Two production campaign menus over loopback. Only the combat outcome
## and purse are scripted. The sender, recipient, save and ACK are real.
const Receipts := preload("res://scripts/game/evolution_receipts.gd")
var acks := []
var results := []
var replays := 0
var joined_id := 0
var stable_owner := ""

func _ready() -> void:
	var side := OS.get_environment("GATE_PEER")
	folder = OS.get_environment("GATE_INFO")
	if side not in ["host", "guest"] or folder.is_empty() or not OS.get_user_data_dir().begins_with(folder.path_join(side) + "/"):
		print("Use tools/loopback_campaign.sh with isolated profiles")
		get_tree().quit(2)
		return
	host = side == "host"
	tag = side.to_upper()
	Save.reset()
	Save.data.name = "Cassia"
	Save.data.coop_stage = 4 if host else 7
	Save.data.coop_run = RUN if host else 3419
	Save.data.coop_evolution = host
	Save.data.coop_lap = 1
	Save.data.coop_evo_lesson = true
	CampaignRun.begin("legionary" if host else "ironman", true)
	Net.my_name = Save.data.name
	Loc.apply("en")
	menu = Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	Net.message.connect(_observe)
	# Optional slow CI mode only. A cold yard can take longer to construct
	# than the production ENet disconnect timer on overloaded test machines.
	if OS.get_environment("LOOPBACK_SLOW") == "1":
		print(tag, " slow runner, ENet timeout 60-120 seconds")
		multiplayer.peer_connected.connect(func(id):
			var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
			if p and p.get_peer(id):
				p.get_peer(id).set_timeout(0, 60000, 120000))
	for i in 3:
		await get_tree().process_frame
	var port := int(OS.get_environment("NET_PORT"))
	if host:
		menu._set_mp_kind(Net.KIND_CAMPAIGN)
		menu._host_room(_host_loopback.bind(port))
		if not await _wait(func(): return menu.screen == "room" and Net.is_host(), "host lobby"):
			return
		_signal("listening")
		if not await _wait(func(): return Net.peers.size() == 1 and _has("joined"), "guest present"):
			return
		joined_id = Net.peers.keys()[0]
		print(tag, " guest id=", joined_id)
		var start := menu.find_child("LobbyCampaign", true, false) as Button
		if not start:
			_abort("missing campaign button")
			return
		start.pressed.emit()
	else:
		if Net.join_enet("127.0.0.1", port) != OK:
			_abort("join failed")
			return
		if not await _wait(func(): return menu.screen == "room" and Save.coop() and Net.room_list().size() == 2, "joined campaign room"):
			return
		_signal("joined")
	if not await _wait(_in_yard, "both fighters in yard"):
		return
	print(tag, " journal=", Save.journal != null)
	_check(Net.room_kind == Net.KIND_CAMPAIGN and Net.coop_run == RUN and Save.coop(), "shared campaign profile")
	Save.set_value("coins", 150)
	Save.set_value("rep", 0)
	Save.set_value("missions", [{"id":"shove","n":0}, {"id":"kill2","n":0}, {"id":"fists","n":0}])
	if host:
		if not await _wait(func(): return Net.peers.size() == 1 and menu.evo_skill_session._links.has(Net.peers.keys()[0]) and _has("ready"), "guest profile authenticated"):
			return
		joined_id = Net.peers.keys()[0]
		stable_owner = menu.evo_skill_session._links[joined_id]
		menu._through_gate(0)
	else:
		if not await _wait(func(): return _in_yard() and menu.match_.yard.gate_info.get("b", []).size() == 1, "one boss card from host"):
			return
		if Save.journal:
			_check(Save.journal.at == Vector2i(4, 1), "journal observes host stage without consuming the gate")
		_signal("ready")
	if not await _wait(_in_bout, "both fighters in the bout"):
		return
	var m: Match = menu.match_
	_check(m.coop and m.evolution and m.stage == 4 and GateChoice.boss_bout(m.evolution_bout), "Evolution boss stage")
	print(tag, " MATCH ", m.result_id, " names=", m.humans().map(func(e): return e.f.display_name))
	var id := m.result_id
	if host:
		if not await _wait(func(): return _has("fight") and not m.hold and m.time > 0.05 and m.enemies().size() == 1, "live boss and registered guest"):
			return
		var guest: Dictionary = m.humans().filter(func(e): return e.kind == "remote")[0]
		# A network reconnection changes peer numbers, but ownership must stay stable.
		joined_id = guest.peer
		_check(not stable_owner.is_empty() and m.evo_skill_roster.get(joined_id, "") == stable_owner, "same guest owner after assembly")
		m.mission_event("shove", 4, guest)
		var foe = m.enemies()[0].f
		foe.last_attacker = guest.f
		foe.die("wounds")
		m._credit_kill(foe, guest.f)
		m.campaign_decided.connect(func(r): results.append(r.duplicate(true)))
		m._end(true, "Victory", "", 20)
		if results.is_empty() or not results[0].get("earned_guest_receipts", {}).has(stable_owner):
			_abort("host missing earned receipt")
			return
		var receipt: Dictionary = results[0].earned_guest_receipts[stable_owner]
		_check(not Receipts.pending(stable_owner, RUN, 0).is_empty(), "host queued correct guest receipt")
		if not await _wait(func(): return acks.has(id) and Receipts.pending(stable_owner, RUN, 0).is_empty(), "guest ACK cleared delivery queue"):
			return
		Net.send_to(joined_id, "evo_skills", {"op":"receipt","run":RUN,"revision":0,"player":stable_owner,"result":receipt})
		if not await _wait(func(): return acks.count(id) >= 2, "duplicate ACK over ENet"):
			return
		_signal("acked")
	else:
		_signal("fight")
		if not await _wait(func(): return results.size() == 1 and replays == 1 and _has("acked"), "live result and replay acknowledged"):
			return
		_check(results[0].id == id and results[0].credit.kills == 1 and results[0].credit.missions.shove == 4, "guest kill and mission payload")
		_check(Save.get_value(Receipts.LATEST) == id and Receipts.paid_ids().count(id) == 1, "receipt committed once")
	var saved: Dictionary = Save._read(Save.path).get("coop_profiles", {}).get(str(RUN), {})
	var coins := int(saved.get("coins", -1))
	var rep := int(saved.get("rep", -1))
	print(tag, " PROFILE coins=", coins, " rep=", rep, " deliveries=", results.size(), " replays=", replays, " acks=", acks.size())
	_check(coins == (170 if host else 195) and rep == (35 if host else 54), "personal money and reputation on disk")
	# Finish the guest's normal goodbye before tearing down the host socket.
	if host:
		if not await _wait(func(): return _has("verified") and Net.peers.is_empty(), "guest completed disk check and left"):
			return
		Net.leave()
	else:
		Net.leave()
		if not await _wait(func(): return Net._dying.is_empty(), "guest transport drained"):
			return
		_signal("verified")
	print(tag, " RECEIPT_RESULT ", "PASS" if errors == 0 else "FAIL", " errors=", errors)
	get_tree().quit(0 if errors == 0 else 1)

func _observe(kind: String, data, from: int) -> void:
	if kind == "evo_result" and not host and from == 1:
		results.append(data)
	elif kind == "evo_skills" and data is Dictionary:
		if host and from == joined_id and data.get("op") == "receipt_ack":
			acks.append(data.data.id)
		if not host and from == 1 and data.get("op") == "receipt":
			replays += 1
