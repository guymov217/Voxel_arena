extends RefCounted
## Campaign save and party authority for personal experimental skills.

const Skills = preload("res://scripts/game/evolution_skills.gd")
const Receipts = preload("res://scripts/game/evolution_receipts.gd")
const EvolutionDebug = preload("res://scripts/game/evolution_debug.gd")
const PROFILE := "evo_skills"
const PLAYER_SECRET := "evo_skill_owner"
const PARTY_ROSTER := "coop_evo_skill_roster"
const LOAN_ROSTER := "coop_evo_loan_roster"
const Trials = preload("res://scripts/game/campaign_trials.gd")
const MESSAGE := "evo_skills"

var menu
var _links := {}
var _links_run := 0
var _sync_key := ""
var _send_at := 0.0
var _seen_receipt := ""
var _intro_run := 0
var _needs_publish := false

func _init(owner: Node) -> void:
	menu = owner

func active() -> bool:
	return not Save.arena() and Save.evolution_active(Save.coop()) and "skills" not in EvolutionDebug.solo("local", Save.coop(), Net.active())

func run() -> int:
	return Save.evolution_run(Save.coop())

func revision() -> int:
	return Save.evolution_revision(Save.coop())

func _scope_links(run_id: int) -> void:
	if _links_run != run_id:
		_links.clear()
		_links_run = run_id

func profile() -> Dictionary:
	return Skills.state(Save.get_value(PROFILE), run())

func equipped_for_guest() -> Dictionary:
	return Skills.equipped(Save.get_value(PROFILE), run()) if active() else {}

func _secret() -> String:
	var own := Skills.participant(Save.get_value(PLAYER_SECRET))
	if own.is_empty():
		own = Skills.new_participant()
		Save.set_value(PLAYER_SECRET, own)
	return own

static func player_id(secret: String) -> String:
	return secret.sha256_text().left(32) if not secret.is_empty() else ""

func _roster() -> Dictionary:
	var raw = Save.get_value(PARTY_ROSTER, {})
	if raw is Dictionary and raw.get("run", 0) == run() and raw.get("profiles") is Dictionary:
		return raw.profiles.duplicate(true)
	return {}

func _store_roster(profiles: Dictionary) -> void:
	Save.set_value(PARTY_ROSTER, {"run": run(), "profiles": profiles})

func prepare(opts: Dictionary) -> void:
	if opts.get("mode") != "campaign" or opts.get("evolution") != true or not active():
		return
	var run_id := run()
	if run_id <= 0:
		return
	_scope_links(run_id)
	var local_id := player_id(_secret())
	var loadouts := {1: Skills.equipped(Save.get_value(PROFILE), run_id)}
	var roster := {1: local_id}
	if opts.get("role") == "host" and Save.coop():
		var profiles := _roster()
		for peer in opts.get("peers", []):
			var id: int = int(peer.id)
			var player: String = _links.get(id, "")
			if not player.is_empty():
				roster[id] = player
				loadouts[id] = Skills.equipped(profiles.get(player), run_id)
		if opts.get("coop") == true and Trials.enabled("loan"):
			opts.evo_loans = _loans(opts, roster, profiles, run_id)
	opts.evo_skill_run = run_id
	opts.evo_skill_revision = revision()
	opts.evo_skill_loadouts = loadouts
	opts.evo_skill_roster = roster

## Only the host records whether an identified guest entered this run late and
## empty-handed. Selling personal arms later does not create a new entitlement.
## This per-run roster contains no items. Boss credit ends the loan even before
## the guest chooses a reward, regardless of which boss the gate offered.
static func _starter_only(gear: Dictionary) -> bool:
	if gear.get("off"):
		return false
	var weapon = gear.get("main")
	if not weapon:
		return true
	# Compare the actual stick too, not just a player-editable design name.
	if not Arms.is_stick(weapon):
		return false
	# JSON loads coordinates as floats, while Net sanitizes them to integers.
	var clean = Net.clean_design(weapon)
	return clean != null and clean == Net.clean_design(Data.shop.stick)

static func _loans(opts: Dictionary, roster: Dictionary, profiles: Dictionary, run_id: int) -> Dictionary:
	var raw = Save.get_value(LOAN_ROSTER)
	var seen: Dictionary = raw.players.duplicate() if raw is Dictionary and raw.get("run") == run_id and raw.get("players") is Dictionary else {}
	var loans := {}
	var changed := false
	var late := int(opts.get("stage", 1)) > 1 or int(opts.get("lap", 1)) > 1
	for peer in opts.get("peers", []):
		var id := int(peer.id)
		if id == 1 or not roster.has(id):
			continue
		var player: String = roster[id]
		var starter := peer.get("loadout") is Dictionary and _starter_only(peer.loadout)
		if not seen.has(player):
			seen[player] = late and starter
			changed = true
		if late and starter and seen[player] == true and Skills.state(profiles.get(player), run_id).receipts.is_empty():
			loans[id] = player
	if changed:
		Save.set_value(LOAN_ROSTER, {"run": run_id, "players": seen})
	return loans

## Called by the authoritative result transaction, before its checkpoint is captured.
func awards(result: Dictionary, match_) -> void:
	_needs_publish = false
	if not result.get("won", false) or match_ == null or match_.mode != "campaign" or not match_.evolution or match_.role == "guest":
		return
	var run_id := run()
	if run_id <= 0 or match_.evo_skill_run != run_id or match_.evo_skill_revision != revision():
		return
	var bout: int = int(result.get("bout", 0))
	var entry: Dictionary = Ladder.bout(bout)
	var boss := ""
	for enemy in entry.get("foes", []):
		if enemy.get("boss", false):
			boss = String(enemy.get("e", enemy.get("beast", "")))
			break
	if boss.is_empty():
		return
	var profiles := _roster() if Save.coop() else {}
	var changed := false
	for peer in match_.evo_skill_roster:
		var player: String = match_.evo_skill_roster[peer]
		if not match_.evo_skill_participated.has(player):
			continue
		if int(peer) == 1:
			Save.set_value(PROFILE, Skills.award(Save.get_value(PROFILE), run_id, match_.lap, bout, boss, player))
		else:
			profiles[player] = Skills.award(profiles.get(player), run_id, match_.lap, bout, boss, player)
			changed = true
	if changed:
		_store_roster(profiles)
	_needs_publish = changed

func committed() -> Dictionary:
	var states := {}
	if _needs_publish and Net.active() and Net.is_host() and Save.coop() and active():
		var profiles := _roster()
		for peer in Net.peers:
			var player: String = _links.get(peer, "")
			if not player.is_empty():
				states[int(peer)] = _peer_state(player, profiles)
	_needs_publish = false
	return states

func disconnected(peer: int) -> void:
	_links.erase(peer)

func reconnect() -> void:
	_sync_key = ""
	_send_at = 0.0

func pulse() -> void:
	if not Net.active() or Net.is_host() or not Save.coop() or not active() or run() <= 0:
		_sync_key = ""
		_send_at = 0.0
		return
	var key := "%d/%d" % [run(), revision()]
	var now := Time.get_ticks_msec() / 1000.0
	if key != _sync_key and now >= _send_at:
		_send_at = now + 1.0
		_send("request", {})

func request(op: String, data: Dictionary) -> void:
	if not active() or not menu.in_yard():
		return
	if Net.active() and not Net.is_host():
		_send(op, data)
		return
	var next := _apply(profile(), op, data)
	if next.is_empty():
		return
	Save.begin_result()
	Save.set_value(PROFILE, next)
	if not Save.commit_result():
		menu.show_screen("evo_skills", Loc.t("Could not save. Check your storage and try again."))
		return
	if op == "choose" and Skills.FINISHES.has(data.get("id")):
		menu.refresh_trophy_wall()
	menu.show_screen("evo_skills")

func _send(op: String, data: Dictionary) -> void:
	Net.send_host(MESSAGE, {"op": op, "run": run(), "revision": revision(), "secret": _secret(), "data": data})

func _publish_peer(peer: int, player: String, profiles: Dictionary) -> void:
	if Net.peers.has(peer):
		Net.send_to(peer, MESSAGE, _peer_state(player, profiles))

func _peer_state(player: String, profiles: Dictionary) -> Dictionary:
	return {"op": "state", "run": run(), "revision": revision(), "player": player, "state": Skills.state(profiles.get(player), run())}

func receipt_saved(id: String) -> void:
	if Net.active() and not Net.is_host():
		_send("receipt_ack", {"id": id})

func _send_pending(peer: int, player: String) -> void:
	var pending := Receipts.pending(player, run(), revision())
	if not pending.is_empty():
		Net.send_to(peer, MESSAGE, {"op": "receipt", "run": run(), "revision": revision(), "player": player, "result": pending})

func accept_result(packet) -> void:
	if packet is Dictionary and packet.get("run") == run() and packet.get("revision") == revision() and packet.get("player") == player_id(_secret()):
		Save.set_value(PROFILE, Skills.state(packet.get("state"), run()))

func receive(packet, peer: int) -> void:
	if not (packet is Dictionary) or not Save.coop() or not active() or run() <= 0:
		return
	if packet.get("run") != run() or packet.get("revision") != revision():
		return
	var op := str(packet.get("op", ""))
	if not Net.is_host():
		if peer != 1 or packet.get("player") != player_id(_secret()):
			return
		if op == "receipt" and packet.get("result") is Dictionary:
			if menu._recover_evo_receipt(packet.result):
				receipt_saved(str(packet.result.id))
			else:
				_sync_key = ""
			return
		if op == "state":
			Save.begin_result()
			accept_result(packet)
			if not Save.commit_result():
				_sync_key = ""
				return
			_sync_key = "%d/%d" % [run(), revision()]
			if menu.in_yard():
				# The player may have left the coach before the host replied.
				menu.refresh_trophy_wall()
				if menu.visible and menu.screen == "evo_skills":
					menu.show_screen("evo_skills")
				elif not menu.visible:
					maybe_show()
		return
	if not Net.peers.has(peer):
		return
	_scope_links(run())
	var player := player_id(Skills.participant(packet.get("secret")))
	if player.is_empty() or player == player_id(_secret()) or _links.get(peer, player) != player:
		return
	for id in _links:
		if id != peer and Net.peers.has(id) and _links[id] == player:
			return
	var profiles := _roster()
	if op == "request":
		_links[peer] = player
		var match_ = menu.match_
		if is_instance_valid(match_) and match_.evolution and match_.evo_skill_run == run() and match_.evo_skill_revision == revision():
			match_.evo_skill_resume(peer, player, Skills.equipped(profiles.get(player), run()))
		_publish_peer(peer, player, profiles)
		_send_pending(peer, player)
		return
	if op == "receipt_ack" and _links.get(peer) == player and packet.get("data") is Dictionary:
		if Receipts.acknowledge(player, str(packet.data.get("id", "")).left(96), run(), revision()):
			_send_pending(peer, player)
		return
	if _links.get(peer) != player or not menu.in_yard() or not (packet.get("data") is Dictionary):
		return
	var next := _apply(Skills.state(profiles.get(player), run()), op, packet.data)
	if next.is_empty():
		return
	profiles[player] = next
	Save.begin_result()
	_store_roster(profiles)
	if Save.commit_result():
		_publish_peer(peer, player, profiles)

func _apply(raw: Dictionary, op: String, data: Dictionary) -> Dictionary:
	var id := str(data.get("id", "")).left(32)
	var replace := str(data.get("replace", "")).left(32)
	match op:
		"intro":
			raw.intro_seen = true
			return raw
		"style":
			if id.is_empty() or Skills.STYLES.has(id):
				return Skills.set_style(raw, run(), id)
		"choose":
			return Skills.choose(raw, run(), str(data.get("receipt", "")).left(80), id, replace)
		"equip":
			if data.get("equipped") is bool and raw.ranks.has(id):
				if raw.equipped.has(id) == data.equipped:
					return raw
				return Skills.equip(raw, run(), id, replace)
	return {}

## Show a new offer once in the yard, with the coach still available after deferring it.
func maybe_show() -> void:
	if not active() or not menu.in_yard() or menu.visible:
		return
	# Do not consume an offer behind the loading screen. A guest can also
	# receive the same prompt through profile sync during assembly.
	if menu.match_.hold:
		if not menu.match_.released.is_connected(maybe_show):
			menu.match_.released.connect(maybe_show, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	if Net.active() and not Net.is_host() and _sync_key != "%d/%d" % [run(), revision()]:
		return
	var current := profile()
	if not current.pending.is_empty() and current.pending[0].id != _seen_receipt:
		_seen_receipt = current.pending[0].id
		menu._open_evo_coach()
	elif _intro_run != run() and not current.intro_seen and current.style.is_empty() and current.receipts.is_empty() and menu._can_evo_lesson():
		_intro_run = run()
		if Net.active() and not Net.is_host():
			_send("intro", {})
		else:
			current.intro_seen = true
			Save.set_value(PROFILE, current)
		menu._open_evo_coach()
