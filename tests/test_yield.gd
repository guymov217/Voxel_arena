extends Node
## A bot on his feet with no hand that works (both arms broken) gives himself up (the owner's pick, "option A"): after three seconds of it, one with his blood low after one, he goes down on his knees with
## his hands low and open, says so and begs for his life, and is harmless from then on, so that the bots leave him be; and the fight ends for him (the owner: "when they give in they are to go down on their
## knees and beg, and the fight is to end"): two and a half seconds after he gave in the rules count him with the fallen, a bout whose last foe is on his knees is won, and training brings its next man in. A
## man with one hand that works fights on; a boss does not give in; and a bot with a dead hand does not reach for a weapon with it or jab with it.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.state = "dead"
	return m

func _bot(m: Match, pos: Vector3, lo: Dictionary, team: int, boss := false) -> Dictionary:
	return m.spawn_fighter({"kind": "bot", "name": "B%d" % team, "loadout": lo, "team": team, "pos": pos, "yaw": 0.0, "diff": 0.7, "boss": boss})

## Both his arms broken (a break under the skin: a hand that does not work).
func _break_arms(f: Fighter, sides := ["R", "L"]) -> void:
	for sd in sides:
		f.arm[sd].upper.fractured = true

func test_a_man_with_no_hand_that_works_gives_himself_up_after_three_seconds() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 6), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(e.f)
	t.check(not e.f.hand_works("R") and not e.f.hand_works("L"), "both his hands are out")
	await _steps(int(Social.YIELD_T * 120.0) - 60)
	t.check(not e.get("yielded", false), "not yet, before the three seconds are out")
	await _steps(120)
	t.check(e.get("yielded", false) and e.get("harmless", false), "after them he has given himself up, harmless")
	var inp: Dictionary = m.social.before(e, {"mz": 1.0, "jabR": true, "kick": true, "main": {"x": 0.5, "y": 0.5}}, 1.0 / 120.0)
	t.check(not inp.get("jabR", false) and not inp.get("kick", false) and float(inp.get("mz", 1.0)) == 0.0 and inp.get("kneel", false) and float(inp.main.y) < 0.0, "he is asked to kneel with his hands low, and does none of what the bot asks")
	t.check(not m.enemies().any(func(x): return x == e) or e.get("harmless", false), "(the others have no use for him: he is not an enemy to go for)")
	m.queue_free()

func test_one_who_is_bleeding_out_gives_in_sooner() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 6), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(e.f)
	e.f.blood = 30.0
	await _steps(int(Social.YIELD_BLEED_T * 120.0) + 20)
	t.check(e.get("yielded", false), "with his blood at 30 he gives in within the second")
	m.queue_free()

func test_a_man_with_one_good_hand_a_boss_and_a_giant_fight_on() -> void:
	var m := _match()
	var one := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var boss := _bot(m, Vector3(4, 0, 0), {"main": "gladius", "off": ""}, 1, true)
	var foe := _bot(m, Vector3(0, 0, 8), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(one.f, ["R"])
	_break_arms(boss.f)
	await _steps(int(Social.YIELD_T * 120.0) + 60)
	t.check(not one.get("yielded", false), "one hand that works is a man who can fight")
	t.check(not boss.get("yielded", false), "a boss does not give in")
	m.queue_free()

func test_a_hand_that_works_again_ends_it() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 6), {"main": "gladius", "off": ""}, 0)
	await _steps(60)
	_break_arms(e.f)
	await _steps(int(Social.YIELD_T * 120.0) + 60)
	t.check(e.get("yielded", false), "he has given in")
	e.f.arm["R"].upper.fractured = false
	m.social.before(e, {}, 1.0 / 120.0)
	t.check(not e.get("yielded", false) and not e.get("harmless", false), "the arm mended, he is a man to be fought as before")
	m.queue_free()

func _scene_hands() -> Array:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 0.7), {"main": "gladius", "off": ""}, 0)
	return [m, e, foe]

func test_a_bot_with_a_dead_hand_does_not_jab_with_it() -> void:
	var r := _scene_hands()
	var m: Match = r[0]
	var e: Dictionary = r[1]
	var foe: Dictionary = r[2]
	await _steps(60)
	var b: Bot = e.bot
	var jabs := 0
	for k in 600:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		jabs += 1 if (inp.get("jabR", false) or inp.get("jabL", false)) else 0
	t.check(jabs > 0, "(a man with hands jabs: %d in five seconds)" % jabs)
	_break_arms(e.f)
	jabs = 0
	for k in 600:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		jabs += 1 if (inp.get("jabR", false) or inp.get("jabL", false)) else 0
	t.check(jabs == 0, "with his hands out he jabs none (%d)" % jabs)
	m.queue_free()

func test_a_bot_with_a_dead_hand_does_not_go_for_a_weapon_on_the_sand() -> void:
	var r := _scene_hands()
	var m: Match = r[0]
	var e: Dictionary = r[1]
	var foe: Dictionary = r[2]
	var sword := m.spawn_loose_weapon(Data.preset("gladius").duplicate(true), Vector3(0.6, 0.1, 0.0))
	await _steps(60)
	var b: Bot = e.bot
	e.f.release("R")
	var reached := false
	for k in 240:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		reached = reached or (inp.has("faceAt") and (inp.faceAt as Vector3).distance_to(sword.global_position) < 0.5)
	t.check(reached, "(a man with hands, empty-handed, turns to the sword on the sand)")
	_break_arms(e.f)
	reached = false
	for k in 240:
		var inp: Dictionary = b.update(1.0 / 120.0, foe.f, m._world_of(e))
		reached = reached or (inp.has("faceAt") and (inp.faceAt as Vector3).distance_to(sword.global_position) < 0.5)
	t.check(not reached, "with his hands out he does not")
	m.queue_free()

# ---------- On his knees, begging, and the fight over ----------

func _part_of(f: Fighter, nm: String) -> VoxelPart:
	return f.by_name[nm]

## He goes down on his knees (not a crouch on his feet): his trunk comes down to a kneeling man's height, his thighs are upright under him and his shins lie along the sand; he stays so,
## bowing and coming up again, and begs: a cry every few seconds and his words in the feed.
func test_he_goes_down_on_his_knees_and_begs() -> void:
	var m := _match()
	var lines := []
	m.feed.connect(func(s): lines.append(String(s)))
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 9), {"main": "gladius", "off": ""}, 0)
	foe.training = "still"   # (he only stands and looks on)
	await _steps(60)
	var stand_y: float = e.f.torso.global_position.y
	var head_stand: float = e.f.head.global_position.y
	_break_arms(e.f)
	await _steps(int(Social.YIELD_T * 120.0) + 30)
	t.check(e.get("yielded", false), "he has given himself up")
	await _steps(int((Fighter.KNEEL_DOWN_S + 1.2) * 120.0))
	var f: Fighter = e.f
	t.check(f.kneeling and f.state == "rising" and f.alive, "he is on his knees (kneeling %s, %s)" % [f.kneeling, f.state])
	var ty: float = f.torso.global_position.y
	t.check(ty < stand_y * 0.78 and ty > stand_y * 0.4, "his trunk has come down to a kneeling man's height (%.2f m, on his feet %.2f)" % [ty, stand_y])
	for sd in ["L", "R"]:
		var th := _part_of(f, "thigh" + sd)
		var sh := _part_of(f, "shin" + sd)
		t.check(absf(th.global_transform.basis.y.y) > 0.55, "his %s thigh is upright under him (%.2f)" % [sd, th.global_transform.basis.y.y])
		t.check(sh.global_position.y < 0.22 and absf(sh.global_transform.basis.y.y) < 0.6, "his %s shin lies along the sand (%.2f m up, %.2f)" % [sd, sh.global_position.y, sh.global_transform.basis.y.y])
	# He stays so, and bows as he begs: over a bow and a half his head goes down and comes up.
	var lo := INF
	var hi := -INF
	for i in int(Fighter.KNEEL_BOW_S * 1.5 * 120.0):
		await get_tree().physics_frame
		lo = minf(lo, f.head.global_position.y)
		hi = maxf(hi, f.head.global_position.y)
	t.check(f.kneeling and f.alive and e.get("yielded", false), "he is still on his knees")
	t.check(hi - lo > 0.1 and hi < head_stand * 0.85, "he bows and comes up again (his head from %.2f to %.2f m; on his feet %.2f)" % [lo, hi, head_stand])
	t.check(int(e.get("pleas", 0)) >= 2, "he has cried out for his life (%d times)" % int(e.get("pleas", 0)))
	var said := lines.filter(func(l): return Social.PLEAS.any(func(p): return l.contains(Loc.t(p))) and l.begins_with(f.display_name))
	t.check(not said.is_empty(), "and his words are in the feed (%s)" % str(said))
	t.check(lines.any(func(l): return l == Loc.t("%s yields") % f.display_name), "after the line that he gives in")
	m.queue_free()

## Struck down from his knees he is a man to be fought as before.
func test_struck_down_from_his_knees_he_is_fought_again() -> void:
	var m := _match()
	var e := _bot(m, Vector3(0, 0, 0), {"main": "gladius", "off": ""}, 1)
	var foe := _bot(m, Vector3(0, 0, 9), {"main": "gladius", "off": ""}, 0)
	foe.training = "still"
	await _steps(60)
	_break_arms(e.f)
	await _steps(int((Social.YIELD_T + Fighter.KNEEL_DOWN_S + 1.0) * 120.0))
	t.check(e.get("yielded", false) and e.f.kneeling, "on his knees")
	e.f.fall(3.0)
	await _steps(6)
	t.check(not e.f.kneeling and not e.get("yielded", false) and not e.get("harmless", false), "thrown down, he kneels and begs no more: a man to be fought")
	m.queue_free()

## The fight ends: the campaign's bout is called when its last foe has been on his knees two and a half seconds (not before), and he is not thrown down limp when it is.
func test_a_bout_whose_last_foe_is_on_his_knees_is_won() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 1, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}})
	await _steps(30)
	var foes := m.enemies()
	t.check(foes.size() >= 1, "the bout has its foe")
	for i in range(1, foes.size()):
		foes[i].f.die("wounds")
	var e: Dictionary = foes[0]
	e.training = "still"   # (he only stands where he is: the giving in is what is looked at)
	await _steps(30)
	_break_arms(e.f)
	await _steps(int(Social.YIELD_T * 120.0) + 20)
	t.check(e.get("yielded", false), "he has given himself up")
	t.check(not m.over and m.between <= 0.0, "the bout is not called the moment he gives in")
	await _steps(int(Social.YIELD_OUT * 120.0) + 40)
	t.check(m.over or m.between > 0.0, "two and a half seconds on, on his knees, the round is called (over %s, the next in %.1f s)" % [m.over, m.between])
	await _steps(120)
	t.check(e.f.alive and e.f.kneeling and e.f.state == "rising", "and he is left on his knees, not thrown down limp (kneeling %s, %s)" % [e.f.kneeling, e.f.state])
	m.let_go()
	m.queue_free()

## Training brings its next man in when one gives in, and the one on his knees is led off the sand.
func test_training_brings_the_next_man_when_one_gives_in() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "gladiator", "count": 1, "behaviour": "still", "respawn": true, "weapon": "gladius"}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	await _steps(40)
	var e: Dictionary = m.enemies()[0]
	var id := int(e.id)
	_break_arms(e.f)
	await _steps(int((Social.YIELD_T + Social.YIELD_OUT) * 120.0) + 60)
	t.check(e.get("yielded", false) and e.get("respawned", false), "he gave in, and the next man was sent for")
	await _steps(int(Match.YIELD_LED_OFF * 120.0) + 240)
	var now := m.enemies()
	t.check(not now.any(func(x): return int(x.id) == id), "the one who gave in has been led off the sand")
	t.check(now.size() == 1 and now[0].f.alive and not now[0].get("yielded", false), "and a fresh man stands in his place (%d)" % now.size())
	m.let_go()
	m.queue_free()

## A duel of the Arena ends too: the man who gave in has lost it, once he has been on his knees and begged.
func test_a_duel_ends_when_the_other_man_gives_in() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "duel", "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}})
	await _steps(40)
	var bots := m.entities.filter(func(x): return x.kind == "bot")
	t.eq(bots.size(), 1, "a duel: one man against him")
	var e: Dictionary = bots[0]
	e.training = "still"
	_break_arms(e.f)
	await _steps(int(Social.YIELD_T * 120.0) + 20)
	t.check(e.get("yielded", false) and not m.over, "he gives in, and the duel is not over that instant")
	await _steps(int(Social.YIELD_OUT * 120.0) + 60)
	t.check(m.over, "on his knees, the duel is over")
	m.let_go()
	m.queue_free()
