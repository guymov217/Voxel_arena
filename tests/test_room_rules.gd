extends Node
## What a room's waiting room runs on, apart from the screen: the places a room keeps for guests whose line dropped (Seats), what is said in
## it (LobbyChat), which rooms the list shows and the one Quick play takes (LobbyFilter), the line a card says of a man's kit and the plan a
## campaign room tells (Net), the password a room asks, the host's books for a guest who is ready, who speaks and who comes back, and the
## way back a guest whose line dropped has (Net's reconnecting).

var t

func _guest(name: String, token := "", seq := 0) -> Dictionary:
	return {"name": name, "ver": Net.build_tag(), "loadout": {}, "kit": {}, "body": {}, "rt": token, "seq": seq}

func _clear_room() -> void:
	Net.peers.clear()
	Net.guest_pings.clear()
	Net.seats.clear()
	Net.chat_log.clear()
	Net._chat_last.clear()
	Net._banned.clear()
	Net.room_password = ""
	Net.room_plan = {}
	Net.my_ready = false
	Net._seq = 0
	Net.transport = ""
	Net.room_kind = Net.KIND_CAMPAIGN
	Net.reconnecting = false
	Net.rejoin = {}
	Net.my_token = ""
	Net.join_password = ""
	Net.leave_reason = ""
	Net._closing = false

# ---------- Seats ----------

func test_a_kept_place_is_the_guests_until_it_runs_out() -> void:
	var s := Seats.new()
	t.check(s.keep("aabbccdd11", "Brutus", 3, 1000), "a place is kept for a guest who gave a word")
	t.check(s.has("aabbccdd11", 1000), "it is there")
	t.eq(s.count(1000), 1, "one place is kept")
	var row: Dictionary = s.list(1000)[0]
	t.eq(String(row.name), "Brutus", "in his name")
	t.eq(int(row.seq), 3, "in the order he came")
	t.check(absf(float(row.left) - float(Seats.KEEP_MS) / 1000.0) < 0.01, "for the whole time to start with")
	t.check(absf(float(s.list(61000)[0].left) - 60.0) < 0.01, "and less as it goes")
	t.eq(s.count(1000 + Seats.KEEP_MS - 1), 1, "kept to the last moment")
	t.eq(s.count(1000 + Seats.KEEP_MS), 0, "and gone when the time is out")
	t.check(not s.has("aabbccdd11", 1000 + Seats.KEEP_MS), "no longer his")

func test_a_place_is_given_to_the_one_who_has_the_word_and_once() -> void:
	var s := Seats.new()
	s.keep("aabbccdd11", "Brutus", 3, 0)
	s.keep("1122334455", "Cassia", 4, 0)
	t.eq(s.take("ffffffff", 10), {}, "a word that was not given takes nothing")
	t.eq(s.take("", 10), {}, "and no word takes nothing")
	var got: Dictionary = s.take("aabbccdd11", 10)
	t.eq(String(got.get("name", "")), "Brutus", "the right word gets the place")
	t.eq(int(got.get("seq", 0)), 3, "with its order in the room")
	t.eq(s.take("aabbccdd11", 10), {}, "and only once")
	t.eq(s.count(10), 1, "the other place is still kept")
	t.eq(s.take("1122334455", Seats.KEEP_MS + 5), {}, "a place that ran out is nobody's")

func test_no_word_no_place_and_a_room_keeps_so_many() -> void:
	var s := Seats.new()
	t.check(not s.keep("", "Nameless", 1, 0), "no word, no place")
	for i in Seats.MOST:
		t.check(s.keep("%016x" % (i + 1), "G%d" % i, i, 0), "place %d" % i)
	t.check(not s.keep("%016x" % 999, "One too many", 99, 0), "no more than the room may keep")
	t.check(s.keep("%016x" % 3, "G2 again", 2, 5000), "a place already kept may be kept again (the clock starts anew)")
	t.eq(s.count(5000), Seats.MOST, "the same number")
	t.eq(s.list(5000).map(func(r): return int(r.seq)), range(Seats.MOST), "in the order they came")
	s.drop("%016x" % 1)
	t.eq(s.count(5000), Seats.MOST - 1, "a place given up is gone")
	s.clear()
	t.eq(s.count(5000), 0, "and a room closed keeps none")

func test_a_token_is_sixteen_hex_digits_and_wire_junk_is_none() -> void:
	var a := Seats.new_token()
	var b := Seats.new_token()
	t.eq(a.length(), 16, "sixteen digits")
	t.check(a != b, "each is new")
	t.eq(Seats.clean_token(a), a, "and it is taken as it is")
	for bad in [null, 5, [], {}, "", "abc", "ABCDEF0123456789", "ghijklmnopqrstuv", "0123456789abcdef0123456789abcdef0", "0123 456789abcdef"]:
		t.eq(Seats.clean_token(bad), "", "not a token: %s" % str(bad))

# ---------- What is said ----------

func test_a_line_is_made_plain_before_it_is_kept() -> void:
	t.eq(LobbyChat.clean_text("  hello   [b]world[/b]\n\t! "), "hello b world /b !", "no markup, no control characters, spaces folded, trimmed")
	t.eq(LobbyChat.clean_text("[[[]]]"), "", "brackets alone are nothing")
	t.eq(LobbyChat.clean_text("x".repeat(500)).length(), LobbyChat.MAX_LEN, "a line is cut to its length")
	for bad in [null, 5, 1.5, [], {}, true]:
		t.eq(LobbyChat.clean_text(bad), "", "not a line: %s" % str(bad))
	t.eq(LobbyChat.clean_text(&"fine"), "fine", "a name of a string is as good")
	t.eq(LobbyChat.clean_text("שלום לכולם"), "שלום לכולם", "any language")

func test_a_message_is_a_line_or_a_numbered_phrase_and_nothing_else() -> void:
	t.eq(LobbyChat.entry(9, "Eve", {"t": "hi"}), {"from": 9, "name": "Eve", "t": "hi"}, "a line, with who said it")
	t.eq(LobbyChat.entry(9, "Eve", {"q": 2}), {"from": 9, "name": "Eve", "q": 2}, "a phrase is its number")
	t.eq(LobbyChat.entry(9, "Eve", {"q": 2, "t": "mixed"}).has("q"), true, "a number wins over a line")
	for bad in [{"q": 99}, {"q": -1}, {"q": "x"}, {"q": NAN}, {"t": ""}, {"t": "[[]]"}, {"t": 5}, {}, 5, null, "text", [1]]:
		t.eq(LobbyChat.entry(9, "Eve", bad), {}, "not a message: %s" % str(bad))
	t.eq(LobbyChat.text_of({"t": "hi"}), "hi", "a line is itself")
	for i in LobbyChat.PHRASES.size():
		t.eq(LobbyChat.text_of({"q": i}), Loc.t(LobbyChat.PHRASES[i]), "a phrase is said in the reader's language: %d" % i)
	t.eq(LobbyChat.text_of({"q": 999}), Loc.t(LobbyChat.PHRASES[LobbyChat.PHRASES.size() - 1]), "a number past the end is the last phrase")

func test_the_log_keeps_the_last_lines_and_a_speaker_waits_between_two() -> void:
	var log := []
	for i in LobbyChat.KEEP + 10:
		LobbyChat.add(log, {"from": 1, "name": "A", "t": "line %d" % i})
	LobbyChat.add(log, {})
	t.eq(log.size(), LobbyChat.KEEP, "the log keeps so many")
	t.eq(String(log[0].t), "line 10", "the oldest went first")
	t.eq(String(log.back().t), "line %d" % (LobbyChat.KEEP + 9), "and the empty line was not added")
	var last := {}
	t.check(LobbyChat.allowed(last, 7, 10000), "the first line is let through")
	t.check(not LobbyChat.allowed(last, 7, 10000 + LobbyChat.GAP_MS - 1), "a second too soon is not")
	t.check(LobbyChat.allowed(last, 8, 10001), "another speaker has his own clock")
	t.check(LobbyChat.allowed(last, 7, 10000 + LobbyChat.GAP_MS), "after the gap he may speak")

# ---------- The room list ----------

func _room(id: int, kind: String, players: int, pw := false, cap := 0, name := "") -> Dictionary:
	return {"id": id, "name": name if name != "" else "Room%d" % id, "players": players, "mode": "Duel", "kind": kind, "pw": pw, "cap": cap}

func test_a_room_filter_is_made_of_three_things_and_junk_is_the_default() -> void:
	t.eq(LobbyFilter.clean(null), {"kind": "any", "free": true, "open": false}, "no filter: any kind, with a place, with or without a password")
	t.eq(LobbyFilter.clean({"kind": "bogus", "free": false, "open": true}), {"kind": "any", "free": false, "open": true}, "a kind that is not one is any")
	t.eq(LobbyFilter.clean({"kind": "arena"}).kind, "arena", "the arena's")
	t.eq(LobbyFilter.clean({"kind": "campaign"}).kind, "campaign", "the campaign's")

func test_a_room_has_the_places_it_says_or_its_kind_takes() -> void:
	t.eq(LobbyFilter.cap_of({"cap": 6}), 6, "what it says")
	t.eq(LobbyFilter.cap_of({"kind": Net.KIND_ARENA}), Net.MAX_PLAYERS, "an Arena room's")
	t.eq(LobbyFilter.cap_of({"kind": Net.KIND_CAMPAIGN}), Net.CAMPAIGN_PLAYERS, "a campaign room's")
	t.eq(LobbyFilter.cap_of({}), Net.CAMPAIGN_PLAYERS, "and a room that says nothing is the smaller one")
	t.check(LobbyFilter.has_place(_room(1, Net.KIND_ARENA, 7)), "7 of 8 has a place")
	t.check(not LobbyFilter.has_place(_room(1, Net.KIND_ARENA, 8)), "8 of 8 has none")
	t.check(not LobbyFilter.has_place(_room(1, Net.KIND_CAMPAIGN, 4)), "4 of 4 has none")
	t.check(LobbyFilter.has_place(_room(1, Net.KIND_ARENA, 4, false, 6)), "4 of 6 has two")

func test_the_list_is_narrowed_and_the_fullest_room_comes_first() -> void:
	var list := [
		_room(1, Net.KIND_ARENA, 2, false, 0, "Bravo"),
		_room(2, Net.KIND_CAMPAIGN, 3, false, 0, "Alfa"),
		_room(3, Net.KIND_ARENA, 8, false, 0, "Full"),
		_room(4, Net.KIND_ARENA, 5, true, 0, "Locked"),
		_room(5, Net.KIND_ARENA, 2, false, 0, "Alpha"),
		"junk", 5, null]
	var ids := func(l: Array) -> Array: return l.map(func(r): return int(r.id))
	t.eq(ids.call(LobbyFilter.apply(list, LobbyFilter.clean({}))), [4, 2, 5, 1], "by default: a place free, the fullest first, then by name; the full room and the junk are not shown")
	t.eq(ids.call(LobbyFilter.apply(list, {"kind": "any", "free": false, "open": false})), [3, 4, 2, 5, 1], "with the full room, if asked")
	t.eq(ids.call(LobbyFilter.apply(list, {"kind": "arena", "free": true, "open": false})), [4, 5, 1], "the Arena's")
	t.eq(ids.call(LobbyFilter.apply(list, {"kind": "campaign", "free": true, "open": false})), [2], "the campaign's")
	t.eq(ids.call(LobbyFilter.apply(list, {"kind": "any", "free": true, "open": true})), [2, 5, 1], "without a password")
	t.eq(LobbyFilter.apply([], LobbyFilter.clean({})), [], "an empty list stays empty")

func test_a_room_of_another_build_is_counted_and_never_listed() -> void:
	var list := [_room(1, Net.KIND_ARENA, 2), _room(2, Net.KIND_ARENA, 6), _room(3, Net.KIND_ARENA, 7)]
	list[1]["ver_ok"] = false
	list[2]["ver_ok"] = true
	t.eq(LobbyFilter.other_versions(list), 1, "one room runs another build")
	t.eq(LobbyFilter.apply(list, LobbyFilter.clean({})).map(func(r): return int(r.id)), [3, 1], "the others are listed: the fullest first")
	t.eq(int(LobbyFilter.best(list).id), 3, "Quick play takes the fullest of them (the one of another build has more people, and is not for him)")
	t.eq(LobbyFilter.other_versions([]), 0, "none")
	t.eq(LobbyFilter.other_versions(["junk", null, {"ver_ok": false}]), 1, "what is not a room is not counted")

func test_quick_play_takes_the_fullest_open_arena_room_with_a_place() -> void:
	var list := [_room(1, Net.KIND_ARENA, 2), _room(2, Net.KIND_CAMPAIGN, 3), _room(3, Net.KIND_ARENA, 8), _room(4, Net.KIND_ARENA, 6, true), _room(5, Net.KIND_ARENA, 5)]
	t.eq(int(LobbyFilter.best(list).id), 5, "an Arena room, a place free, no password, the fullest: not the campaign's, the full one's or the locked one")
	t.eq(LobbyFilter.best([_room(3, Net.KIND_ARENA, 8), _room(4, Net.KIND_ARENA, 6, true), _room(2, Net.KIND_CAMPAIGN, 1)]), {}, "none of them is for it: nothing")
	t.eq(LobbyFilter.best([]), {}, "no rooms, no room")

# ---------- What a card says ----------

func test_a_card_says_the_arms_and_the_armour_a_man_carries() -> void:
	var gl := String(Data.preset("gladius").get("name", "gladius"))
	var sh := String(Data.preset("roundShield").get("name", "roundShield"))
	t.eq(Net.kit_line({"main": "gladius", "off": "roundShield", "armor": ["helmet", "chest", "greaves"]}), [gl, sh, 3], "a sword, a shield and three pieces")
	t.eq(Net.kit_line({"main": {"name": "My Axe", "voxels": []}}), ["My Axe", "", 0], "a forged weapon is its own name")
	t.eq(Net.kit_line({"main": "no_such_thing"}), ["no_such_thing", "", 0], "what is not known by name is the name it came with")
	t.eq(Net.kit_line({}), ["", "", 0], "no kit")
	for bad in [null, 5, "x", []]:
		t.eq(Net.kit_line(bad), ["", "", 0], "not a loadout: %s" % str(bad))
	t.eq(Net.kit_line({"armor": "plate"})[2], 0, "armour that is not a list is none")
	t.eq(Net.kit_line({"armor": range(150)})[2], 99, "and a hundred pieces are too many to count")
	t.eq(Net.kit_line({"main": "x".repeat(60)})[0].length(), 24, "a long name is cut")

func test_a_kit_line_from_the_wire_is_made_safe() -> void:
	t.eq(Net.clean_kit_line(["Gladius", "Round shield", 3]), ["Gladius", "Round shield", 3], "as it was said")
	t.eq(Net.clean_kit_line([1, "[b]x[/b]", 500]), ["1", "(b)x(/b)", 99], "no markup, a number's name and a count that is sane")
	for bad in ["junk", null, 5, [], ["a"], ["a", "b"], {}]:
		t.eq(Net.clean_kit_line(bad), ["", "", 0], "not a line: %s" % str(bad))

func test_the_roster_carries_who_is_ready_what_they_carry_and_who_is_away() -> void:
	var wire := {"p": [[1, "Aulus", 0, 1, ["Gladius", "", 2]], [9, "Brutus", 40, 0, ["", "", 0]], [10, "Cassia", 52, 1, ["Axe", "Shield", 1]], [-1, "Decimus", -2, 0, ["", "", 0], 90], [-2, "Eve", -2, 0, ["", "", 0], 99999], [11, "Old", 10]]}
	var out := Net.clean_roster(wire)
	t.eq(out.size(), 6, "all the rows are kept")
	t.eq([out[0].ready, out[1].ready, out[2].ready], [true, false, true], "who is ready")
	t.eq(out[0].kit, ["Gladius", "", 2], "and what each carries")
	t.eq(out[3].away, true, "a place kept for a friend whose line dropped is away")
	t.eq(out[3].left, 90.0, "with the time it has left")
	t.eq(out[3].ping, -1.0, "and no round trip known")
	t.eq(out[4].left, 600.0, "a time is kept to a sane number")
	t.eq([out[5].ready, out[5].away, out[5].kit], [false, false, ["", "", 0]], "an old-style row (no ready, no kit) is read as not ready and here")
	t.eq(out[1].away, false, "a guest who is here is not away")

func test_the_plan_a_campaign_room_tells_is_made_safe() -> void:
	t.eq(Net.clean_plan({"st": 7, "md": "ironman"}), {"st": 7, "md": "ironman"}, "the bout and how a fall is dealt with")
	t.eq(Net.clean_plan({"st": -5}), {"st": 1}, "a bout below the first is the first")
	t.eq(Net.clean_plan({"st": 99999, "md": "legionary"}), {"st": 999, "md": "legionary"}, "and one past the last is the last")
	t.eq(Net.clean_plan({"md": "bogus"}), {}, "a way that is not one is none")
	for bad in [null, 5, "x", [], {"st": "no"}]:
		t.check(Net.clean_plan(bad).get("md", "") == "" and int(Net.clean_plan(bad).get("st", 1)) >= 1, "not a plan: %s" % str(bad))
	t.eq(Net.clean_plan(5), {}, "a number is no plan")

# ---------- The host's books ----------

func test_a_room_with_a_password_lets_in_only_those_who_bring_it() -> void:
	_clear_room()
	Net.transport = "test"
	Net.room_password = "sesame"
	var wrong := _guest("Eve")
	wrong["pw"] = "open"
	Net._receive("hello", wrong, 31)
	t.check(not Net.peers.has(31), "the wrong word: not let in")
	Net._receive("hello", _guest("Eve"), 32)
	t.check(not Net.peers.has(32), "no word: not let in")
	var right := _guest("Eve")
	right["pw"] = "sesame"
	Net._receive("hello", right, 33)
	t.check(Net.peers.has(33), "the right word: in")
	t.eq(String(Net.peers[33].name), "Eve", "as himself")
	Net.room_password = ""
	Net._receive("hello", _guest("Frida"), 34)
	t.check(Net.peers.has(34), "a room without a password asks none")
	_clear_room()

func test_a_guest_says_he_is_ready_and_the_room_knows_it_to_the_last() -> void:
	_clear_room()
	Net.transport = "test"
	Net.peers[31] = {"name": "Brutus", "loadout": {}, "seq": 1}
	Net.peers[32] = {"name": "Cassia", "loadout": {}, "seq": 2}
	t.check(not Net.all_ready(), "nobody has said it")
	Net._receive("lready", {"on": true}, 31)
	var list := Net.room_list()
	t.eq(list.map(func(r): return r.ready), [true, true, false], "the host always is; Brutus is; Cassia not yet")
	t.check(not Net.all_ready(), "one is not")
	Net._receive("lready", {"on": true}, 32)
	t.check(Net.all_ready(), "all are")
	Net._receive("lready", {"on": false}, 31)
	t.check(not Net.all_ready(), "and one may take it back")
	Net._receive("lready", {"on": true}, 77)
	t.check(not Net.peers.has(77), "a stranger's word makes no guest of him")
	Net._receive("lready", "junk", 31)
	t.check(Net.peers.has(31), "a message that is not one does nothing")
	_clear_room()

func test_what_a_guest_says_goes_to_the_log_made_plain_and_not_too_often() -> void:
	_clear_room()
	Net.transport = "test"
	Net.peers[31] = {"name": "Brutus", "loadout": {}, "seq": 1}
	Net._receive("chat", {"t": "Hail [b]Caesar[/b]"}, 31)
	t.eq(Net.chat_log.size(), 1, "his line is in the log")
	t.eq(String(Net.chat_log[0].t), "Hail b Caesar /b", "made plain")
	t.eq(String(Net.chat_log[0].name), "Brutus", "with his name, the host's book's and not his own word")
	t.eq(int(Net.chat_log[0].from), 31, "and who he was")
	Net._receive("chat", {"t": "again at once"}, 31)
	t.eq(Net.chat_log.size(), 1, "a second line within a breath is not let through")
	Net._chat_last.erase(31)
	Net._receive("chat", {"q": 1}, 31)
	t.eq(Net.chat_log.size(), 2, "a phrase is let through when he may speak")
	t.eq(int(Net.chat_log[1].q), 1, "as its number")
	Net._receive("chat", {"t": "hello"}, 77)
	t.eq(Net.chat_log.size(), 2, "a stranger who is no guest speaks to nobody")
	Net._chat_last.erase(31)
	Net._receive("chat", {"q": 99}, 31)
	Net._receive("chat", "junk", 31)
	t.eq(Net.chat_log.size(), 2, "what is not a message is not kept")
	Net.say({"t": "Welcome"})
	t.eq(String(Net.chat_log.back().t), "Welcome", "the host speaks too")
	t.eq(int(Net.chat_log.back().from), 1, "as the host")
	_clear_room()

func test_a_guests_place_is_kept_when_his_line_drops_and_is_his_when_he_comes_back() -> void:
	_clear_room()
	Net.transport = "test"
	Net.room_kind = Net.KIND_ARENA
	var tok := "0123456789abcdef"
	Net._receive("hello", _guest("Brutus", tok), 31)
	Net._receive("hello", _guest("Cassia", "fedcba9876543210"), 32)
	t.check(Net.peers.has(31) and Net.peers.has(32), "both are in")
	t.eq(int(Net.peers[31].seq) + 1, int(Net.peers[32].seq), "in the order they came")
	var seq_was := int(Net.peers[31].seq)
	t.check(not bool(Net.peers[31].back), "the first time he is not one who came back")
	Net._on_peer_disconnected(31)
	t.check(not Net.peers.has(31), "his fighter's room is given up")
	t.check(Net.seats.has(tok, Time.get_ticks_msec()), "but his place is kept")
	var list := Net.room_list()
	t.eq(list.map(func(r): return r.name), [Net.my_name, "Cassia", "Brutus"], "the host, the guests who are here, then the place kept")
	t.eq(list[2].away, true, "marked away")
	t.check(float(list[2].left) > 100.0, "with the time it has left")
	# A stranger cannot take it: with the host, Cassia and the kept place, the room of eight has five free. In a campaign room of four it is full.
	Net.room_kind = Net.KIND_CAMPAIGN
	Net.peers[40] = {"name": "Dora", "loadout": {}, "seq": 9}
	Net._receive("hello", _guest("Stranger"), 41)
	t.check(not Net.peers.has(41), "a stranger finds the room full: the host, two guests and a place kept make four")
	# He himself comes back by his word.
	Net._receive("hello", _guest("Brutus", tok), 51)
	t.check(Net.peers.has(51), "he is let in to his own place")
	t.check(bool(Net.peers[51].back), "told as one who came back")
	t.eq(int(Net.peers[51].seq), seq_was, "to the place he had: the order he came in")
	t.check(not Net.seats.has(tok, Time.get_ticks_msec()), "and the place is no longer kept")
	t.check(not bool(Net.peers[51].ready), "not ready: he says so again")
	var order: Array = Net.room_list().map(func(r): return r.name)
	t.eq(order.slice(0, 2), [Net.my_name, "Brutus"], "and his card is where it was, before Cassia's")
	_clear_room()

func test_a_guest_who_comes_back_before_the_host_has_seen_his_line_drop_is_the_same_man() -> void:
	_clear_room()
	Net.transport = "test"
	Net.room_kind = Net.KIND_ARENA
	var tok := "0123456789abcdef"
	Net._receive("hello", _guest("Brutus", tok), 31)
	Net._receive("hello", _guest("Cassia", "fedcba9876543210"), 32)
	var seq_was := int(Net.peers[31].seq)
	var left := []
	var cb := func(id): left.append(id)
	Net.peer_left.connect(cb)
	# His old line is still there (nothing has been seen to drop) when he comes in again by his word.
	Net._receive("hello", _guest("Brutus", tok), 41)
	t.check(not Net.peers.has(31), "the old line is gone")
	t.check(Net.peers.has(41), "the new one is in")
	t.eq(int(Net.peers[41].seq), seq_was, "in the place the old one had")
	t.check(bool(Net.peers[41].back), "told as one who came back")
	t.eq(left, [31], "the game is told the old one left, once")
	t.eq(Net.room_list().map(func(r): return r.name), [Net.my_name, "Brutus", "Cassia"], "his card is where it was, and he is in the list once")
	t.eq(Net.seats.count(Time.get_ticks_msec()), 0, "no place is kept for a man who is here")
	# The old line's end, when the host sees it at last, keeps nothing and changes nothing.
	Net._on_peer_disconnected(31)
	t.eq(Net.seats.count(Time.get_ticks_msec()), 0, "so no phantom place appears")
	t.check(Net.peers.has(41) and Net.peers.size() == 2, "and the room is as it was")
	# A word nobody holds is a stranger's.
	Net._receive("hello", _guest("Eve", "aaaaaaaaaaaaaaaa"), 51)
	t.check(Net.peers.has(51) and not bool(Net.peers[51].back), "an unknown word is a new guest")
	Net.peer_left.disconnect(cb)
	_clear_room()

func test_a_guest_who_goes_by_himself_or_is_turned_out_keeps_no_place() -> void:
	_clear_room()
	Net.transport = "test"
	Net.room_kind = Net.KIND_ARENA
	Net._receive("hello", _guest("Brutus", "0123456789abcdef"), 31)
	Net._receive("hello", _guest("Cassia", "fedcba9876543210"), 32)
	Net._receive("hello", _guest("Dora", ""), 33)
	Net._receive("bye", {}, 31)
	Net._on_peer_disconnected(31)
	t.eq(Net.seats.count(Time.get_ticks_msec()), 0, "he said he was going: no place")
	Net.kick(32)
	Net._on_peer_disconnected(32)
	t.eq(Net.seats.count(Time.get_ticks_msec()), 0, "he was turned out: no place")
	Net._on_peer_disconnected(33)
	t.eq(Net.seats.count(Time.get_ticks_msec()), 0, "a guest with no word to prove himself by: none")
	t.eq(Net.room_list().size(), 1, "the host is alone")
	_clear_room()

func test_a_room_that_closes_forgets_what_it_kept() -> void:
	_clear_room()
	Net.transport = "test"
	Net.room_password = "sesame"
	Net.seats.keep("0123456789abcdef", "Brutus", 1, Time.get_ticks_msec())
	Net.chat_log.append({"from": 1, "name": "Host", "t": "hi"})
	Net.room_plan = {"st": 3}
	Net.leave()
	t.eq(Net.seats.count(Time.get_ticks_msec()), 0, "no places kept")
	t.eq(Net.chat_log.size(), 0, "no talk")
	t.eq(Net.room_password, "", "no password")
	t.eq(Net.room_plan, {}, "no plan")
	t.check(not Net.my_ready, "and nobody ready")
	_clear_room()

func test_the_plan_is_told_once_and_only_when_it_changes() -> void:
	_clear_room()
	var told := [0]
	var cb := func(): told[0] += 1
	Net.plan_changed.connect(cb)
	Net.set_plan({"st": 4, "md": "ironman"})
	Net.set_plan({"st": 4, "md": "ironman"})
	t.eq(told[0], 1, "the same plan is no news")
	Net.set_plan({"st": 5, "md": "ironman"})
	t.eq(told[0], 2, "a new one is")
	t.eq(Net.room_plan, {"st": 5, "md": "ironman"}, "and it is kept")
	Net.set_plan({"st": 0, "md": "bogus"})
	t.eq(Net.room_plan, {"st": 1}, "a plan is made safe before it is kept")
	Net.plan_changed.disconnect(cb)
	_clear_room()

# ---------- The way back ----------

func test_a_guest_whose_line_dropped_tries_for_the_room_again_and_a_host_does_not() -> void:
	_clear_room()
	var dropped := [0]
	var cb := func(): dropped[0] += 1
	Net.disconnected.connect(cb)
	Net.rejoin = {"t": "test"}
	Net.my_token = "0123456789abcdef"
	Net.join_password = "sesame"
	Net._on_server_disconnected()
	t.check(Net.reconnecting, "he is on his way back")
	t.check(Net.reconnect_left > 100.0, "with two minutes to do it in")
	t.eq(dropped[0], 1, "the game is told the line is lost")
	t.eq(Net.my_token, "0123456789abcdef", "he keeps the word that gives him his place")
	t.eq(Net.join_password, "sesame", "and the password")
	t.eq(Net.rejoin, {"t": "test"}, "and the way")
	Net.cancel_reconnect()
	t.check(not Net.reconnecting, "he may give it up")
	t.eq(Net.my_token, "", "and then forgets the word")
	t.eq(Net.rejoin, {}, "and the way")
	# Not tried again: no way known, the host's word that he was closing, a reason given.
	for why in ["no way", "closing", "reason"]:
		_clear_room()
		Net.rejoin = {} if why == "no way" else {"t": "test"}
		Net.my_token = "0123456789abcdef"
		Net._closing = why == "closing"
		Net.leave_reason = "The room is full" if why == "reason" else ""
		Net._on_server_disconnected()
		t.check(not Net.reconnecting, "no way back: %s" % why)
	Net.disconnected.disconnect(cb)
	_clear_room()

func test_the_way_back_is_tried_every_few_seconds_and_given_up_when_the_time_is_out() -> void:
	_clear_room()
	var changes := [0]
	var cb := func(): changes[0] += 1
	Net.reconnect_changed.connect(cb)
	Net.rejoin = {"t": "test"}
	Net.my_token = "0123456789abcdef"
	Net._on_server_disconnected()
	t.eq(changes[0], 1, "the screen is told he is on his way")
	var left_was := Net.reconnect_left
	Net._reconnect_step(0.5)
	t.check(absf((left_was - Net.reconnect_left) - 0.5) < 0.001, "time is counted down")
	Net._reconnect_step(1.0)   # (the first attempt: the way is not one the game knows, so it fails at once and the next waits)
	t.check(Net._rc_wait > 2.0, "a failed try waits a while before the next")
	Net._reconnect_step(Net.RECONNECT_S)
	t.check(not Net.reconnecting, "the time is out: he gives up")
	t.eq(Net.rejoin, {}, "and forgets the way")
	t.eq(Net.leave_reason, Loc.t("Could not get back into the room"), "and says why")
	t.eq(changes[0], 2, "the screen is told")
	Net.reconnect_changed.disconnect(cb)
	_clear_room()

func test_a_guest_who_leaves_by_himself_does_not_try_to_come_back() -> void:
	_clear_room()
	Net.rejoin = {"t": "test"}
	Net.my_token = "0123456789abcdef"
	Net.join_password = "sesame"
	Net.leave()
	t.eq(Net.rejoin, {}, "no way")
	t.eq(Net.my_token, "", "no word")
	t.eq(Net.join_password, "", "no password")
	t.check(not Net.reconnecting, "and not on the way back")
	_clear_room()

func test_a_guest_who_is_turned_away_on_the_way_back_stops_there() -> void:
	_clear_room()
	var dropped := [0]
	var cb := func(): dropped[0] += 1
	Net.disconnected.connect(cb)
	Net.rejoin = {"t": "test"}
	Net.my_token = "0123456789abcdef"
	Net._on_server_disconnected()
	t.check(Net.reconnecting, "on his way back")
	Net._receive("kicked", {"why": "password"}, 1)
	t.check(not Net.reconnecting, "turned away by the room: no more tries")
	t.eq(Net.leave_reason, Loc.t("Wrong password"), "with the reason")
	t.eq(Net.my_token, "", "and no word kept")
	Net.disconnected.disconnect(cb)
	_clear_room()
