extends Node
## Exercise real menu routes at maximum UI scale. Network discovery uses the
## same offline Steam peer as test_net_steam. No invitation or join is sent.

const Menu = preload("res://scripts/ui/menu.gd")
const SteamFixture = preload("res://tests/test_net_steam.gd")
var t

func _settle() -> void:
	for frame in 10:
		await get_tree().process_frame

func _compact_menu() -> Menu:
	var vp := SubViewport.new()
	vp.size = Vector2i(1000, 562)
	vp.disable_3d = true
	add_child(vp)
	var menu := Menu.new()
	menu.backdrop_off = true
	vp.add_child(menu)
	return menu

func _fits(menu: Menu, items: Array, tag: String) -> void:
	var area := menu.get_viewport_rect().grow(1)
	for id in items:
		var node := menu.panel if id == "Panel" else menu.panel.find_child(id, true, false) as Control
		t.check(node != null and node.is_visible_in_tree(), "%s visible %s" % [tag, id])
		if node != null:
			t.check(area.encloses(node.get_global_rect()), "%s %s fits %s" % [tag, id, node.get_global_rect()])

func test_kind_preserves_input_and_room_refresh_follows_the_same_lobby() -> void:
	var steam := SteamFixture.new()
	var fake := steam._steam()
	var prev := StationKit.keys_on
	StationKit.keys_on = true
	var menu := _compact_menu()
	await _settle()
	menu.show_screen("mp")
	await _settle()
	_fits(menu, ["Panel", "MpScroll"], "Steam")
	var address: LineEdit = menu.panel.find_child("RoomNumber", true, false)
	address.text = "123 456 789"
	var arena: Button = menu.panel.find_child("RoomKind_arena", true, false)
	var coop: Button = menu.panel.find_child("RoomKind_campaign", true, false)
	for item in [arena, coop]:
		t.check(item != null and item.accessibility_description != "" and item.tooltip_text != "", "kind has an accessible explanation")
		t.check(item.size.y >= 140 and item.size.x >= 200, "artwork has room")
	coop.pressed.emit()
	t.check(coop.button_pressed and not arena.button_pressed and menu._mp_kind() == Net.KIND_CAMPAIGN, "only co-op selected")
	t.eq(address.text, "123 456 789", "room switch preserves typed input")
	for pw in ["JoinPassword", "RoomPassword"]:
		t.check(menu.panel.find_child(pw, true, false).secret, "masked " + pw)
	var rows := [
		{"id": 101, "name": "Aulus", "players": 6, "mode": "Duel", "kind": "arena", "pw": false, "cap": 8},
		{"id": 102, "name": "A long name for a password protected room", "players": 1, "mode": "Lobby", "kind": "campaign", "pw": true, "cap": 4}]
	menu._on_lobbies(rows)
	await _settle()
	var selected: Button = menu.room_list.find_children("*", "Button", true, false)[1]
	selected.grab_focus()
	await _settle()
	rows[0].players = 1
	rows[1].players = 3
	menu._on_lobbies(rows)
	await _settle()
	t.eq(StationKit.focus_key(menu.room_list), "room:102", "a refresh that changed order keeps keyboard focus on the intended room")
	var focused := menu.get_viewport().gui_get_focus_owner()
	t.check(focused != null and menu.get_viewport_rect().grow(1).encloses(focused.get_global_rect()), "join button scrolls into view")
	StationKit.keys_on = prev
	menu.get_parent().queue_free()
	await _settle()
	steam._done(fake)
	steam.free()

func test_compact_host_keeps_steam_and_coop_controls_in_view() -> void:
	var was := Loc.code()
	var menu := _compact_menu()
	await _settle()
	Net.transport = "steam"
	Net.lobby_id = Net.LOBBY_BASE | 536472811
	Net.room_password = "W".repeat(32)
	Net.room_kind = Net.KIND_CAMPAIGN
	Net.peers[9] = {"name": "Cassia", "loadout": {"main": "gladius"}, "ready": true}
	Net.peers[10] = {"name": "W".repeat(24), "loadout": {"main": "axe"}}
	for lang in ["en", "de", "ru", "ja"]:
		Loc.apply(lang)
		menu.show_screen("room")
		await _settle()
		_fits(menu, ["Panel", "LobbyNumber", "LobbyPassword", "LobbyNumberCopy", "LobbyVisibility", "LobbyPlaces", "LobbySaves", "LobbyChatIn", "LobbyDeath", "LobbyCampaign", "LobbyLeave"], lang)
		var places: ScrollContainer = menu.panel.find_child("LobbyPlaces", true, false)
		t.check(places.follow_focus and places.get_h_scroll_bar().max_value <= places.size.x + 1, lang + " places need no horizontal movement")
		var invite: Button = menu.panel.find_child("LobbyInvite0", true, false)
		t.check(invite != null and invite.accessibility_name == Loc.t("Invite"), lang + " Steam invite has an accessible name")
		invite.grab_focus()
		await _settle()
		t.check(places.get_global_rect().grow(1).has_point(invite.get_global_rect().get_center()), lang + " keyboard reaches the last place")
	menu.get_parent().queue_free()
	await _settle()
	Net.peers.clear()
	Net.transport = ""
	Net.lobby_id = 0
	Net.room_password = ""
	Net.room_plan.clear()
	Loc.apply(was)
