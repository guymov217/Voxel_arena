extends Node

const Menu := preload("res://scripts/ui/menu.gd")
const Receipts := preload("res://scripts/game/evolution_receipts.gd")
var t

func _party() -> void:
	Save.box_begin({"coins": 150, "rep": 0, "missions": [{"id": "shove", "n": 0}, {"id": "fists", "n": 0}, {"id": "kill2", "n": 0}]}, "coop", 223)
	Save.accept_host_rules(true, 223, 0)

func test_delayed_boss_kill_and_completed_mission_are_all_credited_once() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party()
	var recent := {"id": "223/1/5/5/0/5", "stage": 5, "bout": 5, "lap": 1, "pay": 40, "won": true,
		"gear": {"kit": {"bandage": 3}}}
	var late := {"id": "223/1/4/4/0/4", "stage": 4, "bout": 4, "lap": 1, "pay": 20, "won": true,
		"gear": {"kit": {"bandage": 1}}, "credit": {"kills": 1, "missions": {"shove": 4, "kill": 1}}}
	t.check(menu._recover_evo_receipt(recent), "a newer regular victory settles")
	t.check(menu._recover_evo_receipt(late), "late boss victory settles")
	t.check(menu._recover_evo_receipt(late), "a duplicate is acknowledged")
	t.eq(Save.get_value("coins"), 235, "both purses and the completed mission pay once")
	t.eq(Save.get_value("rep"), 64, "two wins, boss bonus, one kill and the mission")
	t.eq(Save.get_value("kit").bandage, 3, "late credit cannot rewind newer stock")
	t.eq(Save.get_value("missions").filter(func(m): return m.id == "kill2")[0].n, 1, "no extra kills on retry")
	Save.box_end()
	menu.queue_free()
	await get_tree().process_frame

func test_same_name_guest_earns_their_own_boss_missions_and_rep() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party()
	var host := Match.new()
	add_child(host)
	host.setup({"mode": "campaign", "role": "host", "coop": true, "evolution": true,
		"headless": true, "stage": 4, "bout": 4, "result_id": "223/1/4/4/0/4", "name": "Same",
		"evo_skill_run": 223, "evo_skill_roster": {2: "guest"},
		"peers": [{"id": 2, "name": "Same", "loadout": {"main": "gladius"}}]})
	host.set_physics_process(false)
	var results := []
	host.campaign_decided.connect(func(r): results.append(r))
	var remote: Dictionary = host.humans()[1]
	host.mission_event("shove", 4, remote)
	host.mission_event("punch")
	var foe = host.enemies()[0].f
	foe.last_attacker = remote.f
	foe.die("test")
	host._credit_kill(foe, remote.f)
	host._credit_kill(foe, remote.f)
	await host._end(true, "", "", 20)
	var result: Dictionary = results[0]
	var receipt: Dictionary = result.earned_guest_receipts.guest
	t.eq(result.personal_kills, 0, "a shared name cannot give the host someone else's kill")
	t.eq(result.missions.get("punch"), 1, "host punch counted")
	t.check(not result.missions.has("shove"), "guest shoves stay personal")
	t.eq(result.report.rows.map(func(row): return row.name), ["Same", "Same #2"], "separate names in report")
	t.eq(receipt.credit.kills, 1, "multiple contacts report one kill")
	t.eq(receipt.credit.missions.get("kill"), 1, "a real enemy death goes to the responsible guest")
	t.eq(receipt.credit.missions.get("survive"), 1, "guest was alive at the end")
	t.check(not receipt.credit.missions.has("punch"), "host punch cannot complete a guest mission")
	var guest := Match.new()
	add_child(guest)
	guest.role = "guest"
	guest.coop = true
	guest.evolution = true
	guest.stage = 4
	guest.evolution_bout = 4
	guest.result_id = receipt.id
	menu.match_ = guest
	guest.campaign_decided.connect(menu._settle_evolution)
	guest.guest_evo_result(receipt)
	guest.guest_evo_result(receipt)
	t.check(menu._recover_evo_receipt(receipt), "late duplicate of a live win is acknowledged")
	t.eq(Save.get_value("coins"), 195, "one purse and one mission")
	t.eq(Save.get_value("rep"), 54, "one boss victory, one kill and one mission")
	menu.match_ = null
	Save.box_end()
	guest.queue_free()
	host.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_late_entrant_gets_one_personal_checkpoint_per_segment() -> void:
	_party()
	CampaignRun.keep_first_entry(5, 223, 1)
	Save.set_value("coins", 400)
	CampaignRun.keep_first_entry(5, 223, 1)
	t.check(not CampaignRun.fall_back_own(5, 224, 1), "another party cannot restore this profile")
	t.check(not CampaignRun.fall_back_own(5, 223, 2), "another lap cannot restore this profile")
	t.check(CampaignRun.fall_back_own(5, 223, 1), "the same checkpoint can restore it")
	t.eq(Save.get_value("coins"), 150, "retrying a later bout does not replace the baseline")
	Save.box_end()

func test_guest_mission_facts_are_bounded_and_boss_is_derived() -> void:
	var result := {"bout": 5}
	Receipts.apply_credit(result, {"boss": true, "credit": {"kills": -1, "missions": {"fake": 40, "shove": 700, "kill": -2}}})
	t.check(not result.boss, "a non-boss bout cannot pay boss rep")
	t.eq(result.personal_kills, 0, "negative kills cannot take reputation")
	t.eq(result.missions, {"shove": 4}, "only relevant counts can reach the mission board")

func test_old_replay_cannot_pay_again_after_a_full_lap() -> void:
	_party()
	var ids := []
	for i in range(1, 65):
		ids.append("223/1/%d/%d/0/%d" % [i, i, i])
	Save.set_value(Receipts.PAID, ids)
	Receipts.mark("223/2/2/2/0/66", 66, 223, 0)
	t.check(Receipts.is_paid("223/1/1/1/0/1"), "the first paid receipt cannot be replayed")
	t.check(not Receipts.is_paid("223/2/1/1/0/65"), "a missed result inside the window remains payable")
	Save.box_end()

func test_four_host_rotations_assign_a_boss_kill_to_the_same_fighter() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party()
	var names := ["Alex", "Bryn", "Cato", "Dara"]
	for host_index in 4:
		var peers := []
		var owners := {}
		for i in 4:
			if i != host_index:
				var peer := i + 2
				peers.append({"id": peer, "name": names[i], "loadout": {"main": "gladius"}})
				owners[peer] = names[i]
		var host := Match.new()
		add_child(host)
		host.setup({"mode": "campaign", "role": "host", "coop": true, "evolution": true,
			"headless": true, "stage": 4, "bout": 4, "result_id": "223/1/4/4/0/%d" % (host_index + 1),
			"name": names[host_index], "evo_skill_run": 223, "evo_skill_roster": owners, "peers": peers})
		host.set_physics_process(false)
		var results := []
		host.campaign_decided.connect(func(r): results.append(r))
		var killer = host.humans().filter(func(e): return e.f.display_name == "Alex")[0]
		host._credit_kill(host.enemies()[0].f, killer.f)
		await host._end(true, "", "", 20)
		var result: Dictionary = results[0]
		for name_ in names:
			var r := result
			if name_ != names[host_index]:
				var packet: Dictionary = result.earned_guest_receipts[name_]
				r = {"bout": packet.bout, "won": packet.won}
				Receipts.apply_credit(r, packet)
			Save.set_value("rep", 0)
			Save.set_value("missions", [{"id": "kill2", "n": 0}, {"id": "shove", "n": 0}, {"id": "fists", "n": 0}])
			menu._settle_missions(r, "campaign")
			t.eq(Save.get_value("rep"), 39 if name_ == "Alex" else 35, "%s earns personal reputation with host %s" % [name_, names[host_index]])
		host.queue_free()
		await get_tree().process_frame
	Save.box_end()
	menu.queue_free()
	await get_tree().process_frame
