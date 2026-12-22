extends Node
## Integration coverage for run isolation, cards, warning timing and authoritative payout.
const Vote := preload("res://scripts/game/centre_vote.gd")
const Pace := preload("res://scripts/game/campaign_pace.gd")
const Receipts := preload("res://scripts/game/evolution_receipts.gd")
var t

func test_all_routes_keep_one_of_every_bout_and_an_optional_centre() -> void:
	Save.new_rules(true)
	var maps := {}
	for draw in range(1, 9):
		var won := []
		Save.data.evolution_run = draw
		Save.data.gate_won = won
		for st in range(1, 65):
			var cards := GateChoice.at(st, false)
			t.eq(cards, GateChoice.at(st, false), "preview is stable after reopening")
			var slot := ceili(st / 4.0) * 4
			t.eq(GateChoice.next_boss(st, false), GateChoice.at(slot, false)[0].bout, "yard follows the drawn boss")
			t.check(not cards.is_empty() and cards.size() <= 3, "a playable gate")
			t.eq(cards[0].get("ring_offer", false), st in [49, 53], "available twice only")
			t.check(cards.any(func(c): return not c.has("arena")), "original court always available")
			for card in cards:
				t.check(not won.has(card.bout), "no repeat before the new lap")
				t.eq(GateChoice.boss_bout(card.bout), st % 4 == 0, "boss schedule is stable")
				if card.has("arena"):
					maps[card.arena] = true
				if card.get("ring_offer", false):
					t.eq(card.kind, "ladder", "the crowd card cannot pay the challenge")
			if st == 64:
				t.eq(cards.size(), 2, "dragon has an accessible alternate court")
				t.check(cards.all(func(c): return c.bout == 64), "both fight the dragon")
			won.append(int(cards[(st + draw) % cards.size()].bout))
		won.sort()
		t.eq(won, range(1, 65), "all authored opponents remain")
	t.check(not maps.has("ruined_temple"), "new campaign offers use the original temple")
	for arena_id in GateChoice.COURTS + ["dragon_lair"]:
		t.check(maps.has(arena_id), "court reached: " + str(arena_id))

func test_warning_gives_time_and_never_delays_a_clear() -> void:
	var p := Pace.new()
	p.begin(29, 0.0)
	t.check(not p.due(1, false, true), "early injury")
	t.check(p.alerted, "an early injury warns immediately without advancing the entrance")
	t.eq(p.deadline, 5.0, "minimum")
	t.check(not p.due(2, true, false), "clear needs a warning")
	t.check(p.alerted and p.due(3, true, false), "a clear expedites entry")
	p.begin(29, 0.0)
	t.check(not p.due(7, false, true) and p.alerted, "example at seven seconds")
	t.check(p.due(8, false, false), "two doctors arrive together")
	t.eq(p.take(8, 2), 2, "together")
	p.begin(29, 0.0)
	t.check(not p.due(14, false, false) and p.alerted, "backup cue")
	t.check(p.due(15, false, false), "hard deadline")
	p.begin(43, 0.0)
	t.check(p.due(12, false, false), "first entry")
	t.eq(p.take(12, 2), 1, "one at a time")
	t.check(not p.due(12.5, true, false) and p.due(14, true, false), "no second opening too soon")
	p.begin(49, 0.0)
	t.check(not p.due(8.9, false, false) and p.due(9.0, false, false), "original time")

func test_solo_melee_waits_for_room_without_retracting_a_cue() -> void:
	var p := Pace.new()
	for bout in [46, 58]:
		p.begin(bout, 0.0, 1)
		t.check(not p.due(12.0, false, true, false, 2), "two active foes")
		t.check(not p.due(21.0, false, false, false, 2) and not p.alerted, "avoid a three-way pileup")
		t.check(not p.due(21.01, false, false, false, 1) and p.alerted, "a free place gives a warning")
		t.check(p.due(22.0, false, false, false, 2), "never withdraw an announced entrant")
		p.take(22.0, 2)
		t.check(not p.due(36.0, false, false, false, 2) and not p.alerted, "second responder also waits")
		t.check(not p.due(36.01, true, false, false, 0) and p.alerted, "clearing starts the cue")
		t.check(p.due(37.0, true, false, false, 0), "no missed second entry")
	p.begin(58, 0.0, 0)
	t.check(p.due(16.0, false, false, false, 3), "party capacity untouched")

func test_solo_melee_pairs_react_once_and_warn_for_each_entrant() -> void:
	var p := Pace.new()
	for bout in [46, 58]:
		var first := 28.0 if bout == 46 else 30.0
		var second := first + (4.0 if bout == 46 else 5.0)
		p.begin(bout, 20.0, 1)
		t.check(not p.due(21, false, true) and not p.alerted, "an early wound is remembered without a premature cue")
		t.eq(p.deadline, first, "response floor from the start of this bout")
		t.check(not p.listens_for_hurt(), "do not re-arm on a persistent injury")
		t.check(not p.due(first - 1.0, false, false) and p.alerted, "first cue")
		t.check(p.due(first, false, false) and p.take(first, 2) == 1, "one first responder")
		t.check(not p.due(first + 1.0, false, true) and not p.alerted, "another wound cannot collapse the gap")
		t.eq(p.deadline, second, "full spacing while occupied")
		t.check(not p.due(second - 1.0, false, false) and p.alerted, "second cue")
		t.check(p.due(second, false, false) and p.take(second, 1) == 1, "second responder")
		p.begin(bout, 0.0, 1)
		t.check(not p.due(14, false, false) and p.alerted and p.due(15, false, false), "unchanged deadline if nobody calls")
	p.begin(46, 0.0, 1)
	t.check(not p.due(1, true, false) and p.alerted and p.due(2, true, false), "clear still speeds the first entry")
	t.eq(p.take(2, 2, true), 1, "staged first fighter")
	t.check(not p.due(7, false, false, true) and not p.alerted, "no cue while the first responder is still building")
	t.check(not p.due(8, false, false) and p.deadline == 12.0, "measure from arrival on the sand")
	p.begin(29, 0.0, 1)
	t.check(not p.due(1, false, true) and p.alerted and p.due(5, false, false), "unrelated solo pair keeps its original response")
	t.eq(p.take(5, 2), 2, "both doctors still enter together")

func test_duo_waves_remember_injury_and_time_each_horn() -> void:
	var p := Pace.new()
	for bout in [38,58]:
		p.begin(bout, 20.0, 2)
		var first := 32.0 if bout == 38 else 30.0
		t.check(not p.due(21.0, false, true, false, 3) and not p.alerted, "early injury does not announce early")
		t.eq(p.deadline, first, "measured from the start of the bout")
		t.check(not p.due(first - 1.0, false, false, false, 3) and p.alerted, "one second of warning")
		t.check(p.due(first, false, false, false, 3), "no solo active limit")
		t.eq(p.take(first, 1 if bout == 38 else 2), 1, "one arrival")
		if bout == 58:
			t.check(not p.due(first + 4, false, true) and p.alerted, "second horn")
			t.check(p.due(first + 5, false, false), "second brute arrives")
	p.begin(63, 0.0, 2)
	t.check(not p.due(11, false, true) and p.alerted and p.due(12, false, false), "first guard unchanged")
	t.eq(p.take(12, 2), 1, "one at a time")
	t.check(not p.due(13, false, false) and p.alerted and p.due(14, false, false), "original two second spacing")
	p.begin(58, 0.0, 2)
	t.check(not p.due(12, false, true) and p.due(13, false, false), "wound after floor")
	t.eq(p.take(13, 2, true), 1, "first fighter staged")
	t.check(not p.due(16, false, false, true), "still building")
	t.check(not p.due(17, false, false) and p.deadline == 22.0, "gap from actual arrival")
	t.check(not p.due(17.1, true, false) and not p.alerted, "a clear accelerates entry")
	t.check(not p.due(18, true, false) and p.alerted and p.due(19, true, false), "clear keeps horn and two-second minimum")
	for seats in [0,3,4]:
		p.begin(58, 0.0, seats)
		t.check(not p.due(1.0, false, true) and p.alerted and p.due(5.0, false, false), "ordinary group timing")
		t.eq(p.take(5.0, 2), 2, "unmodified group still arrives together")

func test_duo_wave_uses_selected_encounter_and_preserves_fighters() -> void:
	for trial in [[38,4],[58,5],[63,4]]:
		var m := Match.new()
		add_child(m)
		m.setup({"mode":"campaign","stage":int(trial[0])-1,"bout":trial[0],"role":"host","coop":true,"headless":true,
			"evolution":true,"peers":[{"id":2,"name":"Friend"}],"decrees":[],"hazards":[]})
		m.set_physics_process(false)
		if trial[0] in [38, 58]:
			t.eq(m.enemies().size(), 2, "two initial opponents")
			m.time = 5.0
			m._check_round(Match.TICK)
			t.check(m._party_reserve.get("warned", false) and not m.over, "third fighter announced")
			m.time = 6.0
			m._check_round(Match.TICK)
			t.check(m._party_reserve.is_empty() and m.enemies().size() == 3, "third arrives once")
			t.eq(m.late_at, 15.0, "the reserve did not trigger a call for help")
		m.time = 15.0 if trial[0] != 63 else 12.0
		m._check_round(Match.TICK)
		if trial[0] != 38:
			t.check(not m.over and m.late_wave.size() == 1, "still waiting for the second fighter")
			m.time += 2.0
			m._check_round(Match.TICK)
			if trial[0] == 58:
				t.eq(m.late_wave.size(), 1, "still separated after two seconds")
				m.time += 3.0
				m._check_round(Match.TICK)
		t.check(not m.over and m.late_wave.is_empty() and m.enemies().size() == trial[1], "original roster fights at %d" % trial[0])
		m.free()

func test_gate_sequence_label_requires_multiple_arrivals() -> void:
	var previous := Loc.code()
	for language in Loc.LANGS:
		Loc.apply(language[0])
		for bout in Pace.STAGGERED:
			var label := "A second wave" if bout in [51, 55, 59] else "Reinforcements arrive in sequence"
			var offer := {"bout": bout, "evolution": true}
			var tags := GateScreen.tags_of(offer, [{"spec": {}, "late": true}])
			t.eq(tags, [Loc.t(label)], "%s gate preview of bout %d" % [language[0], bout])
	Loc.apply(previous)

func test_guest_localizes_authoritative_centre_clock_and_wave_notice() -> void:
	var previous := Loc.code()
	var host := Match.new()
	var guest := Match.new()
	host.role = "host"
	guest.role = "guest"
	for m in [host, guest]:
		m.mode = "campaign"
		m.evolution = true
	guest.pace.marker = MeshInstance3D.new()
	guest.add_child(guest.pace.marker)
	Loc.apply("fr")
	var overload_was := Net.overload_on
	Net.overload_on = false  # Keep machine-dependent load notes out of the clock samples.
	host.pace.ring = true
	host.pace.advance(3.25, true)
	var french := host.fight_status()
	t.check(french.begins_with("◆ " + Loc.t("Hold the centre")), "host keeps the local caption")
	var timer := host.fight_status(true)
	host.pace.advance(1.0, false)
	var outside := host.fight_status(true)
	host.pace.advance(9.0, true)
	var complete := host.fight_status(true)
	host.pace.advance(10.0, false)
	host.pace.alerted = true
	var wave := host.fight_status(true)
	Net.overload_on = overload_was
	t.eq(guest.fight_status(), "", "no status before the first update")
	for language in Loc.LANGS:
		Loc.apply(language[0])
		guest.guest_message("fstat", timer)
		t.eq(guest.fight_status(), "◆ %s   3.2 / 12 s   ·   17 s" % Loc.t("Hold the centre"), "host clock in %s" % language[0])
		guest.guest_message("fstat", wave)
		t.eq(guest.fight_status(), Loc.t("Reinforcements at the gate"), "incoming wave in %s" % language[0])
	Loc.apply("ja")
	guest.guest_message("fstat", timer)
	t.check(guest.pace.marker.visible and not guest.pace.ring, "only the visual marker follows the wire")
	guest.guest_message("fstat", outside)
	t.check(guest.fight_status().begins_with("◇ " + Loc.t("Hold the centre")), "outside the ring")
	guest.guest_message("fstat", complete)
	t.check(guest.fight_status().begins_with("✓ " + Loc.t("Hold the centre")), "completed ring")
	guest.guest_message("fstat", wave)
	t.check(not guest.pace.marker.visible, "the wave replaces a finished ring")
	guest.guest_message("fstat", wave + " · note")
	t.eq(guest.fight_status(), Loc.t("Reinforcements at the gate") + " · note", "preserve the host's load note")
	guest.guest_message("fstat", french)
	guest.guest_message("fstat", null)
	guest.guest_message("fstat", {"version": 99})
	t.eq(guest.fight_status(), french, "legacy host caption survives invalid packets")
	guest.guest_message("fstat", timer + "x".repeat(500))
	t.check(guest.fstat.length() == 120 and guest.fight_status().length() <= 120, "bounded on receipt and display")
	guest.guest_message("fstat", "")
	t.check(guest.fight_status() == "" and not guest.pace.marker.visible, "an empty update clears the caption and marker")
	guest.evolution = false
	guest.guest_message("fstat", wave)
	t.eq(guest.fight_status(), wave, "other modes retain their original status format")
	Loc.apply(previous)
	guest.free()
	host.free()

func test_bonus_is_optional_proportional_capped_and_separate_from_victory() -> void:
	var p := Pace.new()
	t.eq(p.bonus(400), 0, "off by default")
	p.ring = true
	t.eq(p.bonus(400), 0, "no time zero")
	p.advance(4.0, false)
	p.advance(6.0, true)
	t.eq(p.bonus(400), 60, "early win")
	p.advance(4.0, false)
	p.advance(5.99, true)
	p.advance(0.01, false)
	p.advance(30.0, true)
	t.eq(p.bonus(400), 0, "no credit after twenty")
	p.court_fault = true
	t.eq(p.bonus(400), 60, "court failure preserves the promised extra upon victory")
	var q := Pace.new()
	q.ring = true
	for i in 2400:
		q.advance(1.0 / 120.0, i % 5 < 3)
	t.eq(q.bonus(400), 60, "exact twelve at physics precision")
	t.check(not Pace.can_offer(49, {"kind":"crowd"}), "never double")
	t.check(not Pace.can_offer(49, {"kind":"ladder", "arena":"marsh"}), "safe court only")

func test_vote_requires_same_roster_same_ticket_and_unanimity() -> void:
	var v := Vote.new()
	v.begin(42, [3, 5], 1000, {"stage":49})
	v.reply(3, {"ticket":41, "accept":true})
	v.reply(5, {"ticket":42, "accept":true})
	v.reply(5, {"ticket":42, "accept":false})
	t.eq(v.result(1050, [3, 5]), 0, "ignore stale and double votes")
	v.reply(3, {"ticket":42, "accept":true})
	t.eq(v.result(1051, [3, 5]), 1, "unanimous")
	t.eq(v.result(1051, [3, 6]), -1, "a substitute never inherits a vote")
	t.eq(v.result(1051, [3]), -1, "disconnect defaults to ordinary fight")
	t.eq(v.result(11000, [3, 5]), -1, "timeout")

func test_party_profiles_and_restore_revision_do_not_leak() -> void:
	t.check(not Save.evolution_active(), "old profile uses classic")
	Save.new_rules(true)
	var solo := Save.evolution_run()
	Save.set_value("story", {"stage": 2})
	Save.coop_open(111)
	Save.box_begin({}, "coop", 111)
	Save.new_rules(true, true)
	Save.set_value("coop_story", {"stage": 3})
	Save.set_value("personal_story", {"trophies": [4]})
	CampaignRun.begin("legionary", true)
	Save.set_value("coop_checkpoint", 5)
	CampaignRun.keep(true)
	Save.erase("coop_story")
	Save.erase("personal_story")
	t.eq(CampaignRun.fall_back(true), 5, "restore")
	t.eq(Save.evolution_revision(true), 1, "new revision")
	t.eq(Save.get_value("coop_story").stage, 3, "invitation restored")
	t.eq(Save.get_value("personal_story").trophies, [4], "trophy restored")
	Save.box_end()
	Save.coop_open(222)
	t.check(not Save.evolution_active(true), "independent party")
	Save.coop_open(111)
	t.check(Save.evolution_active(true), "other party intact")
	t.eq(Save.evolution_run(), solo, "solo id")
	t.eq(Save.get_value("story").stage, 2, "solo story")
	t.eq(Save.evolution_revision(), 0, "no revision leak")

func test_campaign_match_actually_staggers_the_second_wave() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "stage":41, "bout":43, "headless":true, "evolution":true, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	t.eq(m.late_wave.size(), 2, "two archers")
	m.time = 11.0
	m._check_round(Match.TICK)
	t.check(m.pace.alerted and not m.over, "warning before the gate opens")
	m.time = 12.0
	m._check_round(Match.TICK)
	t.eq(m.late_wave.size(), 1, "exactly one arrival")
	m.enemies().map(func(e): e.beaten = true)
	m.time = 13.0
	m._check_round(Match.TICK)
	t.check(not m.over and m.late_wave.size() == 1, "do not win in the gap")
	m.time = 14.0
	m._check_round(Match.TICK)
	t.check(not m.over and m.late_wave.is_empty(), "last arrival")

func test_solo_host_uses_the_selected_bout_and_cannot_win_between_brutes() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "stage":57, "bout":58, "role":"host", "coop":true, "headless":true, "evolution":true, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	t.eq(m.late_wave.size(), 2, "both brutes reserved")
	t.eq(m.enemies().size(), 1, "first executioner alone")
	t.eq(m._party_reserve.spec.tactical_kind, "executioner", "second executioner still required")
	m.enemies()[0].beaten = true
	m.time = 2.0
	m._check_round(Match.TICK)
	t.check(m._party_reserve.warned and not m.over, "early clear accelerates the second executioner")
	m.time = 3.0
	m._check_round(Match.TICK)
	t.check(m.enemies().size() == 2 and m._party_reserve.is_empty(), "second executioner arrives before the brutes")
	m.time += Match.TICK
	m._check_round(Match.TICK)
	t.eq(m.late_at, 10.0, "bout 58 response at gate position 57")
	m.time = 9.0
	m._check_round(Match.TICK)
	t.check(m.pace.alerted and m.late_wave.size() == 2, "gate cue")
	m.time = 10.0
	m._check_round(Match.TICK)
	t.eq(m.late_wave.size(), 1, "first brute alone")
	for enemy in m.enemies():
		enemy.beaten = true
	m.time = 10.1
	m._check_round(Match.TICK)
	t.check(not m.over and not m.pace.alerted and m.late_at == 12.0, "fast clear still leaves two seconds between arrivals")
	m.time = 11.0
	m._check_round(Match.TICK)
	t.check(m.pace.alerted and not m.over and m.late_wave.size() == 1, "clear gives a second warning")
	m.time = 12.0
	m._check_round(Match.TICK)
	t.check(not m.over and m.late_wave.is_empty() and m.enemies().size() == 4, "all four authored foes joined")
	m.free()

func test_campaign_pairs_keep_original_entry_for_party_crowd_and_classic() -> void:
	for opts in [{"coop":true, "role":"host", "peers":[{"id":2, "name":"Friend"}]}, {"crowd":true}, {"evolution":false}]:
		var m := Match.new()
		add_child(m)
		opts.merge({"mode":"campaign", "stage":46, "bout":46, "headless":true, "evolution":true, "decrees":[], "hazards":[]})
		m.setup(opts)
		m.set_physics_process(false)
		t.eq(m.late_wave.size(), 2, "same authored second wave")
		m.time = 15.0
		m._check_round(Match.TICK)
		t.check(not m.over and m.late_wave.is_empty(), "both berserkers arrive together outside regular solo")
		m.free()

func test_bout_purse_adds_only_the_base_and_saves_before_report_once() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.new_rules(true)
	Save.set_value("stage", 49)
	CampaignRun.begin("legionary")
	menu.start({"mode":"campaign", "stage":49, "bout":49, "headless":true, "ring":true})
	var m: Match = menu.match_
	m.set_physics_process(false)
	t.check(m.evolution and m.pace.ring, "experiment opt-in wired through Menu")
	m.pace.advance(12, true)
	m.pace.advance(8, false)
	m._spawn_late()
	for e in m.enemies():
		e.beaten = true
	m._check_round(Match.TICK)
	t.check(m.over and m.result_saved, "synchronous result")
	t.eq(m.bout_purse.ring, roundi(0.15 * m.bout_purse.base), "single base share")
	t.eq(int(Save._read(Save.path).stage), 50, "durable before reading the report")
	var persisted: Dictionary = Save._read(Save.path)
	t.eq(int(persisted.evo_unread.stage), 49, "report survives a normal process restart")
	t.eq(int(BoutReport.clean(persisted.evo_unread.report).purse.ring), int(m.bout_purse.ring), "stored report preserves the bonus")
	var money := int(Save.get_value("coins"))
	menu._settle_evolution({"won":true, "stage":49, "pay":999})
	t.eq(int(Save.get_value("coins")), money, "second delivery never pays again")
	menu._end_match()
	menu.queue_free()
	await get_tree().process_frame

func test_interrupted_party_write_restores_original_box() -> void:
	Save.coop_open(223)
	Save.box_begin({"coins": 499}, "coop", 223)
	Save.accept_host_rules(true, 223, 7)
	Save.begin_result()
	Save.coop_restart(992)
	Save.box_begin({"coins": 150}, "coop", 992)
	var previous_path := Save.path
	Save.path = "user://no-such-evolution-save-directory/test.json"
	var committed := Save.commit_result()
	Save.path = previous_path
	t.check(not committed, "forced write failure was detected")
	t.eq(Save.box_run, 223, "rollback reopens the old room profile")
	t.eq(Save.evolution_revision(true), 7, "rollback restores the remote checkpoint revision")
	t.eq(Save.get_value("coins"), 499, "the old gladiator survived the failed transition")
	Save.set_value("coins", 500)
	t.eq(Save._read(Save.path).coop_profiles["223"].coins, 500, "the restored profile still points into the save")

func test_guest_receipt_is_saved_before_replay_and_scoped_to_attempt() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.box_begin({"coins": 150, "kit": {"bandage": 1}}, "coop", 223)
	Save.accept_host_rules(true, 223, 0)
	var guest := Match.new()
	add_child(guest)
	guest.evolution = true
	guest.role = "guest"
	guest.result_id = "223/1/4/4/0/1"
	guest.stage = 4
	guest.evolution_bout = 4
	menu.match_ = guest
	guest.campaign_decided.connect(menu._settle_evolution)
	guest.guest_evo_result({"id": "223/1/4/4/0/0", "won": true, "pay": 900})
	t.eq(Save.get_value("coins"), 150, "stale attempts pay nothing")
	var receipt := {"id": guest.result_id, "won": true, "pay": 50, "gear": {"kit": {"bandage": 2}}}
	guest.guest_evo_result(receipt)
	t.eq(Save.get_value("coins"), 200, "payout settles before end and replay")
	t.eq(Save.get_value("kit").bandage, 2, "equipment and payout settle together")
	t.eq(Save._read(Save.path).coop_profiles["223"].evo_guest_result_id, guest.result_id, "guest receipt is durable in the correct box")
	guest.guest_evo_result(receipt)
	t.eq(Save.get_value("coins"), 200, "reliable retransmission cannot pay twice")
	menu.match_ = null
	var recovered := {"id": "223/1/5/5/0/3", "won": true, "pay": 40, "stage": 5, "bout": 5, "lap": 1, "gear": {"kit": {"bandage": 3}}}
	t.check(menu._recover_evo_receipt(recovered), "a previously earned reward can apply with no active match")
	t.check(menu._recover_evo_receipt(recovered), "recovering the same receipt again acknowledges it")
	t.eq(Save.get_value("coins"), 240, "receipt recovery pays once")
	var older := {"id": "223/1/5/5/0/2", "won": true, "pay": 25, "stage": 5, "bout": 5, "lap": 1, "gear": {"kit": {"bandage": 1}}}
	t.check(menu._recover_evo_receipt(older), "a missing older payout can be recovered")
	t.eq(Save.get_value("coins"), 265, "a late unpaid attempt is granted exactly once")
	t.eq(Save.get_value("kit").bandage, 3, "older equipment cannot overwrite newer gear")
	Save.accept_host_rules(true, 223, 1)
	t.check(not menu._recover_evo_receipt(older), "a superseded checkpoint revision cannot pay")
	# A lap-one snapshot from a different visit must never be applied in lap two.
	CampaignRun.keep_own(5, 99, 1)
	Save.set_value("coins", 320)
	t.check(not CampaignRun.fall_back_own(5, 99, 2), "checkpoint identity includes the lap")
	t.check(menu._sync_evo_checkpoint([5, 99, 1, 1]), "a guest who missed the loss resyncs from the host's current checkpoint")
	t.eq(Save.get_value("coins"), 265, "restore applies the saved equipment and purse")
	Save.set_value("coins", 300)
	t.check(menu._sync_evo_checkpoint([5, 99, 1, 1]), "a duplicate restore marker can be received harmlessly")
	t.eq(Save.get_value("coins"), 300, "rejoining again cannot undo progress after the restore")
	menu.queue_free()
	await get_tree().process_frame

func test_host_receipt_recovery_survives_save_and_is_limited_to_its_guest() -> void:
	Save.coop_open(223)
	Save.begin_result()
	var packet := {"id": "223/1/4/4/0/1", "won": true, "pay": 40}
	Receipts.keep({"alice": packet}, 223, 0)
	t.check(Save.commit_result(), "committed alongside host settlement")
	Save.load_save()
	t.eq(int(Receipts.pending("alice", 223, 0).pay), 40, "disk reload recovers the unpaid purse")
	t.eq(Receipts.pending("another-alice", 223, 0), {}, "same display name with another identity cannot see it")
	t.eq(Receipts.pending("alice", 223, 1), {}, "previous checkpoint's payouts cannot be replayed")
	t.eq(Receipts.pending("alice", 224, 0), {}, "a different co-op run cannot see it")
	Receipts.acknowledge("another-alice", packet.id, 223, 0)
	t.check(not Receipts.pending("alice", 223, 0).is_empty(), "a different identity cannot acknowledge it")
	Receipts.acknowledge("alice", packet.id, 223, 0)
	t.eq(Receipts.pending("alice", 223, 0), {}, "only the owning guest advances the queue")
	var m := Match.new()
	add_child(m)
	m.pace.ring = true
	m.bout_purse = {"ring": 15}
	t.eq(m._settlement_packet({"fell": false}, {}, 115, true, true).pay, 115, "eligible starter receives challenge pay")
	t.eq(m._settlement_packet({"fell": false}, {}, 115, true, false).pay, 100, "late joiner receives regular pay")

func test_gate_flag_is_visual_only_and_expires() -> void:
	var court := Node3D.new()
	add_child(court)
	Pace.wave_flag(court, Vector3(-8, 0, 1))
	t.eq(court.get_child_count(), 1, "one warning")
	t.check(court.get_child(0) is MeshInstance3D, "visual only")
	for i in 125:
		await get_tree().physics_frame
	t.eq(court.get_child_count(), 0, "flag cleared")

func test_existing_party_and_unused_slots_retain_their_original_rules() -> void:
	var profile := {"coop_run": 3, "coop_stage": 1, "coop_slots": {"4": {"state": {"coop_stage": 1}}}}
	Save._mark_legacy_runs(profile)
	t.eq(profile.evolution, false, "solo original")
	t.eq(profile.coop_evolution, false, "old active group before first victory")
	t.eq(profile.coop_slots["4"].state.coop_evolution, false, "old inactive group before first victory")
	Save.data.merge(profile, true)
	Save.coop_open(4)
	t.eq(Save.get_value("coop_evolution"), false, "old party is never prompted into new rules")
	Save.coop_open(9)
	t.check(not Save.data.has("coop_evolution"), "a new party may choose")

func test_the_centre_choice_works_with_keyboard_or_controller() -> void:
	Save.new_rules(true)
	var holder := Control.new()
	add_child(holder)
	var screen := GateScreen.open(holder, GateChoice.at(49, false), 49, 1, {"previews": false})
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_C
	screen._unhandled_input(key)
	t.check(screen.ring_requested and screen.ring_switch.button_pressed, "keyboard opt in")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true
	screen._unhandled_input(pad)
	t.check(not screen.ring_requested and not screen.ring_switch.button_pressed, "pad opt out")
