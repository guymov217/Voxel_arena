extends Node

const Menu := preload("res://scripts/ui/menu.gd")
const CampaignStory := preload("res://scripts/game/campaign_story.gd")
const Receipts := preload("res://scripts/game/evolution_receipts.gd")
var t

class ConnectedGuest extends MultiplayerPeerExtension:
	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
		return MultiplayerPeer.CONNECTION_CONNECTED
	func _is_server() -> bool:
		return false
	func _get_unique_id() -> int:
		return 2
	func _poll() -> void:
		pass
	func _get_available_packet_count() -> int:
		return 0
	func _get_max_packet_size() -> int:
		return 1 << 24
	func _is_server_relay_supported() -> bool:
		return false
	func _put_packet_script(_packet: PackedByteArray) -> Error:
		return OK
	func _set_target_peer(_peer: int) -> void:
		pass
	func _set_transfer_channel(_channel: int) -> void:
		pass
	func _set_transfer_mode(_mode: MultiplayerPeer.TransferMode) -> void:
		pass

func _connect_guest() -> Array:
	var old := [Net.multiplayer.multiplayer_peer, Net.transport, Net.room_kind, Net.coop_run]
	var peer := ConnectedGuest.new()
	Net.multiplayer.multiplayer_peer = peer
	Net.transport = "enet"
	peer.peer_connected.emit(1)
	return old

func _disconnect_guest(old: Array) -> void:
	Net.multiplayer.multiplayer_peer = old[0]
	Net.transport = old[1]
	Net.room_kind = old[2]
	Net.coop_run = old[3]

func _party(run: int) -> void:
	Save.box_begin({"coins": 150}, "coop", run)
	Save.accept_host_rules(true, run, 0)

func _receipt(stage: int, serial: int, story := {}) -> Dictionary:
	return {"id": "223/1/%d/%d/0/%d" % [stage, stage, serial], "lap": 1, "stage": stage,
		"bout": stage, "won": true, "pay": 20, "story": story,
		"report": {"won": true, "rows": [{"name": "Gladiator"}], "purse": {"each": 27, "ring": 7}}}

func test_late_win_credits_story_without_overwriting_newer_report_or_gear() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.set_value("evo_unread", {"stage": 2})
	_party(223)
	var closing := _receipt(8, 80)
	closing.gear = {"kit": {"bandage": 3}}
	t.check(menu._recover_evo_receipt(closing), "the latest win settles")
	t.eq(CampaignStory.personal().nickname, "Survivor", "the chapter has a provisional nickname")
	var late := _receipt(4, 40, {"blocks": 8})
	late.gear = {"kit": {"bandage": 1}}
	t.check(menu._recover_evo_receipt(late), "the late win settles")
	t.check(menu._recover_evo_receipt(late), "a repeated receipt is acknowledged")
	var personal := CampaignStory.personal()
	t.eq(int(personal.trophies.get("4", {}).get("count", 0)), 1, "the late boss trophy is earned exactly once")
	t.eq(int(personal.counts.blocks), 8, "late counts reach the closed chapter")
	t.eq(personal.nickname, "Wall of the arena", "late facts correct the latest chapter nickname")
	t.eq(personal.last, "1/8", "the player's visible progress does not rewind")
	t.eq(Save.get_value("kit").bandage, 3, "the older receipt cannot replace gear")
	t.eq(Save.get_value("coins"), 190, "both earned purses pay once")
	t.eq(menu._party_unread().id, closing.id, "the old report cannot overwrite the newest unread result")
	var saved: Dictionary = Save._read(Save.path).coop_profiles["223"].evo_party_unread
	t.eq(saved.id, closing.id, "the unread report is durable in this profile")
	t.eq(int(saved.report.purse.each), 20, "the saved report only displays the guest's earned purse")
	menu._read_party_report({"id": late.id, "run": 223, "revision": 0})
	t.eq(menu._party_unread().id, closing.id, "reading a stale report cannot erase a newer one")
	_party(224)
	t.check(menu._party_unread().is_empty(), "a different party sees no report")
	_party(223)
	t.eq(menu._party_unread().id, closing.id, "reopening the same party restores its report")
	menu._read_party_report(menu._party_unread())
	t.check(menu._party_unread().is_empty(), "reading the exact report clears it")
	Save.box_end()
	t.eq(Save.get_value("evo_unread"), {"stage": 2}, "the solo report is preserved")
	menu.queue_free()
	await get_tree().process_frame

func test_live_guest_report_commits_before_the_end_message_and_retries_cleanly() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	var guest := Match.new()
	add_child(guest)
	guest.role = "guest"
	guest.coop = true
	guest.evolution = true
	guest.stage = 4
	guest.evolution_bout = 4
	var receipt := _receipt(4, 40)
	guest.result_id = receipt.id
	menu.match_ = guest
	guest.campaign_decided.connect(menu._settle_evolution)
	var bad_live := receipt.duplicate(true)
	bad_live.stage = 4.5
	guest.guest_evo_result(bad_live)
	t.check(guest._guest_result.is_empty(), "a live packet cannot change the match's exact stage")
	var path := Save.path
	Save.path = "user://no-such-evolution-save-directory/test.json"
	guest.guest_evo_result(receipt)
	Save.path = path
	t.check(menu._party_unread().is_empty(), "a failed settlement leaves no unread report")
	t.eq(Save.get_value("coins"), 150, "a failed settlement grants no purse")
	t.check(CampaignStory.personal().is_empty(), "a failed settlement grants no story awards")
	menu.match_ = null
	t.check(menu._recover_evo_receipt(receipt), "a resend settles and stores its report")
	t.eq(menu._party_unread().id, receipt.id, "the receipt stores the report without an end packet")
	t.eq(Save.get_value("coins"), 170, "only the committed result pays")
	var next := Match.new()
	add_child(next)
	next.role = "guest"
	next.coop = true
	next.evolution = true
	next.stage = 5
	next.evolution_bout = 5
	var live := _receipt(5, 50)
	next.result_id = live.id
	menu.match_ = next
	next.campaign_decided.connect(menu._settle_evolution)
	next.guest_evo_result(live)
	t.eq(menu._party_unread().id, live.id, "the live guest can recover its report before receiving end")
	t.eq(Save.get_value("coins"), 190, "the live next result pays once")
	menu.match_ = null
	var wrong := _receipt(4, 82)
	wrong.stage = 8
	t.check(not menu._recover_evo_receipt(wrong), "receipt details must agree with the committed identity")
	t.eq(Save.get_value("coins"), 190, "a mismatched receipt changes nothing")
	guest.queue_free()
	next.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_legacy_trophies_and_latest_nickname_survive_a_recovered_older_chapter() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	Save.set_value("personal_story", {"last": "1/8", "nickname": "Wall of the arena",
		"counts": {"chapter": "1/0", "blocks": 8}, "trophies": {"4": {"lap": 1, "count": 1}}})
	var latest := _receipt(16, 160, {"lifts": 2})
	t.check(menu._recover_evo_receipt(latest), "new results extend the legacy profile")
	var old := _receipt(4, 40, {"blocks": 2})
	t.check(menu._recover_evo_receipt(old), "old receipts still recover their payout")
	var story := CampaignStory.personal()
	t.eq(int(story.trophies["4"].count), 1, "an ambiguous legacy boss lap cannot award a second trophy")
	t.eq(story.counts.chapter, "1/1", "older facts leave the active chapter intact")
	t.eq(story.nickname, "Rescuer", "older facts leave the latest completed nickname intact")
	t.eq(int(story.guest_chapters["1"].blocks), 10, "legacy counts are retained when a late fact fills the old chapter")
	menu.queue_free()
	await get_tree().process_frame

func test_host_saves_the_party_report_and_the_guest_copy_with_progress() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	var host := Match.new()
	add_child(host)
	host.role = "host"
	host.coop = true
	host.evolution = true
	host.stage = 3
	host.evolution_bout = 3
	var result := _receipt(3, 30)
	host.result_id = result.id
	result.coop = true
	result.earned_guest_receipts = {"guest": _receipt(3, 30)}
	menu.match_ = host
	menu._settle_evolution(result)
	var persisted: Dictionary = Save._read(Save.path)
	t.eq(int(persisted.coop_stage), 4, "the host's next stage is durable")
	t.eq(persisted.coop_profiles["223"].evo_party_unread.id, result.id, "the host's report was saved with progress")
	t.eq(Receipts.pending("guest", 223, 0).report.rows.size(), 1, "the reconnect receipt includes the guest's report")
	t.check(not persisted.has("evo_unread"), "no party report goes into the solo campaign")
	menu.match_ = null
	host.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_rejoining_lobby_refreshes_saved_report_after_host_rules_arrive() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	var result := _receipt(4, 40)
	t.check(menu._recover_evo_receipt(result), "the report has been received and saved")
	t.check(Receipts.outbox().is_empty(), "there is no pending host receipt to refresh the lobby")
	Save.box_end()
	var network := _connect_guest()
	menu.show_screen("room")
	Net._receive("room", {"k": Net.KIND_CAMPAIGN, "run": 223, "evo": true, "rev": 0}, 1)
	t.check(not menu._party_report_button.visible, "the guest's local rules are unavailable during the room signal")
	await get_tree().process_frame
	t.check(menu._party_report_button.visible, "the host's rules make the saved report accessible")
	t.eq(menu._party_unread().get("id"), result.id, "the button opens the correct saved result")
	_disconnect_guest(network)
	menu.queue_free()
	await get_tree().process_frame

func test_slot_switch_closes_old_view_and_checkpoint_preserves_same_run_loss() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	var loss := _receipt(4, 40)
	loss.won = false
	loss.pay = 0
	loss.report.won = false
	CampaignRun.keep_own(3, 141, 1)
	Save.begin_result()
	menu._remember_party_report(loss, loss.id, null)
	t.check(Save.commit_result(), "the party's loss report is durably saved")
	var network := _connect_guest()
	menu.report_info = menu._party_unread().duplicate(true)
	menu.report_wait = true
	menu.show_screen("report")
	Net._receive("room", {"k": Net.KIND_CAMPAIGN, "run": 223, "evo": true, "rev": 1, "restore": [3, 141, 1, 1]}, 1)
	t.eq(menu.screen, "report", "a same-run checkpoint revision keeps the view open")
	t.eq(int(Save.get_value("evo_checkpoint_revision", 0)), 1, "the legitimate checkpoint was applied")
	t.eq(menu._party_unread().get("id"), loss.id, "an already committed loss remains readable after checkpoint restore")
	Net._receive("room", {"k": Net.KIND_CAMPAIGN, "run": 224, "evo": true, "rev": 0}, 1)
	t.eq(menu.screen, "room", "switching slots closes the now-stale view")
	t.check(not menu.report_wait and menu.report_info.is_empty(), "the stale report stops waiting")
	t.check(menu._party_unread().is_empty(), "the new party inherits no loss report")
	Net._receive("room", {"k": Net.KIND_CAMPAIGN, "run": 223, "evo": true, "rev": 1}, 1)
	await get_tree().process_frame
	t.check(menu._party_report_button.visible, "returning to the previous party still offers its report")
	t.eq(menu._party_unread().get("id"), loss.id, "closing a stale view did not acknowledge it")
	_disconnect_guest(network)
	menu.queue_free()
	await get_tree().process_frame

func test_committed_yard_receipt_refreshes_the_existing_trophy_wall() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	var yard := Match.new()
	add_child(yard)
	yard.mode = "yard"
	yard.party_rules = true
	yard.yard = YardPlay.new(yard)
	menu.match_ = yard
	t.check(menu._recover_evo_receipt(_receipt(8, 80)), "the chapter closes in the yard")
	var sign := yard.yard._wall_title
	var old_wall := yard.yard._wall
	t.check(sign != null and sign.text.contains("Survivor"), "the yard shows the committed nickname")
	var late := _receipt(4, 40, {"blocks": 8})
	t.check(menu._recover_evo_receipt(late), "the older boss win arrives while the guest is in the yard")
	t.check(yard.yard._wall != old_wall and yard.yard._wall_trophies.has("4"), "the new trophy is shown immediately")
	t.check(yard.yard._wall_title == sign and sign.text.contains("Wall of the arena"), "the existing sign gets the new nickname")
	var refreshed := yard.yard._wall
	t.check(menu._recover_evo_receipt(late), "a retransmission is acknowledged")
	t.eq(yard.yard._wall, refreshed, "a repeated settlement adds no duplicate wall")
	menu.match_ = null
	yard.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_recovered_packet_requires_finite_exact_raw_coordinates() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	for key in ["lap", "stage", "bout"]:
		for value in [null, 0, 1.5, INF, "1"]:
			var bad := _receipt(1, 10)
			if value == null:
				bad.erase(key)
			else:
				bad[key] = value
			t.check(not menu._recover_evo_receipt(bad), "%s rejects malformed values before conversion" % key)
	for key in ["stage", "bout"]:
		var bad := _receipt(64, 640)
		bad[key] = 65
		t.check(not menu._recover_evo_receipt(bad), "%s cannot be clamped into the last bout" % key)
	t.eq(Save.get_value("coins"), 150, "invalid coordinates give no coins")
	t.check(CampaignStory.personal().is_empty(), "invalid coordinates do not count toward story")
	t.check(Save.get_value(Receipts.LATEST) == null and menu._party_unread().is_empty(), "invalid coordinates record no result or report")
	var from_json := _receipt(1, 10)
	from_json.merge({"lap": 1.0, "stage": 1.0, "bout": 1.0}, true)
	t.check(menu._recover_evo_receipt(from_json), "the equivalent integral JSON floats are accepted")
	menu.queue_free()
	await get_tree().process_frame

func test_departed_guest_is_in_the_completed_host_report_and_recovery_receipt() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	_party(223)
	var host := Match.new()
	add_child(host)
	host.setup({"mode": "campaign", "role": "host", "coop": true, "evolution": true,
		"headless": true, "stage": 3, "bout": 3, "result_id": "223/1/3/3/0/30", "name": "Host",
		"evo_skill_run": 223, "evo_skill_roster": {2: "departed"},
		"peers": [{"id": 2, "name": "Departing guest", "loadout": {"main": "gladius"}}]})
	host.set_physics_process(false)
	menu.match_ = host
	host.campaign_decided.connect(menu._settle_evolution)
	host.evo_skill_participated["departed"] = true
	host.party_tally["Departing guest"] = {"dmg": 88.0, "hits": 4}
	host.drop_peer(2)
	t.eq(host.humans().size(), 1, "the guest is gone from the live fight")
	await host._end(true, "", "", 20)
	var receipt := Receipts.pending("departed", 223, 0)
	var rows: Array = receipt.get("report", {}).get("rows", [])
	t.check(rows.size() <= BoutReport.MOST, "the recovered report remains bounded")
	t.eq(rows.map(func(row): return row.name), ["Host", "Departing guest"], "the report includes the departed participant once")
	if rows.size() == 2:
		t.eq(rows[1].dmg, 88, "the guest's damage is captured at departure")
		t.eq(rows[1].hits, 4, "the guest's hit count is retained")
	menu.match_ = null
	host.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_terminal_scroll_waits_for_live_loss_report_without_leaking_to_next_run() -> void:
	var menu := Menu.new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	var network := _connect_guest()
	Net.room_kind = Net.KIND_CAMPAIGN
	for mode in ["ironman", "legionary"]:
		_party(223)
		Net.coop_run = 223
		Save.set_value("coop_mode", mode)
		var guest := Match.new()
		add_child(guest)
		guest.role = "guest"
		guest.coop = true
		guest.evolution = true
		guest.stage = 4
		guest.evolution_bout = 4
		var loss := _receipt(4, 40)
		loss.won = false
		loss.report.won = false
		if mode == "ironman":
			loss.restore = []
		else:
			loss.erase("restore")
		guest.result_id = loss.id
		menu.match_ = guest
		guest.campaign_decided.connect(menu._settle_evolution)
		guest.guest_evo_result(loss)
		var report := menu._report_data(guest._guest_result, guest)
		var advice := str(report.get("advice", ""))
		t.eq(advice.contains(Loc.t("Campaign over")), mode == "ironman", "only an explicit empty restore confirms the end of a guest run")
		t.eq(menu._party_unread().get("id"), loss.id, "the live loss initially belongs to the original run")
		menu._on_net("new_run", {"run": 224}, 1)
		menu._on_net("scroll", {"result_id": loss.id, "s": {}}, 1)
		t.check(menu.match_ == guest and guest.has_meta("party_defeat_scroll"), "the closing scroll waits for the live report")
		t.check(menu._party_unread().is_empty(), "the next run never inherits unread data from a retired profile")
		Save.accept_host_rules(true, 224, 0)
		Save.begin_result()
		menu._remember_party_report(guest._guest_result, loss.id, guest)
		t.check(Save.commit_result(), "a host can commit without recording the retired report in the successor")
		t.check(menu._party_unread().is_empty(), "even a terminal host result cannot publish under its successor")
		menu.match_ = null
		guest.queue_free()
		await get_tree().process_frame
	_disconnect_guest(network)
	menu.queue_free()
	await get_tree().process_frame
