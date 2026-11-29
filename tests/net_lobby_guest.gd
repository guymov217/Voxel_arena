extends Node
## Guest side of tests/net_lobby_host.gd: comes to a room with a password, first with a wrong word (and is told so on the Multiplayer screen), then
## with the right one; says he is ready, types a line, presses two quick phrases, sees the host's word and the plan; his line is cut and the game
## puts up the screen of the way back, tries again, and he is in his place again (not ready, the talk given again); the host then closes the room, and
## he does not try to come back to a room that was closed.

const MenuScript := preload("res://scripts/ui/menu.gd")

var menu: Node
var ways_back := 0

func _ready() -> void:
	var port := int(OS.get_environment("NET_PORT")) if OS.get_environment("NET_PORT") != "" else 17781
	Net.my_name = "Guest"
	menu = MenuScript.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	# (The ways back begun, counted as they begin: the host cuts the line as soon as it sees the yard, which this game may not have finished building.)
	Net.reconnect_changed.connect(func():
		if Net.reconnecting:
			ways_back += 1)
	var ok := true
	# A wrong word: turned away, and the screen says why.
	menu.show_screen("mp")
	await get_tree().process_frame
	var pw: LineEdit = menu.find_child("JoinPassword", true, false)
	ok = ok and pw != null
	pw.text = "nope"
	pw.text_changed.emit("nope")
	menu._join_address("127.0.0.1", port)
	ok = await _until(func(): return menu.screen == "mp" and _said(Loc.t("Wrong password")), 40.0, "the wrong password to be told") and ok
	print("GUEST the wrong word was told on the Multiplayer screen: ", _said(Loc.t("Wrong password")), "; not in a room: ", not Net.active())
	ok = ok and not Net.active() and not Net.reconnecting
	# The right word.
	pw = menu.find_child("JoinPassword", true, false)
	ok = ok and pw != null and String(pw.text) == "nope"   # (what was typed is where it was)
	pw.text = "sesame"
	pw.text_changed.emit("sesame")
	menu._join_address("127.0.0.1", port)
	ok = await _until(func(): return menu.screen == "room" and Net.room_list().size() == 2 and Net.room_kind == Net.KIND_ARENA, 40.0, "the lobby") and ok
	var token := Net.my_token
	print("GUEST in the lobby: ", Net.room_list().map(func(r): return r.name), " token kept ", token.length() == 16)
	ok = ok and token.length() == 16
	await get_tree().create_timer(1.0).timeout
	# Ready.
	var rb: Button = menu.find_child("LobbyReady", true, false)
	ok = ok and rb != null
	rb.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	print("GUEST ready: ", Net.my_ready, " the button now says '", rb.text, "'")
	ok = ok and Net.my_ready and rb.text == Loc.t("Not ready")
	# A typed line, which the host passes on to everyone (he sees it with his name, as it came back).
	var box: LineEdit = menu.find_child("LobbyChatIn", true, false)
	ok = ok and box != null
	box.text_submitted.emit("Hail from the guest")
	ok = await _until(func(): return Net.chat_log.any(func(e): return e.has("t") and String(e.t) == "Hail from the guest" and int(e.from) == Net.my_id()), 20.0, "his own line to come back from the host") and ok
	ok = await _until(func(): return Net.chat_log.any(func(e): return e.has("t") and String(e.t) == "Welcome" and int(e.from) == 1), 20.0, "the host's word") and ok
	ok = await _until(func(): return Net.room_plan == {"st": 4, "md": "ironman"}, 20.0, "the plan") and ok
	print("GUEST the host's word and the plan came: ", Net.room_plan, "; shown in the talk: ", menu.find_children("*", "Label", true, false).any(func(l): return String(l.text).ends_with(": Welcome")))
	ok = ok and menu.find_children("*", "Label", true, false).any(func(l): return String(l.text).ends_with(": Welcome"))
	await get_tree().create_timer(0.8).timeout
	(menu.find_child("LobbyPhrase3", true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.8).timeout
	(menu.find_child("LobbyPhrase5", true, false) as Button).pressed.emit()
	# His line is cut by the host: the way back.
	var saw_back_screen := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and not (menu.screen == "room" and Net.active() and Net.room_list().size() == 2 and saw_back_screen):
		await get_tree().process_frame
		if menu.screen == "reconnect" and Net.reconnecting:
			saw_back_screen = true
	print("GUEST the screen of the way back was up: ", saw_back_screen, "; back in the lobby: ", menu.screen == "room", " ready again: ", Net.my_ready, " the same word: ", Net.my_token == token)
	ok = ok and saw_back_screen and menu.screen == "room" and not Net.my_ready and Net.my_token == token and not Net.reconnecting
	ok = await _until(func(): return Net.chat_log.any(func(e): return e.has("t") and String(e.t) == "Welcome"), 20.0, "the talk to be given again") and ok
	print("GUEST the talk given again: ", Net.chat_log.map(func(e): return str(e.get("t", e.get("q", "?")))))
	ok = ok and Net.chat_log.any(func(e): return e.has("t") and String(e.t) == "Hail from the guest")
	# The host opens the yard and he is walked in; his line is cut again there, and he is walked in again.
	ok = await _until(func(): return menu.in_yard() and menu.match_.humans().size() == 2, 40.0, "the yard") and ok
	print("GUEST in the yard with the host: ", menu.in_yard())
	var saw_back_screen2 := false
	var last_state := ""
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
		var state := "%s/%s/%s" % [menu.screen, Net.reconnecting, menu.in_yard()]
		if state != last_state:
			last_state = state
			print("GUEST (after ", Time.get_ticks_msec() - t0, " ms) screen/reconnecting/in the yard: ", state)
		if ways_back >= 2:
			saw_back_screen2 = true
		if saw_back_screen2 and not Net.reconnecting and menu.in_yard() and menu.match_.humans().size() == 2:
			break
	print("GUEST the way back from the yard: the screen was up ", saw_back_screen2, "; in the yard again ", menu.in_yard(), ", men ", menu.match_.humans().size() if menu.in_yard() else -1)
	ok = ok and saw_back_screen2 and menu.in_yard() and menu.match_.humans().size() == 2
	await get_tree().create_timer(1.0).timeout
	Net.say({"q": 4})
	# The host closes the room: no way back is tried.
	ok = await _until(func(): return menu.screen == "mp" and not Net.active(), 30.0, "the closed room to send him to the Multiplayer screen") and ok
	print("GUEST the room was closed: the screen ", menu.screen, ", on the way back ", Net.reconnecting, ", word kept '", Net.my_token, "'")
	ok = ok and not Net.reconnecting and Net.my_token == "" and menu.screen == "mp"
	await get_tree().create_timer(3.0).timeout   # (and he stays so: no try is made)
	ok = ok and not Net.reconnecting and menu.screen == "mp"
	print("GUEST ", "ok" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

func _said(text: String) -> bool:
	return menu.find_children("*", "Label", true, false).any(func(l): return String(l.text).contains(text))

func _until(cond: Callable, secs: float, what: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > int(secs * 1000.0):
			print("GUEST timed out waiting for ", what)
			return false
	return true
