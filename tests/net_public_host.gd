extends Node
## Two-process test of the public rooms, through the game's own menus, host side (`-- --probe net_public_host`; Steam itself stands in: tests/steam_loopback.gd,
## a folder the two games share, STEAM_FAKE_DIR; the bytes go over ENet on localhost): a room opened friends only is not in the other game's list; the host
## makes it public from the lobby's switch and it appears in the list by itself (the list asks again every ROOMS_REFRESH_S seconds) under the name the host gave it,
## with a room of another build counted beside it and not listed; the guest joins it from the list; and a room the host takes back to invite only is gone from the list.

const MenuScript := preload("res://scripts/ui/menu.gd")
const Loop := preload("res://tests/steam_loopback.gd")

var menu: Node
var dir := ""

func _ready() -> void:
	dir = OS.get_environment("STEAM_FAKE_DIR")
	var port := int(OS.get_environment("NET_PORT")) if OS.get_environment("NET_PORT") != "" else 17783
	var fake = Loop.install(dir, 76561198000000001, "Aulus", port)
	var ok := Net.steam_available()
	print("HOST Steam stands in: ", ok)
	menu = MenuScript.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	menu._set_mp_kind(Net.KIND_ARENA)
	# A room for friends only, named by its host.
	menu._host_room(func(): Net.host_steam(false, "", false, "Open house"))
	ok = await _until(func(): return menu.screen == "room" and Net.transport == "steam", 10.0, "the room") and ok
	var id: int = Net.lobby_id
	print("HOST friends only: ", Net.room_visibility, ", the lobby's type ", fake._read(id).get("type"), ", named ", fake.getLobbyData(id, "name"))
	ok = ok and Net.room_visibility == Net.VIS_FRIENDS and int(fake._read(id).get("type", -1)) == 1 and fake.getLobbyData(id, "name") == "Open house"
	var box: OptionButton = menu.find_child("LobbyVisibility", true, false)
	print("HOST the lobby has the switch: ", box != null, " (on '", box.get_item_text(box.selected) if box != null else "-", "')")
	ok = ok and box != null and box.selected == 1
	_mark("s1")
	ok = await _until(func(): return _marked("s2"), 40.0, "the guest to have looked at the list") and ok
	# A room of another build in the same list of Steam's: counted, not listed.
	var old_id := 1000000000000 + randi() % 900000000000
	fake._write(old_id, {"id": old_id, "owner": "76561198000000099", "type": 2, "max": 8, "joinable": true,
		"data": {"game": Net.LOBBY_KEY, "ver": "0.0.1.1.full", "name": "Old house", "kind": "arena", "mode": "Duel", "pw": "0", "cap": "8"}})
	# Public now, from the lobby's switch.
	box.select(0)
	box.item_selected.emit(0)
	print("HOST made public: ", Net.room_visibility, ", the lobby's type ", fake._read(id).get("type"))
	ok = ok and Net.room_visibility == Net.VIS_PUBLIC and int(fake._read(id).get("type", -1)) == 2
	Net.set_lobby_info("Duel")
	_mark("s3")
	ok = await _until(func(): return not Net.peers.is_empty(), 60.0, "the guest to join from the list") and ok
	print("HOST the guest came in from the list: ", Net.peers.size(), " of the room; lobby members ", fake.getNumLobbyMembers(id))
	ok = ok and Net.peers.size() == 1
	await get_tree().create_timer(1.0).timeout
	# Taken back to invite only: out of the list again.
	box.select(2)
	box.item_selected.emit(2)
	print("HOST invite only: ", Net.room_visibility, ", the lobby's type ", fake._read(id).get("type"))
	ok = ok and Net.room_visibility == Net.VIS_PRIVATE and int(fake._read(id).get("type", -1)) == 0
	_mark("s4")
	ok = await _until(func(): return _marked("s5"), 40.0, "the guest to have looked at the list again") and ok
	Net.leave()
	await get_tree().create_timer(1.5).timeout
	DirAccess.remove_absolute(dir.path_join("lobby_%d.json" % old_id))
	print("HOST ", "ok" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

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
			print("HOST timed out waiting for ", what)
			return false
	return true
