extends Node
## A competitive round never offers or accepts rescue, even for two teammates
## or when an old client sends the held button in its input packet.

var t

func _room(mode: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": mode, "stage": 1, "role": "host", "headless": true, "seed": 9,
		"peers": [{"id": 7, "name": "Friend", "loadout": {"main": "axe"}}],
		"teams": {1: 0, 7: 0}, "decrees": [], "hazards": []})
	return m

func test_competitive_fatal_blow_does_not_wait_for_rescue() -> void:
	for mode in ["pvp", "teams"]:
		var m := _room(mode)
		var other: Dictionary = m.humans()[1]
		t.eq(other.team == m.me.team, mode == "teams", "%s: correct opponents or teammates" % mode)
		m.me.f.die("wounds")
		t.check(not m.me.f.alive and m.me.f.dying == 0.0 and not m.me.f.spared, "%s: fatal hit resolves immediately" % mode)
		m.queue_free()
		await get_tree().physics_frame

func test_no_competitive_prompt_or_lift_even_with_a_stale_dying_state() -> void:
	var m := _room("teams")
	var hud := Hud.new(m)
	var helper: Dictionary = m.me
	var fallen: Dictionary = m.humans()[1]
	fallen.f.teleport(helper.f.torso.global_position + Vector3.RIGHT * 0.8)
	fallen.f.dying = 6.0
	for mode in ["duel", "bo3", "ffa", "pvp", "teams", "king", "tourney", "hill", "lastLimb", "forgefight"]:
		m.mode = mode
		for role in ["host", "guest"]:
			m.role = role
			t.check(m.dying_friend_of(helper) == null, "%s/%s: no selectable rescue" % [mode, role])
			var prompt := hud._prompt_for(helper.f)
			t.check(prompt.is_empty() or not prompt[0].has("revive"), "%s/%s: no B prompt" % [mode, role])
			t.check(hud._prompt_for(fallen.f).is_empty(), "%s/%s: no promise of rescue" % [mode, role])
		m.role = "host"
		helper.input = {"revive": true}
		m._lift_tick(Fighter.LIFT_T + 0.1)
		t.eq(fallen.f.dying, 6.0, "%s: the host cannot lift a fallen player" % mode)
	# A packed command from an older client keeps all other buttons.
	var old := PlayerInput.unpack(PlayerInput.pack({"revive": true, "kick": true, "grip": true}))
	t.check(old.revive, "legacy packet carries the held button")
	var received := m._fair_input(fallen, old)
	t.check(not received.revive and received.kick and received.grip, "host filters only rescue")
	m.probe_input = {"revive": true, "grip": true}
	for role in ["host", "guest"]:
		m.role = role
		var inp := m._player_input(helper.f, 1.0 / 120.0)
		t.check(not inp.revive and inp.grip, "%s: held rescue ignored before prediction" % role)
	hud.free()
	m.queue_free()

func test_cooperative_lifts_require_a_teammate_and_work_for_a_guest() -> void:
	var m := _room("campaign")
	var hud := Hud.new(m)
	var helper: Dictionary = m.humans()[1]
	var f: Fighter = m.me.f
	helper.f.teleport(f.torso.global_position + Vector3.RIGHT * 0.8)
	f.die("wounds")
	t.check(f.alive and f.dying > 0.0, "cooperative lethal wound allows rescue")
	for mode in ["campaign", "coop", "hunt", "endless"]:
		m.mode = mode
		m.role = "guest"
		t.check(m.dying_friend_of(helper) == m.me, "%s: friend can be selected" % mode)
		t.eq(hud._prompt_for(helper.f)[0], ["revive"], "%s: rescue key remains visible" % mode)
		t.check(not hud._prompt_for(f).is_empty(), "%s: fallen player sees time left" % mode)
	m.mode = "campaign"
	m.role = "host"
	helper.team = 1
	t.check(not m._may_spare(f, "wounds") and m.dying_friend_of(helper) == null, "opponents can never rescue one another")
	helper.team = m.me.team
	helper.input = m._fair_input(helper, PlayerInput.unpack(PlayerInput.pack({"revive": true})))
	m._lift_tick(Fighter.LIFT_T + 0.1)
	t.check(f.alive and f.dying == 0.0 and f.lifts == 1, "host accepts a cooperative player's rescue input")
	hud.free()
	m.queue_free()

func _campaign(size: int) -> Match:
	var peers := []
	for i in size - 1:
		peers.append({"id": 7 + i, "name": "Ally%d" % i, "loadout": {"main": "axe"}})
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 1, "role": "host", "headless": true,
		"evolution": true, "coop": true, "peers": peers, "seed": 9, "decrees": [], "hazards": []})
	return m

func test_two_patients_never_share_a_rescue_clock() -> void:
	var m := _campaign(3)
	var actors := m.humans()
	var a: Fighter = actors[1].f
	var b: Fighter = actors[2].f
	a.teleport(Vector3(0.6, 0, -6))
	b.teleport(Vector3(-1.2, 0, -6))
	a.die("wounds")
	b.die("wounds")
	m.me.input = {"revive": true}
	m._lift_tick(2.4)
	a.teleport(Vector3(1.5, 0, -6))
	m._lift_tick(0.1)
	t.check(a.dying > 0.0 and b.dying > 0.0, "moving closer to a different patient starts from zero")
	m._lift_tick(2.39)
	t.eq(b.lifts, 0, "the new patient still needs the last 0.01s")
	m._lift_tick(0.01)
	t.check(a.dying > 0.0 and b.lifts == 1, "only the second patient gets up")
	m.queue_free()

func test_same_tick_rescuers_are_order_independent() -> void:
	var m := _campaign(4)
	var actors := m.humans()
	var guest: Dictionary = actors[1]
	var a: Fighter = actors[2].f
	var b: Fighter = actors[3].f
	guest.f.teleport(Vector3(0.2, 0, -6))
	a.teleport(Vector3(0.6, 0, -6))
	b.teleport(Vector3(-1.2, 0, -6))
	a.die("wounds")
	b.die("wounds")
	m.me.input = {"revive": true}
	guest.input = {"revive": true}
	m.entities.reverse()
	m._lift_tick(1.3)
	t.check(a.lifts == 0 and b.lifts == 0, "two helpers cannot add their elapsed time")
	m._lift_tick(1.2)
	t.check(a.lifts == 1 and b.lifts == 0, "no redirection of the second hold in the same tick")
	t.eq(m.me.get("story_lifts", 0), 1, "same-tick credit goes to the lower fighter ID")
	t.eq(guest.get("story_lifts", 0), 0, "only one tally for the lift")
	t.check(m.me.get("lift_t", 0.0) == 0.0 and guest.get("lift_t", 0.0) == 0.0, "both timers cleared")
	m.queue_free()

func test_hold_requires_all_300_ticks_even_after_interruptions() -> void:
	var m := _campaign(2)
	var helper: Dictionary = m.humans()[1]
	m.me.f.die("wounds")
	helper.input = {"revive": true}
	for reason in ["release", "distance", "fall", "disconnect"]:
		m._lift_tick(2.4)
		match reason:
			"release": helper.input.revive = false
			"distance": helper.f.teleport(Vector3(3, 0, -6))
			"fall": helper.f.state = "down"
			"disconnect": m.reserve_bout_peer(7, 10)
		m._lift_tick(0.2)
		t.check(m.me.f.dying > 0.0 and helper.get("lift_t", 0.0) == 0.0, "%s cancels the helper's hold" % reason)
		helper.f.teleport(Vector3(0.8, 0, -6))
		helper.f.state = "stand"
		helper.input = {"revive": true}
	helper.erase("resume_seat")
	helper.erase("resume_until")
	for tick in 299:
		m._lift_tick(1.0 / 120.0)
	t.eq(m.me.f.lifts, 0, "299 ticks are not enough")
	m._lift_tick(1.0 / 120.0)
	t.eq(m.me.f.lifts, 1, "exactly 300 ticks complete a hold")
	m.queue_free()

func test_last_blow_resolves_before_the_lift() -> void:
	var m := _campaign(2)
	var victim: Fighter = m.me.f
	var helper: Dictionary = m.humans()[1]
	helper.input = {"revive": true}
	var causes := []
	victim.died.connect(func(_f, why): causes.append(why))
	victim.die("wounds")
	victim.dying = 5.0
	m._lift_tick(2.49)
	var shin: VoxelPart = victim.by_name.shinR
	var hit := {"impulse": 4.0, "type": "blunt", "point": shin.global_position,
		"dir": Vector3.FORWARD, "axis": Vector3.FORWARD, "edge": Vector3.ZERO}
	victim.apply_hit(shin, hit)
	t.check(victim.alive and victim.dying == 2.5, "a landed blow shortens the window")
	victim.apply_hit(shin, hit)
	m._lift_tick(0.01)
	victim.lift()
	t.check(not victim.alive and victim.dying == 0.0 and victim.lifts == 0, "a blow using up the timer is terminal")
	t.eq(causes, ["bleed"], "one death with the same cause as clock expiry")
	m.queue_free()

func test_repeat_windows_and_fatal_injury_cancel_rescue() -> void:
	var m := _campaign(2)
	var f: Fighter = m.me.f
	var friend: Dictionary = m.humans()[1]
	friend.input = {"revive": true}
	for seconds in [20, 15, 10, 8, 8]:
		f.die("wounds")
		t.eq(f.dying, float(seconds), "each new fall has the correct deadline")
		m._lift_tick(Fighter.LIFT_T)
		t.check(f.alive and f.dying == 0.0, "rescued in time")
	f.die("wounds")
	m._lift_tick(2.4)
	f.die("heart")
	m._lift_tick(0.1)
	f.lift()
	t.check(not f.alive and f.dying == 0.0 and f.lifts == 5, "a fatal injury clears the timer and prevents a late lift")
	m.queue_free()

func test_campaign_return_preserves_live_body_and_stops_at_120_seconds() -> void:
	var m := _campaign(2)
	var guest: Dictionary = m.humans()[1]
	var f: Fighter = guest.f
	f.blood = 48.0
	guest.inventory = {"bandage": 2}
	m.evo_skill_roster[7] = "player"
	m.evo_skill_loadouts[7] = {"pressure": 1}
	Net.peers[7] = {"seq": 10, "back": true}
	m.reserve_bout_peer(7, 10)
	m.drop_peer(7)
	guest.resume_until -= 119000
	t.check(m.resume_bout_peer(7, 10), "second 119 still accepts a return on the same peer ID")
	t.check(m.evo_skill_roster.get(7) == "player" and m.evo_skill_loadouts.get(7) == {"pressure": 1}, "peer reuse keeps skills")
	t.check(m.humans().size() == 2 and is_same(m.humans()[1].f, f) and f.blood == 48.0 and guest.inventory == {"bandage": 2}, "no extra body, healing or item loss")
	t.check(not m.resume_bout_peer(7, 10), "reservation consumed once")
	Net.peers.erase(7)
	Net.peers[9] = {"seq": 10, "back": true}
	m.reserve_bout_peer(7, 10)
	f.die("heart")
	t.check(not m.resume_bout_peer(9, 11), "a different seat cannot take the body")
	t.check(m.resume_bout_peer(9, 10) and not guest.f.alive and guest.peer == 9, "a different peer ID reclaims the same dead body")
	t.check(m.evo_skill_roster.get(9) == "player" and not m.evo_skill_roster.has(7), "skill record follows the returning seat")
	m.reserve_bout_peer(9, 10)
	guest.resume_until -= 120000
	t.check(not m.resume_bout_peer(9, 10), "second 120 is past the deadline")
	guest.resume_until -= 1000
	t.check(not m.resume_bout_peer(9, 10), "second 121 is past the deadline")
	Net.peers.erase(9)
	m.queue_free()

const LoanSession = preload("res://scripts/game/evolution_skill_session.gd")
const Trials = preload("res://scripts/game/campaign_trials.gd")
const LATE := "0d15366984ad720a372800e2ae61b52e"
const START := "1d15366984ad720a372800e2ae61b52e"
const ARMED := "2d15366984ad720a372800e2ae61b52e"

func _loan_peer(id: int) -> Dictionary:
	var gear := Net.sanitize_loadout(Arms.loadout(Arms.empty()))
	return {"id": id, "name": "Ally%d" % id, "loadout": gear, "worn": {"R": [4]}, "kit": {"bandage": 2}}

func _loan_opts(stage: int, peers: Array) -> Dictionary:
	return {"mode": "campaign", "role": "host", "headless": true, "stage": stage,
		"evolution": true, "coop": true, "peers": peers, "seed": 9, "decrees": [], "hazards": []}

func _loan_session():
	Save.coop_open(183)
	Save.box_begin({}, "coop", 183)
	Save.new_rules(true, true)
	var session := LoanSession.new(self)
	session._scope_links(183)
	session._links = {7: LATE, 8: START, 9: ARMED}
	return session

func test_loan_only_for_late_starter_and_until_personal_boss() -> void:
	var old := ",".join(Trials._active.keys())
	var session = _loan_session()
	Trials.set_for_test("")
	var disabled := _loan_opts(2, [_loan_peer(7)])
	session.prepare(disabled)
	t.check(not disabled.has("evo_loans") and Save.get_value(LoanSession.LOAN_ROSTER) == null, "disabled trial records nothing")
	Trials.set_for_test("loan")
	var first := _loan_opts(1, [_loan_peer(8)])
	session.prepare(first)
	t.eq(first.evo_loans, {}, "initial roster keeps its stick")
	var armed := _loan_peer(9)
	armed.loadout.off = "roundShield"
	var late := _loan_opts(2, [_loan_peer(7), _loan_peer(8), armed, _loan_peer(10)])
	session.prepare(late)
	t.eq(late.evo_loans, {7: LATE}, "only the new, identified starter qualifies")
	var next := _loan_opts(3, [_loan_peer(7), _loan_peer(9)])
	next.peers[0].loadout.main = "axe"
	session.prepare(next)
	t.eq(next.evo_loans, {}, "personal arms take precedence, selling an original weapon cannot qualify")
	var boss := _loan_opts(4, [_loan_peer(7)])
	session.prepare(boss)
	t.eq(boss.evo_loans, {7: LATE}, "loan still available entering first boss")
	var m := Match.new()
	add_child(m)
	m.setup(boss)
	m._evo_skill_participation(m.humans()[1])
	session.awards({"won": false, "bout": 4}, m)
	session.prepare(boss)
	t.eq(boss.evo_loans, {7: LATE}, "failed attempt does not consume entitlement")
	session.awards({"won": true, "bout": 4}, m)
	session._links[11] = LATE
	var won := _loan_opts(5, [_loan_peer(11)])
	session.prepare(won)
	t.eq(won.evo_loans, {}, "boss receipt expires loan across new peer ID before choosing the reward")
	m.queue_free()
	Save.box_end()
	Trials.set_for_test(old)

func test_borrowed_arms_never_become_owned_or_billed_after_shed_or_reconnect() -> void:
	var old := ",".join(Trials._active.keys())
	Trials.set_for_test("loan")
	var session = _loan_session()
	var opts := _loan_opts(3, [_loan_peer(7)])
	var source: Dictionary = opts.peers[0].duplicate(true)
	Save.set_value("arms", Arms.empty())
	var owned: Dictionary = Save.get_value("arms").duplicate(true)
	session.prepare(opts)
	var m := Match.new()
	add_child(m)
	m.setup(opts)
	var guest: Dictionary = m.humans()[1]
	var f: Fighter = guest.f
	t.check(guest.spec.get("loan") == true and guest.spec.loadout.main == "gladius" and guest.spec.loadout.off == "roundShield", "borrowed presets reach the actual match")
	if guest.spec.get("loan") == true:
		var blade: Weapon = f.weapons.R
		t.check(blade.alive[4] != 0 and f.weapons.L.is_shield, "starter wear not copied onto borrowed weapon")
		blade.remove_voxels([blade.alive.size() - 1])
		f.arm.L.fore.severed = true
		var shield: Weapon = f.release("L")
		t.check(f.fell_with_arm.L == shield, "shield shed with the arm")
		var outgoing := m._spawn_msg(guest)
		Match._resume_loan(outgoing, f)
		t.check(outgoing.loadout.off == "" and outgoing.worn.R.has(blade.alive.size() - 1), "resume packet reflects the actual missing shield and chipped sword")
		Net.peers[15] = {"seq": 50, "back": true}
		m.reserve_bout_peer(7, 50)
		t.check(m.resume_bout_peer(15, 50) and f.weapons.L == null and is_same(f.weapons.R, blade), "return restores neither dropped equipment nor wear")
		Net.peers.erase(15)
		var gear := m._settlement_gear(guest, {})
		t.eq(gear.weapons, {}, "no damage for either borrowed side")
		t.eq(gear.kit, Net.sanitize_kit(source.kit), "consumable bag unchanged")
		m.me.f.release("L")
		t.check(m.me.f.pick_up("L", shield) and not m.wear_of(m.me).has("L"), "a second holder cannot be billed for the loan")
	t.eq(opts.peers[0], source, "no edits to peer-owned equipment")
	t.eq(Save.get_value("arms"), owned, "no personal gear or rack changes")
	t.check(Arms.sell(owned, "R").has("error") and Arms.sell(owned, "L").has("error"), "the smith has no loan to buy")
	m.queue_free()
	Save.box_end()
	Trials.set_for_test(old)
