extends Node
## The Steam side of multiplayer (scripts/net/net.gd), run against a stand-in for GodotSteam: the test
## machine has no Steam client. It holds what Valve's lobby calls are asked and in what order, what a room
## carries (its build, its name, the presence friends see), that a room of another build is refused on
## either side, that a friend's invite leaves the room one is in, and that a build without the multiplayer
## extension says so instead of failing. (What the real library answers is for `-- --steam-check`.)

var t

## The part of GodotSteam the game calls, answering as a lobby server would.
class FakeSteam extends Object:
	signal lobby_created(result, id)
	signal lobby_joined(id, perm, locked, response)
	signal lobby_match_list(list)
	signal join_requested(lobby, friend)
	var calls := []
	var data := {}
	var owner := {}
	var rich := {}
	var next_lobby := 1001
	func steamInitEx(app_id := 0, _embed := false) -> Dictionary:
		calls.append(["steamInitEx", app_id])
		return {"status": 0, "verbal": "ok"}
	func getSteamID() -> int:
		return 7001
	func getPersonaName() -> String:
		return "Tester"
	func initRelayNetworkAccess() -> void:
		calls.append(["initRelayNetworkAccess"])
	func run_callbacks() -> void:
		pass
	func createLobby(kind, slots) -> void:
		calls.append(["createLobby", kind, slots])
		var id := next_lobby
		next_lobby += 1
		data[id] = {}
		owner[id] = 7001
		lobby_created.emit(1, id)
	func setLobbyData(id, k, v) -> bool:
		data[id][k] = v
		return true
	func getLobbyData(id, k) -> String:
		return str(data.get(id, {}).get(k, ""))
	func setLobbyJoinable(_id, _on) -> bool:
		return true
	func setLobbyType(id, kind) -> bool:
		calls.append(["setLobbyType", id, kind])
		return true
	func getLobbyOwner(id) -> int:
		return int(owner.get(id, 0))
	func getNumLobbyMembers(_id) -> int:
		return 3
	func leaveLobby(id) -> void:
		calls.append(["leaveLobby", id])
	func joinLobby(id) -> void:
		calls.append(["joinLobby", id])
		lobby_joined.emit(id, 0, false, 1)
	func addRequestLobbyListStringFilter(k, v, cmp) -> void:
		calls.append(["filter", k, v, cmp])
	func addRequestLobbyListDistanceFilter(d) -> void:
		calls.append(["distance", d])
	func addRequestLobbyListFilterSlotsAvailable(n) -> void:
		calls.append(["slots", n])
	func addRequestLobbyListResultCountFilter(n) -> void:
		calls.append(["count", n])
	func requestLobbyList() -> void:
		calls.append(["requestLobbyList"])
	func setRichPresence(k, v) -> bool:
		rich[k] = v
		return true
	func clearRichPresence() -> void:
		rich.clear()
	func activateGameOverlayInviteDialog(id) -> void:
		calls.append(["invite", id])

## The Steam transport's peer, offline: it only says whether it was made as a host or as a client.
class FakePeer extends OfflineMultiplayerPeer:
	var made := ""
	func create_host(_vport) -> int:
		made = "host"
		return OK
	func create_client(host_id, _vport) -> int:
		made = "client:%d" % host_id
		return OK

const Loop := preload("res://tests/steam_loopback.gd")

## Extensions that name the call that says whose Steam id a peer is in their own way.
class PeerOld extends Object:
	func get_steam64_from_peer_id(id: int) -> int:
		return 1
class PeerNew extends Object:
	func get_steam_id_from_peer_id(id: int) -> int:
		return 2
class PeerOdd extends Object:
	func get_steam_identity_from_peer(id: int) -> int:
		return 3
class PeerBackwards extends Object:
	func get_peer_id_from_steam64(steam_id: int) -> int:
		return 4
class PeerTwoArgs extends Object:
	func get_steam_thing_from_peer(a: int, b: int) -> int:
		return 5
## A peer of the Steam kind that names the call its own way, for the turned-away list.
class PeerNamedNew extends OfflineMultiplayerPeer:
	func get_steam_id_from_peer_id(id: int) -> int:
		return 76561190000000000 + id
## Room calls that do not do what the game asks of them.
class PeerRefuses extends OfflineMultiplayerPeer:
	func create_host(_vport) -> int:
		return ERR_UNAVAILABLE
	func create_client(_host_id, _vport) -> int:
		return OK
class PeerReturnsNothing extends OfflineMultiplayerPeer:
	func create_host(_vport) -> void:
		pass
	func create_client(_host_id, _vport) -> void:
		pass

## A multiplayer extension that can open a room but not join one (another extension's API, or an old one).
class PartialPeer extends OfflineMultiplayerPeer:
	func create_host(_vport) -> int:
		return OK

var _name := ""

func _steam(peer_works := true) -> FakeSteam:
	Net.leave()
	_name = Net.my_name
	var fake := FakeSteam.new()
	Engine.register_singleton("Steam", fake)
	Net.steam = null
	Net.steam_ready = false
	Net.steam_problem = ""
	if peer_works:
		Net.steam_peer_factory = func(): return FakePeer.new()
	Net._init_steam()
	return fake

func _done(fake: FakeSteam) -> void:
	Net.leave()
	Net.steam_peer_factory = Callable()
	Net.steam = null
	Net.steam_ready = false
	Net.steam_problem = ""
	Net.lobby_id = 0
	Net.transport = ""
	Net.my_name = _name
	Engine.unregister_singleton("Steam")
	fake.free()

func _called(fake: FakeSteam, what: Array) -> bool:
	return fake.calls.has(what)

func test_a_room_is_made_with_its_build_its_name_and_the_friends_join_string() -> void:
	var fake := _steam()
	t.check(Net.steam_ready and Net.steam_available(), "Steam is up")
	t.check(_called(fake, ["initRelayNetworkAccess"]), "the relay network is asked for at the start, as Valve advises")
	Net.host_steam(true)
	t.check(_called(fake, ["createLobby", 2, 4]), "a public lobby for four (a campaign's party is four at most)")
	var id := 1001
	t.eq(Net.lobby_id, id, "the room is that lobby")
	t.eq(Net.transport, "steam", "over Steam")
	t.eq(fake.data[id].game, Net.LOBBY_KEY, "tagged as this game's")
	t.eq(fake.data[id].ver, Net.build_tag(), "and with the host's build, so a friend on another one is told before he joins")
	t.eq(fake.data[id].name, "Tester's party", "named for its host (a campaign room is the host's party, as its lobby says)")
	t.eq(fake.rich.get("connect", ""), "+connect_lobby %d" % id, "friends get a Join Game that starts this game for the room")
	t.eq(fake.rich.get("steam_player_group", ""), str(id), "and see the player in that group")
	Net.invite_friends()
	t.check(_called(fake, ["invite", id]), "the invite button opens Steam's invite window for the room")
	Net.leave()
	t.check(_called(fake, ["leaveLobby", id]), "leaving leaves the lobby")
	t.check(fake.rich.is_empty(), "and the friends' Join Game goes with it")
	Net.host_steam(false)
	t.check(_called(fake, ["createLobby", 1, 4]), "friends only is Steam's friends-only lobby")
	_done(fake)

func test_a_lobby_says_what_the_room_is_for() -> void:
	var fake := _steam()
	Net.room_kind = Net.KIND_ARENA
	Net.host_steam(true)
	var id := Net.lobby_id
	t.check(_called(fake, ["createLobby", 2, 8]), "an Arena room's lobby has the eight seats")
	t.eq(fake.data[id].get("kind"), "arena", "an Arena room's lobby says so, for the list")
	t.eq(fake.data[id].get("name"), "Tester's arena", "and is named an arena, as the lobby screen's title is")
	Net.leave()
	t.eq(Net.room_kind, Net.KIND_CAMPAIGN, "leaving a room forgets what it was for")
	Net.room_kind = Net.KIND_ARENA
	Net.host_steam(true)   # (over a room still open: the kind asked for is kept)
	t.eq(Net.room_kind, Net.KIND_ARENA, "the kind asked for survives the old room's leaving")
	Net.host_steam(true)
	t.eq(fake.data[Net.lobby_id].get("kind"), "arena", "and the new lobby says it")
	fake.data[4001] = {"game": Net.LOBBY_KEY, "ver": Net.build_tag(), "name": "A", "kind": "arena", "mode": "Arena"}
	fake.data[4002] = {"game": Net.LOBBY_KEY, "ver": Net.build_tag(), "name": "B", "mode": "Campaign · stage 3"}
	var rows: Array = Net._describe([4001, 4002])
	t.eq(rows.map(func(r): return r.kind), ["arena", "campaign"], "the list tells which is which (a lobby that says nothing is the campaign's)")
	Net.leave()
	Net.room_kind = Net.KIND_CAMPAIGN
	_done(fake)

func test_the_app_id_goes_by_the_environment_and_init_takes_no_guesses() -> void:
	var had_app := OS.get_environment("SteamAppId")
	var had_game := OS.get_environment("SteamGameId")
	OS.unset_environment("SteamAppId")
	OS.unset_environment("SteamGameId")
	var fake := _steam()
	t.check(_called(fake, ["steamInitEx", 0]), "the library's init is called with no id of its own (no argument order to get wrong)")
	t.eq(OS.get_environment("SteamAppId"), "480", "a game started by hand is Valve's test app")
	t.eq(OS.get_environment("SteamGameId"), "480", "under both names")
	_done(fake)
	OS.set_environment("SteamAppId", "123456")
	OS.unset_environment("SteamGameId")
	fake = _steam()
	t.eq(OS.get_environment("SteamAppId"), "123456", "an id Steam (or the player) has set is kept")
	t.eq(OS.get_environment("SteamGameId"), "123456", "and the other name follows it")
	_done(fake)
	for pair in [["SteamAppId", had_app], ["SteamGameId", had_game]]:
		if pair[1] == "":
			OS.unset_environment(pair[0])
		else:
			OS.set_environment(pair[0], pair[1])

func test_the_older_init_is_read_by_its_own_answer() -> void:
	# GodotSteam's older steamInit answers {status: 1} when it worked (steamInitEx {status: 0}).
	var old_steam := OldSteam.new()
	Net.leave()
	Engine.register_singleton("Steam", old_steam)
	Net.steam = null
	Net.steam_ready = false
	Net.steam_problem = ""
	Net.steam_peer_factory = func(): return FakePeer.new()
	Net._init_steam()
	t.check(Net.steam_ready, "an older GodotSteam that answers 1 is up")
	Net.steam = null
	Net.steam_ready = false
	Net.steam_peer_factory = Callable()
	Engine.unregister_singleton("Steam")
	old_steam.free()

## A GodotSteam from before steamInitEx: steamInit only, its answer 1 for "it worked".
class OldSteam extends Object:
	signal lobby_created(result, id)
	signal lobby_joined(id, perm, locked, response)
	signal lobby_match_list(list)
	func steamInit() -> Dictionary:
		return {"status": 1, "verbal": "Steamworks active"}
	func getSteamID() -> int:
		return 7002
	func getPersonaName() -> String:
		return "Old"
	func run_callbacks() -> void:
		pass

func test_the_list_asks_for_this_games_rooms_of_every_build_anywhere_with_a_place_free() -> void:
	var fake := _steam()
	Net.list_steam_lobbies()
	for want in [["filter", "game", Net.LOBBY_KEY, 0], ["distance", 3], ["slots", 1], ["count", 50], ["requestLobbyList"]]:
		t.check(_called(fake, want), "asks %s" % str(want))
	t.check(not fake.calls.any(func(c): return c[0] == "filter" and c[1] == "ver"), "no build is asked for: rooms of another build are told apart in the list, not left out of it")
	t.eq(fake.calls.back(), ["requestLobbyList"], "the filters first, then the request")
	_done(fake)

func test_a_room_is_public_friends_only_or_invite_only_and_may_be_named() -> void:
	var fake := _steam()
	Net.host_steam(true, "", false, "Newbies welcome")
	t.check(_called(fake, ["createLobby", 2, 4]), "a public room is Steam's public lobby")
	t.eq(Net.room_visibility, Net.VIS_PUBLIC, "and says so")
	t.eq(fake.data[Net.lobby_id].name, "Newbies welcome", "listed under the name its host gave it")
	Net.host_steam(false, "", false, "[b]Friends[/b]")
	t.check(_called(fake, ["createLobby", 1, 4]), "friends only is Steam's friends-only lobby")
	t.eq(Net.room_visibility, Net.VIS_FRIENDS, "and says so")
	t.eq(fake.data[Net.lobby_id].name, "(b)Friends(/b)", "a name is made safe: no markup")
	Net.host_steam(false, "", true)
	t.check(_called(fake, ["createLobby", 0, 4]), "invite only is Steam's private lobby")
	t.eq(Net.room_visibility, Net.VIS_PRIVATE, "and says so")
	t.eq(fake.data[Net.lobby_id].name, "Tester's party", "a room with no name of its own is the host's")
	Net.host_steam(true, "", false, "x".repeat(60))
	t.eq(String(fake.data[Net.lobby_id].name).length(), 32, "a name is 32 letters at most")
	Net.leave()
	t.eq([Net.room_visibility, Net.room_title], [Net.VIS_PUBLIC, ""], "a room that is left forgets its name and who could find it")
	_done(fake)

func test_the_host_changes_who_can_find_his_room_while_it_is_open() -> void:
	var fake := _steam()
	var told := [0]
	var cb := func(): told[0] += 1
	Net.visibility_changed.connect(cb)
	t.check(not Net.set_room_visibility(Net.VIS_FRIENDS), "no room, nothing to change")
	Net.host_steam(true)
	var id := Net.lobby_id
	t.check(Net.set_room_visibility(Net.VIS_FRIENDS) and _called(fake, ["setLobbyType", id, 1]), "friends only is Steam's friends-only type")
	t.check(Net.set_room_visibility(Net.VIS_PRIVATE) and _called(fake, ["setLobbyType", id, 0]), "invite only is the private one")
	t.check(Net.set_room_visibility(Net.VIS_PUBLIC) and _called(fake, ["setLobbyType", id, 2]), "and public again")
	t.eq(told[0], 3, "each change is told")
	t.check(not Net.set_room_visibility("everyone and his dog"), "a way of being found that is not one is refused")
	t.eq(Net.room_visibility, Net.VIS_PUBLIC, "and nothing changes")
	t.eq(told[0], 3, "and nothing is told")
	Net.visibility_changed.disconnect(cb)
	Net.leave()
	_done(fake)

func test_the_list_tells_rooms_of_this_build_from_the_others() -> void:
	var fake := _steam()
	fake.data[5001] = {"game": Net.LOBBY_KEY, "ver": Net.build_tag(), "name": "Mine", "kind": "arena", "mode": "Duel", "pw": "0", "cap": "8"}
	fake.data[5002] = {"game": Net.LOBBY_KEY, "ver": "0.0.1.1.full", "name": "Old", "kind": "arena", "cap": "8"}
	fake.data[5003] = {"game": Net.LOBBY_KEY, "name": "No build"}
	var rows: Array = Net._describe([5001, 5002, 5003])
	t.eq(rows.map(func(r): return r.ver_ok), [true, false, false], "the room of this build can be joined, the others cannot (a lobby with no build tag is another version too)")
	t.eq(rows[1].ver, "0.0.1.1.full", "and the build it runs is known")
	t.eq(LobbyFilter.other_versions(rows), 2, "two are of another build")
	t.eq(LobbyFilter.apply(rows, LobbyFilter.clean({"free": false})).map(func(r): return int(r.id)), [5001], "only the one of this build is listed")
	t.eq(int(LobbyFilter.best(rows).get("id", 0)), 5001, "and Quick play takes only that one")
	_done(fake)

func _menu_over_steam() -> Node:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	return menu

func test_the_multiplayer_screen_offers_the_three_kinds_of_room_and_the_list_of_public_ones() -> void:
	var fake := _steam()
	var menu := _menu_over_steam()
	await get_tree().process_frame
	await get_tree().process_frame
	menu.show_screen("mp")
	await get_tree().process_frame
	var texts: Array = menu.find_children("*", "Button", true, false).map(func(b): return String(b.text))
	for want in ["Public room", "Friends only", "Invite only", "Quick play", "Refresh rooms", "Host by address"]:
		t.check(texts.has(want), "a button: %s" % want)
	t.check(not texts.has("Host a Steam lobby"), "the old name of the public room's button is gone")
	t.check(menu.find_child("RoomName", true, false) is LineEdit, "a box for the room's name")
	t.check(menu.find_child("RoomVisibilityNote", true, false) != null, "and a line that says what public, friends only and invite only are")
	t.check(menu.find_child("NoPublicRoomsNote", true, false) == null, "with Steam there is nothing to say of its lack")
	t.check(menu.find_child("RoomList", true, false) is VBoxContainer and menu.find_child("RoomListScroll", true, false) is ScrollContainer, "the list of public rooms, in a box of its own that scrolls")
	t.check(menu.find_child("MpScroll", true, false) is ScrollContainer, "the screen scrolls when the window is too low for it")
	t.check(_called(fake, ["requestLobbyList"]), "the list is asked for as the screen opens")
	t.check(menu.ROOMS_REFRESH_S > 3.0 and menu.ROOMS_REFRESH_S < 30.0, "and again by itself, every few seconds")
	# The rooms that come, and the one of another build: counted.
	fake.data[6001] = {"game": Net.LOBBY_KEY, "ver": Net.build_tag(), "name": "Open house", "kind": "arena", "mode": "Duel", "pw": "1", "cap": "8"}
	fake.data[6002] = {"game": Net.LOBBY_KEY, "ver": "0.0.1.1.full", "name": "Old house", "kind": "arena", "cap": "8"}
	fake.lobby_match_list.emit([6001, 6002])
	await get_tree().process_frame
	var rows := _list_lines(menu)
	t.eq(rows.size(), 1, "one room is listed: %s" % str(rows))
	t.check(rows.size() == 1 and rows[0].contains("Open house") and rows[0].contains("3/8") and rows[0].contains(Loc.t("Password")), "with its name, its places and that it asks a password")
	var other: Label = menu.find_child("OtherVersions", true, false)
	t.check(other != null and String(other.text) == Loc.t("Rooms on another version of the game: %d") % 1, "and the room of another build is counted")
	fake.lobby_match_list.emit([])
	await get_tree().process_frame
	t.check(menu.find_children("*", "Label", true, false).any(func(l): return not l.is_queued_for_deletion() and String(l.text).begins_with("No public rooms are open")), "no room: it says so, and what to do")
	# "Public room" opens a public room under the name in the box.
	menu.room_title = "Open house"
	var pub: Button = menu.find_children("*", "Button", true, false).filter(func(b): return b.text == "Public room")[0]
	pub.pressed.emit()
	await get_tree().process_frame
	t.check(_called(fake, ["createLobby", 2, 4]) or _called(fake, ["createLobby", 2, 8]), "the button opens a public lobby")
	t.eq(fake.data[Net.lobby_id].get("name"), "Open house", "under the name in the box")
	menu._end_match()
	menu._box_off()
	menu.queue_free()
	_done(fake)

func _list_lines(menu: Node) -> Array:
	var out := []
	var list: Node = menu.find_child("RoomList", true, false)
	for row in list.get_children():
		if row.is_queued_for_deletion() or not (row is HBoxContainer):
			continue
		out.append(String((row.find_children("*", "Label", true, false)[0] as Label).text))
	return out

func test_without_steam_the_multiplayer_screen_says_where_public_rooms_are() -> void:
	Net.leave()
	var menu := _menu_over_steam()
	await get_tree().process_frame
	await get_tree().process_frame
	menu.show_screen("mp")
	await get_tree().process_frame
	t.check(menu.find_child("NoPublicRoomsNote", true, false) != null, "no Steam: the screen says that public rooms are listed through Steam, and that a friend is given the address")
	t.check(menu.find_child("RoomList", true, false) == null and menu.find_child("RoomName", true, false) == null, "and has no list and no room name to give")
	t.check(menu.find_child("RoomPassword", true, false) is LineEdit and menu.find_child("JoinPassword", true, false) is LineEdit, "the passwords are there still, for a room by address")
	menu.queue_free()

func test_the_host_of_a_steam_room_has_a_switch_for_who_can_find_it() -> void:
	var fake := _steam()
	var menu := _menu_over_steam()
	await get_tree().process_frame
	await get_tree().process_frame
	menu._set_mp_kind(Net.KIND_ARENA)
	menu._host_room(func(): Net.host_steam(true, "", false, "Open house"))
	await get_tree().process_frame
	await get_tree().process_frame
	t.eq(menu.screen, "room", "the room is open")
	var box: OptionButton = menu.find_child("LobbyVisibility", true, false)
	t.check(box != null and box.item_count == 3, "its lobby has the switch: public, friends only, invite only")
	t.eq(box.selected, 0, "on public, as the room was opened")
	box.item_selected.emit(1)
	t.check(_called(fake, ["setLobbyType", Net.lobby_id, 1]) and Net.room_visibility == Net.VIS_FRIENDS, "friends only: Steam is told, and the room says it")
	box.item_selected.emit(2)
	t.check(_called(fake, ["setLobbyType", Net.lobby_id, 0]) and Net.room_visibility == Net.VIS_PRIVATE, "invite only: Steam is told")
	box.item_selected.emit(0)
	t.check(_called(fake, ["setLobbyType", Net.lobby_id, 2]) and Net.room_visibility == Net.VIS_PUBLIC, "and public again")
	menu._end_match()
	menu._box_off()
	menu.queue_free()
	Net.leave()
	_done(fake)

func test_joining_a_room_of_this_build_makes_a_client_to_its_owner() -> void:
	var fake := _steam()
	fake.data[2001] = {"ver": Net.build_tag(), "name": "Friend's arena"}
	fake.owner[2001] = 9009
	Net.join_steam(2001)
	t.eq(Net.transport, "steam", "joined")
	t.eq(Net.lobby_id, 2001, "that lobby")
	t.eq((Net.multiplayer.multiplayer_peer as FakePeer).made, "client:9009", "a client to the lobby's owner")
	t.eq(fake.rich.get("connect", ""), "+connect_lobby 2001", "and friends can join him there")
	_done(fake)

func test_a_room_of_another_build_is_refused_and_left() -> void:
	var fake := _steam()
	fake.data[2002] = {"ver": "0.0.9.1.full"}
	fake.owner[2002] = 9009
	var told := []
	var on_fail := func(why): told.append(why)
	Net.connection_failed.connect(on_fail)
	Net.join_steam(2002)
	Net.connection_failed.disconnect(on_fail)
	t.eq(told.size(), 1, "the player is told")
	t.check(String(told[0]).contains("another version") and String(told[0]).contains("0.0.9.1.full"), "which: %s" % str(told))
	t.check(_called(fake, ["leaveLobby", 2002]), "the lobby is left again")
	t.eq(Net.transport, "", "no connection made")
	t.eq(Net.lobby_id, 0, "no room")
	_done(fake)

func test_a_lobby_without_a_build_tag_is_another_version_too() -> void:
	var fake := _steam()
	fake.data[2003] = {"game": Net.LOBBY_KEY}   # (an older build of this game: its lobby has the game's key and no build)
	fake.owner[2003] = 9009
	var told := []
	var on_fail := func(why): told.append(why)
	Net.connection_failed.connect(on_fail)
	Net.join_steam(2003)
	Net.connection_failed.disconnect(on_fail)
	t.check(told.size() == 1 and String(told[0]).contains("another version"), "an older game's lobby: told, not joined (%s)" % str(told))
	_done(fake)

func test_a_friends_invite_while_in_a_room_leaves_that_room_first() -> void:
	var fake := _steam()
	Net.host_steam(true)
	var mine := Net.lobby_id
	fake.data[2004] = {"ver": Net.build_tag()}
	fake.owner[2004] = 9009
	var left := [0]
	var on_gone := func(): left[0] += 1
	Net.disconnected.connect(on_gone)
	fake.join_requested.emit(2004, 1234)   # Steam's "Join Game" in the friends list or the overlay
	Net.disconnected.disconnect(on_gone)
	t.check(_called(fake, ["leaveLobby", mine]), "the room one was in is left")
	t.eq(left[0], 1, "the game is told it left (the match ends, the screen changes)")
	t.eq(Net.lobby_id, 2004, "and the friend's room is joined")
	t.eq((Net.multiplayer.multiplayer_peer as FakePeer).made, "client:9009", "as a guest")
	var again := fake.calls.size()
	fake.join_requested.emit(2004, 1234)
	t.eq(fake.calls.size(), again, "the same invite twice joins nothing twice")
	_done(fake)

func test_a_build_without_the_multiplayer_extension_says_so_and_does_not_fail() -> void:
	var fake := _steam(false)
	t.check(Net.steam_ready and not Net.steam_available(), "Steam runs, but its lobbies are off")
	t.check(Net.steam_problem.begins_with("Steam is running"), "with the reason: %s" % Net.steam_problem)
	var told := []
	var on_fail := func(why): told.append(why)
	Net.connection_failed.connect(on_fail)
	Net.host_steam(true)
	Net.join_steam(2005)
	Net.list_steam_lobbies()
	Net.connection_failed.disconnect(on_fail)
	t.eq(told.size(), 2, "hosting and joining are each answered")
	t.check(fake.calls.filter(func(c): return c[0] == "createLobby" or c[0] == "joinLobby").is_empty(), "no lobby is made or joined")
	_done(fake)

func test_a_peer_that_cannot_be_made_leaves_the_lobby_again() -> void:
	var fake := _steam()
	Net.steam_peer_factory = func(): return null
	var told := []
	var on_fail := func(why): told.append(why)
	Net.connection_failed.connect(on_fail)
	Net.host_steam(true)
	Net.connection_failed.disconnect(on_fail)
	t.eq(told.size(), 1, "told")
	t.check(_called(fake, ["leaveLobby", 1001]), "the lobby just made is closed, not left open with nobody serving it")
	t.eq(Net.lobby_id, 0, "no room")
	t.eq(Net.transport, "", "no transport")
	_done(fake)

func test_a_friends_invite_that_started_the_game_is_read_from_its_command_line() -> void:
	t.eq(Net.lobby_from_args(PackedStringArray(["+connect_lobby", "109775241234567890"])), 109775241234567890, "the lobby id after +connect_lobby")
	t.eq(Net.lobby_from_args(PackedStringArray(["--windowed", "+connect_lobby", "77", "--x"])), 77, "among other arguments")
	t.eq(Net.lobby_from_args(PackedStringArray(["--windowed"])), 0, "none")
	t.eq(Net.lobby_from_args(PackedStringArray(["+connect_lobby"])), 0, "no id")
	t.eq(Net.lobby_from_args(PackedStringArray(["+connect_lobby", "abc"])), 0, "not an id")
	Net.launch_lobby = 555
	t.eq(Net.take_launch_lobby(), 555, "taken once")
	t.eq(Net.take_launch_lobby(), 0, "and not again")

func test_a_guest_of_another_build_is_turned_away_and_one_of_this_build_is_not() -> void:
	var joined := []
	var on_join := func(id, _info): joined.append(id)
	Net.peer_joined.connect(on_join)
	Net.transport = "test"   # (the offline peer: this game is id 1, the host)
	Net._receive("hello", {"name": "Old", "ver": "0.0.1.1.full", "loadout": {"main": "axe"}}, 11)
	Net._receive("hello", {"name": "Older", "loadout": {"main": "axe"}}, 12)
	Net._receive("hello", {"name": "Demo", "ver": Net.build_tag().replace("full", "demo"), "loadout": {"main": "axe"}}, 13)
	t.eq(joined, [], "another version, no version, or the other edition: none comes in")
	Net._receive("hello", {"name": "Same", "ver": Net.build_tag(), "loadout": {"main": "axe"}}, 14)
	t.eq(joined, [14], "the same build does")
	Net.peer_joined.disconnect(on_join)
	Net.peers.erase(14)
	Net.transport = ""

func test_a_guest_turned_away_for_his_version_is_told_which() -> void:
	var gone := [0]
	var on_gone := func(): gone[0] += 1
	Net.disconnected.connect(on_gone)
	Net.leave_reason = ""
	Net._receive("kicked", {"why": "version", "ver": "9.9.9.1.full"}, 1)   # (a guest's view: no transport)
	Net.disconnected.disconnect(on_gone)
	t.eq(gone[0], 1, "he is out of the room")
	t.check(Net.leave_reason.contains("another version") and Net.leave_reason.contains("9.9.9.1.full"), "told why: %s" % Net.leave_reason)
	Net.leave_reason = ""
	Net._receive("kicked", {}, 1)
	t.eq(Net.leave_reason, "The host removed you from the room", "a plain removal reads as it did")
	Net.leave_reason = ""

func test_the_steam_report_says_what_is_there_and_what_is_not() -> void:
	var fake := _steam()
	var text := "\n".join(Net.steam_report())
	t.check(text.contains("signed in as Tester") and text.contains("Steam multiplayer: READY"), "ready: %s" % text.substr(0, 200))
	t.check(not text.contains("MISSING"), "every call it needs is there")
	t.check(text.contains("Multiplayer extension (SteamMultiplayerPeer): found") and text.contains("peer call create_host: yes") and text.contains("peer call create_client: yes"), "the peer's two calls are there: %s" % text.substr(0, 400))
	_done(fake)
	var bare := "\n".join(Net.steam_report())
	t.check(bare.contains("NOT FOUND") and bare.contains("not available"), "without Steam: says so (%s)" % bare.replace("\n", " | ").substr(0, 160))

func test_the_steam_report_names_a_peer_that_lacks_a_call_the_game_makes() -> void:
	var fake := _steam()
	Net.steam_peer_factory = func(): return PartialPeer.new()
	var text := "\n".join(Net.steam_report())
	t.check(text.contains("peer call create_host: yes") and text.contains("peer call create_client: MISSING"), "says which one: %s" % text.substr(0, 400))
	t.check(text.contains("peer call get_steam64_from_peer_id: no (optional"), "the kick's call is optional and says so")
	_done(fake)

func test_the_calls_of_the_multiplayer_extension_are_listed_by_name_and_arguments() -> void:
	var text := Net.api_text([{"name": "create_host", "args": [{"name": "n_local_virtual_port"}, {"name": "options"}]}, {"name": "_poll", "args": []},
		{"name": "get_peer_id_from_steam64", "args": [{"name": "steam_id"}]}, {"name": "", "args": []}, {"name": "close"}])
	t.eq(text, "create_host(n_local_virtual_port, options); get_peer_id_from_steam64(steam_id); close()", "each call with its arguments, no private ones")

func test_the_call_that_names_a_peers_steam_id_is_found_by_its_name() -> void:
	for pair in [[PeerOld, "get_steam64_from_peer_id"], [PeerNew, "get_steam_id_from_peer_id"], [PeerOdd, "get_steam_identity_from_peer"]]:
		var o = pair[0].new()
		t.eq(Net.steam_id_call(o), pair[1], "%s" % pair[1])
		o.free()
	for cls in [PeerBackwards, PeerTwoArgs]:
		var o2 = cls.new()
		t.eq(Net.steam_id_call(o2), "", "the opposite call, or one with two arguments, is not it")
		o2.free()

func test_a_guest_turned_away_is_remembered_by_his_steam_id_whatever_the_call_is_named() -> void:
	var fake := _steam()
	var peer := PeerNamedNew.new()
	Net.multiplayer.multiplayer_peer = peer
	Net.transport = "steam"
	t.eq(Net._peer_key(5), "steam:76561190000000005", "the key is his Steam id")
	Net.transport = ""
	_done(fake)

func test_the_live_room_test_opens_a_room_and_a_guest_joins_it_and_a_packet_goes_through() -> void:
	var fake := _steam()
	Net.steam_peer_factory = func():
		var p := Loop.FakePeer.new()
		p.port = 18011
		return p
	var lines: Array = await Net.steam_selftest(3000)
	var text := "\n".join(lines)
	t.check(text.contains("create_host(0): OK (0)") and text.contains("create_client(7001, 0): OK (0)"), "both calls answered OK: %s" % text)
	t.check(text.contains("joined after") and text.contains("a packet sent by the guest arrived: [7, 7, 7]"), "the guest joined and its packet arrived: %s" % text)
	t.check(not text.contains("FAILED"), "nothing failed")
	_done(fake)

func test_the_live_room_test_says_so_when_nobody_can_join() -> void:
	var fake := _steam()
	var text := "\n".join(await Net.steam_selftest(300))
	t.check(text.contains("nobody joined") and not text.contains("FAILED"), "no fault, and it says a second PC is the test: %s" % text)
	_done(fake)

func test_the_live_room_test_fails_a_room_that_does_not_open_or_a_call_that_answers_no_error() -> void:
	var fake := _steam()
	Net.steam_peer_factory = func(): return PeerRefuses.new()
	var text := "\n".join(await Net.steam_selftest(100))
	t.check(text.contains("FAILED: the room did not open"), "a room that does not open is a FAILED: %s" % text)
	Net.steam_peer_factory = func(): return PeerReturnsNothing.new()
	text = "\n".join(await Net.steam_selftest(100))
	t.check(text.contains("not an Error") and text.contains("FAILED"), "a call that answers nothing where the game reads an Error is a FAILED: %s" % text)
	_done(fake)

# ---------- A room's number (user, #432: "remove the IP example in the multiplayer: a player who opens a private or a public room gets a number that the other types, and a password if there is one") ----------

func test_a_rooms_number_is_what_tells_its_lobby_from_the_others() -> void:
	var lobby: int = Net.LOBBY_BASE | 536472811
	t.eq(Net.room_number_of(lobby), 536472811, "a Steam lobby's number is its low 32 bits")
	t.eq(Net.lobby_of_number(536472811), lobby, "and the lobby is read back from it")
	for n in [100000, 99999999, 2791043817, 4294967295]:
		t.eq(Net.room_number_of(Net.lobby_of_number(n)), n, "%d: the number of the lobby of a number is the number" % n)
	var stand_in := 1500000000123
	t.eq(Net.room_number_of(stand_in), stand_in, "an id of any other make is its own number")
	t.eq(Net.lobby_of_number(stand_in), stand_in, "and a number past 32 bits is an id")
	t.eq(Net.number_text(536472811), "536 472 811", "read out in threes")
	t.eq(Net.number_text(2791043817), "2 791 043 817", "ten digits too")
	t.eq(Net.number_text(12345), "12 345", "and short ones")
	for n in [536472811, 2791043817, 12345, stand_in]:
		t.eq(Net.parse_room_number(Net.number_text(n)), n, "%d: what is read out is read back" % n)
	t.eq(Net.parse_room_number("536472811"), 536472811, "typed with no spaces")
	t.eq(Net.parse_room_number("  536-472-811 "), 536472811, "or with dashes")
	t.eq(Net.parse_room_number("536 472 811"), 536472811, "or the spaces pasted from a page")
	for notnum in ["192.168.1.20", "10.0.0.5:7777", "play.example.com", "abc", "", "   ", "12", "1234", "536 472 811 x", "12345678901234567890"]:
		t.eq(Net.parse_room_number(notnum), 0, "'%s' is not a room's number" % notnum)

func test_the_multiplayer_screen_shows_no_address_to_copy_with_steam_or_without() -> void:
	var ipv4 := RegEx.create_from_string("\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}")
	for with_steam in [true, false]:
		var fake: FakeSteam = null
		if with_steam:
			fake = _steam()
		else:
			Net.leave()
		var menu := _menu_over_steam()
		await get_tree().process_frame
		await get_tree().process_frame
		menu.show_screen("mp")
		await get_tree().process_frame
		var shown := []
		for e in menu.find_children("*", "LineEdit", true, false):
			shown.append(String((e as LineEdit).placeholder_text))
			shown.append(String((e as LineEdit).text))
		for l in menu.find_children("*", "Label", true, false):
			shown.append(String((l as Label).text))
		for b in menu.find_children("*", "Button", true, false):
			shown.append(String((b as Button).text))
		var bad := shown.filter(func(s): return ipv4.search(String(s)) != null)
		t.check(bad.is_empty(), "%s: no address is shown as an example (%s)" % ["with Steam" if with_steam else "without it", str(bad)])
		var edit: LineEdit = menu.find_child("RoomNumber", true, false)
		t.check(edit != null, "the box to join by is there")
		if edit != null:
			t.eq(String(edit.placeholder_text), "Room number" if with_steam else "Host address", "and asks for what it is for")
		t.check(menu.find_child("JoinPassword", true, false) is LineEdit, "with the password beside it")
		t.check(menu.find_child("JoinHow", true, false) != null, "and a line that says where the number is")
		menu.queue_free()
		if fake != null:
			_done(fake)
		await get_tree().process_frame

## What is typed: a number goes to Steam, an address to the host's port, nothing at all is told.
func test_what_is_typed_to_join_by_is_a_number_or_an_address() -> void:
	var fake := _steam()
	var menu := _menu_over_steam()
	await get_tree().process_frame
	menu.show_screen("mp")
	await get_tree().process_frame
	fake.calls.clear()
	menu._join_typed("536 472 811")
	t.check(_called(fake, ["joinLobby", Net.LOBBY_BASE | 536472811]), "a number joins the lobby of that number (%s)" % str(fake.calls.slice(-2)))
	t.check(Net.join_password == "", "with no password if none was typed")
	menu.queue_free()
	_done(fake)
