extends Node
## How a man stands when he is still (user, #414: "add all three to the game and I'll test each through the Options"): Options > Fighting stance, none (as he always stood), light, medium or
## strong, one level for the whole match (Match.setup reads it; a guest only draws what the host simulates). The feet apart and staggered, the knees bent, the head lower, the trunk turned
## on to the foe; it comes as he stops and goes as he walks, and is not there in a kick, a fall, a faint, a stone or on a giant. With none, nothing of it runs at all.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _menu() -> Node:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	return menu

## A fresh match in training with the setting as given ("" for none kept), the player away at the far end, and one man standing in the middle with a sword and a shield (his input: `st.mz`,
## the walk, 0 to stand): {m, f, st}.
func _man(word: String) -> Dictionary:
	Save.reset()
	if word != "":
		Save.set_value("settings", {"stance": word})
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -14))
	var e = m.spawn_fighter({"kind": "bot", "name": "S", "loadout": {"main": "gladius", "off": "roundShield"}, "team": 1, "pos": Vector3(0, 0, 0), "yaw": 0.0})
	e.erase("bot")
	var st := {"mz": 0.0}
	e.drive = func(_e): return {"mz": st.mz}
	return {"m": m, "f": e.f, "st": st}

## What he shows once he has stood `secs` s: how much of the stance he has, how far the lead foot is before the other and how far apart the two stand across (m, where each is planted), his
## head's height (m) and how far his trunk is turned off the way he faces (degrees).
func _look(d: Dictionary) -> Dictionary:
	var f = d.f
	var lead: String = f._stance_lead()
	var rear := "L" if lead == "R" else "R"
	var fwd: Vector3 = Quaternion(Vector3.UP, f.yaw) * Vector3(0, 0, 1)
	var side: Vector3 = Quaternion(Vector3.UP, f.yaw) * Vector3(1, 0, 0)
	var gap: Vector3 = f.feet[lead].anchor - f.feet[rear].anchor
	var tf: Vector3 = f.torso.global_transform.basis * Vector3(0, 0, 1)
	tf.y = 0.0
	return {"k": f.stance_k, "stagger": gap.dot(fwd), "wide": absf(gap.dot(side)), "head": f.head.global_position.y, "twist": rad_to_deg(absf(fwd.signed_angle_to(tf.normalized(), Vector3.UP))), "live": f.stance_live}

func _done(d: Dictionary) -> void:
	(d.m as Match).queue_free()
	Fighter.stance_level = 0
	Save.reset()

# ---------- What the option says ----------

func test_the_words_of_the_option_are_the_levels() -> void:
	t.eq([Fighter.stance_level_of("off"), Fighter.stance_level_of("light"), Fighter.stance_level_of("medium"), Fighter.stance_level_of("strong")], [0, 1, 2, 3], "the four words")
	t.eq([Fighter.stance_level_of(null), Fighter.stance_level_of(""), Fighter.stance_level_of("huge"), Fighter.stance_level_of(7)], [0, 0, 0, 0], "anything else is no stance")
	t.check(Fighter.STANCES.size() == 4 and Fighter.STANCE_NAMES.size() == 4, "one set of numbers for each word")
	var prev := -1.0
	for lv in range(1, 4):
		var s: Dictionary = Fighter.STANCES[lv]
		var sum := float(s.lead) + float(s.rear) + float(s.twist) + float(s.crouch) + float(s.lean)
		t.check(sum > prev, "each level is more than the one before (%d: %.2f)" % [lv, sum])
		prev = sum
	t.check(Fighter.STANCES[0].values().all(func(v): return float(v) == 0.0), "and level 0 is nothing at all")

func test_the_match_reads_the_setting_and_a_fresh_one_has_none() -> void:
	for pair in [["", 0], ["light", 1], ["medium", 2], ["strong", 3], ["nonsense", 0]]:
		var d: Dictionary = _man(pair[0])
		t.eq(Fighter.stance_level, int(pair[1]), "the setting '%s' is level %d for the match" % [pair[0], int(pair[1])])
		_done(d)

func test_the_options_page_offers_the_four_and_keeps_the_pick() -> void:
	Save.reset()
	var menu := _menu()
	await _steps(2)
	menu.options_tab = "game"
	menu.show_screen("options")
	await _steps(2)
	var pick: OptionButton = menu.find_child("StanceChoice", true, false)
	t.check(pick != null, "a Fighting stance row on the Game page")
	if pick != null:
		t.eq(pick.item_count, 4, "four choices")
		t.eq(pick.selected, 0, "none, as before, is the one lit by default")
		t.eq(pick.get_item_text(0), "Neutral, as before", "and it says so")
		pick.select(2)
		pick.item_selected.emit(2)
		t.eq(str(Save.get_value("settings", {}).get("stance", "")), "medium", "a pick is kept as its word")
		menu.show_screen("options")
		await _steps(2)
		pick = menu.find_child("StanceChoice", true, false)
		t.eq(pick.selected, 2, "and is the one lit when the page is opened again")
	menu.queue_free()
	Save.reset()

# ---------- The stance itself ----------

func test_with_none_a_man_stands_as_he_always_did() -> void:
	var d: Dictionary = _man("")
	await _steps(360)
	var lk := _look(d)
	t.check(lk.k == 0.0 and not lk.live, "none of it runs (k %.2f)" % lk.k)
	t.check(d.f.stance.L == Vector2.ZERO and d.f.stance.R == Vector2.ZERO, "the feet's rest is where it always was")
	t.check(absf(lk.stagger) < 0.03, "neither foot before the other (%.3f)" % lk.stagger)
	_done(d)

func test_each_level_stands_him_further_into_it() -> void:
	var base: Dictionary = _man("")
	await _steps(480)
	var b := _look(base)
	_done(base)
	var seen := []
	for word in ["light", "medium", "strong"]:
		var d: Dictionary = _man(word)
		await _steps(480)
		var lk := _look(d)
		seen.append(lk)
		print("STANCE ", word, " k ", snappedf(lk.k, 0.01), " stagger ", snappedf(lk.stagger, 0.001), " wide ", snappedf(lk.wide, 0.001), " (", snappedf(b.wide, 0.001), ") head ", snappedf(lk.head, 0.001), " (", snappedf(b.head, 0.001), ") twist ", snappedf(lk.twist, 0.1), " (", snappedf(b.twist, 0.1), ")")
		t.check(lk.k > 0.9, "%s: he has the most of it once he has stood a while (%.2f)" % [word, lk.k])
		t.check(lk.stagger > 0.15, "%s: the lead foot is before the other (%.3f m)" % [word, lk.stagger])
		t.check(lk.wide > b.wide + 0.03, "%s: and they stand wider apart (%.3f against %.3f)" % [word, lk.wide, b.wide])
		_done(d)
	# Lower, and turned further on, as the level goes up.
	for i in 3:
		var floor_cm: float = [2.4, 4.1, 5.5][i]
		var twist_deg: float = [10.0, 18.0, 28.0][i]
		t.check(float(b.head) - float(seen[i].head) > floor_cm / 100.0, "level %d: the head is lower by more than %.1f cm (%.1f)" % [i + 1, floor_cm, (float(b.head) - float(seen[i].head)) * 100.0])
		t.check(float(seen[i].twist) > twist_deg and float(seen[i].twist) > float(b.twist) + 5.0, "level %d: the trunk is turned more than %.0f degrees (%.1f)" % [i + 1, twist_deg, float(seen[i].twist)])
	t.check(seen[0].head > seen[1].head and seen[1].head > seen[2].head, "each level lower than the one before")
	t.check(seen[0].twist < seen[1].twist and seen[1].twist < seen[2].twist, "and turned further")

func test_it_goes_as_he_walks_and_comes_back_as_he_stops() -> void:
	var d: Dictionary = _man("medium")
	await _steps(360)
	t.check(d.f.stance_k > 0.9, "standing, he has it (%.2f)" % d.f.stance_k)
	d.st.mz = 1.0
	await _steps(240)
	t.check(d.f.stance_k < 0.1, "walking, it is gone (%.2f)" % d.f.stance_k)
	t.check((d.f.stance.L as Vector2).length() < 0.03 and (d.f.stance.R as Vector2).length() < 0.03, "and the feet's rest with it")
	d.st.mz = 0.0
	await _steps(480)
	var lk := _look(d)
	t.check(lk.k > 0.9 and lk.stagger > 0.15, "stopped, he sets his feet in it again (k %.2f, stagger %.3f)" % [lk.k, lk.stagger])
	_done(d)

func test_he_does_not_shuffle_his_feet_for_ever() -> void:
	for word in ["light", "medium", "strong"]:
		var d: Dictionary = _man(word)
		await _steps(480)
		var steps := 0
		var was := false
		for k in 480:
			await _steps(1)
			var sw: bool = d.f.feet.L.swing or d.f.feet.R.swing
			if sw and not was:
				steps += 1
			was = sw
		t.eq(steps, 0, "%s: standing set, he takes no more steps (%d in four seconds)" % [word, steps])
		t.check(int(d.f.stance_tries.L) <= Fighter.STANCE_TRIES and int(d.f.stance_tries.R) <= Fighter.STANCE_TRIES, "%s: each foot was set at most %d times (%s)" % [word, Fighter.STANCE_TRIES, str(d.f.stance_tries)])
		_done(d)

func test_it_is_not_there_in_a_kick_a_fall_a_faint_a_stone_or_on_a_giant() -> void:
	var d: Dictionary = _man("strong")
	await _steps(240)
	var f = d.f
	t.check(f._stance_target() > 0.9, "a man standing still wants it all (%.2f)" % f._stance_target())
	f.kick_timer = 0.3
	t.eq(f._stance_target(), 0.0, "not in a kick")
	f.kick_timer = 0.0
	f.state = "down"
	t.eq(f._stance_target(), 0.0, "not on the ground")
	f.state = "stand"
	f.petrified = true
	t.eq(f._stance_target(), 0.0, "not as a stone")
	f.petrified = false
	f.alive = false
	t.eq(f._stance_target(), 0.0, "not dead")
	f.alive = true
	var s_was: float = f.S
	f.S = 1.5
	t.eq(f._stance_target(), 0.0, "not on a giant")
	f.S = s_was
	var v := Vector3(0, 0, 2.0)
	f.torso.linear_velocity = v
	t.eq(f._stance_target(), 0.0, "not at a walk (2 m/s)")
	f.torso.linear_velocity = Vector3(0, 0, 0.7)
	t.check(absf(f._stance_target() - 0.5) < 0.05, "half at half the pace it goes by (%.2f)" % f._stance_target())
	_done(d)

func test_a_changed_setting_lets_go_of_it_and_leaves_no_trace_in_the_feet() -> void:
	var d: Dictionary = _man("strong")
	await _steps(360)
	t.check(d.f.stance_k > 0.9 and d.f.stance_live, "he has it")
	Fighter.stance_level = 0
	await _steps(120)
	t.check(d.f.stance_k == 0.0 and not d.f.stance_live, "the setting gone, so is it (k %.2f)" % d.f.stance_k)
	t.check(d.f.stance.L == Vector2.ZERO and d.f.stance.R == Vector2.ZERO, "and the feet's rest is put back to where it was")
	_done(d)

# ---------- It is a fight still ----------

func test_two_men_still_fight_in_every_level() -> void:
	for word in ["", "light", "medium", "strong"]:
		Save.reset()
		if word != "":
			Save.set_value("settings", {"stance": word})
		seed(31)
		var m := Match.new()
		add_child(m)
		m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": []})
		m.me.f.teleport(Vector3(0, 0, -30))
		var lo := {"main": "gladius", "off": "roundShield"}
		var a = m.spawn_fighter({"kind": "bot", "name": "A", "loadout": lo, "team": 2, "pos": Vector3(0, 0, -13.5), "yaw": 0.0})
		var b = m.spawn_fighter({"kind": "bot", "name": "B", "loadout": lo, "team": 1, "pos": Vector3(0, 0, -9.0), "yaw": PI})
		var hits := [0]
		m.combat.hit.connect(func(_h): hits[0] += 1)
		await _steps(1500)
		var sane := true
		for f in [a.f, b.f]:
			for p in f.parts:
				if not is_finite(p.global_position.x + p.global_position.y + p.global_position.z) or p.global_position.length() > 200.0:
					sane = false
		t.check(sane, "'%s': every body is where a body is" % word)
		t.check(hits[0] >= 3, "'%s': they met and traded blows (%d hits in 12 s)" % [word, hits[0]])
		m.queue_free()
		Fighter.stance_level = 0
		await _steps(2)
	Save.reset()
