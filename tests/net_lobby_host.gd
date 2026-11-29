extends Node
## Two-process test of what the waiting room adds, through the game's own menus, host side (`-- --probe net_lobby_host`): an Arena room opened with a
## password turns away a guest who brings the wrong one and lets in the one who brings the right one; the guest's ready tick and the kit on his card are
## the host's to see; the talk goes both ways (a typed line, a quick phrase, the host's own) and the plan is told; then the guest's line is cut (he is
## not turned out): his place is kept, shown as a card with its clock, and he comes back to it (told as one who came back, in the order he had, his talk
## given again); and a room that closes says so, so that its guests do not try to come back.

const MenuScript := preload("res://scripts/ui/menu.gd")

var menu: Node
var joined := 0

func _ready() -> void:
	var port := int(OS.get_environment("NET_PORT")) if OS.get_environment("NET_PORT") != "" else 17781
	Net.my_name = "Host"
	menu = MenuScript.new()
	menu.backdrop_off = true
	add_child(menu)
	Net.peer_joined.connect(func(_id, _info): joined += 1)
	await get_tree().process_frame
	await get_tree().process_frame
	menu._set_mp_kind(Net.KIND_ARENA)
	menu.room_pw = "sesame"
	menu._host_room(func(): print("HOST listen ", Net.host_enet(port, menu.room_pw)))
	var ok := true
	ok = await _until(func(): return menu.screen == "room", 10.0, "the host's lobby") and ok
	print("HOST the room asks a password: ", Net.room_password != "")
	ok = ok and Net.room_password == "sesame"
	# The guest tries first with a wrong word (he is turned away), then with the right one.
	ok = await _until(func(): return not Net.peers.is_empty(), 40.0, "the guest, who brings the right password") and ok
	var gid: int = Net.peers.keys()[0]
	var seq0 := int(Net.peers[gid].seq)
	print("HOST the guest is in; guests who came in: ", joined, " (the one with the wrong word was not let in)")
	ok = ok and joined == 1 and not bool(Net.peers[gid].back)
	await get_tree().create_timer(1.0).timeout   # (the roster goes to the guest)
	# He says he is ready: it is on his card, and in the head's count.
	ok = await _until(func(): return bool(Net.peers.get(gid, {}).get("ready", false)), 20.0, "the guest's ready tick") and ok
	await get_tree().create_timer(0.6).timeout
	var row: Dictionary = Net.room_list()[1]
	var card_texts: Array = []
	var slot: Node = menu.find_child("Slot1", true, false)
	if slot != null:
		card_texts = slot.find_children("*", "Label", true, false).map(func(l): return String(l.text))
	print("HOST his card: ", card_texts, "; ready ", row.ready, "; the head: ", String(menu.find_child("LobbyReadyCount", true, false).text) if menu.find_child("LobbyReadyCount", true, false) != null else "-")
	ok = ok and bool(row.ready) and card_texts.any(func(s): return s.contains(Loc.t("READY")))
	var kit1: Label = menu.find_child("Kit1", true, false)
	ok = ok and kit1 != null and String(kit1.text) == LobbyScreen.kit_text(Net.kit_line(Net.peers[gid].get("loadout", {})))
	print("HOST what he carries, on his card: '", kit1.text if kit1 != null else "-", "'")
	# His line is in the host's log under the name the host knows him by, and the host answers; the plan is told.
	ok = await _until(func(): return Net.chat_log.any(func(e): return e.has("t") and String(e.t) == "Hail from the guest"), 20.0, "the guest's typed line") and ok
	var line: Dictionary = Net.chat_log.filter(func(e): return e.has("t"))[0]
	print("HOST his line: ", line)
	ok = ok and String(line.name) != "" and int(line.from) == gid   # (named as the host has him in his books: the Arena room gives each man his gladiator's name)
	Net.say({"t": "Welcome"})
	Net.set_plan({"st": 4, "md": "ironman"})
	ok = await _until(func(): return Net.chat_log.any(func(e): return e.has("q") and int(e.q) == 3), 20.0, "the guest's quick phrase") and ok
	print("HOST his quick phrase came as a number; the log: ", Net.chat_log.map(func(e): return str(e.get("t", e.get("q", "?")))))
	# The host cuts his line (he is not turned out: the line is lost).
	ok = await _until(func(): return Net.chat_log.any(func(e): return e.has("q") and int(e.q) == 5), 20.0, "the guest's last word before the drop") and ok
	print("HOST his line is cut")
	Net.multiplayer.multiplayer_peer.disconnect_peer(gid)
	ok = await _until(func(): return Net.peers.is_empty(), 10.0, "the host to see him gone") and ok
	var kept := Net.seats.count(Time.get_ticks_msec())
	var away_row: Dictionary = Net.room_list()[1] if Net.room_list().size() > 1 else {}
	print("HOST his place is kept: ", kept, " away ", away_row.get("away", "-"), " for ", snappedf(float(away_row.get("left", 0.0)), 0.1), " s")
	ok = ok and kept == 1 and bool(away_row.get("away", false)) and float(away_row.get("left", 0.0)) > 100.0
	await get_tree().create_timer(1.0).timeout
	var away_label: Node = menu.find_child("Away1", true, false)
	print("HOST his card says so: ", away_label != null, " ", String(away_label.text) if away_label != null else "-")
	ok = ok and away_label != null
	# He comes back to his own place.
	ok = await _until(func(): return not Net.peers.is_empty(), 60.0, "the guest to come back") and ok
	var gid2: int = Net.peers.keys()[0] if not Net.peers.is_empty() else -1
	print("HOST he is back: new id ", gid2 != gid, ", told as one who came back ", Net.peers.get(gid2, {}).get("back", "-"), ", his place in the order ", Net.peers.get(gid2, {}).get("seq", "-"), " (was ", seq0, "), places kept now ", Net.seats.count(Time.get_ticks_msec()), ", ready ", Net.peers.get(gid2, {}).get("ready", "-"))
	ok = ok and gid2 != gid and bool(Net.peers.get(gid2, {}).get("back", false)) and int(Net.peers.get(gid2, {}).get("seq", -1)) == seq0 and Net.seats.count(Time.get_ticks_msec()) == 0 and not bool(Net.peers.get(gid2, {}).get("ready", true))
	ok = ok and joined == 2
	# What he carries comes again, as it did the first time (his own gladiator, sent as "me").
	ok = await _until(func(): return String(Net.kit_line(Net.peers.get(gid2, {}).get("loadout", {}))[0]) != "", 20.0, "his kit again") and ok
	# The host opens the yard: the man who came back is walked in.
	var enter: Button = menu.find_child("LobbyEnter", true, false)
	ok = ok and enter != null
	enter.pressed.emit()
	ok = await _until(func(): return menu.in_yard() and menu.match_.humans().size() == 2, 40.0, "the yard with the man who came back") and ok
	print("HOST the yard has both: ", menu.match_.humans().size())
	# His line is cut again, now in the yard: his fighter goes at once and his place is kept; when he comes back he is walked in again (one fighter of his, not two).
	var gid3: int = Net.peers.keys()[0] if not Net.peers.is_empty() else -1
	Net.multiplayer.multiplayer_peer.disconnect_peer(gid3)
	ok = await _until(func(): return menu.match_.humans().size() == 1, 10.0, "his fighter to go") and ok
	print("HOST his fighter went from the yard; places kept ", Net.seats.count(Time.get_ticks_msec()))
	ok = ok and Net.seats.count(Time.get_ticks_msec()) == 1
	ok = await _until(func(): return not Net.peers.is_empty() and menu.in_yard() and menu.match_.humans().size() == 2, 60.0, "him to be walked in again") and ok
	await get_tree().create_timer(1.0).timeout
	var theirs: int = menu.match_.entities.filter(func(e): return e.kind == "remote").size()
	print("HOST he is in the yard again: ", menu.match_.humans().size(), " men; fighters of his ", theirs, "; came in ", joined)
	ok = ok and menu.match_.humans().size() == 2 and theirs == 1 and joined == 3
	# His word that he has seen it all, then the host closes the room.
	ok = await _until(func(): return Net.chat_log.any(func(e): return e.has("q") and int(e.q) == 4), 40.0, "the guest's word that he is back in the yard") and ok
	await get_tree().create_timer(0.5).timeout
	Net.leave()
	await get_tree().create_timer(2.5).timeout
	print("HOST ", "ok" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

func _until(cond: Callable, secs: float, what: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > int(secs * 1000.0):
			print("HOST timed out waiting for ", what)
			return false
	return true
