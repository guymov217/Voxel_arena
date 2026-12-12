extends Node
## Orders use the real boss clock. The last test also runs the ragdoll and
## contact solver. No damage is injected into the opponent.

var t
const DT := 1.0 / 120.0

func _scene(gap: float, kind := "titan") -> Dictionary:
	seed(57)
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none", "respawn":false}, "headless":true,
		"seed":5, "decrees":[], "hazards":[]})
	var man: Fighter = m.me.f
	man.teleport(Vector3.ZERO)
	man.mods.toughness = 4.0
	var spec := m.enemy_spec({"e":kind, "boss":true}, 0, 1)
	spec.pos = Vector3(0, 0.1, gap)
	spec.yaw = PI
	var e: Dictionary = m.spawn_fighter(spec)
	return {"m":m, "man":man, "f":e.f, "bot":e.bot}

func _cut(f: Fighter, side: String) -> void:
	f.detach_limb(f.arm[side].fore, {"removed":[], "severed":[]}, true)

func _step(s: Dictionary, world := {}) -> Dictionary:
	s.f.boss_step(DT, false)
	return s.bot.update(DT, s.man, world)

func test_titan_loses_hammer_mid_swing_then_warns_and_kicks_under_his_shield() -> void:
	var s := _scene(2.8)
	var f: Fighter = s.f
	var bot: Bot = s.bot
	bot.think = 0.0
	_step(s)
	t.check(bot.boss_draw > 0 and bot.state == "attack", "hammer is being drawn")
	_cut(f, "R")
	t.check(not f.hand_works("R") and f.weapons.L.is_shield, "shield remains after the real sever")
	bot.think = 30.0
	f.teleport(Vector3(0, 0.1, 1.45))
	_step(s)
	t.check(bot.boss_draw == 0.0 and f.boss_warn_kind == "punt" and f.boss_warn_t >= 0.5, "lost stroke gives way to a full kick warning")
	var release := -1.0
	var illegal := false
	for i in 110:
		var inp := _step(s)
		illegal = illegal or inp.get("grab", false) or inp.get("jabL", false) or inp.get("jabR", false) or inp.has("ability")
		if inp.get("kick", false):
			release = (i + 1) * DT
			break
	t.check(not illegal and release >= 0.5 and release < 0.65, "full warning, then a kick without borrowing either hand")
	_step(s)
	t.check(f.boss_open_t > 0.0, "a missed kick leaves a counter window")

func test_neither_hand_needed_for_pressure_or_a_stamp_warning() -> void:
	var s := _scene(4.5)
	_cut(s.f, "R")
	_cut(s.f, "L")
	s.bot.grab_cool = 0.0
	var approach := _step(s)
	t.check(approach.mz > 0.0 and s.bot._free_hand() == "", "a giant without arms still closes")
	s.man.fall(2.0, true)
	s.f.teleport(Vector3(0, 0.1, 1.7))
	_step(s)
	t.eq(s.f.boss_warn_kind, "stamp", "a grounded target changes the choice")
	s.f.by_name.shinL.fractured = true
	var illegal := false
	for i in 180:
		var inp := _step(s)
		illegal = illegal or inp.get("grab", false) or inp.get("kick", false) or inp.get("jabL", false) or inp.get("jabR", false)
	t.check(not illegal and s.f.boss_warn_t <= 0.0 and s.bot.cmove == "", "a broken supporting leg cancels the stamp and cannot be replaced by a phantom hand")

func test_healthy_off_hand_can_attack_but_not_take_over_a_boulder() -> void:
	var s := _scene(1.0, "giant")
	_cut(s.f, "R")
	s.f.by_name.shinR.fractured = true
	s.bot.grab_cool = 30.0
	var left := false
	var illegal := false
	for i in 150:
		var inp := _step(s)
		left = left or (inp.get("jabL", false) and inp.get("jabAtAll", false) and inp.get("crush", false))
		illegal = illegal or inp.get("jabR", false) or inp.get("kick", false)
	t.check(left and not illegal, "a working bare left fist can deliver the aimed strike")
	s.f.teleport(Vector3(0, 0.1, 8))
	s.bot.boulder_t = 0.0
	for i in 300:
		var inp := _step(s)
		illegal = illegal or inp.has("ability") or s.f.boss_warn_kind == "boulder"
	t.check(not illegal, "no two-handed boulder with an arm gone")

func test_lost_grip_does_not_trap_a_giant_in_an_unreachable_pickup() -> void:
	var s := _scene(1.4)
	var hammer: Weapon = s.f.release("R")
	var world := {"loose":[hammer]}
	s.bot.grab_cool = 20.0
	var pickup := _step(s, world)
	t.check(pickup.get("grab", false) and not s.f.weapons.R, "a reachable hammer gets a pickup attempt, never an instant equip")
	for i in 170:
		_step(s, world)
	t.check(s.bot.cmove != "" and s.f.boss_warn_t > 0.0 and not s.f.weapons.R, "a pickup that cannot complete gives way to a real attack")
	t.check(s.f.pick_up("R", hammer), "a recovered hammer can be held again")
	_step(s)
	t.check(not s.bot.giant_disarmed and s.bot.cmove == "", "armed combat resumes on recovery")

func test_recovery_foreign_warnings_and_low_stamina_take_precedence() -> void:
	var s := _scene(1.5)
	_cut(s.f, "R")
	s.f.boss_open(0.8)
	for i in 50:
		_step(s)
	t.check(s.bot.cmove == "" and s.f.boss_warn_t == 0.0, "does not start in an opening")
	s.f.boss_open_t = 0.0
	s.f.boss_warn("gaze", 0.5)
	_step(s)
	t.eq(s.f.boss_warn_kind, "gaze", "other warnings stay in control")
	s.f.boss_warn("", 0.0)
	s.f.stamina = 1.0
	_step(s)
	t.check(s.bot.cmove == "" and s.f.stamina == 1.0, "no free attack on empty breath")
	s.f.stamina = s.f.breath_reserve()
	_step(s)
	t.eq(s.f.boss_warn_kind, "punt", "the existing giant reserve is sufficient")

func test_titan_kick_is_a_real_shin_contact_after_main_arm_loss() -> void:
	var s := _scene(4.0)
	var f: Fighter = s.f
	for i in 36:
		await get_tree().physics_frame
	_cut(f, "R")
	var landed := []
	s.m.combat.hit.connect(func(h):
		if h.get("attacker") == f and h.get("char") == s.man and h.get("att_part") is VoxelPart and String(h.att_part.part_name).begins_with("shin"):
			landed.append(h))
	var warned := false
	var released := false
	for i in 400:
		await get_tree().physics_frame
		warned = warned or f.boss_warn_kind == "punt"
		released = released or (warned and f.kick_timer > 0.0)
		if not landed.is_empty():
			break
	t.check(released and not landed.is_empty() and float(landed[0].J) > 0.0, "warns, steps into range, then lands through the existing contact solver")
