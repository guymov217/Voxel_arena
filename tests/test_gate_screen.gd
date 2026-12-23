extends Node
## The arena gate's cards (GateScreen): a card a fight on offer, its foes the very ones the fight
## brings, picked with the pointer or the keys, through the gate or back to the yard; in a room
## each one's pick on the cards and the host leading them through, and what of it comes over the
## wire made safe.

var t

func _ready() -> void:
	# Standalone gate tests run without the yard's input controller.
	if not InputMap.has_action("va_left"):
		var input := PlayerInput.new()
		input.setup_actions({})
		input.free()

func _screen(o := {}, stage := 3) -> GateScreen:
	var holder := Control.new()
	add_child(holder)
	var opts := {"previews": false}
	for k in o:
		opts[k] = o[k]
	return GateScreen.open(holder, GateChoice.offers(stage, 7, []), stage, 1, opts)

func _gone(g: GateScreen) -> void:
	var holder := g.get_parent()
	holder.queue_free()
	await get_tree().process_frame

func _key(g: GateScreen, action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	g._unhandled_input(e)

## The prize follows the selection. A single roster on each portrait is
## enough, without a second list on the flag or advance tactical hints.
func test_a_card_for_each_fight() -> void:
	var g := _screen()
	t.eq(g.cards.size(), 3, "three fights at the third bout's gate")
	t.eq(g.cards[0].detail.find_child("GatePrize", true, false).text, Loc.t("%d denarii") % Body.bout_pay(3), "selected prize")
	_key(g, "ui_right")
	t.eq(g.at, 1, "selected crowd offer")
	var labels := g.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree())
	t.check(labels.any(func(l): return l.text == Loc.t("%d denarii") % Body.bout_pay(3, true)), "the crowd's prize")
	t.eq(g.find_children("RosterTotal","Label",true,false).size(), 3, "one caption per portrait")
	t.check(not labels.any(func(l): return l.text.begins_with(Loc.t("Armed with: %s") % "")), "no weapons list")
	t.check(g.find_child("CourtDescription",true,false) == null and g.find_child("Opponents",true,false) == null, "no tactical guide or duplicate roster")
	await _gone(g)

func test_stage_heading_fits_small_windows_in_each_language() -> void:
	var original := Loc.code()
	for language in Loc.LANGS:
		Loc.apply(language[0])
		var holder := Control.new()
		holder.size = Vector2(1067, 600)
		add_child(holder)
		var offers := [{"bout": 41, "kind": "ladder"}, {"bout": 43, "kind": "other"}]
		var gate := GateScreen.open(holder, offers, 41, 2, {"previews": false, "party": true, "host": false})
		gate._focus(1, false)
		await get_tree().process_frame
		var heading := gate.find_child("GateProgress", true, false) as Label
		t.eq(heading.text, (Loc.t("Stage %d") % 41) + " / 64", "the guest sees stage 41 even when previewing bout 43")
		var px := heading.get_theme_font_size("font_size")
		t.check(px * gate.sheet.scale.y >= 17.0, "%s stage remains legible at 600p" % language[0])
		t.eq(heading.get_line_count(), 1, "%s stage fits on one line" % language[0])
		t.check(not heading.get_global_rect().intersects(gate.sheet.court.get_global_rect()), "%s stage clears the arena name" % language[0])
		await _gone(gate)
	Loc.apply(original)

func test_localized_captions_fit_under_each_portrait() -> void:
	var original := Loc.code()
	var offers := [{"bout": 41, "kind": "ladder"}, {"bout": 43, "kind": "other"}]
	for language in ["en", "es", "fr", "it", "ru"]:
		Loc.apply(language)
		var holder := Control.new()
		holder.size = Vector2(1600, 900)
		add_child(holder)
		var gate := GateScreen.open(holder, offers, 41, 4, {"previews": false})
		for frame in 4:
			await get_tree().process_frame
		for card in gate.cards:
			var caption := card.panel.find_child("RosterTotal", true, false) as Label
			t.check(card.panel.find_child("BoutNumber", true, false) == null, "internal bout IDs stay off the artwork")
			t.check(card.panel.get_global_rect().encloses(caption.get_global_rect()), "caption fits inside its frame")
			t.check(not card.svc.get_global_rect().intersects(caption.get_global_rect()), "caption leaves the arena clear")
			var px := caption.get_theme_font_size("font_size")
			t.check(px >= 14, "caption remains legible across languages")
			var width := caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			t.check(width <= caption.size.x, "%s needs %d px with %d available" % [caption.text, width, caption.size.x])
		await _gone(gate)
	Loc.apply(original)

## The foes on a card are the ones the fight brings: the same men by name, with the same arms,
## and the second wave as it will come through the other gate.
func test_the_cards_foes_are_the_fights_own() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	for c in [[3, 3, false], [5, 5, true], [9, 9, false], [13, 13, false]]:
		var specs := Match.bout_foes(int(c[0]), 1, int(c[1]), bool(c[2]))
		menu.start({"mode": "campaign", "stage": int(c[0]), "bout": int(c[1]), "crowd": bool(c[2])})
		var m: Match = menu.match_
		var first: Array = specs.filter(func(f): return not f.late).map(func(f): return _said(f.spec))
		var late: Array = specs.filter(func(f): return f.late).map(func(f): return _said(f.spec))
		t.eq(m.enemies().map(func(e): return _said(e.spec)), first, "bout %d%s: the first wave" % [int(c[1]), " (the crowd's)" if c[2] else ""])
		t.eq(m.late_specs.map(func(sp): return _said(sp)), late, "bout %d: the second wave" % int(c[1]))
		if not m.late_wave.is_empty():
			m._spawn_late()
			t.eq(m.enemies().slice(first.size()).map(func(e): return _said(e.spec)), late, "and it comes as shown")
		menu._end_match()
		await get_tree().process_frame
	menu.queue_free()
	await get_tree().process_frame

static func _said(sp: Dictionary) -> String:
	if String(sp.get("kind", "")) == "beast":
		return String(sp.beast)
	var lo: Dictionary = sp.get("loadout", {})
	var main = lo.get("main")
	return "%s/%s" % [String(sp.get("name", "")), String(main.get("name", "")) if main is Dictionary else ""]

## Picked with the keys, then through the gate with Enter: the screen goes dark, then the fight is
## the card's. Esc goes back.
func test_picked_and_through_the_gate() -> void:
	var g := _screen()
	t.eq(g.at, 0, "the first forward")
	_key(g, "ui_right")
	_key(g, "ui_right")
	t.eq(g.at, 2, "→ →: the third")
	_key(g, "ui_right")
	t.eq(g.at, 2, "no further than the last")
	_key(g, "ui_left")
	t.eq(g.at, 1, "←: back to the second")
	var went := []
	g.chosen.connect(func(i): went.append(i))
	_key(g, "ui_accept")
	t.check(g.done, "Enter: through the gate")
	_key(g, "ui_left")
	t.eq(g.at, 1, "and no more picking once it is")
	var t0 := Time.get_ticks_msec()
	while went.is_empty() and Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame
	t.eq(went, [1], "the second card's fight")
	await _gone(g)
	var g2 := _screen()
	var back := []
	g2.closed.connect(func(): back.append(true))
	_key(g2, "ui_cancel")
	t.eq(back, [true], "Esc: back to the yard")
	await _gone(g2)

## A boss's day: one card, nothing to choose.
func test_a_boss_day_is_one_card() -> void:
	var g := _screen({}, 4)
	t.eq(g.cards.size(), 1, "one card")
	t.check(g.find_child("PreviousOffer",true,false) == null and g.find_child("NextOffer",true,false) == null, "no navigation for a single fight")
	await _gone(g)

## In a room: the card's button is his pick (the host is told), the party's picks on the cards and
## the one they are led to; a guest cannot lead them through, nor the host while the room is too full.
func test_a_party_picks_its_fight() -> void:
	var g := _screen({"party": true, "host": false, "mine": 0})
	var picks := []
	g.voted.connect(func(i): picks.append(i))
	g._press(2)
	t.eq([g.mine, picks], [2, [2]], "his pick: the third")
	t.eq(String((g.cards[2].go as Button).text), Loc.t("Your pick"), "and the card says so")
	g.set_votes([["Ann"], [], ["Bob", "Cy"]], 2)
	var chips: Array = (g.cards[2].chips as Node).get_children()
	t.eq(chips.size(), 3, "the party's pick and the two for it")
	var went := []
	g.chosen.connect(func(i): went.append(i))
	g._go(2)
	_key(g, "ui_accept")
	t.check(went.is_empty() and not g.done, "a guest leads nobody through")
	await _gone(g)
	var h := _screen({"party": true, "host": true, "lead_block": "Too many"})
	h._press(1)
	t.check(h.mine == 1 and not h.done, "too many in the room: his pick is a pick, the party is not led through")
	h._go(0)
	t.check(not h.done, "not even with the keys")
	await _gone(h)

## Every one of the party sees what each of them is for, and who is still choosing (user: "I want everyone to see, at every stage's
## choice, what each player voted for, and not only THE PARTY'S PICK"); a guest is told it with the picks, made safe.
func test_everyone_sees_each_ones_vote() -> void:
	var g := _screen({"party": true, "host": false, "mine": 0})
	g.set_votes([["Ann"], [], ["Bob", "Cy"]], 2, [["Ann", 0], ["Bob", 2], ["Cy", 2], ["Dio", -1]])
	var line := g.find_child("GateVotes", true, false) as Label
	t.check(line != null and line.text == Loc.t("Still choosing: %s") % "Dio", "one short line: only who is still choosing (%s)" % (line.text if line else "none"))
	t.check(line != null and line.get_combined_minimum_size().y < 24.0, "and it is small")
	var on_cards: Array = [0, 1, 2].map(func(j): return (g.cards[j].chips as Node).find_children("*", "Label", true, false).map(func(l): return String(l.text)))
	t.check(on_cards[0].has("Ann") and on_cards[2].has("Bob") and on_cards[2].has("Cy"), "each vote is a small name on its card (%s)" % str(on_cards))
	g.set_votes([["Ann"], [], ["Bob", "Cy", "Dio"]], 2, [["Ann", 0], ["Bob", 2], ["Cy", 2], ["Dio", 2]])
	t.eq(line.text, Loc.t("Everyone has voted"), "all in")
	var lead := g.find_child("PartyLeader", true, false)
	t.check(lead != null and (lead.find_children("*", "Label", true, false)[0] as Label).text.contains("3 of 4"), "the party's pick says how many of them are for it")
	var seen := YardPlay.clean_picks({"v": [["Ann"], [], ["Bob"]], "l": 2, "r": [["Ann", 0], ["Bob", 2], ["Dio", -1], ["X", 99], "junk"]})
	t.eq(seen.r, [["Ann", 0], ["Bob", 2], ["Dio", -1], ["X", YardPlay.MOST_FIGHTS - 1]], "a guest's copy: names and fights made safe, junk dropped")
	await _gone(g)

## The host's own pick on a card is the way through for the party: no button of its own for it any more.
func test_the_hosts_pick_leads_the_party() -> void:
	var h := _screen({"party": true, "host": true})
	t.check(h.find_children("*", "Button", true, false).all(func(b): return String(b.text) != "Lead the party through"), "no button to lead the party through")
	t.eq(String((h.cards[0].go as Button).text), Loc.t("Fight"), "his cards say Fight, as they do when alone")
	var picks := []
	var went := []
	h.voted.connect(func(i): picks.append(i))
	h.chosen.connect(func(i): went.append(i))
	_key(h, "ui_right")
	_key(h, "ui_accept")
	t.eq(picks, [1], "his pick is told")
	t.check(h.done, "and the party goes through the gate")
	var t0 := Time.get_ticks_msec()
	while went.is_empty() and Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame
	t.eq(went, [1], "to the second card's fight")
	await _gone(h)
	var g := _screen({"party": true, "host": false})
	t.eq(String((g.cards[0].go as Button).text), Loc.t("Pick this fight"), "a guest's card is still a pick, no more")
	await _gone(g)

func test_majority_changes_the_departure_preview_without_changing_the_host_vote() -> void:
	var holder := Control.new()
	add_child(holder)
	var offers := [
		{"bout": 9, "kind": "ladder", "evolution": true, "arena": "twilight_forest"},
		{"bout": 9, "kind": "crowd", "evolution": true}
	]
	var h := GateScreen.open(holder, offers, 9, 3, {"party": true, "host": true, "previews": false})
	var votes := []
	var through := []
	h.voted.connect(func(i): votes.append(i))
	h.chosen.connect(func(i): through.append(i))
	h.refresh = func(g): g.set_votes([["Bob", "Cy"], ["Ann"]], GateChoice.majority([1, 0, 0], 2))
	h._press(1)
	t.eq(h.sheet.court.text, Loc.t("Twilight Forest"), "departure shows the arena which won the vote")
	t.check(h.cards[0].detail.visible and not h.cards[1].detail.visible, "the prize belongs to the winning fight")
	t.eq([h.at, h.mine, votes], [0, 1, [1]], "focusing the winner never casts another vote")
	var start := Time.get_ticks_msec()
	while through.is_empty() and Time.get_ticks_msec() - start < 3000:
		await get_tree().process_frame
	t.eq(through, [1], "the final tally still receives the original host vote")
	await _gone(h)

## The party's picks at the host's: each one's the card he picked last; a pick that is not a card
## is none.
func test_the_hosts_tally_of_the_picks() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "yard", "role": "host", "headless": true, "name": "Ann", "seed": 1, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}, "peers": [{"id": 2, "name": "Bob", "loadout": {"main": "axe"}}]})
	await get_tree().physics_frame
	var n: int = m.yard.board_texts_now.size()
	t.eq(m.yard.stands(), [-1, -1], "nobody's pick yet")
	m.yard.take_pick(2, 1)
	t.eq(m.yard.stands(), [-1, 1], "Bob picked the second on his cards")
	m.yard.take_pick(2, "1")
	t.eq(m.yard.stands(), [-1, -1], "a pick that is not a number is none")
	m.yard.take_pick(2, n)
	t.eq(m.yard.stands()[1], -1, "nor one past the cards")
	m.yard.take_pick(2, NAN)
	t.eq(m.yard.stands()[1], -1, "nor nothing at all")
	m.yard.take_pick(2, n - 1)
	var bob = m.humans().filter(func(e): return e.kind == "remote")[0]
	for i in 3:
		await get_tree().physics_frame
	t.eq(m.yard.stands()[1], n - 1, "the last card: his pick, where he stands in the yard notwithstanding (%s)" % str(bob.f.torso.global_position))
	var names: Array = m.yard.pick_names()
	t.check((names[n - 1] as Array).has("Bob"), "his name on it: %s" % str(names))
	m.queue_free()
	await get_tree().physics_frame

## What a guest is told of the gate's fights and of the party's picks, made safe.
func test_the_gate_from_the_wire_is_made_safe() -> void:
	var gi := YardPlay.clean_gate({"s": 1e9, "l": -3, "b": [[3, "ladder"], [1e9, "crowd"], ["x", "other"], [2, "dragon"], [5, "other"]]})
	t.eq(gi.get("b", []), [{"bout": 3, "kind": "ladder"}, {"bout": Ladder.BOUTS.size(), "kind": "crowd"}], "bouts as bouts, kinds as kinds, three fights at most")
	t.eq([int(gi.s), int(gi.l)], [Ladder.BOUTS.size(), 1], "the stage and the time round in bounds")
	t.eq(YardPlay.clean_gate({"b": []}), {}, "nothing to choose: nothing")
	t.eq(YardPlay.clean_gate("x"), {}, "not a gate: nothing")
	var pk := YardPlay.clean_picks({"v": [["[b]Ann[/b]", "B", "C", "D", "E"], "x", []], "l": 40})
	t.eq((pk.v[0] as Array).size(), Net.CAMPAIGN_PLAYERS, "no more names than a party holds")
	t.check(not String(pk.v[0][0]).contains("["), "a name as a name: %s" % str(pk.v[0][0]))
	t.eq(pk.v[1], [], "a card's names that are not a list: none")
	t.eq(int(pk.l), YardPlay.MOST_FIGHTS - 1, "the card they are led to is a card")
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "yard", "role": "guest", "headless": true, "seed": 1, "decrees": [], "hazards": []})
	var told := []
	m.gate_picks.connect(func(): told.append(true))
	m.guest_message("yard_next", {"t": "B|X", "o": ["B|PVGNA 3\nF|Recruit"], "g": {"s": 3, "l": 1, "b": [[3, "ladder"]]}})
	t.eq(m.yard.gate_info.get("b", []), [{"bout": 3, "kind": "ladder"}], "the guest knows the fights on offer")
	m.guest_message("gate_picks", {"v": [["Ann"], ["Bob"]], "l": 1})
	t.eq([m.yard.picks_seen.get("l"), told], [1, [true]], "and the party's picks, his cards told")
	m.queue_free()
	await get_tree().physics_frame

func test_early_accept_never_reveals_departing_cards_again() -> void:
	var holder := Control.new()
	add_child(holder)
	holder.size = Vector2(1600, 900)
	var gate := GateScreen.open(holder, GateChoice.offers(3, 7, []), 3, 1, {"previews": false})
	var choices := []
	gate.chosen.connect(func(i): choices.append(i))
	for i in 8:
		await get_tree().process_frame
	gate._press(0)
	gate._press(1)
	var last := [1.0, 1.0, 1.0]
	var reappeared := false
	for i in 72:
		await get_tree().process_frame
		for j in range(1, gate.cards.size()):
			var alpha: float = gate.cards[j].panel.modulate.a
			reappeared = reappeared or alpha > float(last[j]) + 0.0001
			last[j] = alpha
	t.check(not reappeared, "departing cards only fade out during a quick choice")
	t.eq(choices, [0], "early accept launches only the first selection")
	holder.queue_free()
	await get_tree().process_frame

func test_route_rebuilds_for_each_campaign_length_and_lap() -> void:
	var route := GateScreen.Journey.Route.new()
	var bounds := Rect2(479, 34, 1100, 471) # Between the side cloth, frame and party votes.
	for total in [Ladder.BOUTS.size(), Edition.DEMO_STAGES]:
		route.configure(1, total)
		t.eq(route.stops.size(), total, "one stop per campaign stage")
		t.eq(route.bosses.size(), 2 if total == Edition.DEMO_STAGES else 16, "only boss stages have buildings")
		t.eq(route.bosses[-1], total, "the last fortress ends this edition's route")
		var stops := route.stops.duplicate()
		var seen := []
		for n in range(1, total + 1):
			route.configure(n, total)
			t.eq(route.bosses.has(n), GateChoice.boss_bout(n), "boss status for stage %d" % n)
			t.eq(route.current_stop, stops[n - 1], "flag advances along the same road")
			t.check(not seen.has(route.current_stop), "a distinct stop for each fight")
			seen.append(route.current_stop)
			var banner := route.banner_rect()
			t.check(bounds.encloses(banner), "banner stays on the parchment at stage %d" % n)
			var clear := true
			for pin in stops:
				if banner.grow(6).has_point(pin):
					clear = false
					break
			t.check(clear, "banner leaves stage markers clear at %d" % n)
		route.configure(total + 1, total)
		t.eq(route.current_stop, stops[-1], "the ending cannot overflow the map")
		route.configure(1, total)
		t.eq(route.current_stop, stops[0], "a fresh lap starts at the first stop")
	route.free()

func test_journey_follows_the_selected_court_and_counts_waves() -> void:
	var holder := Control.new()
	holder.size = Vector2(1067, 600)
	add_child(holder)
	var offers := [
		{"bout":9, "kind":"ladder", "evolution":true},
		{"bout":10, "kind":"crowd", "evolution":true},
		{"bout":13, "kind":"other", "evolution":true, "arena":"twilight_forest"}
	]
	var g := GateScreen.open(holder, offers, 9, 1, {"previews":false})
	for i in 5:
		await get_tree().process_frame
	var marker := g.sheet.landmark.region
	var flag := g.sheet.route.current_stop
	t.eq(g.sheet.court.text, Loc.t(ArenaMap.COLOSSEUM_NAME), "the first card uses the campaign default")
	_key(g, "ui_right")
	_key(g, "ui_right")
	t.check(g.sheet.landmark.region != marker, "the map swaps the illustrated building for trees")
	t.eq(g.sheet.route.stage, 9, "the offered fight 13 still advances stage 9")
	t.eq(g.sheet.route.current_stop, flag, "browsing changes only the venue, never the flag")
	t.eq(g.sheet.court.text, Loc.t("Twilight Forest"), "the map follows the highlighted offer, not the stage")
	var detail: Control = g.cards[2].detail
	var unit := YardPlay.foe_label({"beast":"hyena"})
	t.eq(g.cards[2].panel.find_child("RosterTotal", true, false).text, unit + " ×3", "one total includes both waves")
	t.check(not detail.find_children("*","Label",true,false).any(func(l): return l.text.contains(unit)), "enemy names never repeated on the standard")
	for i in 3:
		t.eq(g.cards[i].go.is_visible_in_tree(), i == 2, "only the selected fight can be launched from the banner")
		t.eq(g.cards[i].detail.is_visible_in_tree(), i == 2, "only the selected reward is visible")
	_key(g, "ui_left")
	t.eq(g.sheet.landmark.region, marker, "the previous arena returns on going back")
	t.eq(g.sheet.court.text, Loc.t(ArenaMap.COLOSSEUM_NAME), "the previous court name returns with it")
	t.eq(g.cards[1].specs.size(), 3, "the crowd choice includes its extra fighter")
	await _gone(g)

func test_campaign_courts_have_distinct_map_illustrations() -> void:
	var marks := []
	var g := _screen()
	var maps := [ArenaMap.COLOSSEUM] + ArenaMap.MAPS.keys() + ArenaMap.Evolution.IDS
	for i in maps.size():
		var map_id: String = maps[i]
		g.sheet.choose((i+1)%3, map_id)
		var region := g.sheet.landmark.region
		t.check(not marks.has(region), "unique court engraving for %s" % map_id)
		t.check(Rect2(Vector2.ZERO, g.sheet.landmark.atlas.get_size()).encloses(region), "the engraving fits the atlas")
		marks.append(region)
	await _gone(g)

func test_larger_party_portraits_represent_each_unit_but_count_every_fighter() -> void:
	var holder := Control.new()
	holder.size = Vector2(1067, 600)
	add_child(holder)
	var offers := [
		{"bout": 43, "kind": "other", "arena": "frozen_lake", "evolution": true},
		{"bout": 59, "kind": "ladder", "evolution": true},
	]
	var g := GateScreen.open(holder, offers, 41, 4, {"previews": false, "party": true})
	var c: Dictionary = g.cards[0]
	t.eq(c.specs.size(), 6, "the four-player fight still contains all six opponents")
	t.eq(c.portrait_specs, [c.specs[0], c.specs[4]], "one real Murmillo and one real Archer, including the reinforcement")
	var line := YardPlay.foe_label({"e": "murmillo"})
	var archer := YardPlay.foe_label({"e": "sagittarius"})
	t.eq(c.specs.filter(func(s): return not s.late).size(), 4, "the actual first wave")
	t.eq(c.specs.filter(func(s): return s.late).size(), 2, "the actual second wave")
	t.eq(c.panel.find_child("RosterTotal", true, false).text, line + " ×4 · " + archer + " ×2", "the portrait caption lists all six")
	t.eq(c.detail.find_child("MoreFoes", true, false), null, "every unit type is represented")
	var legion: Dictionary = g.cards[1]
	t.eq(legion.portrait_specs, [legion.specs[0], legion.specs[1], legion.specs[2], legion.specs[5]], "the fourth distinct fighter in The Legion is represented")
	g._focus(1)
	g._hover(0, true)
	t.eq(g.at, 1, "crossing another portrait to reach the fight button keeps the current pick")
	await _gone(g)

func test_large_force_selection_prefers_rivals_and_bosses_without_dropping_named_units() -> void:
	var ids := [0, 1, 2, 3, 4, 5]
	var units := [
		{"e": "murmillo"}, {"e": "murmillo", "rival": {"name": "Cassia"}},
		{"e": "champion", "title": "A"}, {"e": "champion", "title": "B"},
		{"beast": "wolf"}, {"beast": "lion", "boss": true}
	]
	var pick := GateScreen.portrait_selection(units, ids)
	t.eq(pick.actors, [1, 5, 2, 3], "the rival stands for their class and the boss is visible before ordinary units")
	t.eq(pick.missing, 1, "only the entirely unrepresented wolf is absent")
	t.eq(GateScreen.portrait_selection(units.slice(0, 3), ids.slice(0, 3)).actors, [0, 1, 2], "three or fewer show every individual")

func test_every_authored_roster_preserves_its_types_and_wave_counts() -> void:
	for stage in range(1, Ladder.BOUTS.size()+1):
		for players in range(1, Net.CAMPAIGN_PLAYERS+1):
			for crowd in ([false, true] if GateChoice.crowd_ok(stage) else [false]):
				var data := Data.stage(stage, players, stage, crowd)
				var all: Array = data.rounds[0] + data.late
				var whole := all.duplicate(true)
				var pick := GateScreen.portrait_selection(all, all)
				t.eq(pick.missing, 0, "no authored enemy class is lost at bout %d" % stage)
				t.eq(all, whole, "the actual roster is untouched")
				t.check(pick.actors.size() <= GateScreen.MOST_SHOWN, "one gallery group at most")
				for f in all:
					t.check(pick.actors.has(f), "a view of each authored enemy kind at bout %d" % stage)


func test_gate_shows_each_fact_once_and_never_marks_an_empty_vote() -> void:
	for party in [false, true]:
		var g := _screen({"party":party, "host":not party})
		if party:
			g.set_votes([[], [], []], 0, [["Brutus",-1], ["Cassia",-1]])
			t.check(g.find_child("PartyLeader",true,false) == null, "the fallback index is not a vote")
			t.eq(g.votes_row.text, Loc.t("Still choosing: %s") % "Brutus, Cassia", "no second heading for party votes")
		for i in g.cards.size():
			var texts := []
			for label in g.find_children("*", "Label", true, false):
				if label.is_visible_in_tree() and not label.text.is_empty():
					texts.append(label.text)
			t.eq(texts.count(Loc.t(ArenaMap.name_of(g.cards[i].arena_id))), 1, "one selected arena name")
			t.eq(texts.count((Loc.t("Stage %d") % 3) + " / %d" % Ladder.BOUTS.size()), 1, "one progress line")
			t.check(not texts.has("III") and not texts.has("×2"), "no repeated stage number or second multiplier on the total prize")
			t.check(g.find_child("GateRoute",true,false) == null, "no flavour title for the selected offer")
			t.check(not texts.any(func(text): return text.contains("×1")), "no unit count of one")
			g.find_child("NextOffer",true,false).pressed.emit()
			t.eq(g.at, (i+1)%g.cards.size(), "cycle offers, including two in the same arena")
		g.find_child("PreviousOffer",true,false).pressed.emit()
		t.eq(g.at, g.cards.size()-1, "reverse the selection")
		await _gone(g)

func test_same_boss_in_two_arenas_names_the_opponent_once() -> void:
	var holder := Control.new()
	add_child(holder)
	var offers := [{"kind":"boss","bout":64,"arena":"dragon_lair","evolution":true}, {"kind":"boss","bout":64,"evolution":true}]
	var g := GateScreen.open(holder, offers, 64, 1, {"previews":false})
	var boss := String(g.cards[0].roster)
	var first := g.sheet.landmark.region
	for i in 2:
		g._focus(i, false)
		t.eq(g.sheet.court.text, boss, "one shared enemy above both options")
		t.eq(g.find_children("*","Label",true,false).filter(func(l): return l.text == boss).size(), 1, "no repeated enemy name")
		t.eq(g.cards[i].panel.find_child("ArenaTitle",true,false).text, Loc.t(ArenaMap.name_of(g.cards[i].arena_id)), "each card names the actual difference")
	t.check(first != g.sheet.landmark.region, "the illustration still follows the choice")
	await _gone(g)

## Closing takes the cards out of the tree at once (Menu._gate_shut). Esc asked them for their viewport after that, and the game stopped on it.
func test_escape_in_the_campaign_yard_goes_back_to_it() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.start({"mode": "yard", "seed": 7})
	for i in 600:
		if menu.in_yard():
			break
		await get_tree().process_frame
	t.check(menu.in_yard(), "in the campaign's yard")
	for key in [KEY_ESCAPE, KEY_ESCAPE]:
		menu._gate_open()
		t.eq(menu.screen, "gate_cards", "the next fight's cards are up")
		var press := InputEventKey.new()
		press.keycode = key
		press.physical_keycode = key
		press.pressed = true
		get_viewport().push_input(press)
		t.check(menu.gate_screen == null, "Esc puts the cards away")
		t.check(menu.pause_layer == null, "and the same press opens nothing else")
		t.check(menu.in_yard() and not menu.visible, "back in the yard")
		await get_tree().process_frame
		await get_tree().process_frame
	menu.queue_free()
	await get_tree().process_frame
