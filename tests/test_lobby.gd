extends Node
## The room's waiting room: who is in the room as each side tells it (Net.room_list, the roster a host sends and a guest reads),
## the screen that draws it (LobbyScreen: a card for each of the eight places, Mute, Remove, the way in for the host, the pause
## menu's door to it), and the way a room opens on it before anyone is in the yard.

var t

func _menu(parent: Node = null) -> Node:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	(parent if parent != null else self).add_child(menu)
	return menu

func _steps(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## A menu with a yard in name only (what the screens ask is whether he is in it), hosting a room of this kind (the offline peer:
## this game is the host).
func _room_menu(kind: String, parent: Node = null) -> Array:
	var menu := _menu(parent)
	var fake := Match.new()
	fake.mode = "yard"
	(parent if parent != null else self).add_child(fake)
	menu.match_ = fake
	Net.transport = "test"
	Net.room_kind = kind
	Net.my_name = "Aulus"
	if kind == Net.KIND_ARENA:
		menu._box_on()
	else:
		menu._coop_on(4242)
	return [menu, fake]

func _leave_room_menu(pair: Array) -> void:
	pair[0]._box_off()
	pair[0].match_ = null
	pair[1].queue_free()
	pair[0].queue_free()
	Net.peers.clear()
	Net.guest_pings.clear()
	VoiceChat.muted.clear()
	Net.transport = ""
	Net.room_kind = Net.KIND_CAMPAIGN

func _named(menu: Node, what: String) -> Node:
	return menu.find_child(what, true, false)

func _buttons(menu: Node, prefix := "") -> Array:
	return menu.find_children("*", "Button", true, false).filter(func(b): return String(b.text).begins_with(prefix))

func _slots(menu: Node) -> Array:
	return menu.find_children("Slot*", "PanelContainer", true, false)

# ---------- Who is in the room ----------

func test_the_list_has_the_host_first_and_every_guest_as_he_came() -> void:
	Net.transport = "test"
	Net.my_name = "Aulus"
	Net.peers[12] = {"name": "Cassia"}
	Net.peers[9] = {"name": "Brutus"}
	Net.guest_pings[9] = 40.0
	var list := Net.room_list()
	t.eq(list.map(func(r): return r.name), ["Aulus", "Brutus", "Cassia"], "the host, then the guests by the order of their ids")
	t.eq(list.map(func(r): return r.host), [true, false, false], "only the first is the host")
	t.eq(list.map(func(r): return r.you), [true, false, false], "and the host is this game")
	t.eq(list.map(func(r): return r.ping), [0.0, 40.0, -1.0], "each guest's round trip, unknown until it is measured")
	Net.peers.clear()
	Net.guest_pings.clear()
	Net.transport = ""
	t.eq(Net.room_list(), [], "no room, no list")

func test_a_roster_from_the_wire_is_made_safe() -> void:
	var wire := {"p": [[1, "Aulus", 0], [7, "[b]Bold[/b]", 31.4], [8, "x".repeat(100), 99999], "junk", [3], [4, 5, "ping"], [5, "Eve", NAN], [6, "Ova", -50]]}
	var out := Net.clean_roster(wire)
	t.eq(out.size(), 6, "what is not an entry is dropped: %s" % str(out.map(func(r): return r.name)))
	t.eq(out[1].name, "(b)Bold(/b)", "no markup in a name")
	t.eq(String(out[2].name).length(), 24, "a name of 24 letters at most")
	t.eq(out[2].ping, 9999.0, "a round trip is kept to a sane number")
	t.eq(out[3].name, "5", "a number is a name that is written out")
	t.eq(out[3].ping, -1.0, "and a ping that is not a number is not known")
	t.eq(out[4].ping, -1.0, "NaN is not known either")
	t.eq(out[5].ping, -1.0, "and a ping below nothing is not known")
	var many := []
	for i in 20:
		many.append([i, "P%d" % i, 10])
	t.eq(Net.clean_roster({"p": many}).size(), Net.MAX_PLAYERS, "eight places and no more")
	for bad in [null, 5, "x", [], {"q": 1}, {"p": "no"}]:
		t.eq(Net.clean_roster(bad), [], "anything else is no roster: %s" % str(bad))

func test_the_addresses_to_join_by_are_the_networks_first() -> void:
	var got := Net.lan_from(["::1", "127.0.0.1", "169.254.7.7", "8.8.4.4", "10.1.2.3", "fe80::1", "172.17.0.2", "192.168.1.20", "192.168.1.20", "172.40.0.1", "0.0.0.0", "300.1.1.1", "a.b.c.d", "172.20.3.4"])
	t.eq(got, ["192.168.1.20", "10.1.2.3", "172.17.0.2", "172.20.3.4", "8.8.4.4", "172.40.0.1"], "the private ranges in order, then the rest; never the loopback or a link-local one")
	t.eq(Net.lan_from([]), [], "none found")

func test_latency_label_ranges_and_seat_colours() -> void:
	t.eq(LobbyScreen.bars_of(-1.0), 0, "not known yet")
	for pair in [[0.0, 4], [60.0, 4], [61.0, 3], [110.0, 3], [111.0, 2], [180.0, 2], [181.0, 1], [9999.0, 1]]:
		t.eq(LobbyScreen.bars_of(pair[0]), pair[1], "%d ms" % int(pair[0]))
	t.check(LobbyScreen.bars_colour(4) != LobbyScreen.bars_colour(2) and LobbyScreen.bars_colour(2) != LobbyScreen.bars_colour(1), "good, middling and poor look different")
	t.eq(LobbyScreen.ping_text(-1.0), "—", "unknown")
	t.eq(LobbyScreen.ping_text(34.4), "34 ms", "a round number of milliseconds")
	var seen := {}
	for i in Net.MAX_PLAYERS:
		seen[LobbyScreen.tint_of(i)] = true
	t.eq(seen.size(), Net.MAX_PLAYERS, "each place has a colour of its own")

# ---------- The screen ----------

func test_the_lobby_keeps_eight_places_and_says_who_holds_them() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.peers[9] = {"name": "Brutus", "loadout": {"main": "gladius"}}
	Net.guest_pings[9] = 34.0
	menu.show_screen("room")
	await _steps(3)
	var lobby: Node = _named(menu, "Lobby")
	t.check(lobby != null, "the screen is the lobby")
	t.eq(lobby._grid.get_child_count(), Net.MAX_PLAYERS, "eight places, held or waiting")
	t.eq(_slots(menu).size(), 2, "two of them held: the host and a friend")
	t.eq(lobby._count.text, "2 / 8", "the count says so")
	t.check(_named(menu, "Mute1") != null and _named(menu, "Remove1") != null, "the friend can be muted and, by the host, removed")
	t.check(_named(menu, "Mute0") == null and _named(menu, "Remove0") == null, "the host's own card has neither")
	# A friend comes in: his card is there within a moment, without the screen being drawn again.
	var grid_was: Node = lobby._grid
	Net.peers[10] = {"name": "Cassia", "loadout": {"main": "gladius"}}
	await _steps(40)
	t.eq(_slots(menu).size(), 3, "a friend who came is on a card")
	t.eq(lobby._count.text, "3 / 8", "and in the count")
	t.check(lobby._grid == grid_was, "the screen itself stayed")
	Net.peers.erase(9)
	await _steps(40)
	t.eq(_slots(menu).map(func(c): return String(c.name)), ["Slot0", "Slot1"], "one who went is gone from the cards")
	_leave_room_menu(pair)

func test_removing_a_friend_asks_twice() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.peers[9] = {"name": "Brutus", "loadout": {"main": "gladius"}}
	menu.show_screen("room")
	await _steps(3)
	var rm: Button = _named(menu, "Remove1")
	var first := rm.text
	rm.pressed.emit()
	t.check(rm.text != first and rm.has_meta("armed"), "the first press only asks: '%s'" % rm.text)
	t.check(Net.peers.has(9), "and he is still there")
	_leave_room_menu(pair)

func test_mute_is_for_the_listener_alone_and_toggles() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.peers[9] = {"name": "Brutus", "loadout": {"main": "gladius"}}
	menu.show_screen("room")
	await _steps(3)
	var mb: Button = _named(menu, "Mute1")
	var first := mb.text
	mb.pressed.emit()
	t.check(VoiceChat.muted.has(9), "his voice is not played here")
	t.check(mb.text != first, "and the button says how to undo it: '%s'" % mb.text)
	mb.pressed.emit()
	t.check(not VoiceChat.muted.has(9), "pressed again he is heard")
	t.eq(mb.text, first, "and the button is as it was")
	_leave_room_menu(pair)

func test_a_long_name_is_cut_on_its_card_and_kept_in_the_tooltip() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.peers[9] = {"name": "Decimus Maximus Meridius", "loadout": {"main": "gladius"}}
	menu.show_screen("room")
	await _steps(3)
	var names: Array = _named(menu, "Slot1").find_children("*", "Label", true, false).filter(func(l): return String(l.text) == "Decimus Maximus Meridius")
	t.eq(names.size(), 1, "his name is on his card")
	t.check(names[0].clip_text and names[0].text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, "cut with dots where the card ends")
	t.eq(names[0].tooltip_text, "Decimus Maximus Meridius", "and whole in its tooltip")
	_leave_room_menu(pair)

# ---------- What the host does next, by the kind of room ----------

func test_the_host_of_an_arena_room_has_the_yard_to_enter() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	menu.match_ = null   # (the waiting room: no yard yet)
	menu.show_screen("room")
	await _steps(3)
	t.check(_named(menu, "LobbyEnter") is Button, "the way into the yard")
	t.check(_named(menu, "LobbyCampaign") == null, "no campaign to start in the friends' room")
	t.check(_named(menu, "LobbyLeave") is Button and String(_named(menu, "LobbyLeave").text).contains("CLOSE"), "and the room to close")
	t.check(_named(menu, "LobbyInvite0") != null or Net.lan_addresses().is_empty(), "the first free place gives a friend the way in (the address, copied) when this computer has one")
	t.check(_named(menu, "LobbyWait") == null, "he waits for no one")
	pair[0].match_ = pair[1]
	_leave_room_menu(pair)

func test_the_host_of_a_campaign_room_has_the_campaign_to_start() -> void:
	Save.set_value("coop_stage", 1)
	var pair := _room_menu(Net.KIND_CAMPAIGN)
	var menu: Node = pair[0]
	menu.match_ = null
	menu.show_screen("room")
	await _steps(3)
	t.check(_named(menu, "LobbyCampaign") is Button, "the campaign to begin")
	t.check(_named(menu, "LobbyYard") == null and _named(menu, "LobbyEnter") == null, "and no other way in: it begins in the yard, as it does alone")
	t.check(String(_named(menu, "LobbyCampaign").text).to_lower().contains("campaign"), "named for the campaign")
	t.eq(menu.find_children("*", "OptionButton", true, false).size(), 2, "the host chooses death and campaign rules separately")
	var death := _named(menu, "LobbyDeath") as OptionButton
	var rules := _named(menu, "CampaignRules") as OptionButton
	t.check(death != null and death.item_count == 2, "before the first bout he says how death is dealt with")
	t.check(rules != null and rules.item_count == 2 and rules.selected == 0
		and rules.get_item_text(0) == Loc.t("Evolution") and rules.get_item_text(1) == Loc.t("Original rules"),
		"a new party defaults to Evolution and can choose the original rules")
	var cap: Button = _named(menu, "LobbyCampaign")
	t.check(not cap.disabled, "alone, the campaign can begin")
	# Pressed, it begins in the yard (the lobby), never in a bout.
	cap.pressed.emit()
	await _steps(4)
	t.check(menu.in_yard() and menu.match_ != pair[1], "pressed, the campaign begins in the yard")
	t.check(Save.evolution_active(true), "the yard uses the campaign rules chosen by the host")
	menu._end_match()
	menu.match_ = null
	# The room takes four: its places are four, and a fifth is turned away.
	t.eq(Net.room_cap(), 4, "a campaign room has four places")
	for i in 3:
		Net.peers[20 + i] = {"name": "Friend%d" % i, "loadout": {"main": "gladius"}}
	menu.show_screen("room")
	await _steps(40)
	t.eq(_slots(menu).size(), 4, "and all four are on cards")
	t.check(not Net.campaign_full(), "four in the room: the campaign takes them")
	Net._receive("hello", {"name": "Fifth", "ver": Net.build_tag(), "loadout": {}, "kit": {}, "body": {}}, 99)
	t.check(not Net.peers.has(99), "a fifth is not let in")
	for i in 3:
		Net.peers.erase(20 + i)
	menu.match_ = pair[1]
	_leave_room_menu(pair)

## The campaign picker exposes the party names and stage directly.
func test_the_host_of_a_campaign_room_has_a_card_for_each_campaign_he_keeps() -> void:
	Save.data["coop_run"] = 4242
	Save.set_value("coop_stage", 6)
	Save.coop_note_members(["Cassia"])
	Save.coop_open(5151)   # (another group's: 4242 is put away as it is)
	Save.set_value("coop_stage", 2)
	Save.coop_open(4242)
	var pair := _room_menu(Net.KIND_CAMPAIGN)
	var menu: Node = pair[0]
	menu.match_ = null
	menu.show_screen("room")
	await _steps(3)
	t.check(_named(menu, "LobbySaves") is ScrollContainer, "the host's campaigns are a row of their own")
	var open_card: Button = _named(menu, "LobbySave4242")
	var other: Button = _named(menu, "LobbySave5151")
	t.check(open_card != null and other != null and _named(menu, "LobbyNewSave") is Button, "a card for each, and a button for a new one")
	t.eq(open_card.find_children("*", "Label", true, false).size(), 2, "party and bout are both readable on the card")
	var mk: Label = _named(open_card, "SavedMembers")
	t.check(mk.text == "Cassia" and _named(open_card, "SavedBout").text == "Bout 6", "the open one: Cassia plays it, at bout 6")
	var mk2: Label = _named(other, "SavedBout")
	t.check(_named(other, "SavedMembers") == null and mk2.text == "Bout 2", "the other: nobody has played it yet, at bout 2")
	t.check(open_card.get_theme_stylebox("normal") != other.get_theme_stylebox("normal"), "and the open one is ringed apart")
	# The friends in the room are the open campaign's.
	Net.peers[20] = {"name": "Friend", "loadout": {"main": "gladius"}}
	await _steps(60)
	mk = _named(_named(menu, "LobbySave4242"), "SavedMembers")
	t.check(mk.text.contains("Friend") and mk.text.contains("Cassia"), "the friends in the room are shown on the open campaign's card")
	Net.peers.erase(20)
	# A card opens its campaign for the room.
	other = _named(menu, "LobbySave5151")
	other.pressed.emit()
	await _steps(3)
	t.check(Net.coop_run == 5151 and menu.screen == "room" and Save.box_run == 5151, "a card opens that campaign: its run, its gladiator, the lobby again")
	t.eq(int(Save.get_value("coop_stage", 1)), 2, "at its bout")
	t.check(String(_named(menu, "LobbyCampaign").text).to_lower().contains("continue"), "to continue")
	t.check(_named(menu, "LobbyDeath") == null, "and how death is dealt with is not asked again, past the first bout")
	t.check(_named(menu, "CampaignRules") == null, "an existing campaign keeps its rules")
	# The plus is a campaign for a new group: a run of its own, begun as a campaign begins.
	_named(menu, "LobbyNewSave").pressed.emit()
	await _steps(3)
	var made: int = Net.coop_run
	t.check(made != 5151 and made != 4242 and made > 0 and _named(menu, "LobbySave%d" % made) != null, "the plus opens a campaign of a new group, with a card of its own")
	t.eq(menu.find_children("LobbySave*", "Button", true, false).size(), 3, "three campaigns are kept")
	t.check(String(_named(menu, "LobbyCampaign").text).to_lower().contains("begin") and _named(menu, "LobbyDeath") != null, "it begins, and how death is dealt with is asked")
	menu.match_ = pair[1]
	_leave_room_menu(pair)

func test_the_saves_row_is_the_campaign_hosts_alone() -> void:
	Save.data["coop_run"] = 4242
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	menu.match_ = null
	menu.show_screen("room")
	await _steps(3)
	t.check(_named(menu, "LobbySaves") == null and _named(menu, "LobbyNewSave") == null, "the friends' Arena room has no campaigns to choose from")
	pair[0].match_ = pair[1]
	_leave_room_menu(pair)
	pair = _room_menu(Net.KIND_CAMPAIGN)
	menu = pair[0]
	menu._toggle_pause()
	await _steps(2)
	var door := _buttons(menu, "The room")
	t.eq(door.size(), 1, "the pause menu has a door to the room")
	if door.size() == 1:
		door[0].pressed.emit()
		await _steps(3)
		t.check(menu.over_match and menu.screen == "room", "the room's screen, over the game")
		t.check(_named(menu, "LobbySaves") == null, "over the yard the campaign cannot be changed")
	menu._close_overlay()
	_leave_room_menu(pair)

func test_over_the_yard_the_room_leads_back_or_to_the_gate() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.peers[9] = {"name": "Brutus", "loadout": {"main": "gladius"}}
	menu._toggle_pause()
	await _steps(2)
	var door := _buttons(menu, "The room")
	t.eq(door.size(), 1, "the pause menu has a door to the room")
	t.check(String(door[0].text).contains("2 of 8"), "and says how many are in it: %s" % door[0].text)
	door[0].pressed.emit()
	await _steps(3)
	t.check(menu.over_match and menu.screen == "room", "the room's screen, over the game")
	t.check(_named(menu, "LobbyGate") is Button, "the host can go on to the gate from it")
	t.check(_named(menu, "LobbyEnter") == null, "he is in the yard: nothing to enter")
	t.check(_named(menu, "Mute1") != null and _named(menu, "Remove1") != null, "and the friends can be muted and removed")
	var way_out: Array = menu.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("leave"))
	t.eq(way_out.size(), 1, "and the way back at the top, as from every stall")
	way_out[0].pressed.emit()
	t.check(not menu.visible and not menu.over_match, "back in the yard")
	_leave_room_menu(pair)

# ---------- A room opens on its waiting room ----------

func test_a_room_opens_on_the_lobby_and_the_yard_waits_for_the_host() -> void:
	var menu := _menu()
	await _steps(2)   # (the menu's world root is added deferred)
	Net.transport = "test"
	Net.room_kind = Net.KIND_ARENA
	Net.my_name = "Aulus"
	Net.connected.emit()
	await _steps(3)
	t.eq(menu.screen, "room", "the room is open: the host is on its waiting room")
	t.check(not menu.in_yard(), "not in the yard yet")
	t.check(Save.boxed, "and the friends' room has its sandbox already")
	var enter: Button = _named(menu, "LobbyEnter")
	t.check(enter != null, "the way in is a button")
	if enter != null:
		enter.pressed.emit()
		await _steps(4)
		t.check(menu.in_yard(), "pressed, the yard is open")
		t.eq(menu.match_.role, "host", "and he is its host")
	menu._end_match()
	menu._box_off()
	menu.queue_free()
	Net.peers.clear()
	Net.transport = ""
	Net.room_kind = Net.KIND_CAMPAIGN

func test_leaving_the_lobby_goes_back_to_the_multiplayer_screen() -> void:
	var menu := _menu()
	await _steps(2)
	Net.transport = "test"
	Net.room_kind = Net.KIND_CAMPAIGN
	Net.connected.emit()
	await _steps(3)
	t.eq(menu.screen, "room", "on the waiting room")
	var out: Button = _named(menu, "LobbyLeave")
	t.check(out != null and String(out.text).contains("CLOSE"), "the host closes the room")
	menu._lobby_leave()
	t.eq(menu.screen, "mp", "and is at the Multiplayer screen")
	t.check(not Net.active(), "the room is closed")
	menu.queue_free()
	Net.transport = ""

# ---------- What the waiting room adds: who is ready, what each carries, the plan, the talk, the places kept ----------

func test_a_card_says_what_its_man_carries_and_who_is_ready() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.my_loadout = {"main": "gladius", "off": "roundShield", "armor": ["helmet", "chest"]}
	Net.peers[9] = {"name": "Brutus", "loadout": {"main": "axe"}, "seq": 1, "ready": true}
	Net.peers[10] = {"name": "Cassia", "loadout": {}, "seq": 2, "ready": false}
	menu.show_screen("room")
	await _steps(3)
	var kit0: Label = _named(menu, "Kit0")
	t.check(kit0 != null and String(kit0.text).contains(String(Data.preset("gladius").get("name", "gladius"))), "the host's card says his sword: %s" % (kit0.text if kit0 != null else "-"))
	t.check(String(kit0.text).contains("2"), "and his two pieces of armour")
	var kit1: Label = _named(menu, "Kit1")
	t.check(kit1 != null and String(kit1.text).contains(String(Data.preset("axe").get("name", "axe"))), "a friend's card says his axe")
	t.eq(String(_named(menu, "Kit2").text), "", "a man with nothing says nothing")
	var texts := _slots(menu).map(func(c): return c.find_children("*", "Label", true, false).map(func(l): return String(l.text)))
	t.check(texts[1].any(func(s): return s.contains(Loc.t("READY"))), "Brutus is marked ready")
	t.check(not texts[2].any(func(s): return s.contains(Loc.t("READY"))), "and Cassia is not")
	t.check(not texts[0].any(func(s): return s.contains(Loc.t("READY"))), "nor the host, who is not waited for")
	var count: Label = _named(menu, "LobbyReadyCount")
	t.eq(String(count.text) if count != null else "-", Loc.t("%d of %d ready") % [2, 3], "the head counts them (the host is never waited for): two of the three")
	Net.my_loadout = {}
	_leave_room_menu(pair)

func test_a_card_that_is_ready_or_armed_differently_is_drawn_again() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.peers[9] = {"name": "Brutus", "loadout": {}, "seq": 1, "ready": false}
	menu.show_screen("room")
	await _steps(3)
	var lobby: Node = _named(menu, "Lobby")
	t.eq(String(_named(menu, "Kit1").text), "", "nothing carried yet")
	Net.peers[9].loadout = {"main": "axe"}
	Net.peers[9].ready = true
	await _steps(40)
	t.check(String(_named(menu, "Kit1").text) != "", "the card follows what he now carries")
	t.check(_slots(menu)[1].find_children("*", "Label", true, false).any(func(l): return String(l.text).contains(Loc.t("READY"))), "and that he is ready")
	t.check(_named(menu, "Lobby") == lobby, "without the screen being drawn again")
	_leave_room_menu(pair)

func test_the_host_of_a_campaign_room_tells_the_plan_and_the_screen_says_it() -> void:
	Save.set_value("coop_stage", 3)
	var pair := _room_menu(Net.KIND_CAMPAIGN)
	var menu: Node = pair[0]
	menu.match_ = null
	menu.show_screen("room")
	await _steps(40)
	t.eq(int(Net.room_plan.get("st", 0)), 3, "the host's room has the bout he is at")
	var plan: Label = _named(menu, "LobbyPlan")
	t.check(plan != null and plan.visible and String(plan.text).contains("3"), "the screen says it: %s" % (plan.text if plan != null else "-"))
	pair[0].match_ = pair[1]
	_leave_room_menu(pair)
	pair = _room_menu(Net.KIND_ARENA)
	menu = pair[0]
	menu.match_ = null
	menu.show_screen("room")
	await _steps(40)
	t.check(not (_named(menu, "LobbyPlan") as Label).visible, "the friends' Arena room has no plan to say")
	pair[0].match_ = pair[1]
	_leave_room_menu(pair)

func test_what_is_said_in_the_room_is_on_the_screen_and_the_phrases_say_it() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.chat_log.clear()
	menu.show_screen("room")
	await _steps(3)
	var box: LineEdit = _named(menu, "LobbyChatIn")
	t.check(box != null, "a line to type in")
	box.text = "  Hail   [b]all[/b] "
	box.text_submitted.emit(box.text)
	await _steps(2)
	t.eq(Net.chat_log.size(), 1, "what the host typed is said")
	t.eq(String(Net.chat_log[0].t), "Hail b all /b", "made plain")
	t.eq(box.text, "", "and the line is empty again")
	box.text_submitted.emit("   ")
	t.eq(Net.chat_log.size(), 1, "an empty line is not said")
	var phrases := menu.find_children("LobbyPhrase*", "Button", true, false)
	t.eq(phrases.size(), LobbyChat.PHRASES.size(), "a button for each quick phrase")
	phrases[2].pressed.emit()
	await _steps(2)
	t.eq(int(Net.chat_log[1].q), 2, "a phrase goes as its number")
	var shown: Array = menu.find_children("*", "Label", true, false).map(func(l): return String(l.text)).filter(func(s): return s.contains("Hail b all /b") or s.contains(Loc.t(LobbyChat.PHRASES[2])))
	t.check(shown.size() >= 2, "both are in the room's talk: %s" % str(shown))
	# A friend's word, said when the screen is up, comes in by itself; and a muted friend's is not shown.
	Net.peers[9] = {"name": "Brutus", "loadout": {}, "seq": 1}
	var before := menu.find_children("*", "Label", true, false).size()
	Net._chat_last.clear()
	Net._receive("chat", {"t": "Morituri"}, 9)
	await _steps(2)
	t.check(menu.find_children("*", "Label", true, false).any(func(l): return String(l.text) == "Brutus: Morituri"), "his line is shown with his name")
	VoiceChat.muted[9] = true
	Net._chat_last.clear()
	Net._receive("chat", {"t": "Hidden"}, 9)
	await _steps(2)
	t.check(not menu.find_children("*", "Label", true, false).any(func(l): return String(l.text).contains("Hidden")), "but a muted friend's is not")
	t.check(before > 0, "(the screen had its labels)")
	Net.chat_log.clear()
	_leave_room_menu(pair)

func test_a_place_kept_for_a_friend_whose_line_dropped_is_a_card_the_host_can_give_up() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	Net.seats.keep("0123456789abcdef", "Brutus", 1, Time.get_ticks_msec())
	menu.show_screen("room")
	await _steps(3)
	var away: Label = _named(menu, "Away1")
	t.check(away != null, "a card for the place kept, with its clock")
	t.check(away != null and (String(away.text).begins_with("1:5") or String(away.text).begins_with("2:00")), "which counts down from two minutes: %s" % (away.text if away != null else "-"))
	t.check(_named(menu, "Mute1") == null and _named(menu, "Remove1") == null, "it has no mute or removal: nobody is there")
	t.eq(_slots(menu).size(), 2, "the host's card and the kept place")
	var free: Button = _named(menu, "FreeSeat1")
	t.check(free != null, "the host may give the place up")
	free.pressed.emit()
	await _steps(40)
	t.eq(Net.seats.count(Time.get_ticks_msec()), 0, "he did")
	t.eq(_slots(menu).size(), 1, "and the card is gone")
	_leave_room_menu(pair)

func test_the_clock_of_a_kept_place_is_minutes_and_seconds() -> void:
	t.eq(LobbyScreen.clock_text(120.0), "2:00", "two minutes")
	t.eq(LobbyScreen.clock_text(59.2), "1:00", "a part of a second counts as a whole one")
	t.eq(LobbyScreen.clock_text(9.0), "0:09", "seconds are two digits")
	t.eq(LobbyScreen.clock_text(-5.0), "0:00", "and nothing is below nothing")
	t.eq(LobbyScreen.kit_text(["Gladius", "Round shield", 3]), "%s · %s · %s" % [Loc.t("Gladius"), Loc.t("Round shield"), Loc.t("%d pieces of armour") % 3], "a kit in a line")
	t.eq(LobbyScreen.kit_text(["", "", 1]), Loc.t("1 piece of armour"), "one piece")
	t.eq(LobbyScreen.kit_text(["", "", 0]), "", "nothing")
	t.eq(LobbyScreen.kit_text(null), "", "no kit")

# ---------- The way back, and the Multiplayer screen ----------

func test_a_guest_whose_line_dropped_sees_the_way_back_and_may_give_it_up() -> void:
	var menu := _menu()
	await _steps(2)
	Net.rejoin = {"t": "test"}
	Net.my_token = "0123456789abcdef"
	Net._on_server_disconnected()
	await _steps(3)
	t.eq(menu.screen, "reconnect", "the screen says the connection is lost")
	var info: Label = _named(menu, "ReconnectInfo")
	t.check(info != null and (String(info.text).contains("2:00") or String(info.text).contains("1:5")), "and how long the way back is tried for: %s" % (info.text if info != null else "-"))
	var cancel: Button = _named(menu, "ReconnectCancel")
	t.check(cancel != null, "with a way to give it up")
	cancel.pressed.emit()
	await _steps(2)
	t.check(not Net.reconnecting, "he gave it up")
	t.eq(menu.screen, "mp", "and is at the Multiplayer screen")
	menu.queue_free()
	Net.leave_reason = ""
	Net.transport = ""

func test_a_way_back_that_ran_out_ends_at_the_multiplayer_screen_with_the_reason() -> void:
	var menu := _menu()
	await _steps(2)
	Net.rejoin = {"t": "test"}
	Net.my_token = "0123456789abcdef"
	Net._on_server_disconnected()
	await _steps(2)
	t.eq(menu.screen, "reconnect", "on the way back")
	Net._reconnect_step(Net.RECONNECT_S + 1.0)
	await _steps(2)
	t.eq(menu.screen, "mp", "the time is out: the Multiplayer screen")
	var said: Array = menu.find_children("*", "Label", true, false).filter(func(l): return String(l.text).contains(Loc.t("Could not get back into the room")))
	t.check(not said.is_empty(), "which says why")
	menu.queue_free()
	Net.leave_reason = ""
	Net.transport = ""

func test_a_room_asks_a_password_and_the_screen_keeps_what_is_typed() -> void:
	var menu := _menu()
	await _steps(2)
	menu.show_screen("mp")
	await _steps(2)
	var room_pw: LineEdit = _named(menu, "RoomPassword")
	var join_pw: LineEdit = _named(menu, "JoinPassword")
	t.check(room_pw != null and join_pw != null, "a box for the password of a room opened and one for a room joined")
	t.check(room_pw.max_length > 0 and room_pw.max_length <= 32, "kept to a length")
	room_pw.text = "sesame"
	room_pw.text_changed.emit("sesame")
	join_pw.text = "open"
	join_pw.text_changed.emit("open")
	menu.show_screen("mp")   # (drawn again: the Back from a message, a refresh)
	await _steps(2)
	t.eq(String((_named(menu, "RoomPassword") as LineEdit).text), "sesame", "the password of the room is where it was")
	t.eq(String((_named(menu, "JoinPassword") as LineEdit).text), "open", "and the other")
	menu.room_pw = ""
	menu.join_pw = ""
	menu.queue_free()

func test_the_room_list_is_narrowed_by_its_filters_and_says_which_has_a_password() -> void:
	var menu := _menu()
	await _steps(2)
	menu.room_list = VBoxContainer.new()
	menu.add_child(menu.room_list)
	var list := [
		{"id": 1, "name": "Aulus's arena", "players": 3, "mode": "Duel", "kind": Net.KIND_ARENA, "pw": false, "cap": 8},
		{"id": 2, "name": "Cassia's party", "players": 2, "mode": "Lobby", "kind": Net.KIND_CAMPAIGN, "pw": true, "cap": 4},
		{"id": 3, "name": "Full house", "players": 8, "mode": "Duel", "kind": Net.KIND_ARENA, "pw": false, "cap": 8}]
	menu.lobby_filter = {"kind": "any", "free": true, "open": false}
	menu._on_lobbies(list)
	await _steps(2)
	var lines := func() -> Array:
		return menu.room_list.get_children().filter(func(c): return not c.is_queued_for_deletion()).map(func(row):
			return String(row.text) if row is Label else String(row.find_children("*", "Label", true, false)[0].text))
	var got: Array = lines.call()
	t.eq(got.size(), 2, "the full room is not shown: %s" % str(got))
	t.check(String(got[0]).contains("Aulus's arena") and String(got[0]).contains("3/8"), "the fullest first, with its places")
	t.check(String(got[1]).contains("2/4") and String(got[1]).contains(Loc.t("Password")), "and the one with a password says so")
	menu.lobby_filter = {"kind": "arena", "free": false, "open": false}
	menu._on_lobbies(list)
	await _steps(2)
	t.eq(lines.call().size(), 2, "the Arena's rooms, the full one too")
	menu.lobby_filter = {"kind": "any", "free": true, "open": true}
	menu._on_lobbies(list)
	await _steps(2)
	t.eq(lines.call().size(), 1, "without a password: one")
	menu.lobby_filter = {"kind": "campaign", "free": true, "open": true}
	menu._on_lobbies(list)
	await _steps(2)
	t.check(lines.call().size() == 1 and String(lines.call()[0]).contains(Loc.t("No public rooms are open right now. Open one, and others can join it from this list.")), "no room fits: it says so")
	menu.lobby_filter = {"kind": "any", "free": true, "open": false}
	menu.queue_free()

func test_quick_play_joins_the_best_open_arena_room_or_says_there_is_none() -> void:
	var menu := _menu()
	await _steps(2)
	menu.show_screen("mp")
	await _steps(2)
	# No Steam in the tests: the list comes back empty at once, and Quick play says so.
	menu._quick_play()
	await _steps(3)
	t.check(not menu._quick_pending, "it asked and the answer came")
	t.eq(menu.screen, "mp", "the Multiplayer screen")
	var said: Array = menu.find_children("*", "Label", true, false).filter(func(l): return String(l.text).contains(Loc.t("No open Arena room right now: host one and invite your friends.")))
	t.check(not said.is_empty(), "with the reason, no room to join")
	# A list with only rooms that are not for it (a full one, a locked one, the campaign's): the same.
	menu._quick_pending = true
	menu._on_lobbies([{"id": 3, "name": "Full", "players": 8, "mode": "Duel", "kind": Net.KIND_ARENA, "pw": false, "cap": 8}, {"id": 4, "name": "Locked", "players": 2, "mode": "Duel", "kind": Net.KIND_ARENA, "pw": true, "cap": 8}])
	await _steps(2)
	t.check(not menu._quick_pending and menu.screen == "mp", "none of them is for it")
	# A room that is: it is joined, with the password typed (Steam is not here, so the join says so).
	menu.join_pw = ""
	menu._quick_pending = true
	menu._on_lobbies([{"id": 5, "name": "Open", "players": 4, "mode": "Duel", "kind": Net.KIND_ARENA, "pw": false, "cap": 8}])
	await _steps(2)
	t.check(not menu._quick_pending, "the best room was taken")
	menu.queue_free()
	Net.leave_reason = ""

func test_a_room_by_address_has_no_switch_for_who_can_find_it() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	menu.show_screen("room")
	await _steps(3)
	t.check(_named(menu, "LobbyVisibility") == null, "only a Steam room is public or not: a room by address is found by the address alone")
	_leave_room_menu(pair)

# ---------- The room is on the screen it is on (user: the friends' room of eight "stretches beyond the screen and its text breaks") ----------
# It was the head's "1 of 8 ready" given no width (a label that may wrap asks its row for none: ten lines, a letter each, 177 px high), the cards 239 high, the talk 145 and
# the buttons 62 under them: a plate 1038 high on a screen 900 high, the buttons 150 px below its edge.

## Writing that was given next to no width: what a label that may wrap is given by a row that has other things to size.
func _slivers(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).filter(func(l): return (l as Label).is_visible_in_tree() and String((l as Label).text).length() >= 3 and (l as Label).size.x < 24.0)

## How a room sits on its screen: the plate and every button inside the screen's edges, the head one row, the count of the ready one line, no writing squeezed to a sliver.
func _sits(menu: Node, tag: String, sideways := true) -> void:
	var vp: Vector2 = menu.get_viewport().get_visible_rect().size
	var lobby: Node = _named(menu, "Lobby")
	t.check(lobby != null, "%s: the lobby is there" % tag)
	if lobby == null:
		return
	var rect: Rect2 = menu.panel.get_global_rect()
	t.check(rect.position.y >= -0.5 and rect.end.y <= vp.y + 0.5, "%s: the plate is between the screen's top and bottom (%.0f to %.0f of %.0f)" % [tag, rect.position.y, rect.end.y, vp.y])
	if sideways:
		t.check(rect.position.x >= -0.5 and rect.end.x <= vp.x + 0.5, "%s: and between its sides (%.0f to %.0f of %.0f)" % [tag, rect.position.x, rect.end.x, vp.x])
	for nm in ["LobbyEnter", "LobbyCampaign", "LobbyLeave", "LobbyReady", "LobbyWait", "LobbyBack", "LobbyGate", "LobbyDeath", "LobbyVisibility", "LobbyChatIn", "LobbySaves"]:
		var c := _named(menu, nm)
		if c is Control and (c as Control).is_visible_in_tree():
			var r := (c as Control).get_global_rect()
			t.check(r.end.y <= vp.y + 0.5 and (not sideways or (r.end.x <= vp.x + 0.5 and r.position.x >= -0.5)), "%s: %s is on the screen (%s of %s)" % [tag, nm, str(r), str(vp)])
	var rl: Label = (lobby as LobbyScreen)._ready_lbl
	if rl.text != "":
		t.eq(rl.get_line_count(), 1, "%s: '%s' is one line" % [tag, rl.text])
	var squeezed := _slivers(lobby)
	t.check(squeezed.is_empty(), "%s: no writing squeezed to a sliver: %s" % [tag, str(squeezed.map(func(l): return "%s %.0f" % [l.text, l.size.x]))])
	var head: Control = lobby.get_child(0)
	t.check(head.size.y < 90.0, "%s: the head is one row (%.0f high)" % [tag, head.size.y])

## A friends' room of eight with the longest names there are, kits, some ready and a place kept for one whose line dropped (the tallest card there is).
func _fill_eight(away: bool) -> void:
	var kits := [{"main": "gladius", "off": "scutum"}, {"main": "spear"}, {"main": "axe"}, {"main": "mace", "off": "scutum"}, {"main": "zweihander"}, {"main": "axe", "off": "scutum"}]
	var count := 6 if away else 7
	for i in count:
		Net.peers[20 + i] = {"name": "W".repeat(24) if i % 2 == 0 else "Quintus Sertorius Maximus", "loadout": kits[i % kits.size()], "ready": i % 3 == 0}
		Net.guest_pings[20 + i] = 33.0 + 40.0 * i
	if away:
		Net.seats.keep("0123456789abcdef", "Brutus", 1, Time.get_ticks_msec())

func _clear_eight() -> void:
	Net.seats.drop("0123456789abcdef")

## The room of eight, at the sizes a window is: it ends above the screen's bottom with its buttons on it, and "1 of 8 ready" is a line.
func test_the_room_of_eight_is_on_the_screen_at_every_window_size() -> void:
	var win := get_tree().root
	var was := win.size
	for sz in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(1024, 768), Vector2i(800, 600), Vector2i(1600, 1200)]:
		win.size = sz
		await _steps(2)
		var pair := _room_menu(Net.KIND_ARENA)
		var menu: Node = pair[0]
		menu.match_ = null
		_fill_eight(false)
		menu.show_screen("room")
		await _steps(30)
		_sits(menu, "%dx%d" % [sz.x, sz.y])
		var lobby: LobbyScreen = _named(menu, "Lobby")
		t.eq(_slots(menu).size(), 8, "%dx%d: all eight places are held" % [sz.x, sz.y])
		t.eq(lobby._ready_lbl.text, "4 of 8 ready", "%dx%d: and the count says who is ready (the host and three friends)" % [sz.x, sz.y])
		var places: ScrollContainer = _named(menu, "LobbyPlaces")
		t.check(places != null and places.custom_minimum_size.y >= lobby._grid.get_combined_minimum_size().y - 0.5, "%dx%d: nothing of the eight needs scrolling to (the places %.0f of %.0f)" % [sz.x, sz.y, places.custom_minimum_size.y if places != null else -1.0, lobby._grid.get_combined_minimum_size().y])
		menu.match_ = pair[1]
		_leave_room_menu(pair)
	win.size = was
	await _steps(2)

## The same with a place kept for a friend (the tallest card), and the room over the yard (the pause menu's door to it).
func test_a_kept_place_does_not_stretch_the_room() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	menu.match_ = null
	_fill_eight(true)
	menu.show_screen("room")
	await _steps(30)
	_sits(menu, "a kept place")
	t.eq(_slots(menu).size(), 8, "six friends, the host and the kept place are on cards")
	var clock: Control = menu.find_children("Away*", "Label", true, false)[0] if not menu.find_children("Away*", "Label", true, false).is_empty() else null
	var away: Control = clock.get_parent().get_parent() if clock != null else null
	var card: Control = _named(menu, "Mute2").get_parent().get_parent().get_parent() if _named(menu, "Mute2") != null else null
	t.check(away != null and card != null and away.get_combined_minimum_size().y <= card.get_combined_minimum_size().y + 60.0, "the kept place's card is not far taller than a held one's (%.0f, %.0f)" % [away.get_combined_minimum_size().y if away != null else -1.0, card.get_combined_minimum_size().y if card != null else -1.0])
	var grid_h: float = (_named(menu, "Lobby") as LobbyScreen)._grid.get_combined_minimum_size().y
	t.check(grid_h < 470.0, "and two rows of cards are under 470 px (%.0f)" % grid_h)
	_clear_eight()
	menu.match_ = pair[1]
	_leave_room_menu(pair)

## In every language: the room of eight as the Steam host sees it (the switch for who can find the room is in the bar too) and the campaign host's room with a row of
## saves, each ends above the screen's bottom and breaks no label to a sliver.
func test_the_room_is_on_the_screen_in_every_language() -> void:
	var was := Loc.code()
	for l in Loc.LANGS:
		var lang: String = l[0]
		Loc.apply(lang)
		var pair := _room_menu(Net.KIND_ARENA)
		var menu: Node = pair[0]
		menu.match_ = null
		Net.transport = "steam"
		_fill_eight(true)
		menu.show_screen("room")
		await _steps(8)
		_sits(menu, "%s arena" % lang)
		_clear_eight()
		menu.match_ = pair[1]
		_leave_room_menu(pair)
		Save.data["coop_run"] = 4242
		Save.set_value("coop_stage", 6)
		Save.coop_note_members(["Cassia"])
		for k in 4:
			Save.coop_open(5100 + k)
		Save.coop_open(4242)
		pair = _room_menu(Net.KIND_CAMPAIGN)
		menu = pair[0]
		menu.match_ = null
		for i in 3:
			Net.peers[20 + i] = {"name": "W".repeat(24), "loadout": {"main": "gladius"}}
		menu.show_screen("room")
		await _steps(8)
		_sits(menu, "%s campaign" % lang)
		t.check(_named(menu, "LobbySaves") != null, "%s: the host has his campaigns" % lang)
		menu.match_ = pair[1]
		_leave_room_menu(pair)
	Loc.apply(was)

## A screen made small by the UI scale (Options, 0.7 to 1.6: the 1600x900 over the scale): the places scroll between the head and the talk and the room still ends above the bottom. A headless window takes
## no UI scale, so the screens are sub-viewports of the heights it gives (720 at 1.25, 643 at 1.4, 562 at 1.6); the room is 1180 wide, and where the screen is narrower than it (the scale above 1.27) its right edge
## is cut: that is not asked here, so these are wide.
func test_the_places_scroll_when_the_screen_is_short() -> void:
	for h in [900, 720, 643, 562]:
		var sv := SubViewport.new()
		sv.size = Vector2i(1600, h)
		sv.disable_3d = true
		add_child(sv)
		var pair := _room_menu(Net.KIND_ARENA, sv)
		var menu: Node = pair[0]
		menu.match_ = null
		_fill_eight(true)
		menu.show_screen("room")
		await _steps(40)
		_sits(menu, "a screen %d high" % h, false)
		var places: ScrollContainer = _named(menu, "LobbyPlaces")
		var grid_h: float = (_named(menu, "Lobby") as LobbyScreen)._grid.get_combined_minimum_size().y
		if h >= 643:
			t.check(places.custom_minimum_size.y >= grid_h - 0.5, "%d high: the screen has room for all the places (%.0f of %.0f)" % [h, places.custom_minimum_size.y, grid_h])
		else:
			t.check(places.custom_minimum_size.y < grid_h - 1.0 and places.custom_minimum_size.y >= LobbyScreen.FIT_LEAST - 0.5, "%d high: the places have what is left of the screen and scroll (%.0f of %.0f)" % [h, places.custom_minimum_size.y, grid_h])
		_clear_eight()
		menu.match_ = pair[1]
		_leave_room_menu(pair)
		sv.queue_free()
		await _steps(2)

func test_resizing_the_open_room_keeps_the_chat_draft_and_actions() -> void:
	for kind in [Net.KIND_ARENA, Net.KIND_CAMPAIGN]:
		var sv := SubViewport.new()
		sv.size = Vector2i(1600, 900)
		sv.disable_3d = true
		add_child(sv)
		var pair := _room_menu(kind, sv)
		var menu: Node = pair[0]
		menu.match_ = null
		for i in Net.room_cap() - 1:
			Net.peers[i + 2] = {"name": "Friend %d" % i, "loadout": {"main": "gladius"}}
		menu.show_screen("room")
		await _steps(10)
		var chat := _named(menu, "LobbyChatIn") as LineEdit
		chat.text = "On my way"
		for dim in [Vector2i(1066, 600), Vector2i(1600, 900)]:
			sv.size = dim
			await _steps(12)
			_sits(menu, "%s after resizing to %s" % [kind, dim])
			t.check(is_instance_valid(chat) and chat.text == "On my way", "chat draft survives resizing")
			var places := _named(menu, "LobbyPlaces") as ScrollContainer
			t.check(places.get_child(0).size.x <= places.size.x + 1, "no part of a player card is cut off at the right")
			if dim.y == 900:
				t.check(not places.get_v_scroll_bar().visible, "all players' buttons visible at full size")
		menu.match_ = pair[1]
		_leave_room_menu(pair)
		sv.queue_free()
		await _steps(2)

## The four places of a campaign room keep their large cards, the eight of an Arena room have the small ones, and names are shown directly.
func test_a_room_of_four_has_large_cards_and_a_room_of_eight_small_ones() -> void:
	Net.room_kind = Net.KIND_CAMPAIGN
	t.check(not LobbyScreen.small_cards(), "four places: the large cards")
	Net.room_kind = Net.KIND_ARENA
	t.check(LobbyScreen.small_cards(), "eight places: the small cards")
	Net.room_kind = Net.KIND_CAMPAIGN
	t.check(LobbyScreen.CARD_SMALL.y < LobbyScreen.CARD.y, "the small card is shorter")

## A Steam room has a number, on the top of its waiting room for whoever is in it to read out, and the host's own password beside it (user, #432: "a player who opens a room gets a number that the other types, and a
## password if there is one"). A room by address has none, and a guest is not shown the password.
func test_a_steam_room_shows_its_number_and_its_hosts_password() -> void:
	var pair := _room_menu(Net.KIND_ARENA)
	var menu: Node = pair[0]
	menu.match_ = null
	Net.transport = "steam"
	Net.lobby_id = Net.LOBBY_BASE | 536472811
	Net.room_password = "tiger"
	_fill_eight(true)
	menu.show_screen("room")
	await _steps(8)
	var row: Node = _named(menu, "LobbyNumberRow")
	t.check(row != null, "the room has its number row")
	if row != null:
		t.eq(String((_named(menu, "LobbyNumber") as Label).text), "536 472 811", "the number, in threes")
		t.eq(String((_named(menu, "LobbyPassword") as Label).text), "tiger", "and the host's password beside it")
		var copy: Button = _named(menu, "LobbyNumberCopy")
		t.check(copy != null, "a button to copy it")
		if copy != null:
			copy.pressed.emit()
			t.eq(String(copy.text), Loc.t("Copied"), "pressed, it says it copied it (a headless window has no clipboard to read back: the number is copied as plain digits, `str(n)`)")
		_sits(menu, "the room with its number")
	_clear_eight()
	menu.match_ = pair[1]
	_leave_room_menu(pair)
	# (A room by address: no number. A room with no password: no password shown.)
	pair = _room_menu(Net.KIND_ARENA)
	menu = pair[0]
	menu.match_ = null
	Net.transport = "enet"
	Net.lobby_id = 0
	_fill_eight(true)
	menu.show_screen("room")
	await _steps(8)
	t.check(_named(menu, "LobbyNumberRow") == null, "a room by address has no number to read out")
	_clear_eight()
	menu.match_ = pair[1]
	_leave_room_menu(pair)
	pair = _room_menu(Net.KIND_ARENA)
	menu = pair[0]
	menu.match_ = null
	Net.transport = "steam"
	Net.lobby_id = Net.LOBBY_BASE | 2791043817
	Net.room_password = ""
	_fill_eight(true)
	menu.show_screen("room")
	await _steps(8)
	t.check(_named(menu, "LobbyNumberRow") != null and _named(menu, "LobbyPassword") == null, "a room with no password shows the number alone")
	t.eq(String((_named(menu, "LobbyNumber") as Label).text), "2 791 043 817", "ten digits too")
	_clear_eight()
	menu.match_ = pair[1]
	_leave_room_menu(pair)
	Net.lobby_id = 0
	Net.room_password = ""

