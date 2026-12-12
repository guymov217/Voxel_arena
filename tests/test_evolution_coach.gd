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

class Session:
	var last := {}
	func request(op: String, data: Dictionary) -> void:
		last = {"op": op, "data": data}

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

func test_three_offers_and_inactive_skill_actions() -> void:
	var session := Session.new()
	var body := VBoxContainer.new()
	add_child(body)
	var personal := Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	personal.pending[0].offer = ["brace", "shield_breath", "cover"]
	Coach._style_choices(body, personal, session)
	Coach._offer(body, personal, session, false)
	var choices := body.get_child(-1) as GridContainer
	t.eq(choices.columns, 3, "one row of rewards")
	var buttons := choices.find_children("*", "Button", true, false)
	t.eq(buttons.size(), 3, "each reward has an action")
	var warnings := 0
	for label in choices.find_children("*", "Label", true, false):
		if label.text == Loc.t("Inactive · needs a working shield"):
			warnings += 1
	t.eq(warnings, 2, "only the two guard skills are marked")
	buttons[0].pressed.emit()
	t.eq(session.last.data.id, "brace", "can still choose a shield skill")
	personal.ranks = {"brace": 1}
	Coach._collection(body, personal, session, false)
	body.get_child(-1).find_children("*", "Button", true, false)[0].pressed.emit()
	t.eq(session.last.data.equipped, true, "can still equip a shield skill")
	body.free()

func test_stall_fits_with_one_exit_and_three_visible_rewards() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	var yard := Match.new()
	yard.mode = "yard"
	menu.match_ = yard
	Save.data.evolution = true
	Save.data.evolution_run = 17
	Save.data.evo_skills = Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	var window := get_tree().root
	var original := window.content_scale_size
	for size in [Vector2i(1600, 900), Vector2i(1067, 600)]:
		window.content_scale_size = size
		await get_tree().process_frame
		menu.show_screen("evo_skills")
		for frame in 44:
			await get_tree().process_frame
		var exits := 0
		var offers := 0
		for b in menu.panel.find_children("*", "Button", true, false):
			if b.has_meta("leave") or b.text == "Return to the yard":
				exits += 1
			if b.text == "Choose":
				offers += 1
				if size.x == 1600:
					var scroll := menu.panel.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
					t.check(scroll.get_global_rect().encloses(b.get_global_rect()), "all offers visible without scrolling")
		t.eq(exits, 1, "exactly one exit")
		t.eq(offers, 3, "three actions")
		t.check(menu.get_viewport_rect().encloses(menu.panel.get_global_rect()), "coach fits %s" % size)
	window.content_scale_size = original
	menu.match_ = null
	yard.free()
	menu.queue_free()
