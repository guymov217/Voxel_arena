extends Node
## Each trial is opt-in and scoped to its authoritative campaign room.
const Tactics := preload("res://scripts/units/enemy_tactics.gd")
const Trials := preload("res://scripts/game/campaign_trials.gd")
var t

func _room(flags: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.stage_in = false
	m.setup({"mode":"campaign", "stage":41, "bout":43, "headless":true, "evolution":true,
		"seed":1, "decrees":[], "hazards":[]})
	m.set_physics_process(false)
	Trials.set_for_test(flags)
	m.enemy_tactics = Tactics.new(m)
	Trials.set_for_test("")
	m.enemy_tactics.tick(1.0, m.stage, m.entities)
	return m

func test_gap_is_gradual_and_experiments_are_scoped() -> void:
	var m := Match.new()
	m.evolution = true
	m.stage = 43
	m.evolution_bout = 41
	var normal := Tactics.new(m)
	normal.place = 16
	t.eq(normal.start_gap(), 0.8, "baseline spacing before step")
	normal.place = 17
	t.eq(normal.start_gap(), 0.45, "baseline spacing after step")
	Trials.set_for_test("tactics,opening,counter,volleys")
	m.role = "host"
	var a := Tactics.new(m)
	t.check(a.gradual and a.volleys and not a.opening and not a.counter, "stage 43 does not imply bout 43")
	for place in range(1, 65):
		a.place = place
		var expected := 0.80 - 0.35 * clampi(place - 9, 0, 23) / 23.0
		t.check(is_equal_approx(a.start_gap(), expected), "spacing at stage %d" % place)
	m.attract = true
	t.check(not Tactics.new(m).gradual, "no menu demo changes")
	m.attract = false
	m.role = "guest"
	t.check(not Tactics.new(m).gradual, "no guest decisions")
	m.role = "local"
	m.mode = "training"
	t.check(not Tactics.new(m).gradual, "training unchanged")
	m.mode = "campaign"
	m.evo_off.append("ai")
	t.check(not Tactics.new(m).gradual, "AI switch takes precedence")
	Trials.set_for_test("")
	m.free()

func test_first_swing_gives_one_opening_only_after_a_miss() -> void:
	var m := _room("opening,counter")
	var a := m.enemy_tactics
	var f: Fighter = m.me.f
	var lead: Dictionary = m.enemies()[0]
	var second: Dictionary = m.enemies()[1]
	t.check(a.opening and a.counter and not a.volleys, "bout 43 in a different slot")
	t.check(a.announce_opening(lead, f), "first windup")
	t.check(not a.announce_opening(second, f), "no second extension")
	a.watch_swing(lead, f, lead.f.weapons.R)
	a._watch_contact({"char":f, "attacker":lead.f, "weapon":lead.f.weapons.R, "res":{"blocked":true, "dmg":3}})
	a._watch_contact({"char":f, "attacker":second.f, "weapon":second.f.weapons.R, "res":{"dmg":9}})
	a.finish_swing(lead.f, f.get_instance_id())
	a.now = 1.649
	t.check(not a.can_begin(second, f), "partner waits after deflection")
	t.check(a.can_begin(lead, f), "the original attacker keeps its normal recovery")
	var friend := Fighter.new()
	friend.team = f.team
	friend.player = true
	t.check(a.can_begin(second, friend), "other player remains a legal target")
	a.now = 1.65
	t.check(a.can_begin(second, f), "end of 650ms")
	a.watch_swing(second, f, second.f.weapons.R)
	a.finish_swing(second.f, f.get_instance_id())
	t.check(a.can_begin(lead, f), "the same player gets just one window")
	a.watch_swing(lead, friend, lead.f.weapons.R)
	a.finish_swing(lead.f, friend.get_instance_id())
	t.check(not a.can_begin(second, friend), "independent window per player")
	a.now += Match.TICK
	a._watch_contact({"char":friend, "attacker":lead.f, "weapon":lead.f.weapons.R, "res":{"dmg":9}})
	t.check(a.can_begin(second, friend), "a real hit reported the next tick prevents a false window")
	m.pace.entered = 1
	t.check(not a.announce_opening(second, friend), "reinforcements end the opening")
	friend.free()
	m.queue_free()

func test_tactical_release_uses_first_windup_duration() -> void:
	var m := _room("opening,counter")
	var a := m.enemy_tactics
	var f: Fighter = m.me.f
	var lead: Dictionary = m.enemies()[0]
	var b: Bot = lead.bot
	f.teleport(Vector3(0, 0.1, 0))
	lead.f.teleport(Vector3(0, 0.1, 1.5))
	var world := m._tactical_world(lead)
	b.state = "attack"
	b.attack = Bot.ATTACKS.overhead
	b.tactical_target = f.get_instance_id()
	b.tactical_opening = a.announce_opening(lead, f)
	var elapsed := 0.0
	while elapsed < 1.2 and b.key == 0:
		b.update(Match.TICK, f, world)
		elapsed += Match.TICK
	var base := 0.5 * float(b.p.get("windup", 1.0)) * (1.25 - 0.4 * b.skill) * 1.15
	t.check(absf(elapsed - base - 0.15) <= Match.TICK, "150ms extra before release")
	t.check(a.first_swings.has(f.get_instance_id()), "actual release watched")
	for i in 120:
		a.now += Match.TICK
		b.update(Match.TICK, f, world)
		if b.key != 1 or b.state != "attack":
			break
	t.check(not a.can_begin(m.enemies()[1], f), "finishing the swing without a hit opens a window")
	a.now += 0.65
	t.check(a.can_begin(m.enemies()[1], f), "partner allowed again after the recovery")
	m.queue_free()

func test_same_target_volleys_wait_for_real_release() -> void:
	var m := _room("volleys")
	var a := m.enemy_tactics
	var f: Fighter = m.me.f
	f.teleport(Vector3(0, 0.1, 0))
	for e in m.enemies():
		e.f.teleport(Vector3(5, 0.1, 4))
	var archers := []
	for x in [-1, 1]:
		var spec := m.enemy_spec({"e":"sagittarius"}, 0, 1)
		spec.tactical_kind = "sagittarius"
		spec.pos = Vector3(x, 0.1, 8)
		spec.yaw = PI
		archers.append(m.spawn_fighter(spec))
	var inp := {"tactical_bow":f, "tactical_bow_release":true, "tactical_bow_draw":1.7}
	var one: Weapon = archers[0].f.weapons.R
	var two: Weapon = archers[1].f.weapons.R
	var blocker: Fighter = m.enemies()[0].f
	var from := one.global_transform * one.center_of_mass + Vector3.UP * 0.15
	blocker.teleport(from.lerp(f.torso.global_position, 0.5) - Vector3.UP * 0.3)
	one.set_meta("draw", 0.9)
	m.throwables._draw_bow(archers[0], one, inp, Match.TICK)
	t.check(a.arrow_ready(f), "a blocked shot does not start the delay")
	blocker.teleport(Vector3(5, 0.1, 4))
	one.set_meta("draw", 0.9)
	two.set_meta("draw", 0.9)
	m.throwables._draw_bow(archers[0], one, inp, Match.TICK)
	m.throwables._draw_bow(archers[1], two, inp, Match.TICK)
	t.check(float(one.get_meta("nock", 0.0)) > 0.5, "first shot away")
	t.check(float(two.get_meta("draw", 0.0)) >= 0.9 and archers[1].bot.draw_t == 1.7, "second bow still drawn")
	a.now = 1.249
	t.check(not a.arrow_ready(f) and a.arrow_ready(archers[0].f), "only this target must wait")
	a.now = 1.25
	m.throwables._draw_bow(archers[1], two, inp, Match.TICK)
	t.check(float(two.get_meta("nock", 0.0)) > 0.5, "second shot released after 250ms")
	m.queue_free()

func test_first_return_to_guard_is_per_pair_and_does_not_stack() -> void:
	var m := _room("regroup")
	var a := m.enemy_tactics
	var f: Fighter = m.me.f
	var lead: Dictionary = m.enemies()[0]
	var partner: Dictionary = m.enemies()[1]
	var ally := Fighter.new()
	ally.team = f.team
	ally.player = true
	t.check(a.regroup and not a.opening and not a.counter, "independent of the two other trials")
	t.check(a.can_begin(lead, f), "does not delay the first stroke")
	a.return_to_guard(lead, f)
	a.now = 1.499
	t.check(not a.begin(lead, f), "same fighter cannot immediately chain including thrusts")
	t.check(a.can_begin(partner, f) and a.can_begin(lead, ally), "one pair only")
	a.return_to_guard(lead, f)
	a.now = 1.50
	t.check(a.can_begin(lead, f), "half a second, no renewal")
	a.return_to_guard(lead, ally)
	t.check(not a.can_begin(lead, ally), "independent first guard for another target")
	m.pace.entered = 1
	a.return_to_guard(partner, f)
	t.check(a.can_begin(partner, f), "no new windows after reinforcements")
	ally.free()
	m.free()

func test_regroup_requires_authoritative_bout_43() -> void:
	var m := Match.new()
	m.evolution = true
	m.stage = 43
	m.evolution_bout = 41
	Trials.set_for_test("regroup")
	t.check(not Tactics.new(m).regroup, "different card in position 43")
	m.evolution_bout = 43
	m.role = "guest"
	t.check(not Tactics.new(m).regroup, "no guest decisions")
	m.role = "host"
	t.check(Tactics.new(m).regroup, "host active")
	Trials.set_for_test("")
	t.check(not Tactics.new(m).regroup, "production default off")
	m.free()

func test_solo_riposte_after_a_real_release_and_step() -> void:
	var m := _room("")
	var a := m.enemy_tactics
	var f: Fighter = m.me.f
	var lead: Dictionary = m.enemies()[0]
	var partner: Dictionary = m.enemies()[1]
	var b: Bot = lead.bot
	f.teleport(Vector3.ZERO)
	lead.f.teleport(Vector3(0, 0, 1.5))
	var world := m._tactical_world(lead)
	t.check(a.solo_riposte and m.combat.hit.is_connected(a._watch_contact) and m.combat.clang.is_connected(a._watch_parry), "ordinary card in slot 41 watches actual combat signals")
	b.state = "attack"
	b.attack = Bot.ATTACKS.overhead
	b.tactical_target = f.get_instance_id()
	for i in 144:
		a.now += Match.TICK
		b.update(Match.TICK, f, world)
		if b.key == 1:
			break
	t.check(a.solo_swings.has(lead.f.get_instance_id()) and a.can_begin(partner, f), "release alone does not buy a window")
	f.teleport(Vector3(0.35, 0, 0))
	for i in 120:
		a.now += Match.TICK
		b.update(Match.TICK, f, world)
		if b.key != 1 or b.state != "attack":
			break
	t.check(not a.can_begin(lead, f) and not a.can_begin(partner, f), "dodging denies both the immediate repeat and the partner's new start")
	var bow := m.enemy_spec({"e":"sagittarius"}, 0, 1)
	bow.tactical_kind = "sagittarius"
	bow.pos = Vector3(0, 0, 8)
	bow.yaw = PI
	t.check(a.can_begin(m.spawn_fighter(bow), f) and a.arrow_ready(f), "archers unaffected")
	m.players_count = 2
	t.check(a.can_begin(lead, f) and not Tactics.new(m).solo_riposte, "no solo protection in a party")
	m.players_count = 1
	a.now += 0.649
	t.check(not a.can_begin(partner, f), "still open before the deadline")
	a.now += 0.001
	t.check(a.can_begin(lead, f) and a.can_begin(partner, f), "650 ms ends on time")
	m.stage_info.crowd = true
	t.check(not Tactics.new(m).solo_riposte, "ordinary card only")
	m.stage_info.crowd = false
	m.evolution_bout = 42
	t.check(not Tactics.new(m).solo_riposte, "no adjacent bout change")
	m.free()

func test_solo_riposte_requires_an_answer_and_a_clean_miss() -> void:
	var m := _room("")
	var a := m.enemy_tactics
	var f: Fighter = m.me.f
	var lead: Dictionary = m.enemies()[0]
	var partner: Dictionary = m.enemies()[1]
	var blade: Weapon = lead.f.weapons.R
	var touch := {"attacker":lead.f, "char":f, "weapon":blade, "res":{"dmg":1.0}}
	var pair := "%d:%d" % [f.weapons.L.get_instance_id(), blade.get_instance_id()]
	f.teleport(Vector3.ZERO)
	lead.f.teleport(Vector3(0, 0, 1.5))
	a.watch_swing(lead, f, blade)
	a._watch_parry({"pair":pair, "J":3.99})
	a.finish_swing(lead.f, f.get_instance_id())
	t.check(a.can_begin(lead, f), "standing still and brushing weapons buys nothing")
	a.watch_swing(lead, f, blade)
	f.teleport(Vector3(4, 0, 0))
	a.finish_swing(lead.f, f.get_instance_id())
	t.check(a.can_begin(lead, f), "running away cannot hold the pursuit")
	a.watch_swing(lead, f, blade)
	f.teleport(Vector3.ZERO)
	a._watch_contact(touch)
	a.finish_swing(lead.f, f.get_instance_id())
	t.check(a.can_begin(lead, f), "a damaging hit retains normal chaining")
	a.watch_swing(lead, f, blade)
	a.watch_swing(partner, f, partner.f.weapons.R)
	a._watch_parry({"pair":pair, "J":4.0})
	a.finish_swing(partner.f, f.get_instance_id())
	t.check(a.can_begin(lead, f), "the partner did not meet this shield")
	a.finish_swing(lead.f, f.get_instance_id())
	t.check(not a.can_begin(lead, f), "a solid shield parry also gives a window")
	a.now += Match.TICK
	a._watch_contact(touch)
	t.check(a.can_begin(lead, f) and a.can_begin(partner, f), "a hit reported one tick later retracts the window")
	m.free()
