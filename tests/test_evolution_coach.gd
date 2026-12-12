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
	var footer := HBoxContainer.new()
	add_child(footer)
	Coach._offer(body, personal, session, false, footer)
	var choices := body.get_child(-1) as GridContainer
	t.eq(choices.columns, 3, "one row of rewards")
	t.check(body.find_children("*", "TextureRect", true, false).is_empty(), "preferences and reward cards use text only")
	var buttons := choices.find_children("*", "Button", true, false)
	t.eq(buttons.size(), 3, "each reward has an action")
	var warnings := 0
	for label in choices.find_children("*", "Label", true, false):
		if label.text == Loc.t("Inactive · needs a working shield"):
			warnings += 1
	t.eq(warnings, 2, "only the two guard skills are marked")
	buttons[0].pressed.emit()
	t.check(session.last.is_empty(), "the first click only previews the skill")
	footer.get_child(0).pressed.emit()
	t.eq(session.last.data.id, "brace", "can still choose a shield skill")
	var families := body.find_children("*", "Button", true, false).filter(func(b): return str(b.get_meta("key", "")).begins_with("family:"))
	t.eq(families.size(), Skills.STYLES.size(), "each preference has a selectable card")
	for family in families:
		family.pressed.emit()
		t.eq(session.last.op, "style", "family cards change preference only")
		t.eq(family.get_meta("key"), "family:" + session.last.data.id, "preference matches the selected family")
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
			if b.name.begins_with("Reward_"):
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

func _has_text(parent: Node, target: String) -> bool:
	for label in parent.find_children("*", "Label", true, false):
		if label.text == target:
			return true
	return false

func test_first_visit_explains_skills_and_specialization() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	var yard := Match.new()
	yard.mode = "yard"
	menu.match_ = yard
	Save.data.evolution = true
	Save.data.evolution_run = 17
	Save.data.evo_skills = Skills.state({}, 17)
	menu.show_screen("evo_skills")
	t.check(_has_text(menu.panel, Loc.t("Defeat a boss and choose one reward. Equipped skills trigger automatically in campaign fights.")), "how to earn and activate a skill")
	t.check(_has_text(menu.panel, Loc.t("Slots unlock at your first, second, and fourth boss wins.")), "slot milestones before the first boss")
	t.check(_has_text(menu.panel, Loc.t("Specialization affects future reward choices only. It grants no bonus by itself.")), "preference is separate from equipment")
	for family in Skills.STYLES:
		t.check(_has_text(menu.panel, Loc.t(Coach.FAMILY_HINTS[family])), "family effect %s" % family)
	t.check(menu.panel.find_children("*", "MenuButton", true, false).is_empty(), "no swap without skills")
	menu.match_ = null
	yard.free()
	menu.queue_free()

func test_single_pressure_card_shows_effect_without_swap_controls() -> void:
	var body := VBoxContainer.new()
	add_child(body)
	var session := Session.new()
	var personal := Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	personal.pending.clear()
	personal.ranks = {"pressure": 1}
	personal.equipped = ["pressure"]
	Coach._collection(body, personal, session, false)
	t.eq(body.get_child(-1).columns, 1, "one skill occupies the full row")
	t.check(_has_text(body, Loc.t("Equipped")), "equipped flag")
	t.check(_has_text(body, Coach._effect("pressure", 1)), "shows trigger and exact bonus")
	t.check(body.find_children("*", "OptionButton", true, false).is_empty(), "no redundant selection")
	var buttons := body.find_children("*", "Button", true, false)
	t.eq(buttons.size(), 1, "unequip is the only action")
	buttons[0].pressed.emit()
	t.eq(session.last.data.equipped, false, "can remove Pressure")
	body.free()

func test_replacements_are_explicit_and_rewards_can_be_saved() -> void:
	var body := VBoxContainer.new()
	add_child(body)
	var session := Session.new()
	var personal := Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	personal.pending[0].offer = ["cover", "brace", "silver"]
	personal.ranks = {"brace": 1, "pressure": 1}
	personal.equipped = ["brace"]
	Coach._collection(body, personal, session, false)
	t.check(_has_text(body, Loc.t("Inactive · needs a working shield")), "unusable equipped skill marked")
	t.check(_has_text(body, Loc.t("In reserve")), "spare skills marked")
	var swaps := body.find_children("*", "MenuButton", true, false)
	t.eq(swaps.size(), 1, "only a reserve card offers replacement")
	var swap: PopupMenu = swaps[0].get_popup()
	t.eq(swap.item_count, 1, "must select a replacement to equip")
	t.check(session.last.is_empty(), "no automatic replacement")
	swap.index_pressed.emit(0)
	t.eq(session.last.data, {"id": "pressure", "replace": "brace", "equipped": true}, "replace chosen equipped skill")
	var footer := HBoxContainer.new()
	add_child(footer)
	Coach._offer(body, personal, session, false, footer)
	var choices := body.get_child(-1)
	for id in ["brace", "silver"]:
		choices.get_node("Reward_" + id).pressed.emit()
		t.check(not (footer.get_child(0) is MenuButton), "rank upgrades and cosmetics do not prompt for a replacement")
	choices.get_node("Reward_cover").pressed.emit()
	var options := footer.find_children("*", "MenuButton", true, false)
	t.eq(options.size(), 1, "one confirmation menu for the selected reward")
	var choice: PopupMenu = options[0].get_popup()
	for i in choice.item_count:
		t.check(choice.get_item_icon(i) == null and not choice.get_item_text(i).is_empty(), "replacement actions are named")
	choice.index_pressed.emit(0)
	t.eq(session.last.data.replace, "", "keep current loadout when saving a reward")
	choice.index_pressed.emit(1)
	t.eq(session.last.data.replace, "brace", "choose and equip in one request")
	t.eq(session.last.data.id, "cover", "replacement applies to this reward only")
	body.free()

func test_stale_offer_cannot_exceed_rank_two() -> void:
	var body := VBoxContainer.new()
	add_child(body)
	var personal := Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	personal.pending[0].offer = ["cover", "brace", "silver"]
	personal.ranks = {"cover": 2}
	var footer := HBoxContainer.new()
	add_child(footer)
	Coach._offer(body, personal, Session.new(), false, footer)
	var actions := body.find_children("*", "Button", true, false)
	t.eq(actions[0].disabled, true, "an outdated reward cannot grant a third rank")
	t.eq(actions[1].disabled, false, "other rewards remain available")
	t.check(_has_text(body, Coach._effect("cover", 2)), "display stays within the catalogue")
	t.check(actions[1].button_pressed, "the first available card is selected")
	body.free()

func test_selecting_a_skill_is_reversible_until_confirmation() -> void:
	var menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	var yard := Match.new()
	yard.mode = "yard"
	menu.match_ = yard
	Save.data.evolution = true
	Save.data.evolution_run = 17
	var before := Skills.award({}, 17, 1, 4, "lion", "a".repeat(32))
	before.pending[0].offer = ["pressure", "reset_stance", "precision"]
	Save.data.evo_skills = before.duplicate(true)
	menu.show_screen("evo_skills")
	var panel: Control = menu.panel
	var pressure: Button = panel.find_child("Reward_pressure", true, false)
	var precision: Button = panel.find_child("Reward_precision", true, false)
	t.eq(StationKit.first_focus(panel), pressure, "the pad starts on the first available skill")
	t.check(pressure.button_pressed and not precision.button_pressed, "one initial selection")
	t.check(_has_text(pressure, "+3% melee damage"), "ranked headline")
	t.eq(precision.accessibility_description, Coach._effect("precision", 1), "accessible trigger")
	precision.pressed.emit()
	t.check(precision.button_pressed and not pressure.button_pressed, "preview changes the selected card")
	panel.find_child("CoachPreference", true, false).pressed.emit()
	t.check(not precision.is_visible_in_tree(), "preferring future rewards uses its own page")
	panel.find_child("CoachReward", true, false).pressed.emit()
	t.check(precision.button_pressed and precision.is_visible_in_tree(), "selection survives changing tabs")
	t.eq(Save.data.evo_skills, before, "previewing cards and tabs does not spend a reward")
	var confirm: Button = panel.find_child("RewardConfirm", true, false)
	t.eq(precision.get_node(precision.focus_neighbor_bottom), confirm, "down reaches confirmation")
	t.eq(confirm.get_node(confirm.focus_neighbor_top), precision, "up returns to selected card")
	t.eq(confirm.text, "Equip Precision", "confirmation identifies the selected skill")
	confirm.pressed.emit()
	t.eq(Save.data.evo_skills.equipped, ["precision"], "only the last previewed skill activates")
	t.eq(Save.data.evo_skills.pending, [], "the chosen reward is consumed")
	t.check(_has_text(panel, Loc.t("Equipped")), "the active collection appears after choosing")
	menu.match_ = null
	yard.free()
	menu.queue_free()

func test_scaled_reward_and_collection_keep_actions_on_screen() -> void:
	var menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	Save.data.evolution = true
	Save.data.evolution_run = 17
	var state := Skills.award({}, 17, 1, 4, "lion", "a".repeat(32))
	state = Skills.award(state, 17, 1, 8, "titan", "a".repeat(32))
	state = Skills.award(state, 17, 1, 12, "troll", "a".repeat(32))
	state = Skills.award(state, 17, 1, 16, "cyclops", "a".repeat(32))
	state.ranks = {"pressure": 1, "brace": 2, "shield_breath": 1, "light_step": 1}
	state.equipped = ["pressure", "brace", "shield_breath"]
	state.pending[0].offer = ["shield_breath", "light_step", "read_signs"]
	Save.data.evo_skills = state
	var window := get_tree().root
	var original := window.content_scale_size
	var aspect := window.content_scale_aspect
	var language := Loc.code()
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var sizes := {"en": Vector2i(1600, 900), "de": Vector2i(1067, 600), "ru": Vector2i(960, 540), "pt_BR": Vector2i(680, 383)}
	for locale in sizes:
		Loc.apply(locale)
		window.content_scale_size = sizes[locale]
		await get_tree().process_frame
		menu.show_screen("evo_skills")
		var panel: Control = menu.panel
		# A request redraws the open stall without a window resize.
		for frame in 8:
			await get_tree().process_frame
		menu.show_screen("evo_skills")
		for tab in ["CoachReward", "CoachPreference", "CoachCollection"]:
			if tab != "CoachReward":
				panel.find_child(tab, true, false).pressed.emit()
			for frame in 15:
				await get_tree().process_frame
			var view := panel.get_viewport_rect().grow(1)
			var scroll: Control = panel.find_child("CoachScroll", true, false)
			t.check(view.encloses(panel.get_global_rect()), "%s %s panel fits %s (%s)" % [locale, tab, view, panel.get_global_rect()])
			t.check(scroll.size.y > 60, "%s %s content can scroll" % [locale, tab])
			for b in panel.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and not scroll.is_ancestor_of(b):
					t.check(view.encloses(b.get_global_rect()), "%s %s action visible %s" % [locale, tab, b.name])
	window.content_scale_size = original
	window.content_scale_aspect = aspect
	Loc.apply(language)
	menu.queue_free()
