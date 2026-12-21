extends Node
## One process simulates the authoritative world. Each participant drives a different
## Fighter through the standard input hook and has an isolated disposable save.
const Menu = preload("res://scripts/ui/menu.gd")
const Receipts = preload("res://scripts/game/evolution_receipts.gd")
const Skills = preload("res://scripts/game/evolution_skills.gd")
const STYLES := [[0.85, "turtle"], [0.85, "berserker"], [0.85, "duelist"], [0.90, "standard"]]
const HZ := 120
var menu := Menu.new()
var profiles := []
var opening := 150
var players := 1
var policy := 0
var preference := "ladder"
var sd := 1
var serial := 0
var run_id := 0
var current := -1
var stage := 1
var visits := {}
var trial := ""
var purchases := []
var quote_script: GDScript
var party := false
var loadout_test := false

# Capture one synthetic fight with VA_CAPTURE_BOUT=11. A standalone process
# with VA_REPLAY_BOUT=/absolute/path/to/journey_bout_11_11.bin runs just
# that bout. VA_GROUND_TRACE=1 adds five-second samples to either invocation.
# For the archived run-ladder-0-150-p4-s5 choose VA_JOURNEY_HOST_ID=179
# at capture to reproduce its first two host choices, Resolve and Shield breath.
const SNAPSHOT_VERSION := 1
const MAX_SNAPSHOT_BYTES := 8 * 1024 * 1024

func _ready() -> void:
	if not "--probe" in OS.get_cmdline_user_args() or Engine.physics_ticks_per_second != HZ:
		get_tree().quit(2)
		return
	menu.backdrop_off = true
	add_child(menu)
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	Combat.canonical = true
	Fighter.stance_default_word = "light"
	var journal := "res://scripts/game/campaign_journal.gd"
	if ResourceLoader.exists(journal):
		quote_script = load(journal)
	if OS.has_environment("VA_REPLAY_BOUT"):
		var snapshot := read_snapshot(OS.get_environment("VA_REPLAY_BOUT"))
		if snapshot.is_empty():
			push_error("Invalid journey replay or incompatible settings")
			get_tree().quit(2)
			return
		var row := await replay(snapshot)
		print("JOURNEY_REPLAY ", JSON.stringify(row))
		get_tree().quit(1 if row.result == "error" else 0)
		return
	if OS.has_environment("VA_JOURNEY_HOST_ID"):
		var value := OS.get_environment("VA_JOURNEY_HOST_ID")
		if not value.is_valid_int() or int(value) <= 0 or int(value) in [2,3,4]:
			push_error("Use a positive synthetic host number distinct from guest slots 2 to 4")
			get_tree().quit(2)
			return
	var config = JSON.parse_string(OS.get_environment("VA_JOURNEYS"))
	if not config is Array or config.is_empty():
		push_error("Pass the journey list through tools/campaign_journey.py")
		get_tree().quit(2)
		return
	for spec in config:
		var result := await play(spec)
		print("JOURNEY_END ", JSON.stringify(result))
		if result.reason == "error":
			get_tree().quit(1)
			return
	get_tree().quit()

func activate(i: int) -> void:
	if i == current:
		return
	if current >= 0:
		profiles[current] = Save.data
	Save.box_end()
	Save.data = profiles[i]
	Save.path = "user://journey_%d.json" % i
	if party:
		Save.box_begin(menu._coop_fresh(opening), "coop", run_id)
	current = i

func begin(spec: Dictionary) -> void:
	sd = int(spec.seed)
	seed(sd)
	run_id = 100000 + sd
	players = int(spec.players)
	party = players > 1 or spec.get("host", false)
	opening = int(Save.DEFAULTS.coins) if spec.opening == 150 else menu.START_COINS
	policy = int(spec.policy)
	preference = spec.route
	trial = str(spec.id)
	stage = int(spec.get("fixed", 1))
	loadout_test = spec.has("fixed")
	visits.clear()
	serial = 0
	profiles.clear()
	current = -1
	menu.match_ = null
	menu.fell_back = 0
	menu.last_start = {}
	for i in players:
		Save.reset()
		profiles.append(Save.data)
		current = -1
		Save.data["name"] = "Pilot%d" % (i+1)
		Save.data["evo_skill_owner"] = "%032d" % (i+1)
		Save.data["coins"] = opening
		Save.data["run_seed"] = sd
		Save.data["coop_run"] = run_id
		activate(i)
		# Co-op reads the boxed owner. An explicit synthetic host slot can
		# reproduce a prior reward draw without carrying over a user identity.
		if party and i == 0:
			var slot := int(OS.get_environment("VA_JOURNEY_HOST_ID")) if OS.has_environment("VA_JOURNEY_HOST_ID") else 1
			Save.set_value("evo_skill_owner", "%032d" % slot)
		Save.new_rules(true, party)
		if spec.opening == 60:
			# Exercise the same reset as a loss before the first checkpoint.
			menu._campaign_lost({"coop":party})
			opening = menu.coins()
			Save.set_value("run_seed",sd)
		Save.set_value("evolution_run", run_id)
		CampaignRun.begin("legionary", party)
		menu.missions()
	activate(0)

func gate() -> Dictionary:
	if loadout_test:
		return {"kind": "fixed", "bout": stage}
	var options := GateChoice.now(party)
	for card in options:
		if card.kind == preference:
			return card
	return options[0]

func buy(category: String, item: String, cost: int) -> bool:
	var before := menu.coins()
	var accepted := cost <= before
	if accepted:
		menu.add_coins(-cost)
	purchases.append({"category":category, "item":item, "price":cost, "paid":accepted,
		"before":before, "after":menu.coins()})
	return accepted

func _clinic() -> void:
	# Apply only offers that still exist after the preceding treatment.
	for prefix in ["heal:", "set:", "unstone:", "peg:", "hook:", "stitch:"]:
		for o in Body.offers(menu.body(), stage):
			if String(o.id).begins_with(prefix) and buy("care", o.id, o.price):
				menu.set_body(Body.apply(menu.body(),o.id))
	for hand in ["R", "L"]:
		var r := Arms.repair(menu.arms(), hand)
		if r.cost > 0 and buy("weapon_repair", hand, r.cost):
			menu.set_arms(r.arms)
	for id in menu.worn_armor():
		var r := Armory.mend(menu.armor_wear(), id)
		var replacement := Armory.price(id) - Armory.price(id) / 2
		if r.cost > replacement:
			purchases.append({"category":"repair_quote", "item":id, "quote":r.cost, "replace":replacement})
		if r.cost > 0 and buy("armour_repair", id, r.cost):
			menu.set_armor_wear(r.wear)

func _weapon(key: String, custom := false) -> void:
	var a := menu.arms()
	var hands := Arms.hands_of(menu.body())
	var result: Dictionary
	if custom:
		var blade: Dictionary = Data.preset(key).duplicate(true)
		blade.sharpness = 0.95
		blade.name = "Yard short blade"
		result = Arms.buy_design(a, blade, "", -1, "R", hands)
	else:
		result = Arms.buy(a, key, "", "", hands)
	if result.has("arms") and buy("forge" if custom else "weapon", key, result.cost):
		menu.set_arms(result.arms)

func _shop() -> void:
	_clinic()
	var a: Dictionary = Arms.fit_hands(menu.arms(), menu.body()).arms
	menu.set_arms(a)
	var hands := Arms.hands_of(menu.body())
	var blade_left: bool = a.off is Dictionary and a.off.get("kind") != "shield"
	if (hands.R or hands.L) and not blade_left and (a.main == null or Arms.is_stick(a.main)):
		_weapon(["gladius", "mace", "dagger", "dagger"][policy], policy == 3)
	if policy == 0 and hands.L and hands.R and menu.arms().off == null and not Arms.is_stick(menu.arms().main):
		_weapon("roundShield")
	var kit: Array = [["helmet","manica","greaves","lorica"],["helmet","leatherJerkin"],
		["leatherCap","vambraces"],["helmet","manica"]][policy]
	for id in kit:
		if menu.worn_armor().has(id):
			continue
		var r := Armory.buy(menu.worn_armor(), id)
		if not r.has("worn") or not buy("armour", id, r.cost):
			break
		menu.set_worn_armor(r.worn)
	var reserve := 100 if policy == 2 else 0
	for id in Training.ORDER:
		var r := Training.buy(menu.training_stats(), id, stage, menu.coins() - reserve)
		if r.has("stats") and buy("training", id, r.cost):
			menu.set_training_stats(r.stats)
	var skills := Skills.state(Save.get_value("evo_skills"), run_id)
	if not skills.pending.is_empty():
		var award: Dictionary = skills.pending.front()
		var next := Skills.choose(skills, run_id, award.id, award.offer.front())
		if not next.is_empty():
			Save.set_value("evo_skills",next)

func visit(i: int, card: Dictionary) -> Dictionary:
	activate(i)
	purchases = []
	var before := menu.coins()
	var quote := {"cost":null,"reason":"unavailable"}
	if quote_script and quote_script.has_method("minimum_cost") and not loadout_test:
		quote = quote_script.minimum_cost(menu.body(),menu.arms(),stage)
	if not loadout_test:
		_shop()
		if i == 0:
			CampaignRun.walk_in(stage, party)
		elif stage > 1 and stage % 4 == 1:
			CampaignRun.keep_own(stage, sd, 1)
	var arms := Arms.loadout(menu.arms())
	var lo := {"main":arms.main,"off":arms.off,"armor":menu.worn_armor(),"armor_wear":menu.armor_wear()}
	if not loadout_test:
		Save.save()
	if loadout_test:
		lo = {"main":"gladius","off":"roundShield","armor":["helmet","manica","greaves"]}
	var spec := {"id":i+1,"name":"Pilot%d" % (i+1),"loadout":lo,"worn":arms.worn,
		"body":menu.body(),"kit":menu.kit(),"mods":Training.mods_for("campaign",false,menu.training_stats())}
	print("JOURNEY_VISIT ",JSON.stringify({"id":trial, "player":i+1, "stage":stage,
		"attempt":serial, "bout":card.bout, "visit":visits[stage], "before":before,
		"after":menu.coins(),"minimum":quote,"receipts":purchases,"body_missing":menu.body().get("missing",[]),
		"fractures":menu.body().get("fractures",{}),"armor":lo.armor,"wear":lo.get("armor_wear",{}),
		"main":_name_of(lo.main),"off":_name_of(lo.off),"weapon_wear":arms.worn,"kit":menu.kit(),
		"training":menu.training_stats(),"skills":Skills.equipped(Save.get_value("evo_skills"),run_id)}))
	return spec

func _name_of(item) -> String:
	if item is Dictionary:
		return str(item.get("name",""))
	return str(item) if item != null else ""

func _helper(e: Dictionary, m: Match) -> bool:
	var patient = m.dying_friend_of(e)
	if patient == null:
		return false
	var at: Vector3 = patient.f.torso.global_position
	var dist := at.distance_squared_to(e.f.torso.global_position)
	for other in m.humans():
		if other.id == e.id or m.dying_friend_of(other) != patient:
			continue
		var d := at.distance_squared_to(other.f.torso.global_position)
		if d < dist or (d == dist and other.id < e.id):
			return false
	return true

func _drive(e: Dictionary, m: Match) -> Dictionary:
	if not is_instance_valid(e.f) or not e.f.alive:
		return {}
	var target = m.nearest_enemy(e)
	if target != null:
		var delta: Vector3 = target.f.torso.global_position - e.f.torso.global_position
		e.f.yaw = atan2(delta.x,delta.z)
	if party and e.f.state == "stand" and _helper(e,m):
		return {"revive":true}
	return e.bot.update(1.0 / HZ, target.f if target else null, m._world_of(e))

func fight(card: Dictionary, limit: int, spec: Dictionary) -> Dictionary:
	var _old := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	var opts := {"mode":"campaign","stage":stage,"bout":int(card.bout),"lap":1,"headless":true,
		"coop":party,"role":"host" if party else "local","evolution":true,"autopilot":true,
		"crowd":card.kind=="crowd","arena":card.get("arena","colosseum"),"peers":[],
		"evo_skill_roster":{}, "evo_skill_loadouts":{}, "evo_skill_run":run_id,
		"decrees":[],"hazards":[],"seed":sd*1009+serial}
	var balances := []
	var session = menu.evo_skill_session
	session._scope_links(run_id)
	var guest_skills: Dictionary = session._roster() if party else {}
	for i in players:
		if i > 0:
			activate(i)
			var player: String = session.player_id("%032d" % (i+1))
			session._links[i+1] = player
			Save.set_value("evo_skills",Skills.state(guest_skills.get(player),run_id))
		var person := visit(i,card)
		balances.append(menu.coins())
		if i == 0:
			opts.merge(person)
			opts.inventory = person.kit
		else:
			opts.peers.append(person)
			guest_skills[session._links[i+1]] = Skills.state(Save.get_value("evo_skills"),run_id)
	activate(0)
	if not guest_skills.is_empty():
		session._store_roster(guest_skills)
	session.prepare(opts)
	opts.result_id = "%d/1/%d/%d/%d/%d" % [run_id,stage,card.bout,opts.evo_skill_revision,serial]
	var capture := int(OS.get_environment("VA_CAPTURE_BOUT")) == int(card.bout)
	if capture:
		# Save.reset() created this disposable profile. Only the host profile
		# and synthetic peer fight inputs are needed, never a live player save.
		var snapshot := {"version": SNAPSHOT_VERSION, "hz": HZ, "opts": opts, "card": card, "spec": spec,
			"styles": STYLES, "attempt": serial, "visit": visits[stage], "host": Save.data,
			"trials": OS.get_environment("VA_CAMPAIGN_TRIALS"), "chapters": OS.get_environment("VA_RELIEF_CHAPTERS"),
			"physics_frame": Engine.get_physics_frames(), "off": OS.get_environment("VA_EVOLUTION_OFF")}
		var path := "user://journey_bout_%d_%d.bin" % [int(card.bout), serial]
		if not write_snapshot(path, snapshot):
			push_error("Failed to capture isolated journey or file already exists")
			return {"result":"error"}
		print("JOURNEY_CAPTURE ", JSON.stringify({"id":trial,"path":path}))
	return await _run_fight(opts, card, limit, spec, balances, false, capture)

static func write_snapshot(path: String, snapshot: Dictionary) -> bool:
	if not path.begins_with("user://journey_bout_") or path.contains("..") or FileAccess.file_exists(path):
		return false
	var bytes := var_to_bytes(snapshot)
	if bytes.is_empty() or bytes.size() > MAX_SNAPSHOT_BYTES:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_buffer(bytes)
	file.close()
	return written and FileAccess.get_file_as_bytes(path) == bytes

static func read_snapshot(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 4 or file.get_length() > MAX_SNAPSHOT_BYTES:
		return {}
	# Object decoding is intentionally disabled. The integer seat keys, ordered
	# dictionaries and full-precision fighter options survive the binary trip.
	var snap = bytes_to_var(file.get_buffer(file.get_length()))
	file.close()
	if not (snap is Dictionary) or snap.get("version") != SNAPSHOT_VERSION or snap.get("hz") != HZ or snap.get("styles") != STYLES:
		return {}
	for k in ["host", "opts", "card", "spec"]:
		if not (snap.get(k) is Dictionary):
			return {}
	var opts: Dictionary = snap.opts
	var spec: Dictionary = snap.spec
	if not (opts.get("peers") is Array and opts.get("stage") in range(1,65) and opts.get("bout") in range(1,65)):
		return {}
	if opts.get("mode") != "campaign" or opts.get("headless") != true or opts.get("evolution") != true or opts.get("role") not in ["local", "host"]:
		return {}
	if opts.get("bout") != snap.card.get("bout") or not snap.card.has("kind") or opts.peers.size() + 1 != spec.get("players") or opts.peers.size() > 3:
		return {}
	if snap.get("trials") != OS.get_environment("VA_CAMPAIGN_TRIALS") or snap.get("chapters") != OS.get_environment("VA_RELIEF_CHAPTERS"):
		return {}
	if snap.get("off", "") != OS.get_environment("VA_EVOLUTION_OFF"):
		return {}
	if int(snap.get("attempt",0)) < 1 or int(snap.get("visit",0)) < 1 or int(spec.get("seconds",0)) < 1:
		return {}
	if not spec.has_all(["id","seed","policy"]) or not opts.has_all(["seed","coop","loadout","evo_skill_run"]):
		return {}
	if opts.seed != int(spec.seed) * 1009 + int(snap.attempt) or opts.evo_skill_run != 100000 + int(spec.seed):
		return {}
	return snap

func replay(snapshot: Dictionary) -> Dictionary:
	var spec: Dictionary = snapshot.spec
	var opts: Dictionary = snapshot.opts
	sd = int(spec.seed)
	players = int(spec.players)
	party = opts.coop
	run_id = int(opts.evo_skill_run)
	policy = int(spec.policy)
	trial = str(spec.id)
	serial = int(snapshot.attempt)
	stage = int(opts.stage)
	visits[stage] = int(snapshot.visit)
	loadout_test = spec.has("fixed")
	Save.reset()
	Save.path = "user://journey_replay.json"
	Save.data = snapshot.host
	if party:
		Save.box_begin({}, "coop", run_id)
	var _old := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	return await _run_fight(opts, snapshot.card, int(spec.seconds), spec, [], true, false)

func _run_fight(opts: Dictionary, card: Dictionary, limit: int, spec: Dictionary, balances: Array, replaying: bool, capture: bool) -> Dictionary:
	seed(opts.seed)
	var m := Match.new()
	add_child(m)
	m.setup(opts)
	var people := m.humans()
	var seats := []
	for i in people.size():
		var e: Dictionary = people[i]
		var style: Array = STYLES[(int(spec.get("style",policy)) + i) % 4]
		e.bot = Bot.new(e.f,style[0],style[1],99+i)
		e.drive = _drive.bind(m)
		seats.append({"id":e.id,"style":style[1],"ticks":0,"able_down":0,"max_able_down":0,"off":0,"longest":0,"damage":0.0,"taken":0.0})
	var result := {}
	m.campaign_decided.connect(func(r): result.merge(r))
	m.combat.hit.connect(func(h):
		var damage: float = float(h.res.get("dmg",0)) if h.get("res") is Dictionary else 0.0
		if damage > 0:
			for i in people.size():
				if h.get("char")==people[i].f:
					seats[i].taken += damage
				if h.get("attacker")==people[i].f:
					seats[i].damage += damage)
	var trace = null
	if OS.get_environment("VA_GROUND_TRACE") == "1" and (replaying or capture):
		trace = load("res://tools/campaign_ground_trace.gd").new(m)
	var ticks := 0
	while not m.over and ticks < limit * HZ:
		await get_tree().physics_frame
		if trace != null:
			trace.sample()
		ticks += 1
		for i in people.size():
			var f: Fighter = people[i].f
			if is_instance_valid(f) and f.alive:
				seats[i].ticks+=1
				seats[i].off = seats[i].off + 1 if f.state in ["down","rising"] else 0
				seats[i].longest=maxi(seats[i].longest,seats[i].off)
				var able: bool = f.state == "down" and f.dying <= 0 and f.can_stand()
				seats[i].able_down = seats[i].able_down + 1 if able else 0
				seats[i].max_able_down = maxi(seats[i].max_able_down,seats[i].able_down)
	if trace != null:
		trace.finish()
	if replaying or capture:
		print("JOURNEY_POSITIONS ", JSON.stringify({"id":trial, "stage":stage, "bout":card.bout, "time":m.time, "ticks":ticks, "actors":_positions(m)}))
	var row := {"id":trial,"players":players,"seed":sd,"stage":stage,"bout":card.bout,
		"card":card.kind,"arena":m.arena.theme,"attempt":serial,"visit":visits[stage],"seats":seats,
		"seconds":snappedf(m.time,0.01),"result":"timeout","pay":0, "fixed":loadout_test}
	row.control_seconds = 0.0
	for seat in seats:
		row.control_seconds = maxf(row.control_seconds, float(seat.max_able_down) / HZ)
	if m.stage_info.has("survival_ids"):
		row.survival = 1
		if result.get("won",false):
			var doubled := Match.paid(2.0 * float(m.stage_info.stagePay))
			row.double_paid = int(int(m.bout_purse.get("base",-1)) == doubled)
	if result.has("won"):
		row.result="win" if result.won else "loss"
		row.pay=result.pay
		row.purse=m.bout_purse
		if not loadout_test and not replaying:
			_settle(result,m,balances,row)
	elif m.over:
		row.result = "error"
	for e in people:
		e.erase("drive")
	m.queue_free()
	await get_tree().process_frame
	return row

# Ground-plane separation to the nearest living opponent, excluding harmless
# actors such as surrendered enemies. Injured opponents can still fight down.
static func _positions(m: Match) -> Array:
	var positions := []
	for e in m.entities:
		var f = e.f
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
			continue
		var p: Vector3 = f.torso.global_position
		var actor := {"id":e.id, "team":e.team, "state":f.state, "x":p.x, "y":p.y, "z":p.z,
			"harmless":e.get("harmless",false), "nearest_id":null, "distance_m":null}
		if f is Fighter:
			actor.crawling = f.crawling
			actor.fights_down = f.fights_down()
			actor.can_stand = f.can_stand()
			actor.dying = f.dying
		var best := INF
		for other in m.entities:
			var foe = other.f
			if other.team == e.team or other.get("harmless",false) or not is_instance_valid(foe) or not foe.alive or not is_instance_valid(foe.torso):
				continue
			var d: Vector3 = p - foe.torso.global_position
			var distance := Vector2(d.x, d.z).length()
			if distance < best:
				best = distance
				actor.nearest_id = other.id
				actor.distance_m = distance
		positions.append(actor)
	return positions

# Compare the owned character after normalization by the save reader. JSON
# parses whole numbers as floats. Both sides therefore take the same round trip.
func _fingerprint() -> String:
	var state := [menu.coins(), menu.body(), menu.arms(), menu.kit(), menu.worn_armor(),
		menu.armor_wear(), menu.training_stats(), Skills.state(Save.get_value("evo_skills"),run_id),
		Save.get_value("rep",0), Save.get_value("evo_own_checkpoint",{}),
		Save.get_value("coop_checkpoint_save" if party else "checkpoint_save",{})]
	return JSON.stringify(JSON.parse_string(JSON.stringify(state))).sha256_text()

func _settle(result: Dictionary, m: Match, before: Array, row: Dictionary) -> void:
	menu.match_=m
	menu.fell_back=0
	menu._settle_evolution(result)
	menu.match_=null
	if not m.result_saved or result.has("_save_failed"):
		row.result="error"
		return
	var back := menu.fell_back
	var roster: Dictionary = Save.get_value("coop_evo_skill_roster",{}).get("profiles",{})
	var rev := Save.evolution_revision(party)
	row.back=back
	row.accounts=[]
	for i in players:
		activate(i)
		if i>0:
			menu.fell_back = 0
			if result.won:
				var key: String=m.evo_skill_roster[i+1]
				var receipt: Dictionary=result.earned_guest_receipts.get(key,{})
				if receipt.is_empty() or not menu._recover_evo_receipt(receipt):
					row.result="error"
					break
				if roster.has(key):
					Save.set_value("evo_skills",roster[key])
			else:
				var guest := {"won":false,"stage":stage,"bout":row.bout,"pay":0,
					"checkpoint_restore":result.get("checkpoint_restore",[]),
					"story":result.get("story_guests",{}).get(str(i+1),{})}
				if m.has_method("_guest_credit"):
					var credit: Dictionary = m.call("_guest_credit",m.humans()[i],false)
					guest.personal_kills = credit.kills
					guest.missions = credit.missions
				if not menu._write_evo_guest_receipt(guest,m.result_id,1) or menu.fell_back != back:
					row.result="error"
					break
				if back == 0:
					menu._campaign_lost({"coop":true})
			Save.set_value("coop_evolution_revision",rev)
			Save.save()
		var wallet := menu.coins()
		if Save.last_error != OK:
			row.result="error"
			break
		var fingerprint := _fingerprint()
		Save.reset()
		Save.load_save()
		if party:
			Save.box_begin({},"coop",run_id)
		if menu.coins()!=wallet or not FileAccess.file_exists(Save.path) or _fingerprint()!=fingerprint:
			row.result="error"
		row.accounts.append({"player":i+1,"before":before[i],"after":wallet,"delta":wallet-int(before[i])})
	activate(0)
	if result.won and row.result != "error":
		for i in range(1,players):
			if not Receipts.acknowledge(m.evo_skill_roster[i+1],m.result_id,run_id,rev):
				row.result = "error"

func play(spec: Dictionary) -> Dictionary:
	begin(spec)
	var stop := {"id":trial,"reason":"limit","bouts":0,"players":players}
	while serial < int(spec.budget):
		serial+=1
		visits[stage]=int(visits.get(stage,0))+1
		var row := await fight(gate(),int(spec.seconds),spec)
		print("JOURNEY_BOUT ",JSON.stringify(row))
		stop.bouts=serial
		stop.stage=stage
		if row.result in ["timeout","error"]:
			stop.reason=row.result
			break
		if loadout_test:
			stop.reason="fixed"
			break
		if row.result=="loss" and row.back==0:
			stop.reason="reset"
			break
		if row.result=="win" and stage==64:
			stop.reason="completed"
			break
		stage=int(Save.get_value("coop_stage" if party else "stage",1))
	return stop
