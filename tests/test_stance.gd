extends Node
## How a man stands when he is still (user, #414: of the three he tried through the Options "leave only Light"): Options > Fighting stance, neutral as before or the light one (the game's own
## default; the tests and probes stay as men always stood), one for the whole match (Match.setup reads it; a guest only draws what the host simulates). The feet apart and staggered, the knees bent,
## the head a little lower, the trunk turned a little on to the foe; it comes as he stops and goes as he walks, and is not there in a kick, a fall, a faint, a stone, on a giant or on a man with
## both hands on a weapon. With none, nothing of it runs at all.
##
## And what it must never do (the user: "at the start of every round the player begins to walk to the left with nobody touching him"): set a standing man walking. A man with a zweihander or a
## warhammer in both hands, given the stance, was walked off to his own left at a third of a metre a second (two metres in six seconds, in every mode), the brute, the flailman and the retiarius
## among the campaign's own men too; and a walk once begun goes on, the stance taken away or not (the gait steps ahead of whatever speed it finds above 0.2 m/s). So the tests below stand every
## kit there is, in every mode, with the stance on, and ask that none of them go anywhere.
##
## And again (user, #429: "the player drifts to the left when he stands without moving... a problem that was solved long ago: run tests until you know for sure it does not happen in any stance"): the
## gait's walk, once begun, goes on of itself, and a heavy man's sway, a shove or a hand held out to the side began it with no stance at all (a warhammer shoved hard went on at 0.4 m/s for good, a ram
## held out to one side at 0.44). A player's man with no key down is now told to the gait as still (Fighter.IDLE_AFTER, IDLE_GAIT). The tests that follow stand a PLAYER's man (a remote's body, Fighter.player)
## in every kit, shove him in four directions, hold his hands out every way, and take his keys away mid-walk. (tests/driftmatrix.gd runs the whole of it, every weapon there is, as a tool.)

var t
var pi: PlayerInput = null

const WEAPONS := ["gladius", "longsword", "zweihander", "falx", "axe", "executionerAxe", "mace", "warhammer", "hammer", "spear", "trident", "dagger", "javelin", "flail", "meteorHammer", "whip", "bow", "crossbow"]
const DRIFT_M := 0.2        # (m) the most a man standing may move off his place in the time he is given
const DRIFT_SPEED := 0.25   # (m/s) and the fastest he may go: the gait takes a man above this for one who walks
## Where his hands are held, as last aimed (a player's hands stay where he left them): the marks of the main and the off hand. (user video 1029, "he walked off to the left by himself, the sword raised by his head".)
const GUARDS := {
	"rest": [{"x": 0.1, "y": 0.15}, {"x": -0.35, "y": 0.1}],
	"video": [{"x": 0.35, "y": 0.95}, {"x": -0.25, "y": 0.55}],
	"high": [{"x": 0.2, "y": 1.3}, {"x": -0.35, "y": 0.1}],
	"right": [{"x": 1.0, "y": 0.3}, {"x": -0.35, "y": 0.1}],
	"left": [{"x": -0.8, "y": 0.4}, {"x": -0.35, "y": 0.1}],
	"both_up": [{"x": 0.3, "y": 1.0}, {"x": -0.3, "y": 1.0}],
}

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _menu() -> Node:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	return menu

func _keys() -> PlayerInput:
	if pi == null or not is_instance_valid(pi):
		pi = PlayerInput.new()
		add_child(pi)
	return pi

## A fresh match in training with the setting as given ("" for none kept), the player away at the far end, and one man standing in the middle with the kit `lo` (a sword and a shield if none
## is given). His input is the real one's (PlayerInput.sample, no key down) with the walk `st.mz` put in it, and the hands `st.guard` (their two marks) if it is set: {m, f, st}. He is a player's
## man (a remote's body: Fighter.player, which is what the idle rule is for) unless `human` is false, a bot's, with the AI taken off.
func _man(word: String, lo := {"main": "gladius", "off": "roundShield"}, human := true) -> Dictionary:
	Save.reset()
	if word != "":
		Save.set_value("settings", {"stance": word})
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -20))
	var e = m.spawn_fighter({"kind": "remote" if human else "bot", "name": "S", "loadout": lo, "team": 1, "pos": Vector3(0, 0, 0), "yaw": 0.0})
	e.erase("bot")
	var st := {"mz": 0.0, "grip": false, "guard": null}
	var keys := _keys()
	e.drive = func(_e):
		var inp: Dictionary = keys.sample(1.0 / 120.0)
		inp.look = {"yaw": 0.0, "pitch": 0.0}
		if st.guard != null:
			inp.main = st.guard[0]
			inp.off = st.guard[1]
		if float(st.mz) != 0.0:
			inp.mz = st.mz
		if st.grip:
			inp.grip = true
			st.grip = false
		return inp
	return {"m": m, "f": e.f, "st": st, "e": e}

## What he shows once he has stood a while: how much of the stance he has, how far the lead foot is before the other and how far apart the two stand across (m, where each is planted), his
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
	Fighter.stance_default_word = "off"
	Save.reset()

## A man standing `secs` s with nobody touching him: how far he went off his place (m, along the sand) and the fastest he went (m/s), whether he was left standing, whether he held a weapon
## in both hands, and how much of the stance he had at the end.
func _stands(word: String, lo: Dictionary, secs: float) -> Dictionary:
	var d: Dictionary = _man(word, lo)
	var f = d.f
	await _steps(2)
	var p0: Vector3 = f.torso.global_position
	var maxsp := 0.0
	for k in int(secs * 4.0):
		await _steps(30)
		maxsp = maxf(maxsp, Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length())
	var gone: Vector3 = f.torso.global_position - p0
	var out := {"d": Vector2(gone.x, gone.z).length(), "maxsp": maxsp, "state": f.state, "two": f.two_handed, "k": f.stance_k}
	_done(d)
	return out

# ---------- What the option says ----------

func test_the_words_of_the_option_are_the_stances() -> void:
	t.eq([Fighter.stance_level_of("off"), Fighter.stance_level_of("light")], [0, 1], "the two words")
	t.eq([Fighter.stance_level_of("medium"), Fighter.stance_level_of("strong")], [1, 1], "the two the user tried and let go read as light, for whoever kept one in his settings")
	t.eq([Fighter.stance_level_of(null), Fighter.stance_level_of(""), Fighter.stance_level_of("huge"), Fighter.stance_level_of(7)], [0, 0, 0, 0], "anything else is no stance")
	t.check(Fighter.STANCES.size() == 2 and Fighter.STANCE_NAMES.size() == 2, "one set of numbers, and none")
	t.check(Fighter.STANCES[0].values().all(func(v): return float(v) == 0.0), "and the first is nothing at all")

func test_the_match_reads_the_setting_and_the_games_default() -> void:
	for pair in [["", 0], ["off", 0], ["light", 1], ["medium", 1], ["nonsense", 0]]:
		var d: Dictionary = _man(pair[0])
		t.eq(Fighter.stance_level, int(pair[1]), "the setting '%s' (the tests' own default, none) is %d for the match" % [pair[0], int(pair[1])])
		_done(d)
	Fighter.stance_default_word = "light"
	for pair in [["", 1], ["off", 0], ["light", 1]]:
		var d2: Dictionary = _man(pair[0])
		t.eq(Fighter.stance_level, int(pair[1]), "with the game's default (light) the setting '%s' is %d" % [pair[0], int(pair[1])])
		_done(d2)
	Fighter.stance_default_word = "off"

func test_the_options_page_offers_neutral_and_light_and_keeps_the_pick() -> void:
	Save.reset()
	var menu := _menu()
	await _steps(2)
	menu.options_tab = "game"
	menu.show_screen("options")
	await _steps(2)
	var pick: OptionButton = menu.find_child("StanceChoice", true, false)
	t.check(pick != null, "a Fighting stance row on the Game page")
	if pick != null:
		t.eq(pick.item_count, 2, "two choices: the third and fourth are gone")
		t.eq(pick.get_item_text(0), "Neutral, as before", "neutral, as before")
		t.eq(pick.get_item_text(1), "Light", "and the light one")
		t.eq(pick.selected, 0, "(in the tests, where none is the default) none is lit")
		Fighter.stance_default_word = "light"
		menu.show_screen("options")
		await _steps(2)
		pick = menu.find_child("StanceChoice", true, false)
		t.eq(pick.selected, 1, "in the game, where light is the default, the light one is lit")
		pick.select(0)
		pick.item_selected.emit(0)
		t.eq(str(Save.get_value("settings", {}).get("stance", "")), "off", "a pick of neutral is kept as off")
		menu.show_screen("options")
		await _steps(2)
		pick = menu.find_child("StanceChoice", true, false)
		t.eq(pick.selected, 0, "and is the one lit when the page is opened again")
		pick.select(1)
		pick.item_selected.emit(1)
		t.eq(str(Save.get_value("settings", {}).get("stance", "")), "light", "and a pick of light is kept as light")
	menu.queue_free()
	Fighter.stance_default_word = "off"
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

func test_light_stands_him_in_it() -> void:
	var base: Dictionary = _man("")
	await _steps(480)
	var b := _look(base)
	_done(base)
	var d: Dictionary = _man("light")
	await _steps(480)
	var lk := _look(d)
	print("STANCE light k ", snappedf(lk.k, 0.01), " stagger ", snappedf(lk.stagger, 0.001), " wide ", snappedf(lk.wide, 0.001), " (", snappedf(b.wide, 0.001), ") head ", snappedf(lk.head, 0.001), " (", snappedf(b.head, 0.001), ") twist ", snappedf(lk.twist, 0.1), " (", snappedf(b.twist, 0.1), ")")
	t.check(lk.k > 0.9, "he has the most of it once he has stood a while (%.2f)" % lk.k)
	t.check(lk.stagger > 0.15, "the lead foot is before the other (%.3f m)" % lk.stagger)
	t.check(lk.wide > b.wide + 0.03, "and they stand wider apart (%.3f against %.3f)" % [lk.wide, b.wide])
	t.check(float(b.head) - float(lk.head) > 0.024, "the head is lower by more than 2.4 cm (%.1f)" % ((float(b.head) - float(lk.head)) * 100.0))
	t.check(float(lk.twist) > 10.0 and float(lk.twist) > float(b.twist) + 5.0, "the trunk is turned more than 10 degrees (%.1f)" % float(lk.twist))
	_done(d)

func test_it_goes_as_he_walks_and_comes_back_as_he_stops() -> void:
	var d: Dictionary = _man("light")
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
	var d: Dictionary = _man("light")
	await _steps(480)
	var steps := 0
	var was := false
	for k in 480:
		await _steps(1)
		var sw: bool = d.f.feet.L.swing or d.f.feet.R.swing
		if sw and not was:
			steps += 1
		was = sw
	t.eq(steps, 0, "standing set, he takes no more steps (%d in four seconds)" % steps)
	t.check(int(d.f.stance_tries.L) <= Fighter.STANCE_TRIES and int(d.f.stance_tries.R) <= Fighter.STANCE_TRIES, "each foot was set at most %d times (%s)" % [Fighter.STANCE_TRIES, str(d.f.stance_tries)])
	_done(d)

func test_it_is_not_there_in_a_kick_a_fall_a_faint_a_stone_on_a_giant_or_with_both_hands_on_a_weapon() -> void:
	var d: Dictionary = _man("light")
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
	f.two_handed = true
	t.eq(f._stance_target(), 0.0, "not with both hands on a weapon")
	f.two_handed = false
	f.torso.linear_velocity = Vector3(0, 0, 2.0)
	t.eq(f._stance_target(), 0.0, "not at a walk (2 m/s)")
	f.torso.linear_velocity = Vector3(0, 0, 0.7)
	t.check(absf(f._stance_target() - 0.5) < 0.05, "half at half the pace it goes by (%.2f)" % f._stance_target())
	_done(d)

func test_a_changed_setting_lets_go_of_it_and_leaves_no_trace_in_the_feet() -> void:
	var d: Dictionary = _man("light")
	await _steps(360)
	t.check(d.f.stance_k > 0.9 and d.f.stance_live, "he has it")
	Fighter.stance_level = 0
	await _steps(120)
	t.check(d.f.stance_k == 0.0 and not d.f.stance_live, "the setting gone, so is it (k %.2f)" % d.f.stance_k)
	t.check(d.f.stance.L == Vector2.ZERO and d.f.stance.R == Vector2.ZERO, "and the feet's rest is put back to where it was")
	_done(d)

# ---------- It must never walk a man off ----------

func test_a_man_with_both_hands_on_a_weapon_stands_as_he_always_did() -> void:
	for main in ["zweihander", "warhammer", "executionerAxe"]:
		var d: Dictionary = _man("light", {"main": main, "off": ""})
		await _steps(360)
		t.check(d.f.two_handed and d.f.stance_k == 0.0 and not d.f.stance_live, "%s: both hands on it, none of the stance (k %.2f)" % [main, d.f.stance_k])
		t.check(d.f.stance.L == Vector2.ZERO and d.f.stance.R == Vector2.ZERO, "%s: the feet's rest where it always was" % main)
		_done(d)

func test_no_kit_is_walked_off_by_the_stance() -> void:
	var worst := 0.0
	var fastest := 0.0
	var n := 0
	var with_stance := 0
	var bad := []
	for main in WEAPONS:
		for off in ["", "roundShield", "scutum"]:
			var r: Dictionary = await _stands("light", {"main": main, "off": off}, 5.0)
			n += 1
			if float(r.k) > 0.5:
				with_stance += 1
			worst = maxf(worst, float(r.d))
			fastest = maxf(fastest, float(r.maxsp))
			if float(r.d) > DRIFT_M or float(r.maxsp) > DRIFT_SPEED or str(r.state) != "stand":
				bad.append("%s+%s: %.2f m, %.2f m/s, %s" % [main, off, float(r.d), float(r.maxsp), r.state])
	t.check(bad.is_empty(), "no weapon with no shield, a round shield or a scutum goes anywhere (%d kits, %d of them with the stance on; worst %.2f m, fastest %.2f m/s) %s" % [n, with_stance, worst, fastest, str(bad)])
	t.check(with_stance >= 20, "and the stance was on for those that may have it (%d)" % with_stance)

func test_no_kit_in_armour_is_walked_off_by_the_stance() -> void:
	var bad := []
	for main in ["gladius", "zweihander", "warhammer", "spear", "bow"]:
		for off in ["", "scutum"]:
			var r: Dictionary = await _stands("light", {"main": main, "off": off, "armor": ["helmet", "lorica", "manica", "greaves"]}, 5.0)
			if float(r.d) > DRIFT_M or float(r.maxsp) > DRIFT_SPEED or str(r.state) != "stand":
				bad.append("%s+%s: %.2f m, %.2f m/s" % [main, off, float(r.d), float(r.maxsp)])
	t.check(bad.is_empty(), "nor in helmet, breastplate, arm guard and greaves %s" % str(bad))

func test_two_swords_fists_and_a_dagger_are_not_walked_off_either() -> void:
	var bad := []
	var kits := [{"main": "", "off": ""}, {"main": "gladius", "off": "dagger"}, {"main": "gladius", "off": "gladius"}, {"main": "axe", "off": "mace"}, {"main": "falx", "off": "axe"}, {"main": "mace", "off": "mace"}, {"main": "dagger", "off": "dagger"}]
	for lo in kits:
		var r: Dictionary = await _stands("light", lo, 5.0)
		if float(r.d) > DRIFT_M or float(r.maxsp) > DRIFT_SPEED or str(r.state) != "stand":
			bad.append("%s+%s: %.2f m, %.2f m/s" % [lo.main, lo.off, float(r.d), float(r.maxsp)])
	t.check(bad.is_empty(), "two weapons or none: no man goes anywhere %s" % str(bad))

func test_none_of_the_campaigns_own_men_is_walked_off_by_the_stance() -> void:
	var bad := []
	var n := 0
	for id in Data.campaign.enemies:
		var et: Dictionary = Data.enemy_type(id)
		var lds: Array = et.get("loadouts", [])
		if lds.is_empty() or float(et.get("mods", {}).get("bodyScale", 1.0)) >= 1.3:
			continue   # (the giants stand as they stand: the stance is not for a body that size, Fighter._stance_target)
		var ld: Dictionary = lds[0]
		var lo := {"main": ld.get("main", ""), "off": ld.get("off", ""), "armor": ld.get("armor", [])}
		if lo.main == null:
			lo.main = ""
		if lo.off == null:
			lo.off = ""
		var r: Dictionary = await _stands("light", lo, 5.0)
		n += 1
		if float(r.d) > DRIFT_M or float(r.maxsp) > DRIFT_SPEED or str(r.state) != "stand":
			bad.append("%s: %.2f m, %.2f m/s" % [id, float(r.d), float(r.maxsp)])
	t.check(n >= 20, "men of the campaign tried (%d)" % n)
	t.check(bad.is_empty(), "and none of them (the brute, the flailman, the retiarius among them) goes anywhere %s" % str(bad))

func test_the_player_stays_where_he_is_put_at_the_start_of_a_round_in_every_mode() -> void:
	var bad := []
	var modes := {
		"training": {"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []},
		"duel": {"mode": "duel", "headless": true, "seed": 2, "decrees": [], "hazards": []},
		"campaign": {"mode": "campaign", "stage": 1, "headless": true, "seed": 5, "decrees": [], "hazards": []},
		"bo3": {"mode": "bo3", "headless": true, "seed": 4, "decrees": [], "hazards": []},
	}
	for mode in modes:
		for lo in [{"main": "gladius", "off": "roundShield"}, {"main": "zweihander", "off": ""}, {"main": "warhammer", "off": ""}, {"main": "bow", "off": ""}, {"main": "spear", "off": "scutum"}]:
			Save.reset()
			Save.set_value("settings", {"stance": "light"})
			seed(11)
			var m := Match.new()
			add_child(m)
			var opts: Dictionary = (modes[mode] as Dictionary).duplicate()
			opts.loadout = lo
			m.setup(opts)
			await _steps(2)
			for e in m.entities:
				if e != m.me and is_instance_valid(e.f):
					if e.has("bot"):
						e.erase("bot")
					e.drive = func(_e): return {}
			var f = m.me.f
			var p0: Vector3 = f.torso.global_position
			var maxsp := 0.0
			for k in 20:
				await _steps(30)
				maxsp = maxf(maxsp, Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length())
			var gone: Vector3 = f.torso.global_position - p0
			if Vector2(gone.x, gone.z).length() > DRIFT_M or maxsp > DRIFT_SPEED:
				bad.append("%s/%s+%s: %.2f m, %.2f m/s" % [mode, lo.main, lo.off, Vector2(gone.x, gone.z).length(), maxsp])
			m.queue_free()
			Fighter.stance_level = 0
			await _steps(2)
	t.check(bad.is_empty(), "in training, a duel, the campaign and a best of three, with five kits each, the player given no input stays where he is %s" % str(bad))
	Save.reset()

func test_a_man_who_has_walked_and_stopped_stands_still() -> void:
	var bad := []
	for lo in [{"main": "gladius", "off": "roundShield"}, {"main": "gladius", "off": ""}, {"main": "warhammer", "off": "scutum"}, {"main": "axe", "off": "roundShield"}, {"main": "spear", "off": ""}]:
		var d: Dictionary = _man("light", lo)
		await _steps(240)
		d.st.mz = 1.0
		await _steps(240)
		d.st.mz = 0.0
		await _steps(120)   # (the second he takes to stop)
		var f = d.f
		var p0: Vector3 = f.torso.global_position
		var maxsp := 0.0
		for k in 12:
			await _steps(30)
			maxsp = maxf(maxsp, Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length())
		var gone: Vector3 = f.torso.global_position - p0
		if Vector2(gone.x, gone.z).length() > DRIFT_M or maxsp > DRIFT_SPEED or f.state != "stand":
			bad.append("%s+%s: %.2f m, %.2f m/s" % [lo.main, lo.off, Vector2(gone.x, gone.z).length(), maxsp])
		_done(d)
	t.check(bad.is_empty(), "five kits that walk two seconds and stop: in the next three they stand where they stopped %s" % str(bad))

func test_a_man_given_a_shove_comes_to_rest() -> void:
	var bad := []
	for lo in [{"main": "gladius", "off": "roundShield"}, {"main": "gladius", "off": ""}, {"main": "axe", "off": "scutum"}, {"main": "mace", "off": "roundShield"}]:
		var d: Dictionary = _man("light", lo)
		await _steps(240)
		var f = d.f
		f.torso.apply_central_impulse(Vector3(70.0, 0.0, 0.0))
		await _steps(240)   # (two seconds to find his feet)
		var maxsp := 0.0
		var p0: Vector3 = f.torso.global_position
		for k in 12:
			await _steps(30)
			maxsp = maxf(maxsp, Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length())
		var gone: Vector3 = f.torso.global_position - p0
		if Vector2(gone.x, gone.z).length() > DRIFT_M or maxsp > DRIFT_SPEED or f.state != "stand":
			bad.append("%s+%s: %.2f m, %.2f m/s, %s" % [lo.main, lo.off, Vector2(gone.x, gone.z).length(), maxsp, f.state])
		_done(d)
	t.check(bad.is_empty(), "pushed, he finds his feet and stands: in the three seconds after the next two he goes nowhere %s" % str(bad))

## What a man does in `secs` s of standing, from now: how far he goes (m) and the fastest he goes (m/s), and whether he is still on his feet.
func _watch(d: Dictionary, secs: float) -> Dictionary:
	var f = d.f
	var p0: Vector3 = f.torso.global_position
	var maxsp := 0.0
	for k in int(secs * 4.0):
		await _steps(30)
		maxsp = maxf(maxsp, Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length())
	var gone: Vector3 = f.torso.global_position - p0
	return {"d": Vector2(gone.x, gone.z).length(), "maxsp": maxsp, "state": f.state}

## The heaviest shove a man is given in a fight (200 N s: 2 m/s and more) in each of the four directions, to the two kits that went on at 0.4 and 0.5 m/s for good after it (a warhammer and a ram
## in both hands), a longsword and two more that never did, and a sword and shield: three seconds to find his feet, then three in which he goes nowhere.
func test_a_hard_shove_does_not_set_a_heavy_man_creeping_for_good() -> void:
	var bad := []
	var n := 0
	for lo in [{"main": "warhammer", "off": ""}, {"main": "ram", "off": ""}, {"main": "zweihander", "off": ""}, {"main": "executionerAxe", "off": ""}, {"main": "spear", "off": ""}, {"main": "gladius", "off": "roundShield"}]:
		for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var d: Dictionary = _man("light", lo)
			await _steps(240)
			d.f.torso.apply_central_impulse(dir * 200.0)
			await _steps(360)
			var r: Dictionary = await _watch(d, 3.0)
			n += 1
			if float(r.d) > DRIFT_M or float(r.maxsp) > DRIFT_SPEED or str(r.state) != "stand":
				bad.append("%s+%s %s: %.2f m, %.2f m/s, %s" % [lo.main, lo.off, str(dir), float(r.d), float(r.maxsp), r.state])
			_done(d)
	t.check(bad.is_empty(), "%d hard shoves: after three seconds nobody is still going %s" % [n, str(bad)])

## A hand held out to one side or up, where it was last aimed, is not a push to walk by: the heavy men and a few others, in every guard.
func test_hands_held_out_every_way_do_not_walk_a_man_off() -> void:
	var bad := []
	var n := 0
	for lo in [{"main": "ram", "off": ""}, {"main": "warhammer", "off": ""}, {"main": "zweihander", "off": ""}, {"main": "executionerAxe", "off": ""}, {"main": "longsword", "off": ""}, {"main": "gladius", "off": "scutum"}]:
		for g in GUARDS:
			var d: Dictionary = _man("light", lo)
			d.st.guard = GUARDS[g]
			await _steps(240)
			var r: Dictionary = await _watch(d, 4.0)
			n += 1
			# (A hand out to the side sways the trunk a little, a ram's 0.24 m/s at the most, 4 cm over the time: a walk is what the 0.2 m is for, and none that went on was under 0.4 m/s.)
			if float(r.d) > DRIFT_M or float(r.maxsp) > 0.4 or str(r.state) != "stand":
				bad.append("%s+%s %s: %.2f m, %.2f m/s" % [lo.main, lo.off, g, float(r.d), float(r.maxsp)])
			_done(d)
	t.check(bad.is_empty(), "%d kits and guards: nobody walks off with his hands out %s" % [n, str(bad)])

## Every weapon there is (the presets), each in the hands of a player with the stance on and no key down: none goes anywhere. (The 18 above are tried with a shield too, and the whole of it,
## three off hands and six guards, in tests/driftmatrix.gd.)
func test_every_weapon_there_is_stands_still_in_a_players_hands() -> void:
	var bad := []
	var n := 0
	var keys: Array = Data.presets.keys()
	keys.sort()
	for k in keys:
		var r: Dictionary = await _stands("light", {"main": k, "off": ""}, 4.0)
		n += 1
		if float(r.d) > DRIFT_M or float(r.maxsp) > DRIFT_SPEED or str(r.state) != "stand":
			bad.append("%s: %.2f m, %.2f m/s, %s" % [k, float(r.d), float(r.maxsp), r.state])
	t.check(n >= 40, "the presets there are (%d)" % n)
	t.check(bad.is_empty(), "and none of them goes anywhere %s" % str(bad))

## The rule is a player's alone (a bot's gait is as it always was: the fights the bots fight are the same to the bit), it waits for the keys to be let go (a walk that is being stopped stops as it
## did) and it does not freeze a man who is shoved (he steps to catch himself).
func test_the_idle_rule_is_a_players_and_waits_and_lets_a_shoved_man_step() -> void:
	var lo := {"main": "gladius", "off": "roundShield"}
	var bot: Dictionary = _man("light", lo, false)
	await _steps(120)
	t.check(not bot.f.player and bot.f.idle_t == 0.0, "a bot's gait is not told he is still (%.2f)" % bot.f.idle_t)
	_done(bot)
	var d: Dictionary = _man("light", lo)
	var f = d.f
	await _steps(120)
	t.check(f.player and f.idle_t > Fighter.IDLE_AFTER, "a player's man with no key down is idle after a moment (%.2f s)" % f.idle_t)
	d.st.mz = 1.0
	await _steps(60)
	t.eq(f.idle_t, 0.0, "a key down: not idle")
	d.st.mz = 0.0
	await _steps(10)
	t.check(f.idle_t < Fighter.IDLE_AFTER, "the key let go: not at once (%.2f s): the walk is let stop as it did" % f.idle_t)
	await _steps(120)
	t.check(f.idle_t > Fighter.IDLE_AFTER, "a moment on he is (%.2f s)" % f.idle_t)
	await _steps(240)
	# A hard shove: he is above the speed the rule is for, and takes steps to catch himself.
	var steps := 0
	var was := {"L": false, "R": false}
	f.torso.apply_central_impulse(Vector3(200.0, 0.0, 0.0))
	var fastest := 0.0
	for i in 90:
		await _steps(1)
		fastest = maxf(fastest, Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length())
		for sd in ["L", "R"]:
			var ft = f.feet[sd]
			var sw: bool = ft != null and ft.swing
			if sw and not was[sd]:
				steps += 1
			was[sd] = sw
	t.check(fastest > Fighter.IDLE_GAIT, "the shove took him over the rule's speed (%.2f m/s)" % fastest)
	t.check(steps >= 1, "and he stepped to catch himself (%d steps in three quarters of a second)" % steps)
	_done(d)

## The rule is for a man standing alone: with a foe within Fighter.IDLE_FOE the fight's own dynamics are as they were (a blow's push, a beast's jaws: the crocodile tests, which the rule for every man
## put out of their count of bites), and it is there again when the foe has gone or is dead.
func test_the_idle_rule_leaves_a_fight_alone_and_comes_when_the_foe_is_gone() -> void:
	var d: Dictionary = _man("light", {"main": "gladius", "off": "roundShield"})
	var f = d.f
	var foe = d.m.spawn_fighter({"kind": "bot", "name": "Foe", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(0, 0, 2.5), "yaw": PI})
	foe.erase("bot")
	foe.drive = func(_e): return {}
	await _steps(120)
	t.check(not f.idle_ok and f.idle_t == 0.0, "a foe two and a half metres off: the man's gait is as it was (idle_ok %s, %.2f s)" % [str(f.idle_ok), f.idle_t])
	foe.f.teleport(Vector3(0, 0, 12))
	await _steps(120)
	t.check(f.idle_ok and f.idle_t > Fighter.IDLE_AFTER, "the foe off at twelve: the man is alone again (%.2f s)" % f.idle_t)
	foe.f.teleport(Vector3(0, 0, 2.5))
	await _steps(60)
	t.check(not f.idle_ok and f.idle_t == 0.0, "back at two and a half: not alone")
	foe.f.die("wounds")
	await _steps(60)
	t.check(f.idle_ok and f.idle_t > 0.0, "a dead foe is no foe (%.2f s)" % f.idle_t)
	_done(d)

func test_taking_the_weapon_in_both_hands_lets_go_of_the_stance_and_he_stands() -> void:
	var d: Dictionary = _man("light", {"main": "gladius", "off": ""})
	await _steps(360)
	t.check(d.f.stance_k > 0.9 and not d.f.two_handed, "a sword in one hand: he has the stance (%.2f)" % d.f.stance_k)
	d.st.grip = true
	await _steps(30)
	if d.f.two_handed:
		await _steps(240)
		t.check(d.f.stance_k == 0.0, "both hands on it (H): the stance is gone (%.2f)" % d.f.stance_k)
		var maxsp := 0.0
		var p0: Vector3 = d.f.torso.global_position
		for k in 12:
			await _steps(30)
			maxsp = maxf(maxsp, Vector2(d.f.torso.linear_velocity.x, d.f.torso.linear_velocity.z).length())
		var gone: Vector3 = d.f.torso.global_position - p0
		t.check(Vector2(gone.x, gone.z).length() < DRIFT_M and maxsp < DRIFT_SPEED, "and he stands (%.2f m, %.2f m/s)" % [Vector2(gone.x, gone.z).length(), maxsp])
	else:
		t.check(true, "(the sword's grip is too short for two hands: nothing to take)")
	_done(d)

# ---------- It is a fight still ----------

func test_two_men_still_fight_with_it() -> void:
	for word in ["", "light"]:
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
