extends Node

const Coach := preload("res://scripts/ui/evolution_coach.gd")
const Skills := preload("res://scripts/game/evolution_skills.gd")
var t

class Arm:
	var weapons := {}
	var usable := true
	func hand_works(_side: String) -> bool:
		return usable

class Shield:
	var is_shield := true
	var holder
	var voxels := 1
	func alive_count() -> int:
		return voxels

class CoachYard:
	var match_ := {}
	func in_yard() -> bool:
		return true

func test_shield_requires_working_arm_and_intact_held_shield() -> void:
	var yard := CoachYard.new()
	var arm := Arm.new()
	var shield := Shield.new()
	yard.match_ = {"me": {"f": arm}}
	t.eq(Coach._has_shield(yard), false, "the coach inspects the actual yard fighter")
	for side in ["L", "R"]:
		arm.weapons = {side: shield}
		shield.holder = arm
		t.eq(Coach._has_shield(yard), true, "either working hand")
		shield.voxels = 0
		t.eq(Coach._has_shield(yard), false, "broken")
		shield.voxels = 1
		arm.usable = false
		t.eq(Coach._has_shield(yard), false, "injured hand")
		arm.usable = true
		shield.holder = null
		t.eq(Coach._has_shield(yard), false, "dropped")
	for id in Skills.SKILLS:
		t.eq(Coach._inactive(id, false), id in ["shield_breath", "brace"], "only shield-dependent skills")
		t.eq(Coach._inactive(id, true), false, "shield available")

const Menu := preload("res://scripts/ui/menu.gd")

func _menu(personal: Dictionary, dim := Vector2i(1600,900)) -> Menu:
	var viewport := SubViewport.new()
	viewport.size = dim
	viewport.disable_3d = true
	add_child(viewport)
	var menu := Menu.new()
	menu.backdrop_off = true
	viewport.add_child(menu)
	var yard := Match.new()
	yard.mode = "yard"
	yard.set_physics_process(false)
	viewport.add_child(yard)
	menu.match_ = yard
	Save.data.evolution = true
	Save.data.evolution_run = 17
	Save.data.evo_skills = personal.duplicate(true)
	menu.show_screen("evo_skills")
	return menu

func _offer(ids: Array, wins := 1) -> Dictionary:
	var profile := {}
	for i in wins:
		profile = Skills.award(profile,17,1,4*(i+1),"boss","a".repeat(32))
		profile.pending = [profile.pending.back()]
	profile.pending[0].offer = ids
	return profile

func _has_text(parent: Node, target: String) -> bool:
	for label in parent.find_children("*","Label",true,false):
		if label.text == target:
			return true
	return false

func _button(menu: Menu, key: String) -> Button:
	for b in menu.panel.find_children("*","Button",true,false):
		if b.name == key or b.get_meta("key","") == key:
			return b
	return null

func _press(menu: Menu, key: String) -> void:
	var b := _button(menu,key)
	if t.check(b != null and b.is_visible_in_tree() and not b.disabled, "reachable %s" % key):
		b.pressed.emit()

func _steps() -> void:
	for i in 6:
		await get_tree().process_frame

func test_three_offers_and_inactive_skill_actions() -> void:
	var data := _offer(["brace","shield_breath","cover"])
	var m := _menu(data)
	var choices := m.panel.find_children("Reward_*", "Button", true, false)
	t.check(not m.bg.visible, "the yard remains visible behind the reward")
	t.eq(choices.size(), 3, "one standard per live offer")
	for card in choices:
		t.eq(card.position.y, choices[0].position.y, "three rewards in one row")
		t.check(card.icon == null, "no generic icon")
		t.eq(_has_text(card,Loc.t("Inactive · needs a working shield")), card.name != &"Reward_cover", "only shield skills warn")
	t.check(_button(m, "CoachLesson") != null or _button(m,"Try the yard lesson") != null, "lesson remains available")
	_press(m, "Reward_brace")
	t.eq(Save.data.evo_skills, data, "preview does not consume the reward")
	_press(m,"RewardConfirm")
	t.eq(Save.data.evo_skills.equipped, ["brace"], "can take a shield skill before owning a shield")
	t.check(_has_text(_button(m,"Skill_brace"), Loc.t("Inactive · needs a working shield")), "shield requirement remains visible in tree")
	_press(m, "SkillAction")
	t.eq(Save.data.evo_skills.equipped, [], "unequip shield skill")
	_press(m, "SkillAction")
	t.eq(Save.data.evo_skills.equipped, ["brace"], "can equip it again")
	m.get_parent().queue_free()

func test_first_visit_shows_all_families_and_twelve_independent_skills() -> void:
	var m := _menu(Skills.state({},17))
	t.check(_has_text(m.panel, Loc.t("Defeat a boss and choose one reward. Equipped skills trigger automatically in campaign fights.")), "how skills work")
	t.check(_has_text(m.panel,Loc.t("First slot after boss 1")), "first milestone")
	t.check(m.panel.find_children("*","MenuButton",true,false).is_empty(), "no swap without skills")
	t.eq(m.panel.find_children("Skill_*","Button",true,false).size(), 12, "all skills inspectable without learning")
	for family in Skills.STYLES:
		var banner := _button(m,"family:"+family)
		t.check(banner.tooltip_text.contains(Loc.t(Coach.FAMILY_HINTS[family])), "specialty named")
		t.check(banner.tooltip_text.contains(Loc.t(Coach.FAMILY_ACTION)), "tooltip explains choosing and clearing")
		t.check(banner.accessibility_description.contains(Loc.t("Specialization affects future reward choices only. It grants no bonus by itself.")), "preference explained")
		_press(m,"family:"+family)
		t.eq(Save.data.evo_skills.style, family, "preference applies to future draws")
		for other in Skills.STYLES:
			t.eq(_button(m, "family:" + other).button_pressed, other == family, "only the chosen header is active")
	t.check(_button(m, "CoachPreference") == null, "no duplicate family selector")
	t.check(not _has_text(m.panel, Loc.t("Preferred family")), "no duplicate family caption")
	_press(m, "family:" + Save.data.evo_skills.style)
	t.eq(Save.data.evo_skills.style, "", "reselecting clears preference")
	for family in Skills.STYLES:
		t.check(not _button(m, "family:" + family).button_pressed, "no active family after clearing")
	for id in Skills.SKILLS:
		_press(m, "Skill_" + id)
		var inspector: Control = m.panel.find_child("Coach",true,false).inspector
		t.check(_has_text(inspector,Coach._benefit(id,1)) and _has_text(inspector,Loc.t(Coach.COPY[id][1])), "actual rank and trigger for " + id)
		t.check(_button(m,"SkillAction") == null, "no buying locked skills")
	t.eq(Save.data.evo_skills.ranks, {}, "no training granted by previewing branches")
	m.get_parent().queue_free()

func test_single_skill_shows_both_ranks_and_only_unequip() -> void:
	var state := _offer(["pressure","precision","reset_stance"])
	state = Skills.choose(state,17,state.pending[0].id,"pressure")
	var m := _menu(state)
	var node := _button(m,"Skill_pressure")
	t.check(node.button_pressed and node.accessibility_name.contains(Loc.t("Equipped")), "active skill selected")
	t.eq(node.accessibility_description,Coach._effect("pressure",1), "full effect")
	t.check(_has_text(m.panel,Coach._benefit("pressure",1)), "current rank")
	t.check(_has_text(m.panel,Loc.t("Rank II") + "   " + Coach._benefit("pressure",2)), "next rank")
	t.check(m.panel.find_children("*","MenuButton",true,false).is_empty(), "single equipped skill has no replacement")
	t.eq(_button(m,"SkillAction").text,Loc.t("Unequip"), "only unequip")
	_press(m,"SkillAction")
	t.eq(Save.data.evo_skills.equipped, [], "unequipped")
	t.check(_button(m,"Skill_pressure").accessibility_name.contains(Loc.t("In reserve")), "still learned")
	m.get_parent().queue_free()

func test_replacements_are_explicit_and_rewards_can_be_saved() -> void:
	var profile := _offer(["cover","brace","silver"])
	profile.ranks = {"brace":1,"pressure":1}
	profile.equipped = ["brace"]
	var m := _menu(profile)
	_press(m, "CoachCollection")
	_press(m,"Skill_pressure")
	var swap := _button(m,"SkillAction") as MenuButton
	t.eq(swap.get_popup().item_count,1,"reserve skill requires explicit replacement")
	swap.get_popup().index_pressed.emit(0)
	t.eq(Save.data.evo_skills.equipped, ["pressure"], "chosen replacement applied")
	t.check(_button(m,"Skill_pressure").is_visible_in_tree(),"host redraw preserves the tree")
	t.check(_button(m,"Skill_pressure").button_pressed, "host redraw preserves the inspected node")
	_press(m,"CoachReward")
	_press(m,"Reward_cover")
	var keep := (_button(m,"RewardConfirm") as MenuButton).get_popup()
	t.eq(keep.item_count,2,"save or replace")
	for i in keep.item_count:
		t.check(keep.get_item_icon(i) == null and not keep.get_item_text(i).is_empty(), "named replacement actions")
	t.eq(keep.get_item_text(0),Loc.t("Save for later"), "first option leaves current loadout alone")
	keep.index_pressed.emit(0)
	t.eq(Save.data.evo_skills.equipped,["pressure"],"no automatic replacement")
	t.eq(Save.data.evo_skills.ranks.cover,1,"unlocked skill saved in reserve")
	Save.data.evo_skills = profile.duplicate(true)
	m.show_screen("evo_skills")
	for id in ["brace","silver"]:
		_press(m,"Reward_"+id)
		t.check(not (_button(m,"RewardConfirm") is MenuButton),"active upgrade or cosmetic uses no slot")
	_press(m,"Reward_cover")
	(_button(m,"RewardConfirm") as MenuButton).get_popup().index_pressed.emit(1)
	t.eq(Save.data.evo_skills.equipped,["cover"],"select and replace in one request")
	m.get_parent().queue_free()

func test_stale_offer_and_rank_upgrade() -> void:
	var data := _offer(["cover","brace","silver"])
	data.ranks = {"cover":2,"brace":1}
	data.equipped = ["brace"]
	var m := _menu(data)
	t.check(_button(m,"Reward_cover").disabled, "rank two cannot upgrade")
	t.check(_button(m,"Reward_brace").button_pressed, "first viable skill selected instead")
	t.check(_has_text(_button(m,"Reward_cover"),Coach._benefit("cover",2)), "max value stays in catalogue")
	_press(m,"RewardConfirm")
	t.eq(Save.data.evo_skills.ranks.brace, 2, "rank upgraded")
	t.eq(Save.data.evo_skills.equipped, ["brace"], "still equipped only once")
	t.check(_has_text(m.panel, Loc.t("Maximum rank")), "no inaccessible next rank")
	m.get_parent().queue_free()

func test_selecting_a_skill_is_reversible_until_confirmation() -> void:
	var data := _offer(["pressure","precision","reset_stance"],2)
	data.ranks = {"shield_breath":1}
	data.equipped = ["shield_breath"]
	data.style = "berserker"
	var m := _menu(data)
	var pressure := _button(m,"Reward_pressure")
	t.eq(StationKit.first_focus(m.panel),pressure,"gamepad starts at the selected reward")
	t.check(pressure.button_pressed and _has_text(pressure,"+3% melee damage"),"selected and exact bonus")
	t.check(_has_text(_button(m,"Reward_reset_stance"),"+4 stamina"), "uses actual Back in stance value")
	_press(m,"Reward_precision")
	var precision := _button(m,"Reward_precision")
	t.eq(precision.accessibility_description,Coach._effect("precision",1),"full accessible description")
	t.check(precision.button_pressed and not pressure.button_pressed,"one preview")
	_press(m,"CoachCollection")
	_press(m,"Skill_reset_stance")
	_press(m,"ReviewSkill")
	t.check(_button(m,"Reward_reset_stance").button_pressed,"review jumps to that offer")
	_press(m,"Reward_precision")
	_press(m,"CoachCollection")
	_press(m,"CoachReward")
	t.check(precision.button_pressed and precision.is_visible_in_tree(),"choice remembered")
	t.eq(Save.data.evo_skills,data,"changing tabs and inspecting nodes did not consume anything")
	var confirm := _button(m,"RewardConfirm")
	t.eq(precision.get_node(precision.focus_neighbor_bottom),confirm,"Down reaches confirm")
	t.eq(confirm.get_node(confirm.focus_neighbor_top),precision,"Up reaches selected card")
	t.check(confirm.accessibility_name.contains("Precision"),"confirmation identifies skill")
	_press(m,"RewardConfirm")
	t.eq(Save.data.evo_skills.equipped,["shield_breath","precision"],"only the last preview fills the new slot")
	t.eq(Save.data.evo_skills.pending,[],"claimed exactly once")
	t.check(_button(m,"Skill_precision").button_pressed,"new skill selected in tree")
	t.check(_has_text(m.panel,Loc.t("Third slot after boss 4")),"next unlock")
	m.get_parent().queue_free()

func test_preference_does_not_reroll_and_postponement_preserves_offer() -> void:
	var data := _offer(["pressure","reset_stance","precision"])
	var m := _menu(data)
	_press(m,"CoachCollection")
	_press(m,"family:hunter")
	t.eq(Save.data.evo_skills.pending,data.pending,"host leaves frozen offers intact")
	_press(m, "family:hunter")
	t.eq(Save.data.evo_skills.pending,data.pending,"clearing also leaves frozen offers intact")
	_press(m,"CoachReward")
	_press(m,"CoachExit")
	t.check(not m.visible and Save.data.evo_skills.pending == data.pending, "choose later leaves a pending award")
	m.get_parent().queue_free()

func test_family_header_enter_and_pad_toggle_preserve_focus_and_reward() -> void:
	var old := StationKit.keys_on
	StationKit.keys_on = true
	var state := _offer(["pressure", "light_step", "reset_stance"])
	var m := _menu(state)
	_press(m, "Reward_light_step")
	_press(m, "CoachCollection")
	await _steps()
	var key := "family:duelist"
	t.check(_button(m, "Skill_light_step").has_focus(), "tree starts on the previewed skill")
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.physical_keycode = KEY_UP
	for down in [true, false]:
		up.pressed = down
		m.get_viewport().push_input(up, true)
	t.check(_button(m, key).has_focus(), "Up from the first skill reaches its family")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	for event in [enter, pad]:
		for down in [true, false]:
			event.pressed = down
			m.get_viewport().push_input(event, true)
		await _steps()
		var header := _button(m, key)
		t.check(header.has_focus(), "focus stays on the same header after approval")
		t.eq(header.button_pressed, event == enter, "Enter selects and pad A clears")
		t.eq(Save.data.evo_skills.style, "duelist" if event == enter else "", "saved selection follows the header")
		t.check(_button(m, "Skill_light_step").button_pressed, "inspected node survives family toggle")
	_press(m, "CoachReward")
	t.check(_button(m, "Reward_light_step").button_pressed, "chosen preview is unchanged")
	t.eq(Save.data.evo_skills, state, "no reward, rank or equipment changes")
	StationKit.keys_on = old
	m.get_parent().queue_free()

func test_scaled_reward_and_tree_keep_actions_on_screen() -> void:
	var lang := Loc.code()
	var data := _offer(["shield_breath","light_step","read_signs"],4)
	data.ranks = {"pressure":1,"brace":2,"shield_breath":1,"light_step":1}
	data.equipped = ["pressure","brace","shield_breath"]
	var sizes := {"en":Vector2i(1600,900),"de":Vector2i(1067,600),"ru":Vector2i(960,540),"pt_BR":Vector2i(680,383)}
	for option in Loc.LANGS:
		var locale: String = option[0]
		Loc.apply(locale)
		var m := _menu(data,sizes.get(locale,Vector2i(1067,600)))
		for tab in ["Reward","CoachCollection","CoachReward"]:
			if tab != "Reward":
				_press(m,tab)
			await _steps()
			var bounds := m.get_viewport_rect().grow(1)
			t.check(bounds.encloses(m.panel.get_global_rect()),"%s %s panel fits" % [locale,tab])
			for label: Label in m.panel.find_children("*","Label",true,false):
				if label.is_visible_in_tree():
					t.check(bounds.encloses(label.get_global_rect()), "%s %s label in bounds %s" % [locale,tab,label.text])
					t.check(label.get_line_count() <= label.get_visible_line_count(), "%s full text %s" % [locale,label.text])
			var exits := 0
			for b: Button in m.panel.find_children("*","Button",true,false):
				if not b.is_visible_in_tree():
					continue
				t.check(bounds.encloses(b.get_global_rect()), "%s %s button visible %s" % [locale,tab,b.name])
				if b.has_meta("leave"):
					exits += 1
			t.eq(exits,1,"single visible exit")
		m.get_parent().queue_free()
	Loc.apply(lang)

# In-memory peers exercise the actual Net.message -> Menu -> session -> coach
# route. Save and Net are shared singletons, so restore them before yielding.
const ReceiptReport = preload("res://tests/test_campaign_receipt_report.gd")
const PARTY_RUN := 231
const PARTY_REV := 3

func _party(m: Menu, guest: bool) -> Dictionary:
	var old := {"peer": Net.multiplayer.multiplayer_peer}
	for key in ["peers", "_rate", "transport", "room_kind", "coop_run", "stats", "stats_on"]:
		old[key] = Net.get(key)
	Net.peers = {}
	Net._rate = {}
	Net.stats = {}
	Net.stats_on = true
	Net.room_kind = Net.KIND_CAMPAIGN
	Net.coop_run = PARTY_RUN
	Net.transport = "test"
	Save.box_begin({"kit": {"thunderPot": 1}, "arms": {"main": Data.preset("axe"), "off": null},
		"evo_skill_owner": ("b" if guest else "a").repeat(32)}, "coop", PARTY_RUN)
	if guest:
		var peer := ReceiptReport.ConnectedGuest.new()
		Net.multiplayer.multiplayer_peer = peer
		peer.peer_connected.emit(1)
		Save.accept_host_rules(true, PARTY_RUN, PARTY_REV)
	else:
		Save.data.coop_evolution = true
		Save.data.coop_run = PARTY_RUN
		Save.data.coop_evolution_revision = PARTY_REV
		Net.peers = {2: {"name": "A"}, 3: {"name": "B"}}
	m.match_.role = "guest" if guest else "host"
	m.visible = false
	t.check(Net.active() and Net.is_host() != guest, "in-memory party role")
	return old

func _leave_party(m: Menu, old: Dictionary) -> void:
	Save.box_end()
	Net.multiplayer.multiplayer_peer = old.peer
	old.erase("peer")
	for key in old:
		Net.set(key, old[key])
	m.get_parent().queue_free()

func _client_message(secret: String, op: String, args := {}) -> Dictionary:
	return {"op": op, "secret": secret, "data": args, "run": PARTY_RUN, "revision": PARTY_REV}

func test_host_separates_boss_awards_claims_and_next_bout_loadouts() -> void:
	var solo := _offer(["pressure", "precision", "cover"])
	var m := _menu(solo)
	var old := _party(m, false)
	var session := m.evo_skill_session
	var secret := "b".repeat(32)
	for guest in [2, 3]:
		Net._receive("evo_skills", _client_message(secret if guest == 2 else "c".repeat(32), "request"), guest)
	var fight := {"mode": "campaign", "role": "host", "peers": [{"id": 2}, {"id": 3}], "evolution": true, "lap": 1}
	session.prepare(fight)
	t.eq(fight.evo_skill_roster.size(), 3, "each player has an independent skill owner")
	fight.evo_skill_participated = {fight.evo_skill_roster[1]: true, fight.evo_skill_roster[2]: true}
	var result := {"won": true, "bout": 4}
	Save.begin_result()
	session.awards(result, fight)
	t.check(Save.commit_result(), "boss rewards committed together")
	var replies := session.committed()
	var guest_profile: Dictionary = replies[2].state
	t.eq(guest_profile.pending.size(), 1, "participating guest gets a reward")
	t.check(replies[3].state.pending.is_empty(), "absent guest cannot inherit an award")
	var guest_id: String = replies[2].player
	var award: Dictionary = guest_profile.pending[0]
	m._open_evo_coach()
	var host_award: Dictionary = session.profile().pending[0]
	var pick: String = award.offer[0]
	var mine: String = host_award.offer[1] if host_award.offer[0] == pick else host_award.offer[0]
	_press(m, "Reward_" + mine)
	var request := _client_message(secret, "choose", {"receipt": award.id, "id": pick})
	Net._receive("evo_skills", request, 3)
	Net._receive("evo_skills", request.merged({"revision": PARTY_REV - 1}, true), 2)
	Net._receive("evo_skills", _client_message(secret, "choose", {"receipt": host_award.id, "id": mine}), 2)
	t.eq(session._roster()[guest_id], guest_profile, "wrong sender, stale revision and another receipt have no effect")
	for repeat in 2:
		Net._receive("evo_skills", request, 2)
	t.eq(session._roster()[guest_id].ranks, {pick: 1}, "double delivery learns once")
	t.check(_button(m,"Reward_" + mine).button_pressed, "guest claim leaves host preview alone")
	_press(m, "RewardConfirm")
	t.eq(session.profile().ranks, {mine: 1}, "host learned only the previewed skill")
	_press(m, "family:guard")
	Net._receive("evo_skills", _client_message(secret, "style", {"id": "hunter"}), 2)
	t.eq(session._roster()[guest_id].style, "hunter", "guest picks a different family")
	Net._receive("evo_skills", _client_message(secret, "style", {"id": ""}), 2)
	t.eq(session._roster()[guest_id].style, "", "guest clears only their own preference")
	t.check(session.profile().style == "guard" and _button(m, "family:guard").button_pressed, "host family preserved")
	session.prepare(fight)
	t.eq(fight.evo_skill_loadouts, {1: {mine: 1}, 2: {pick: 1}, 3: {}}, "exact loadouts for the next fight")
	Net._receive("evo_skills", _client_message(secret, "equip", {"id": pick, "equipped": false}), 2)
	session.prepare(fight)
	t.eq(fight.evo_skill_loadouts, {1: {mine: 1}, 2: {}, 3: {}}, "unequip affects only the requesting player")
	t.eq(Save.get_value("kit"), {"thunderPot": 1}, "host bag unchanged")
	_leave_party(m, old)
	t.eq(Save.get_value("evo_skills"), solo, "solo reward still pending")

func test_guest_tree_waits_for_own_host_reply_and_keeps_local_gear() -> void:
	var solo := _offer(["cover", "spacing", "resolve"])
	Save.data.kit = {"bandage": 2}
	var m := _menu(solo)
	var old := _party(m, true)
	var gear: Dictionary = Save.get_value("arms").duplicate(true)
	var session := m.evo_skill_session
	var owner := session.player_id(session._secret())
	var state := Skills.award({}, PARTY_RUN, 1, 4, "cyclops", owner)
	state.pending[0].offer = ["brace", "cover", "pressure"]
	var packet := {"op": "state", "player": owner, "run": PARTY_RUN, "revision": PARTY_REV, "state": state}
	Net._receive("evo_skills", packet, 1)
	t.check(m.visible and m.screen == "evo_skills", "first synced reward opens the coach in the yard")
	t.check(_has_text(_button(m, "Reward_brace"), Loc.t("Inactive · needs a working shield")), "guest has no shield")
	_press(m, "Reward_pressure")
	t.eq(Net.stats.get("evo_skills", 0), 0, "preview sends nothing")
	_press(m, "RewardConfirm")
	t.check(Net.stats.get("evo_skills", 0) > 0, "confirm sends a request to the host")
	t.eq(session.profile(), state, "guest cannot self-award while waiting")
	var claimed := Skills.choose(state, PARTY_RUN, state.pending[0].id, "pressure")
	packet.state = claimed
	Net._receive("evo_skills", packet, 3)
	Net._receive("evo_skills", packet.merged({"revision": PARTY_REV - 1}, true), 1)
	Net._receive("evo_skills", packet.merged({"player": "c".repeat(32)}, true), 1)
	t.eq(session.profile(), state, "no changes from a peer, stale reply or another player")
	Net._receive("evo_skills", packet, 1)
	t.check(_button(m,"Skill_pressure").button_pressed and _button(m,"Skill_pressure").is_visible_in_tree(), "host confirmation opens the chosen node")
	t.eq(session.equipped_for_guest(), {"pressure": 1}, "guest enters the next bout with its own skill")
	_press(m, "SkillAction")
	t.eq(session.profile(), claimed, "unequipping also waits for confirmation")
	packet.state = Skills.equip(claimed, PARTY_RUN, "pressure")
	Net._receive("evo_skills", packet, 1)
	t.eq(_button(m, "SkillAction").text, Loc.t("Equip"), "confirmed reserve state redrawn")
	var hunter := _button(m, "family:hunter")
	hunter.button_pressed = true # Godot toggles a header immediately before pressed.
	_press(m, "family:hunter")
	t.eq(session.profile().style, "", "family request is pending")
	t.check(not hunter.button_pressed, "selection waits for the host")
	_press(m, "CoachExit")
	packet.state = Skills.set_style(packet.state, PARTY_RUN, "hunter")
	Net._receive("evo_skills", packet, 1)
	t.check(not m.visible, "a late reply does not reopen the tree")
	m._open_evo_coach()
	hunter = _button(m, "family:hunter")
	t.check(hunter.button_pressed, "reopening shows the accepted preference")
	hunter.button_pressed = false
	_press(m, "family:hunter")
	t.check(hunter.button_pressed and session.profile().style == "hunter", "clear also awaits approval")
	packet.state = Skills.set_style(packet.state, PARTY_RUN, "")
	Net._receive("evo_skills", packet, 1)
	t.check(not _button(m, "family:hunter").button_pressed and session.profile().style.is_empty(), "host confirms clear")
	t.eq(Save.get_value("arms"), gear, "guest weapons preserved")
	t.eq(Save.get_value("kit"), {"thunderPot": 1}, "guest bag preserved")
	_leave_party(m, old)
	t.eq(Save.get_value("evo_skills"), solo, "guest's solo skill profile untouched")
	t.eq(Save.get_value("kit"), {"bandage": 2}, "guest's solo bag untouched")

func test_guest_swap_reply_keeps_inspected_node_and_pending_reward_separate() -> void:
	var m := _menu(Skills.state({}, 17))
	var old := _party(m, true)
	var session := m.evo_skill_session
	var owner := session.player_id(session._secret())
	var state := {}
	# The third win grants a reserve skill. The fourth opens the last slot.
	for id in ["brace", "precision", "pressure", "resolve"]:
		var bout: int = 4 * (state.get("receipts", {}).size() + 1)
		state = Skills.award(state, PARTY_RUN, 1, bout, "boss", owner)
		state.pending[0].offer = [id, "spacing", "read_signs"]
		state = Skills.choose(state, PARTY_RUN, state.pending[0].id, id)
	state = Skills.award(state, PARTY_RUN, 1, 20, "boss", owner)
	state.pending[0].offer = ["cover", "spacing", "read_signs"]
	var reply := {"op": "state", "player": owner, "run": PARTY_RUN, "revision": PARTY_REV, "state": state}
	Net._receive("evo_skills", reply, 1)
	_press(m, "Reward_spacing")
	_press(m, "CoachCollection")
	_press(m, "Skill_pressure")
	var swap := _button(m, "SkillAction") as MenuButton
	if t.check(swap != null, "reserve skill can replace one of the three active skills"):
		swap.get_popup().index_pressed.emit(0)
		t.eq(session.profile(), state, "await the host before changing equipment")
		reply.state = Skills.equip(state, PARTY_RUN, "pressure", "brace")
		Net._receive("evo_skills", reply, 1)
		t.eq(session.profile().equipped, ["pressure", "precision", "resolve"], "host-approved loadout")
		t.check(_button(m, "Skill_pressure").button_pressed, "reply preserves the selected tree node")
		t.eq(_button(m, "SkillAction").text, Loc.t("Unequip"), "correct action on the newly equipped skill")
		_press(m, "CoachReward")
		t.check(_button(m, "Reward_spacing").button_pressed, "the separate reward preview remains selected")
		t.eq(session.profile().pending, state.pending, "swapping never spends or rerolls the pending award")
	_leave_party(m, old)
