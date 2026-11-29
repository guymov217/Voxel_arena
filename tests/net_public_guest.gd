extends Node
## Guest side of tests/net_public_host.gd: on the Multiplayer screen, with the list of public rooms in front of him: a room that is friends only is not in it;
## the room the host makes public comes into it by itself (no press on Refresh), under its name, with the room of another build counted and not listed; he
## joins it from the list; the host's taking it back to invite only takes it out of the list.

const MenuScript := preload("res://scripts/ui/menu.gd")
const Loop := preload("res://tests/steam_loopback.gd")

var menu: Node
var dir := ""

func _ready() -> void:
	dir = OS.get_environment("STEAM_FAKE_DIR")
	var port := int(OS.get_environment("NET_PORT")) if OS.get_environment("NET_PORT") != "" else 17783
	Loop.install(dir, 76561198000000002, "Brutus", port)
	var ok := Net.steam_available()
	print("GUEST Steam stands in: ", ok)
	menu = MenuScript.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	menu.show_screen("mp")
	await get_tree().process_frame
	var list: Node = menu.find_child("RoomList", true, false)
	var note: Node = menu.find_child("RoomVisibilityNote", true, false)
	print("GUEST the Multiplayer screen has the list of public rooms: ", list != null, " and says what public, friends only and invite only are: ", note != null)
	ok = ok and list != null and note != null
	ok = await _until(func(): return _marked("s1"), 40.0, "the host's friends-only room") and ok
	# The room is there, and friends only: not in a search. (The list is asked again by hand, as a player does.)
	for i in 4:
		Net.list_steam_lobbies()
		await get_tree().create_timer(0.5).timeout
	var rows := _rows()
	print("GUEST the list while the room is friends only: ", rows)
	ok = ok and rows.is_empty() and _label_with("No public rooms are open") != null
	_mark("s2")
	# Public now: the list shows it by itself (it asks again every ROOMS_REFRESH_S).
	ok = await _until(func(): return _marked("s3"), 40.0, "the room to be made public") and ok
	var t0 := Time.get_ticks_msec()
	ok = await _until(func(): return not _rows().is_empty(), menu.ROOMS_REFRESH_S + 8.0, "the list to show the public room by itself") and ok
	rows = _rows()
	print("GUEST the list now (after ", snappedf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.1), " s, no Refresh pressed): ", rows)
	ok = ok and rows.size() == 1 and String(rows[0]).contains("Open house") and String(rows[0]).contains("1/8")
	var other: Label = _label_with(Loc.t("Rooms on another version of the game: %d") % 1)
	print("GUEST the room of another build is counted: ", other != null, "; not listed: ", not rows.any(func(r): return String(r).contains("Old house")))
	ok = ok and other != null and not rows.any(func(r): return String(r).contains("Old house"))
	# Join it from the list.
	var join: Button = null
	for row in menu.find_child("RoomList", true, false).get_children():
		if row is HBoxContainer:
			join = row.find_children("*", "Button", true, false)[0]
	ok = ok and join != null
	join.pressed.emit()
	ok = await _until(func(): return menu.screen == "room" and Net.room_list().size() == 2, 30.0, "the lobby of the room he joined") and ok
	print("GUEST in the room he found in the list: ", Net.room_list().map(func(r): return r.name))
	await get_tree().create_timer(2.0).timeout
	# Taken back to invite only: out of the list. (He is in a room: the list is on the Multiplayer screen, which he reaches by leaving.)
	ok = await _until(func(): return _marked("s4"), 40.0, "the host to take the room back to invite only") and ok
	Net.leave()
	menu.show_screen("mp")
	await get_tree().process_frame
	for i in 4:
		Net.list_steam_lobbies()
		await get_tree().create_timer(0.5).timeout
	rows = _rows()
	print("GUEST the list while the room is invite only: ", rows)
	ok = ok and rows.is_empty()
	_mark("s5")
	print("GUEST ", "ok" if ok else "FAIL")
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)

## The rooms on the screen, one line each (what the list says of each).
func _rows() -> Array:
	var out := []
	var list: Node = menu.find_child("RoomList", true, false)
	if list == null:
		return out
	for row in list.get_children():
		if row.is_queued_for_deletion() or not (row is HBoxContainer):
			continue
		var labels := row.find_children("*", "Label", true, false)
		if not labels.is_empty():
			out.append(String(labels[0].text))
	return out

func _label_with(text: String) -> Label:
	for l in menu.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion() and String(l.text).contains(Loc.t(text) if not text.contains("%") else text):
			return l
	return null

func _mark(name_: String) -> void:
	var f := FileAccess.open(dir.path_join("mark_" + name_), FileAccess.WRITE)
	if f != null:
		f.close()

func _marked(name_: String) -> bool:
	return FileAccess.file_exists(dir.path_join("mark_" + name_))

func _until(cond: Callable, secs: float, what: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > int(secs * 1000.0):
			print("GUEST timed out waiting for ", what)
			return false
	return true
