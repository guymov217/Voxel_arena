extends Node

const Skills = preload("res://scripts/game/evolution_skills.gd")
const Runtime = preload("res://scripts/game/evolution_skill_runtime.gd")
const YardLesson = preload("res://scripts/ui/evolution_yard_lesson.gd")
const OWNER := "e74be6f43cbd4dcab91c58ea7cb61689"
const RUN := 83

var t

class LessonYard:
	extends Node
	var mode := "yard"

func test_yard_lesson_is_skippable_and_expires_without_save_changes() -> void:
	var yard := LessonYard.new()
	add_child(yard)
	var before := Save.data.duplicate(true)
	var finishes := [0]
	var on_finish := func(): finishes[0] += 1
	var skipped := YardLesson.new(yard, on_finish)
	add_child(skipped)
	t.eq(skipped._heading.text, Loc.t("Read the wind-up"), "lesson starts on the wind-up")
	skipped._advance()
	t.eq(skipped._heading.text, Loc.t("Use cover"), "Next advances to solid cover")
	skipped._finish()
	skipped._finish()
	t.eq(finishes[0], 1, "Skip completes exactly once")
	var expired := YardLesson.new(yard, on_finish)
	add_child(expired)
	expired._started -= YardLesson.LESSON_MS
	expired._process(0.0)
	t.eq(finishes[0], 2, "the lesson auto-closes by the deadline")
	var interrupted := YardLesson.new(yard, on_finish)
	add_child(interrupted)
	interrupted.stop()
	t.eq(finishes[0], 2, "a match transition tears down without opening another screen")
	t.eq(Save.data, before, "the optional lesson leaves every save field unchanged")

func test_choices_are_deferred_frozen_and_safe_to_redeliver() -> void:
	var profile := Skills.set_style({}, RUN, "guard")
	profile = Skills.award(profile, RUN, 1, 8, "lion", OWNER)
	var first: Dictionary = profile.pending[0].duplicate(true)
	t.eq(Skills.SKILLS[first.offer[0]][0], "guard", "the preferred family supplies the first card")
	t.check(Skills.SKILLS[first.offer[1]][0] != Skills.SKILLS[first.offer[2]][0], "alternative families differ")
	t.eq(profile.equipped, [], "a boss win does not choose for the player")
	profile = Skills.award(profile, RUN, 1, 4, "cyclops", OWNER)
	profile = Skills.set_style(profile, RUN, "hunter")
	profile = Skills.award(profile, RUN, 1, 8, "lion", OWNER)
	t.eq(profile.receipts.size(), 2, "an already delivered result does not count twice")
	t.eq(profile.pending[0], first, "changing specialization cannot replace a shown offer")
	t.eq(profile.pending[1].offer, [], "the next offer waits for the first choice")
	t.eq(profile.pending[1].style, "guard", "the next receipt keeps the preference when earned")
	t.eq(Skills.slots(profile.receipts.size()), 2, "deferral does not delay opening a slot")
	var restored := Skills.state(JSON.parse_string(JSON.stringify(profile)), RUN)
	t.eq(restored.pending, profile.pending, "saved offers and backlogged preferences survive reload")
	t.eq(Skills.choose(restored, RUN, restored.pending[1].id, "brace"), {}, "the newer receipt cannot be taken first")
	var picked: String = first.offer[0]
	profile = Skills.choose(restored, RUN, first.id, picked)
	t.eq(profile.equipped, [picked], "fills a free slot")
	t.eq(profile.ranks[picked], 1, "the first copy is rank one")
	t.eq(profile.pending[0].offer.size(), 3, "the next offer draws after the chosen rank is saved")
	t.eq(Skills.choose(profile, RUN, first.id, picked), {}, "a duplicate choice does nothing")
	t.eq(Skills.state(profile, RUN + 1).receipts, {}, "a new or Ironman-restarted run has no leaked receipts")

func test_ranks_slots_and_trophy_only_draws() -> void:
	var profile := Skills.set_style({}, RUN, "guard")
	profile = Skills.award(profile, RUN, 1, 4, "cyclops", OWNER)
	var paid: Dictionary = profile.pending[0]
	profile.equipped = ["brace"]
	profile.ranks = {"brace": 1, "cover": 2, "shield_breath": 2}
	paid.offer = ["brace", "spacing", "pressure"]
	profile = Skills.choose(profile, RUN, paid.id, "brace")
	t.eq(profile.ranks.brace, 2, "rank two replaces rank one without moving its slot")
	t.eq(profile.equipped, ["brace"], "an upgrade retains its active slot")
	for id in Skills.SKILLS:
		profile.ranks[id] = 2
	profile = Skills.award(profile, RUN, 2, 4, "cyclops", OWNER)
	t.eq(profile.pending[0].offer, ["bronze", "silver", "gold"], "maxed campaign receives a full cosmetic choice")
	var finish: Dictionary = profile.pending[0]
	profile = Skills.choose(profile, RUN, finish.id, "silver")
	t.eq(profile.trophies[finish.id], "silver", "finish belongs to that boss and lap")
	t.eq(Skills.equipped(profile, RUN), {"brace": 2}, "cosmetics add no power")
	t.eq([Skills.slots(0), Skills.slots(1), Skills.slots(2), Skills.slots(3), Skills.slots(4)], [0, 1, 2, 2, 3], "slot progression uses eligible wins")

class Example:
	extends RefCounted
	var time := 0.0
	var stamina := 30.0
	var vitality_now := 0.7
	var alive := true
	var team := 0
	var state := "stand"
	var boss_phase := 0
	var boss_open_t := 0.0
	func breath_cap() -> float:
		return 80.0
	func vitality() -> float:
		return vitality_now

func test_sprint_recovery_and_refund_caps() -> void:
	var fighter := Example.new()
	var rt := Runtime.new({"light_step": 2, "approach": 2, "cover": 2, "spacing": 2, "momentum": 2, "resolve": 2})
	rt.has_approach = true
	rt.approach_at = Vector3(0.0, 0.0, 8.0)
	t.check(is_equal_approx(rt.sprint_discount(0.6, 0.4, Vector3.ZERO, Vector3.BACK), 0.12), "both discounts together stop at the sprint cap")
	t.check(is_equal_approx(rt.sprint_discount(0.0, 0.8, Vector3.ZERO, Vector3.BACK), 0.08), "straight approach has no light-step discount")
	t.check(is_equal_approx(rt.sprint_discount(0.6, 0.4, Vector3.ZERO, Vector3.FORWARD), 0.10), "the approach discount requires movement toward the foe")
	rt.cover = true
	rt.space_time = 2.0
	rt.momentum_until = 4.0
	t.check(is_equal_approx(rt.recovery_bonus(1.0), 0.15), "combined bonus stops at the recovery cap")
	rt.advance(fighter, 0.1, {}, false, 0.0)
	fighter.vitality_now = 0.39
	rt.advance(fighter, 0.1, {}, false, 0.0)
	t.eq(fighter.stamina, 39.0, "resolve refunds on the first genuine crossing")
	t.eq(rt._refund(fighter, 6.0), 1.0, "all refunds share the rolling cap")
	fighter.time = 5.01
	fighter.stamina = 79.0
	t.eq(rt._refund(fighter, 9.0), 1.0, "a refund is bounded by the fighter's capacity")

func test_direct_hits_and_openings_require_separate_qualifying_contacts() -> void:
	var fighter := Example.new()
	var enemy := Example.new()
	enemy.team = 1
	enemy.boss_phase = 2
	enemy.boss_open_t = 1.0
	var rt := Runtime.new({"precision": 1, "reset_stance": 2, "pressure": 2})
	rt.direct_hit(fighter, enemy, 1)
	rt.direct_hit(fighter, enemy, 1)
	t.eq(fighter.stamina, 30.0, "one repeated strike cannot trigger precision")
	fighter.time = 0.6
	rt.direct_hit(fighter, enemy, 2)
	t.eq(fighter.stamina, 33.0, "a second direct strike refunds precision")
	enemy.boss_open_t = 0.0
	rt.advance(fighter, 0.1, {}, false, 0.0)
	t.eq(fighter.stamina, 39.0, "closing the boss window refunds once")
	rt.advance(fighter, 0.1, {}, false, 0.0)
	t.eq(fighter.stamina, 39.0, "a closed window cannot grant twice")
	fighter.vitality_now = 0.34
	t.check(is_equal_approx(rt.pressure_bonus(fighter), 0.05), "pressure triggers when live and upright below 35 percent")
	fighter.state = "down"
	t.eq(rt.pressure_bonus(fighter), 0.0, "pressure never applies while down")

func test_checkpoint_restores_personal_skill_state() -> void:
	CampaignRun.begin("legionary")
	Save.set_value("checkpoint", 5)
	var before := Skills.award({}, RUN, 1, 4, "cyclops", OWNER)
	Save.set_value("evo_skills", before)
	CampaignRun.keep()
	var offer: Dictionary = before.pending[0]
	Save.set_value("evo_skills", Skills.choose(before, RUN, offer.id, offer.offer[0]))
	t.eq(CampaignRun.fall_back(), 5, "actual campaign checkpoint restored")
	t.eq(Save.get_value("evo_skills"), before, "checkpoint restores the exact pending choice")

const Session = preload("res://scripts/game/evolution_skill_session.gd")

class AwardMatch:
	extends RefCounted
	var mode := "campaign"
	var evolution := true
	var role := "local"
	var evo_skill_run := 0
	var evo_skill_revision := 0
	var evo_skill_roster := {1: OWNER}
	var evo_skill_participated := {OWNER: true}
	var lap := 1

func test_awards_use_the_final_authored_encounter() -> void:
	Save.new_rules(true)
	var holder := Node.new()
	add_child(holder)
	var session := Session.new(holder)
	var fight := AwardMatch.new()
	fight.evo_skill_run = Save.evolution_run()
	session.awards({"stage": 44, "bout": 44, "won": false}, fight)
	t.eq(session.profile().pending.size(), 0, "the first Phoenix death or any non-win grants nothing")
	session.awards({"stage": 44, "bout": 48, "won": true}, fight)
	t.eq(session.profile().pending[0].boss, "medusa", "the played bout beats the stage number when bosses swap")
	t.eq(session.profile().pending[0].bout, 48, "the receipt keeps the authored bout")
	session.awards({"stage": 44, "bout": 48, "won": true}, fight)
	t.eq(session.profile().pending.size(), 1, "settling twice creates only one choice")
	fight.evo_skill_participated.clear()
	session.awards({"stage": 48, "bout": 44, "won": true}, fight)
	fight.evo_skill_participated[OWNER] = true
	fight.mode = "training"
	session.awards({"stage": 48, "bout": 44, "won": true}, fight)
	t.eq(session.profile().pending.size(), 1, "nonparticipants and practice receive nothing")
	fight.mode = "campaign"
	Save.set_value("evolution_revision", 1)
	session.awards({"stage": 48, "bout": 44, "won": true}, fight)
	t.eq(session.profile().pending.size(), 1, "a pre-rollback result cannot grant the choice again")

func test_equipped_skills_only_reach_the_authorized_fighter() -> void:
	for mode in ["training", "campaign"]:
		var m := Match.new()
		add_child(m)
		m.setup({"mode": mode, "stage": 4, "bout": 4, "evolution": mode == "campaign", "headless": true,
			"seed": 17, "training": {"enemy": "foe:cyclops", "respawn": false}, "loadout": {"main": "gladius", "off": "roundShield"},
			"evo_skill_loadouts": {1: {"shield_breath": 1}}, "evo_skill_roster": {1: OWNER}, "decrees": []})
		var me: Fighter = m.me.f
		var opponent: Fighter = m.enemies()[0].f
		t.eq(me.evo_skills != null, mode == "campaign", "ordinary training ignores the equipped campaign ability")
		t.eq(opponent.evo_skills, null, "bosses and opponents do not receive the player's skills")
		if me.evo_skills != null:
			me.evo_skills.shield_hand = "L"
			me.stamina = 25.0
			me.evo_skills.block(me, "L", opponent)
			me.evo_skills.block(me, "L", opponent)
			t.eq(me.stamina, 28.0, "two shield contacts do not award breath twice")
		m.queue_free()
		await get_tree().physics_frame
