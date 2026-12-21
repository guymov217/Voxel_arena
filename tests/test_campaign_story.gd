extends Node

const Story = preload("res://scripts/game/campaign_story.gd")
const Lesson = preload("res://scripts/game/story_lesson.gd")
const Wall = preload("res://scripts/ui/story_wall.gd")
var t

func _bout(stage: int, bout: int, extra := {}) -> Match:
	var m := Match.new()
	add_child(m)
	var opts := {"mode": "campaign", "stage": stage, "bout": bout, "evolution": true, "headless": true, "name": "Ana"}
	opts.merge(extra, true)
	m.setup(opts)
	m.set_physics_process(false)
	return m

func test_only_living_surrenders_with_both_arms_repairable_can_return() -> void:
	var m := _bout(1, 1, {"crowd": true})
	var foes := m.enemies()
	for e in foes:
		e.f.arm.R.fore.fractured = true
		e.f.arm.L.fore.fractured = true
	t.eq(Story.candidate(foes, 1), {}, "two fractures alone do not imply a surrender")
	for e in foes:
		m.social._yield_check(e, e.f, 20.0)
	var a := Story.candidate([foes[1], foes[0]], 1)
	t.eq(a.get("slot", -1), foes[0].f.slot, "actual surrender and earliest stable entity id")
	foes[0].f.arm.R.fore.hanging = true
	t.eq(Story.candidate(foes, 1).get("slot", -1), foes[1].f.slot, "a hanging arm is excluded")
	foes[1].f.die("wounds")
	t.eq(Story.candidate(foes, 1), {}, "a dead fighter stays dead")
	t.check(not Story.ordinary({"e": "emperor"}), "the Emperor's champion is fixed")
	t.check(not Story.ordinary({"e": "recruit", "name": "A"}), "fixed name")
	t.check(not Story.ordinary({"e": "recruit", "boss": true}), "boss")
	t.check(not Story.ordinary({"e": "giant"}), "giant")

func test_one_rival_on_an_authored_slot_with_ordinary_gear_and_a_cosmetic_scar() -> void:
	var candidate := {"name": "Titus", "slot": 3, "kind": "recruit", "stage": 1, "invited": false}
	Story.settle({"stage": 1, "won": true, "candidate": candidate}, 1, false, true)
	t.eq(Story.rival_for(5, 5, false), {}, "unanswered invitation")
	Story.decide(false, true)
	t.eq(Story.rival_for(3, 5, false), {}, "two more wins required")
	var rival := Story.rival_for(4, 5, false)
	t.check(rival.get("late", false), "the recruit in bout five is in its second wave")
	t.eq(Story.rival_for(4, 3, false), {}, "no changing the opponent type")
	t.eq(Story.rival_for(18, 5, false), {}, "sixteen slots only")
	var normal := Match.bout_foes(4, 4, 1, true)
	var rematch := Match.bout_foes(4, 4, 1, true, 1, Story.rival_for(4, 1, false))
	t.eq(rematch.size(), normal.size(), "no extra enemies")
	t.eq(rematch.filter(func(row): return row.spec.get("rival", false)).size(), 1, "no crowd or party clones")
	t.eq(rematch[0].spec.loadout, normal[0].spec.loadout, "stage equipment")
	t.eq(rematch[0].spec.mods, normal[0].spec.mods, "stage attributes")
	var live := _bout(4, 1)
	var foe = live.enemies()[0]
	t.eq(foe.f.display_name, rematch[0].spec.name, "same name on card and in arena")
	t.eq(foe.f.slot, rematch[0].spec.slot, "same face seed")
	t.check(foe.f.hand_works("R") and foe.f.hand_works("L"), "both fractures set")
	var before: PackedColorArray = foe.f.head.colors.duplicate()
	var count: int = foe.f.head.alive_count
	Story.add_scar(foe.f)
	t.check(before != foe.f.head.colors, "visible cheek mark")
	t.eq(foe.f.head.alive_count, count, "a scar does not change health")
	Story.settle({"stage": 4, "won": true, "rematch": true, "candidate": candidate}, 1, false, true)
	t.eq(Story.rival(false), {}, "a settled score ends the story")

func test_checkpoint_precedes_later_stories_and_lap_counts_trophies_once() -> void:
	Save.new_rules(true)
	CampaignRun.begin("legionary")
	var invitation := {"name": "A", "kind": "hoplite", "slot": 1, "stage": 1, "invited": true}
	Save.set_value("story", invitation)
	Story.settle({"stage": 4, "bout": 8, "won": true, "story": {"blocks": 5}}, 1, false, true)
	CampaignRun.keep()
	Story.settle({"stage": 8, "bout": 8, "won": true, "story": {"blocks": 3}}, 1, false, true)
	t.eq(Story.personal().trophies["8"].count, 1, "same boss and lap, one trophy")
	t.eq(Story.personal().nickname, "Wall of the arena", "chapter total")
	t.eq(Story.nickname({"lifts": 2, "blocks": 8, "hunts": 2}), "Rescuer", "priority")
	t.eq(Story.nickname({"hunts": 2}), "Hunter", "beast bosses")
	t.eq(Story.nickname({}), "Survivor", "fallback")
	var end := {"stage": 17, "won": true}
	Story.settle(end, 1, false, true)
	t.check(not end.yard_line.is_empty() and Story.rival(false).is_empty(), "closing message at the limit")
	Story.settle({"stage": 4, "bout": 8, "won": true}, 2, false, true)
	t.eq(Story.personal().trophies["8"].count, 2, "another lap on the same pedestal")
	var root := Wall.build(self, Vector3.ZERO, Story.personal().trophies)
	t.eq(root.find_children("*", "Label3D", true, false).size(), 1, "one count marker")
	CampaignRun.fall_back()
	t.eq(Story.personal().trophies["8"].count, 1, "later trophy rolled back")
	t.eq(Story.rival(false), invitation, "later closure rolled back")

func test_expense_estimate_and_ring_are_descriptive_only() -> void:
	var b := Body.empty()
	b.fractures = {"skull": 1}
	var before := Save.data.duplicate(true)
	var single := Story.costs(100, 8, b, Arms.empty(), {}, [])
	t.eq(single.treat, Body.set_price("skull", 1, 8), "normal price for a single fracture")
	b.fractures.ribs = 2
	var many := Story.costs(100, 8, b, Arms.empty(), {}, [])
	t.eq(many.treat, Body.treat_all_price(b, 8), "yard bundle price")
	t.eq(many.left, 100 - many.treat, "projected balance")
	t.eq(Save.data, before, "no purchase")
	var report := BoutReport.build(["A"], {}, {}, {}, {"each": 82, "ring": 7}, 4, true)
	var cleaned := BoutReport.clean(report)
	t.eq(cleaned.purse.ring, 7, "bonus survives guest sanitization")
	t.eq(cleaned.purse.each, 82, "already counted")
	var sc := ReportScreen.new(cleaned)
	t.check(sc._purse_text(cleaned.purse, 1).contains("Hold the centre"), "bonus in the breakdown")
	sc.free()

func test_verified_stone_and_last_hit_within_eight_seconds() -> void:
	var m := _bout(48, 48)
	var by = m.enemies()[0]
	var f = m.me.f
	by.f.boss_phase = 2
	by.f.boss_warn("gaze", 0.8)
	m.story_lesson.record(m, f, by.f, f.head, "hit")
	var event: Dictionary = m.story_lesson.events[m.me.id][0]
	t.eq(event.warning, "gaze", "warning captured")
	t.eq(m.story_lesson.verdict(m, m.me).cause, "hit", "a warning alone is no proof of petrification")
	m.time += 8.01
	t.eq(m.story_lesson.verdict(m, m.me).cause, "", "stale hit pruned")
	Stone.petrify(f, "torso", by.id)
	var lesson := m.story_lesson.verdict(m, m.me)
	t.eq(lesson.cause, "gaze", "statue traced to the actual gaze source")
	t.eq(lesson.phase, 2, "phase of defeat")
	t.eq(Lesson.advice(lesson), Loc.t("%s turned you to stone.") % by.f.display_name, "one factual line, no phase number")
	t.eq(Lesson.clean({"phase": 99, "cause": "lie", "blocks": -3}).cause, "", "ignore unknown claims")

func test_delayed_bleed_requires_a_verified_new_wound() -> void:
	var m := _bout(1, 1)
	var enemy = m.enemies()[0].f
	var f = m.me.f
	m.story_lesson.record(m, f, enemy, f.head, "hit")
	m.time += 1.0
	m.story_lesson.record(m, f, null, null, "bleed")
	f.alive = false
	t.check(not m.story_lesson.verdict(m, m.me).delayed, "a recent hit alone does not prove it opened a wound")
	f.alive = true
	m.story_lesson.record(m, f, enemy, f.head, "hit", true)
	m.time += 1.0
	m.story_lesson.record(m, f, null, null, "bleed")
	f.alive = false
	t.check(m.story_lesson.verdict(m, m.me).delayed, "confirmed onset and later bleed-out explain delayed loss")

func test_loss_then_repeated_local_practice_leaves_the_campaign_untouched() -> void:
	Save.new_rules(true)
	var m := _bout(48, 48, {"inventory": {"bread": 2}, "loadout": {"main": "spear", "off": ""}, "lap": 2, "seed": 14276})
	m.me.inventory.clear()
	m.me.f.blood = 15
	m.story_lesson.save_loss(m, {"phase": 3, "gaze": true})
	var lesson := Lesson.latest()
	var old := lesson.duplicate(true)
	old.signature = "retired"
	t.check(Lesson.options(old, true).is_empty(), "retired arena/creature falls back to Training")
	var saved := Save.data.duplicate(true)
	for phase in [1, 2, 3]:
		lesson = JSON.parse_string(JSON.stringify(lesson))
		lesson.phase = phase
		var opts := Lesson.options(lesson, phase > 1)
		opts.headless = true
		var practice := Match.new()
		add_child(practice)
		practice.setup(opts)
		practice.set_physics_process(false)
		var boss = practice.enemies()[0].f
		t.check(practice.story_practice and practice.mode == "training" and practice.role == "local", "isolated local training")
		t.eq(practice.me.inventory, {"bread": 2}, "kit at entry")
		t.eq(practice.me.f.blood, 100.0, "no later injuries")
		t.eq(practice.lap, 2, "same lap")
		t.eq(practice.rng.seed, 14276, "encounter's authored random seed")
		t.eq(boss.boss_key, "medusa", "same variant")
		t.eq(boss.boss_phase, phase, "selected phase")
		t.check(is_equal_approx(boss.vitality(), Lesson.LIFE[phase] / 100.0), "recorded vitality")
		var signals := []
		practice.campaign_decided.connect(func(_r): signals.append(true))
		practice.lost.connect(func(_r): signals.append(true))
		practice.me.inventory.clear()
		if phase == 2:
			practice.me.f.die("wounds")
			practice._check_round(0.01)
		elif phase == 3:
			boss.die("wounds")
			practice._check_round(0.01)
		t.eq(signals, [], "no campaign settlement")
		practice.free()
		t.eq(Save.data, saved, "leaving, losing and winning all preserve the campaign")

func _party_bout() -> Match:
	return _bout(4, 4, {"role": "host", "coop": true, "evo_skill_roster": {7: "guest"},
		"peers": [{"id": 7, "name": "Rufus", "loadout": {"main": "gladius"}}]})

func test_authoritative_ko_is_personal_and_only_after_the_hold() -> void:
	var m := _party_bout()
	var f: Fighter = m.me.f
	var guest: Dictionary = m.humans()[1]
	var result := []
	m.campaign_decided.connect(func(r): result.append(r))
	f.state = "down"
	f.concussion = 1.0
	var boss: Fighter = m.enemies()[0].f
	boss.boss_phase = 2
	m._check_round(0.01)
	t.eq(m.story_lesson.verdict(m, m.me).cause, "", "a momentary concussion is not a KO")
	var hold := ceili(Fighter.OUT_HOLD * Engine.physics_ticks_per_second)
	for i in hold:
		await get_tree().physics_frame
	m._check_round(0.01)
	boss.boss_phase = 3
	var fact := Lesson.clean(m.story_lesson.verdict(m, m.me))
	t.eq(fact.phase, 2, "a teammate fighting on does not move the practice target")
	t.eq(fact.cause, "ko", "down and unable to stand for the existing hold")
	t.eq(Lesson.advice(fact), Loc.t("A head injury knocked you out."), "alive with a head injury")
	t.check(not m.over and f.alive and f.vitality() > 0.0, "the guest can still fight")
	f.state = "stand"
	f.concussion = 0.0
	m._check_round(0.01)
	t.eq(m.story_lesson.verdict(m, m.me).cause, "", "recovery clears the previous KO")
	guest.f.spared = true
	guest.f.die("bleed")
	m.time += Lesson.HISTORY + 1.0
	f.state = "down"
	f.concussion = 1.0
	f._out_since = Engine.get_physics_frames() - hold
	m._check_round(0.01)
	if t.check(result.size() == 1, "the host decided the bout once"):
		t.eq(result[0].story.cause, "ko", "host was knocked out")
		var other := Lesson.clean(result[0].story_guests["7"])
		t.eq(other.cause, "bleed", "the guest's death outlasts the hit history")
		t.eq(Lesson.advice(other), Loc.t("You bled out."), "no speculative source")
	t.eq(Lesson.advice(Lesson.clean({"cause": "ko"})), Loc.t("A head injury ended your fight."), "legacy fatal head injury")
	t.eq(Lesson.advice(Lesson.clean({"cause": "unknown", "nonfatal": true})), "", "unknown receipts keep the generic title")

func test_unfit_recovery_rescue_and_departure_keep_their_own_verdicts() -> void:
	var m := _party_bout()
	var guest: Dictionary = m.humans()[1]
	var f: Fighter = guest.f
	f.state = "down"
	m._check_round(Match.DOWN_OUT)
	t.eq(m.story_lesson.verdict(m, guest).cause, "unfit", "prolonged incapacity is not a KO")
	f.state = "stand"
	m._check_round(2.1)
	t.eq(m.story_lesson.verdict(m, guest).cause, "", "standing again")
	f.teleport(m.me.f.torso.global_position + Vector3.RIGHT * 0.8)
	f.die("wounds")
	m._check_round(0.01)
	t.eq(m.story_lesson.verdict(m, guest).cause, "wounds", "needs a lift")
	m.me.input = {"revive": true}
	m._lift_tick(Fighter.LIFT_T + 0.1)
	t.check(f.alive and f.dying <= 0.0, "lift succeeded")
	t.eq(m.story_lesson.verdict(m, guest).cause, "", "lift clears the verdict immediately")
	f.die("heart")
	m.evo_skill_participated["guest"] = true
	m.drop_peer(7)
	t.eq(m._departed_guests.guest.story.cause, "heart", "guest's own fact saved before removal")
	t.eq(m.story_lesson.verdict(m, m.me).cause, "", "host receives no guest injury")

func test_review_distinguishes_ambient_damage_and_groups_only_verified_releases() -> void:
	var m := _bout(4, 4)
	var f: Fighter = m.me.f
	var review := preload("res://tools/campaign_agent.gd").DamageReview.new(f)
	f.blood = 95
	review.sample(m, f)
	t.check(review.sources.has("unknown"), "a bare loss is not attributed to an enemy")
	f.torso.spots.append({"kind": "fire", "t": 1.0})
	f.blood = 88
	review.sample(m, f)
	f.torso.spots.clear()
	var row := {"cause": ""}
	review.report(row)
	t.check(row.vitality_lost > 0.0 and row.damage_source.has("fire"), "fire can lower vitality without a blow")
	t.eq(row.weapon_contacts, 0, "no fictional weapon hit")
	var e: Dictionary = m.enemies()[0]
	var hit := {"weapon": e.f.weapons.R, "attacker": e.f, "res": {"dmg": 4.5}, "part": f.torso}
	e.bot.state = "attack"
	e.bot.key = 1
	review.releases(m)
	review.contact(hit, 1.0, true)
	review.contact(hit, 1.4, true)
	e.bot.key = 0
	review.releases(m)
	review.contact(hit, 1.41, true)
	review.contact(hit, 1.42, true)
	e.bot.key = 1
	review.releases(m)
	review.contact(hit, 1.43, true)
	t.eq(review.weapons, 5, "retain every contact")
	t.eq(review.incoming.map(func(group): return group.contacts.size()), [2, 1, 1, 1], "a follow-up is a new attack even when close in time")
