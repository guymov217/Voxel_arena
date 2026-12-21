extends Node

const Coach := preload("res://tools/campaign_coach.gd")
const Skills := preload("res://scripts/game/evolution_skills.gd")
const OWNER := "30303030303030303030303030303030"
var t

class CoachYard:
	var shield := false
	func arms() -> Dictionary:
		return {"off":{"kind":"shield"} if shield else null}

func test_only_offered_rewards_and_earned_swaps() -> void:
	var old = Save.get_value("evo_skills")
	var yard := CoachYard.new()
	var profile := Skills.award({}, 23, 1, 4, "lion", OWNER)
	profile.pending.front().offer = ["shield_breath", "read_signs", "resolve"]
	Save.set_value("evo_skills", profile)
	Coach.choose(yard, 23)
	var claimed := Skills.state(Save.get_value("evo_skills"), 23)
	t.eq(claimed.ranks, {"resolve":1}, "no free choice outside this offer")
	t.eq(claimed.equipped, ["resolve"], "skip the shield skill without a shield")
	Coach.choose(yard, 23)
	t.eq(Save.get_value("evo_skills"), claimed, "same visit cannot grant another award")
	for b in [8, 12]:
		profile = Skills.award(claimed, 23, 1, b, "boss", OWNER)
		profile.pending.front().offer = ["shield_breath" if b == 8 else "precision", "light_step", "read_signs"]
		Save.set_value("evo_skills", profile)
		yard.shield = true
		Coach.choose(yard, 23)
		claimed = Skills.state(Save.get_value("evo_skills"), 23)
	t.eq(Skills.equipped(claimed, 23), {"precision":1, "shield_breath":1}, "a better offer can displace an earlier pick")
	yard.shield = false
	Coach.choose(yard, 23)
	var swapped := Skills.state(Save.get_value("evo_skills"), 23)
	t.eq(Skills.equipped(swapped, 23), {"precision":1, "resolve":1}, "no shield on the next visit")
	t.eq(swapped.ranks, claimed.ranks, "gear changes do not reroll skills")
	t.eq(swapped.receipts, claimed.receipts, "only personal boss wins count")
	Save.set_value("evo_skills", old)

func _room() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"campaign", "stage":1, "role":"host", "headless":true, "seed":9,
		"coop":true, "evolution":true, "decrees":[], "hazards":[],
		"peers":[{"id":2, "name":"Ally", "loadout":{"main":"axe"}},
			{"id":3, "name":"Friend", "loadout":{"main":"axe"}}]})
	m.set_physics_process(false)
	for e in m.humans():
		e.f.teleport(Vector3(0, 0.1, 0))
		e.f.yaw = 0.0
		e.bot = Bot.new(e.f, 0.85, "standard", 21)
	return m

func test_one_visible_rescue_walk_no_free_lift_or_melee_abandonment() -> void:
	var m := _room()
	var peers := m.humans()
	var e: Dictionary = m.me
	var ally: Fighter = peers[2].f
	ally.teleport(Vector3(4, 0.1, 0))
	ally.dying = 8.0
	var base := {"mx":0.0, "mz":1.0, "main":{"x":0.1, "y":0.4}}
	var walk := Coach.drive(e, m, null, base)
	t.check(walk.mx > 0.9 and absf(walk.mz) < 0.1 and walk.sprint, "walks toward the ally")
	t.check(not walk.has("revive") and ally.dying == 8.0, "physical arrival and normal hold still required")
	t.eq(walk.main, base.main, "hand inputs preserved")
	t.eq(Coach.drive(peers[1], m, null, base), base, "tied helpers choose the lower ID once")
	e.f.yaw = PI / 2.0
	walk = Coach.drive(e, m, null, base)
	t.check(walk.mz > 0.9 and absf(walk.mx) < 0.1, "turning the player preserves world direction")
	var enemy = m.nearest_enemy(e)
	enemy.f.teleport(Vector3(0, 0.1, 1))
	t.eq(Coach.drive(e, m, enemy, base), base, "stay in the melee")
	m._map_obs.append({"min":Vector2(1.5,-1), "max":Vector2(1.8,1)})
	e.f.yaw = 0.0
	t.eq(Coach.drive(e, m, null, base), base, "no rescue through cover")
	m._map_obs.clear()
	m.mode = "teams"
	t.eq(Coach.drive(e, m, null, base), base, "no competitive rescue")
	m.free()

func test_react_to_displayed_warning_without_overwriting_other_inputs() -> void:
	var m := _room()
	var e: Dictionary = m.me
	var target = m.nearest_enemy(e)
	var foe: Fighter = target.f
	foe.teleport(Vector3(0, 0.1, 2))
	foe.boss_phase = 1
	foe.boss_warn("swing", 0.7)
	var base := {"mx":0.0, "mz":1.0}
	t.eq(Coach.drive(e, m, target, base), base, "reaction delay")
	foe.boss_warn_t = 0.4
	var step := Coach.drive(e, m, target, base)
	t.check(step.mx != 0.0 and step.mz < 0.0, "step diagonally back at close range")
	t.eq(base, {"mx":0.0, "mz":1.0}, "the source orders are not modified")
	for order in [{"power":true}, {"thrust":0.6}, {"kick":true}, {"faceAt":Vector3.RIGHT}, {"revive":true}, {"useItem":0}]:
		t.eq(Coach.drive(e, m, target, order), order, "respect an existing order")
	e.bot.state = "attack"
	t.eq(Coach.drive(e, m, target, base), base, "even an unpowered windup is protected")
	e.bot.state = "approach"
	e.bot.grab_reach = 0.2
	t.eq(Coach.drive(e, m, target, base), base, "do not move away from a committed grab")
	e.bot.grab_reach = 0.0
	foe.teleport(Vector3(0, 0.1, 5))
	var normal: Dictionary = e.bot.update(Match.TICK, foe, m._world_of(e))
	var sidestep := Coach.drive(e, m, target, normal)
	t.check(absf(sidestep.mx) > 0.9 and absf(sidestep.mz) < 0.1, "side step from an actual approach")
	t.eq(sidestep.main, normal.main, "leave real grip controls intact")
	foe.boss_open(1.0)
	t.eq(Coach.drive(e, m, target, base), base, "return control at the opening")
	m.free()
