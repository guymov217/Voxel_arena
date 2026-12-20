extends Node
## sh tools/net_gate_check.sh runs this twice with separate profiles. Files
## only signal readiness. Offers, votes and the fight travel over ENet.
const Menu := preload("res://scripts/ui/menu.gd")
# This run has two Colosseum choices and a five-foe alternative on the ice.
const RUN := 4
const STAGE := 41
const BOUT := 43
const ARENA := "frozen_lake"

var menu: Menu
var host := false
var tag := ""
var folder := ""
var errors := 0
var received := []

func _ready() -> void:
	var side := OS.get_environment("GATE_PEER")
	folder = OS.get_environment("GATE_INFO")
	if side not in ["host", "guest"] or folder.is_empty() or not OS.get_user_data_dir().begins_with(folder.path_join(side) + "/"):
		print("Use tools/net_gate_check.sh with isolated profiles")
		get_tree().quit(2)
		return
	host = side == "host"
	tag = side.to_upper()
	# The guest must see the host's campaign even with a different save.
	Save.reset()
	Save.data.name = "Cassia" if host else "Brutus"
	Save.data.coop_stage = STAGE if host else 7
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
	Net.message.connect(func(kind, data, _from):
		if kind == "gate_pick":
			received.append(int(data)))
	for i in 3:
		await get_tree().process_frame
	if not await _enter_yard(int(OS.get_environment("NET_PORT"))):
		return
	menu._gate_open()
	if not await _wait(func(): return menu.gate_screen != null and menu.screen == "gate_cards", "gate open"):
		return
	var gate: GateScreen = menu.gate_screen
	for i in 6:
		await get_tree().process_frame
	_check(gate.stage == STAGE and gate.players == 2 and gate.host == host and gate.party, "co-op gate")
	_check(gate.run_mode == "legionary", "both players see the host campaign rules")
	if gate.cards.size() != 3:
		_abort("unexpected offer count")
		return
	_check_cards(gate)
	if not await _vote(gate):
		return
	if not await _wait(_in_bout, "both in campaign match"):
		return
	var fight: Match = menu.match_
	print(tag, " FIGHT role=", fight.role, " stage=", fight.stage, " bout=", fight.evolution_bout,
		" arena=", fight._map_id, " humans=", fight.humans().size(), " coop=", fight.coop, " evolution=", fight.evolution)
	_check(fight.stage == STAGE and fight.evolution_bout == BOUT and fight._map_id == ARENA, "selected arena and bout")
	_check(fight.coop and fight.evolution, "evolution co-op remains active")
	if host:
		var info := fight.stage_info
		_check(info.rounds[0].size() == 3 and info.late.size() == 2, "match counts unchanged despite grouping")
		if not await _wait(func(): return _has("guest-done"), "guest confirmed campaign scene"):
			return
	else:
		_signal("guest-done")
	print(tag, " GATE_RESULT ", "PASS" if errors == 0 else "FAIL", " errors=", errors)
	get_tree().quit(0 if errors == 0 else 1)

func _enter_yard(port: int) -> bool:
	if host:
		menu._set_mp_kind(Net.KIND_CAMPAIGN)
		menu._host_room(_host_loopback.bind(port))
		if not await _wait(func(): return menu.screen == "room" and Net.is_host(), "host lobby"):
			return false
		_signal("listening")
		if not await _wait(func(): return Net.peers.size() == 1 and _has("joined"), "guest present"):
			return false
		var start := menu.find_child("LobbyCampaign", true, false) as Button
		if start == null:
			_abort("campaign button missing")
			return false
		start.pressed.emit()
	else:
		var err := Net.join_enet("127.0.0.1", port)
		if err != OK:
			_abort("join failed " + error_string(err))
			return false
		if not await _wait(func(): return menu.screen == "room" and Save.coop() and Net.room_list().size() == 2, "guest in lobby"):
			return false
		_signal("joined")
	if not await _wait(_in_yard, "both fighters in yard"):
		return false
	if not host:
		if not await _wait(func(): return menu.match_.yard.gate_info.get("b", []).size() == 3, "host offers received"):
			return false
	_check(Net.room_kind == Net.KIND_CAMPAIGN and Save.coop(), "campaign room")
	_check(Net.coop_run == RUN, "guest and host attached to same co-op profile")
	return true

func _in_yard() -> bool:
	return menu.in_yard() and menu.match_.yard != null and menu.match_.humans().size() == 2

func _in_bout() -> bool:
	return is_instance_valid(menu.match_) and menu.match_.mode == "campaign" and menu.match_.humans().size() == 2

func _check_cards(gate: GateScreen) -> void:
	var route := gate.sheet.route
	_check(route.stage == STAGE and route.stops.size() == Ladder.BOUTS.size() and route.bosses.size() == 16, "route follows the host save")
	var flag := route.stops[STAGE - 1]
	var progress := gate.find_child("GateProgress", true, false) as Label
	var snapshots := []
	var labels := gate.find_children("*", "Label", true, false)
	for i in gate.cards.size():
		gate._focus(i, false)
		_check(route.stage == STAGE and route.current_stop == flag, "offer %d keeps the campaign flag on stage %d" % [i, STAGE])
		var card: Dictionary = gate.cards[i]
		var roster := (card.panel.find_child("RosterTotal", true, false) as Label).text
		var title := gate.sheet.court.text
		_check(progress.text == "Stage 41 / 64", "current stage shown for offer " + str(i))
		var headings := labels.filter(func(l): return l.is_visible_in_tree() and l.text == title)
		_check(title == Loc.t(ArenaMap.name_of(card.arena_id)) and headings == [gate.sheet.court], "single arena heading for offer " + str(i))
		_check(not roster.contains("×1"), "no redundant singleton count")
		var portraits: Array = card.portrait_specs.map(func(s): return [s.spec.name, s.late, s.slot])
		snapshots.append([card.offer.bout, card.offer.kind, card.arena_id, title, roster, card.specs.size(), portraits])
	gate._focus(0, false)
	print(tag, " CARDS ", JSON.stringify(snapshots))
	var chosen: Dictionary = gate.cards[2]
	_check(chosen.offer.bout == BOUT and chosen.arena_id == ARENA and snapshots[2][3] == Loc.t(ArenaMap.name_of(ARENA)), "Frozen Lake alternative")
	_check(snapshots[2][4] == "Murmillo ×3 · Archer ×2", "full two-player roster on screen")
	var reps: Array = chosen.portrait_specs
	_check(chosen.specs.size() == 5 and reps.size() == 2 and not reps[0].late and reps[1].late, "two representatives for five fighters")

func _vote(gate: GateScreen) -> bool:
	if host:
		if not await _wait(func(): return _has("observed") and gate.lead_to == 2, "host sees updated tally"):
			return false
		var names := menu.match_.yard.pick_names()
		print(tag, " PICKS received=", received, " voters=", names)
		_check(received == [1, 2], "two distinct guest picks came over ENet")
		_check(names[1].is_empty() and names[2] == ["Brutus"], "guest moved to the correct offer")
		_pick(gate, 2)
	else:
		var voted := []
		gate.voted.connect(func(i): voted.append(i))
		var first_marker := gate.sheet.landmark.region
		for i in [1, 2]:
			_pick(gate, i)
			var tallied := func(): return gate.lead_to == i and gate.cards[i].chips.get_child_count() >= 2
			if not await _wait(tallied, "guest sees server vote " + str(i)):
				return false
			_check(gate.mine == i and not gate.done and gate.cards[i].go.text == Loc.t("Your pick"), "vote without starting match")
		_check(voted == [1, 2] and gate.cards[1].chips.get_child_count() == 0, "vote switch cleared stale voter names")
		_check(gate.sheet.landmark.region != first_marker, "map landmark changed with arena")
		_signal("observed")
	return true

func _pick(gate: GateScreen, i: int) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	gate.cards[i].panel.gui_input.emit(click)
	var title := Loc.t(ArenaMap.name_of(gate.cards[i].arena_id))
	_check(gate.at == i and gate.sheet.court.text == title and gate.cards[i].go.is_visible_in_tree(), "panel updates location and action")
	gate.cards[i].go.pressed.emit()

func _host_loopback(port: int) -> void:
	# Net.host_enet listens on all interfaces. Keep this test local only.
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	var err := peer.create_server(port, Net.room_cap() - 1)
	if err == OK and Net.dtls:
		var crypto := Crypto.new()
		var key := crypto.generate_rsa(2048)
		var cert := crypto.generate_self_signed_certificate(key, "CN=" + Net.DTLS_NAME)
		err = peer.host.dtls_server_setup(TLSOptions.server(key, cert))
	if err != OK:
		peer.close()
		_abort("loopback server failed " + error_string(err))
		return
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	Net.transport = "enet"
	Net.room_password = ""
	Net.connected.emit()

func _has(path: String) -> bool:
	return FileAccess.file_exists(folder.path_join(path))

func _signal(path: String) -> void:
	var f := FileAccess.open(folder.path_join(path), FileAccess.WRITE)
	f.close()

func _wait(cond: Callable, desc: String) -> bool:
	var stop := Time.get_ticks_msec() + 100000
	while not cond.call():
		if Time.get_ticks_msec() > stop or _has("abort"):
			_abort("timeout or peer failure: " + desc)
			return false
		await get_tree().process_frame
	print(tag, " OK ", desc)
	return true

func _check(ok: bool, desc: String) -> void:
	if not ok:
		errors += 1
	print(tag, " OK " if ok else " FAILED ", desc)

func _abort(why: String) -> void:
	print(tag, " FATAL ", why, " screen=", menu.screen, " peers=", Net.peers.keys())
	_signal("abort")
	get_tree().quit(2)
