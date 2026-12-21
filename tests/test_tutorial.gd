extends Node
## The tutorial: every key of the fight a step of its own, each done the moment the player has
## done it (the longsword, the pot and the recruit arrive on their steps), the texts with the
## player's own keys; beating the recruit ends it. Then the forge's own lesson, step by step.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _next(tu, title: String, why: String) -> void:
	await _steps(130)
	t.eq(String(tu.view().title), title, why)

func _lesson(id := "move") -> Match:
	var opts := Tutorial.options(id)
	opts.merge({"headless": true, "loadout": opts.loadout_override, "seed": 2, "decrees": [], "hazards": [], "inventory": opts.inventory_override})
	var m := Match.new()
	add_child(m)
	m.setup(opts)
	m.input = PlayerInput.new()
	m.add_child(m.input)
	return m

func _advance(tu: Tutorial, id: String) -> void:
	tu.update(0.01, {})
	t.check(tu.ok_t > 0.0, "%s succeeded" % tu.step().id)
	tu.update(0.91, {})
	t.eq(tu.step().id, id, "advanced once to " + id)

func _press(key: Key, ticks := 5) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await _steps(ticks if down else 5)

func _collect(m: Match, w: Weapon) -> void:
	var p := w.grip_world()
	m.me.f.teleport(Vector3(p.x + 0.15, 0.0, p.z - 0.45))
	m.me.f.yaw = 0.0
	await _steps(40)
	t.check(m.me.f.takeable(m.combat.loose_weapons, "R") == w, "the hand can reach the dropped weapon")
	await _press(KEY_G)
	for tick in 460:
		if m.me.f.weapons.R == w:
			break
		await _steps(1)
	t.check(m.me.f.weapons.R == w, "G retrieves the actual weapon")

func test_early_throw_pick_up_swap_with_real_keys() -> void:
	var m := _lesson("kick")
	var tu := m.tut
	var f: Fighter = m.me.f
	var sword: Weapon = f.weapons.R
	var shield: Weapon = f.weapons.L
	await _steps(40)
	await _press(KEY_F, 9)
	await _steps(225)
	var at := tu.dummy.torso.global_position
	f.teleport(Vector3(at.x, 0.0, at.z - 1.6))
	await _steps(30)
	await _press(KEY_E)
	await _steps(129)
	t.eq(tu.step().id, "swap", "an early throw does not block the kick")
	t.check(f.weapons.R == null and f.weapons.L == shield, "only the shield is held on entry")
	await _collect(m, sword)
	await _steps(40)
	await _press(KEY_J)
	await _steps(45)
	t.check(f.weapons.L == sword and f.weapons.R == shield and tu.s.swaps == 1 and tu.step().id == "swap", "first J reverses the new pair")
	await _press(KEY_J)
	await _steps(180)
	t.check(f.weapons.R == sword and f.weapons.L == shield and tu.s.swaps == 2 and tu.step().id == "throw", "second J restores it and advances")
	var hud := Hud.new(m)
	hud.hands_t = Time.get_ticks_msec() / 1000.0
	var prompt := hud._prompt_for(f)
	t.check(prompt.is_empty() or not prompt[0].has("grip"), "the throw lesson does not also suggest changing grip")
	m.tut = null
	var normal := hud._prompt_for(f)
	t.check(not normal.is_empty() and normal[0].has("grip"), "the normal training hint is still available")
	m.tut = tu
	hud.free()
	m.queue_free()
	await _steps(2)

func test_only_actual_swaps_and_throws_count() -> void:
	var m := _lesson("swap")
	var tu := m.tut
	var f: Fighter = m.me.f
	var sword := f.release("R")
	f.release("L")
	for j in 3:
		t.check(not f.swap_hands(), "empty swap denied")
		tu.update(0.05, {"swap": true})
	t.check(tu.s.swaps == 0 and tu.view().text.contains("G"), "empty hands need an item")
	f.pick_up("R", sword)
	tu.update(0.01, {})
	for j in 2:
		t.check(f.swap_hands(), "one weapon can cross to the empty hand")
		tu.update(0.01, {"swap": true})
	_advance(tu, "throw")
	f.release("R")
	tu.update(0.01, {})
	t.check(tu.ok_t == 0.0 and tu.view().text.contains("G"), "dropping is not throwing")
	f.pick_up("R", sword)
	tu.update(0.01, {})
	f.throw_weapon("R")
	_advance(tu, "fists")
	m.queue_free()
	await _steps(1)

func test_swaps_require_a_free_second_hand() -> void:
	var m := _lesson("swap")
	var tu := m.tut
	var f: Fighter = m.me.f
	f.release("R")
	f.release("L")
	var longsword := m.spawn_loose_weapon(Data.preset("longsword"), Vector3(0, 1, 0))
	f.pick_up("R", longsword)
	tu.update(0.01, {})
	t.check(f.two_handed and tu.view().text.contains("H"), "the second hand must let go before a swap")
	for j in 2:
		f.swap_hands()
		tu.update(0.01, {"swap": true})
	t.eq(tu.s.swaps, 0, "changing sides on one haft is not swapping hands")
	f.toggle_grip()
	tu.update(0.01, {})
	for j in 2:
		t.check(f.swap_hands(), "a hand-off can now take place")
		tu.update(0.01, {"swap": true})
	_advance(tu, "throw")
	m.queue_free()
	await _steps(1)

func test_the_tutorial_walks_through_every_key() -> void:
	var m := _lesson()
	var tu := m.tut
	var f: Fighter = m.me.f
	t.eq(tu.view().title, "Walk", "first, walking")
	t.check(tu.view().text.begins_with("W A S D"), "uses the player's keys")
	await _steps(5)
	f.teleport(f.torso.global_position + Vector3(3, 0, 0))
	tu.update(0.1, {"jump": true, "crouch": true, "look": {"yaw": 3.0}})
	_advance(tu, "look")
	tu.update(0.1, {"look": {"yaw": 0.0}})
	tu.update(0.1, {"look": {"yaw": 2.5}})
	_advance(tu, "jump")
	tu.update(0.4, {"crouch": true})
	t.eq(tu.ok_t, 0.0, "an earlier jump did not count")
	tu.update(0.1, {"jump": true})
	_advance(tu, "freelook")
	m.input.free_look = Vector2.RIGHT
	tu.update(0.6, {})
	_advance(tu, "swing")
	t.check(tu.view().text.contains(Loc.t("LEFT")), "the sword's button named")
	m.input.left_handed = true
	t.check(tu.view().text.contains(Loc.t("RIGHT")), "left-handed layout reverses the mouse hint")
	m.input.left_handed = false
	var h := {"attacker": f, "char": tu.dummy, "J": 9.0, "weapon": f.weapons.R}
	tu.on_hit(h)
	tu.on_hit(h)
	t.eq(tu.s.hits, 0, "walking into the dummy does not count")
	tu.update(0.01, {"main": {"x": 0.0, "y": 0.0}})
	tu.update(0.01, {"main": {"x": 0.0, "y": 0.0}, "jabR": true, "power": true, "grabHands": "R"})
	tu.on_hit(h)
	t.eq(tu.s.hits, 0, "a click without moving the sword is not a swing")
	tu.update(0.01, {"main": {"x": 0.9, "y": 0.0}, "power": true, "grabHands": "R"})
	tu.on_hit(h.merged({"weapon": f.weapons.L}, true))
	tu.on_hit(h.merged({"kick": true}))
	tu.on_hit(h.merged({"thrown": true}))
	t.eq(tu.s.hits, 0, "no shield, kick or projectile credit")
	tu.on_hit(h)
	tu.on_hit(h)
	t.eq(tu.s.hits, 1, "two contacts during one sweep count once")
	tu.update(0.01, {"main": {"x": -0.9, "y": 0.0}, "power": true, "grabHands": "R"})
	tu.on_hit(h)
	_advance(tu, "twist")
	tu.update(0.01, {"twist": 0.0})
	tu.update(0.01, {"twist": 1.0})
	_advance(tu, "thrust")
	t.check(tu.view().text.contains("Hold C"), "the thrust key")
	tu.update(0.4, {"thrust": 1.0})
	_advance(tu, "guard")
	tu.update(0.85, {"power": true, "grabHands": "L", "off": {"y": 0.8}})
	_advance(tu, "kick")
	var at := tu.dummy.torso.global_position
	f.teleport(Vector3(at.x, 0.0, at.z - 1.6))
	tu.update(0.01, {"kick": true})
	_advance(tu, "swap")
	for j in 2:
		t.check(f.swap_hands(), "the fighter really swapped")
		tu.update(0.01, {"swap": true})
	_advance(tu, "throw")
	f.throw_weapon("R")
	tu.update(0.01, {})
	t.eq(tu.ok_t, 0.0, "one throw leaves the shield")
	f.throw_weapon("L")
	_advance(tu, "fists")
	var punch := {"attacker": f, "char": tu.dummy, "J": 9.0, "punch": true, "att_part": f.arm.R.fore}
	tu.on_hit(punch)
	t.eq(tu.s.punches, 0, "a brush is not a punch")
	for j in 2:
		tu.update(0.01, {"jabR": true})
		tu.on_hit(punch)
		tu.update(0.01, {})
	_advance(tu, "grab")
	f.teleport(Vector3(at.x, 0.0, at.z - 0.75))
	f.yaw = 0.0
	await _steps(20)
	if m.social.grab_person(m.me, {"grabHands": "R"}) == null:
		m.social.grab_person(m.me, {"grabHands": "L"})
	t.check(f.holding != null, "a hand took hold of the dummy")
	await _next(tu, "Pick up", "he held him")
	t.check(f.holding == null, "the lesson released the dummy")
	t.eq(m.combat.loose_weapons.size(), 1, "a single longsword on clear sand")
	var w: Weapon = m.combat.loose_weapons.front()
	t.eq(w.get_instance_id(), tu.longsword_id, "the exercise's own blade")
	await _steps(60)
	await _collect(m, w)
	for tick in 560:
		if tu.step().id == "items":
			break
		await _steps(1)
	t.check(f.two_handed and tu.step().id == "items", "both hands took the hilt automatically without H")
	t.eq(int(m.me.inventory.get(Tutorial.POT, 0)), 1, "a smoke pot in the kit")
	m.throwables.use_item(m.me, 0)
	t.check(f.held_item != null, "1 takes the pot in hand")
	m.throwables.throw_held(m.me, {"look": {"yaw": f.yaw, "pitch": 0.0}})
	_advance(tu, "crowd")
	tu.update(0.1, {"taunt": true})
	_advance(tu, "keys")
	get_tree().paused = true
	tu.update(40.0, {})
	get_tree().paused = false
	t.eq(tu.ok_t, 0.0, "pausing did not read a page")
	for id in ["body", "yard", "fight"]:
		tu.update(tu.step().read, {})
		_advance(tu, id)
	t.check(tu.recruit != null and tu.recruit.alive, "a recruit steps in")
	var res := []
	m.finished.connect(func(r): res.append(r))
	tu.recruit.die("wounds")
	await _steps(140)
	t.check(tu.finished and res.size() == 1 and res[0].won, "the real victory ends it once")
	t.check(tu.view().text.contains("forge"), "the forge comes next")
	m.queue_free()
	await _steps(1)

func test_only_lesson_blade_and_manual_grip() -> void:
	var m := _lesson("pickup")
	var tu := m.tut
	var f: Fighter = m.me.f
	var sword: Weapon = m.combat.loose_weapons.front()
	var shield := m.spawn_loose_weapon(Data.preset("roundShield"), Vector3(3, 1, 0))
	f.pick_up("L", shield)
	tu.update(0.01, {})
	t.eq(tu.ok_t, 0.0, "a shield does not count")
	f.release("L")
	f.pick_up("R", sword, true)
	_advance(tu, "both")
	t.check(f.grip_want and not tu.view().text.contains("H puts"), "do not cancel pending automatic grip")
	f.toggle_grip()
	t.check(tu.view().text.contains("H puts"), "show the actual key if the grip was cancelled")
	m.input.setup_actions({"grip": "KeyU"})
	t.check(tu.view().text.contains("U puts"), "manual recovery respects a rebound grip key")
	m.input.setup_actions()
	f.release("R")
	tu.update(0.01, {})
	t.check(tu.view().text.contains("G") and tu.ok_t == 0.0, "dropping the blade during grip allows recovery")
	f.pick_up("R", sword, true)
	f.toggle_grip()
	f.toggle_grip()
	for tick in 460:
		if tu.step().id == "items":
			break
		await _steps(1)
	t.eq(tu.step().id, "items", "manual grip also advances")
	m.queue_free()
	await _steps(1)

func test_all_lesson_retries_are_clean_and_surrender_is_final() -> void:
	var save := Save.data.duplicate(true)
	t.eq(Tutorial.options("unknown").training.lesson_step, "move", "reject unknown steps")
	t.eq(Tutorial.STEPS.size(), 21, "whole lesson")
	for st in Tutorial.STEPS:
		for attempt in 2:
			var m := _lesson(st.id)
			var tu := m.tut
			var f: Fighter = m.me.f
			t.eq(tu.step().id, st.id, "retry %s #%d" % [st.id, attempt])
			t.eq(m.entities.size(), 2, "only player and one partner")
			t.eq(tu.ok_t, 0.0, "no lingering timer")
			t.eq(int(m.me.inventory.get(Tutorial.POT, 0)), int(st.id == "items"), "pot only in kit step")
			t.eq(m.combat.loose_weapons.size(), int(st.id == "pickup"), "loose blade only for pickup")
			t.eq(tu.recruit != null, st.id == "fight", "one recruit at the end")
			if st.id in ["fists", "grab", "pickup"]:
				t.check(not f.weapons.R and not f.weapons.L, "empty hands")
			elif tu.i < 11:
				t.check(f.weapons.R and f.weapons.L and f.weapons.L.is_shield, "sword and shield")
			else:
				t.check(f.weapons.R and not f.weapons.L and f.weapons.R.design.get("twoHanded", false), "longsword")
			if st.id == "grab":
				var old := tu.dummy
				old.die("wounds")
				tu.update(0.01, {})
				t.check(tu.dummy != old and tu.dummy.alive and m.entities.size() == 2, "replace the lost dummy once")
			if st.id == "fight":
				var foe = m.entity_of(tu.recruit)
				foe.yielded = true
				foe.yield_at = m.time
				tu.update(0.01, {})
				t.eq(tu.ok_t, 0.0, "wait through the surrender")
				foe.yield_at -= Social.YIELD_OUT + 0.01
				tu.update(0.01, {})
				t.check(tu.ok_t > 0.0, "confirmed surrender counts")
			m.queue_free()
			await _steps(1)
	t.eq(Save.data, save, "lesson retries change no campaign data")

## The forge's lesson: a card with one thing to do at a time, each done the moment it is done,
## a page to read turned with Next, to the end.
func test_the_forge_lesson_goes_step_by_step() -> void:
	var f = load("res://scripts/ui/forge.gd").new()
	add_child(f)
	f.free_build = true
	f.workshop = true
	f.open(Data.preset("gladius"), 0, func(_d, _c): pass)
	f.start_lesson()
	var ls: ForgeLesson = f.lesson
	t.check(ls != null and f.lesson_card != null, "a lesson, its card over the view")
	t.eq(String(ls.view().title), "Quick start", "first, the cards")
	f._pick_base("silly")
	await _next(ls, "Twists", "a base picked")
	f._toggle_pick(String(f.dealt[0]))
	await _next(ls, "Shape by hand", "a twist taken")
	f._show_mode("voxels")
	await _next(ls, "Turn it round", "block by block")
	f.dragging = true
	for i in 10:
		f.orbit.x += 0.15
		await get_tree().process_frame
	f.dragging = false
	await _next(ls, "Closer", "the view turned round it")
	f.dist *= 0.5
	await _next(ls, "Fly", "drawn in")
	t.check(String(ls.view().text).begins_with("W A S D"), "flown on his own keys: %s" % ls.view().text)
	f.flown += 1.0
	await _next(ls, "Build", "flown")
	for k in 3:
		f.cells[Vector3i(9, 40 + k, 0)] = ["steel", "edge", -1]
	await _next(ls, "Take a block off", "three blocks laid")
	f.cells.erase(Vector3i(9, 42, 0))
	await _next(ls, "What a block does", "one taken off")
	f.cells[Vector3i(9, 42, 0)] = ["steel", "point", -1]
	await _next(ls, "Material", "a point built")
	f.cells[Vector3i(9, 43, 0)] = ["wood" if f.mat != "wood" else "iron", "blunt", -1]
	await _next(ls, "Mirror", "another stuff")
	f.mirror = not f.mirror
	await _next(ls, "Where it is held", "the mirror turned")
	f.design.grips = {"main": [0, 3, 0], "off": [0, 1, 0]}
	await _next(ls, "Undo", "the hand moved")
	f.redo_stack.append([f.cells.duplicate(true), f.design.duplicate(true)])
	await _next(ls, "The bars", "a change taken back")
	t.check(bool(ls.view().read) and f.lesson_bits.next.visible, "a page to read, with Next")
	ls.next()
	await _next(ls, "Gems", "Next turned it")
	ls.next()
	await _next(ls, "Swing it", "and the next")
	f.swing_t = 0.0
	await _next(ls, "Keep the design", "swung")
	f.saves += 1
	await _steps(130)
	t.check(ls.finished and bool(ls.view().done), "saved: the lesson is over")
	t.check(f.lesson_bits.next.visible and not f.lesson_bits.skip.visible, "a Close and nothing to skip")
	f._end_lesson()
	t.check(f.lesson == null, "and the card closes")
	f.queue_free()
	await get_tree().process_frame

## The menu's forge with the lesson (where the tutorial leads): on a plain gladius, the card up.
func test_the_menu_opens_the_forge_with_its_lesson() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	add_child(menu)
	await get_tree().process_frame
	menu._workshop_forge(true)
	await get_tree().process_frame
	var forge = null
	for c in menu.get_children():
		if c.get("lesson") != null:
			forge = c
	t.check(forge != null, "the forge is open, with its lesson")
	if forge:
		t.eq(str(forge.design.get("name", "")), str(Data.preset("gladius").get("name", "")), "on a plain gladius")
		forge.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func _pause_action(menu, caption: String) -> Button:
	for button in menu.pause_layer.find_children("*", "Button", true, false):
		if button.text == caption:
			return button
	return null

func test_pause_retries_only_this_lesson_and_leaving_never_finishes() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu._tutorial()
	await _steps(5)
	var old: Match = menu.match_
	old.me.f.teleport(old.me.f.torso.global_position + Vector3(3, 0, 0))
	await _next(old.tut, "Look", "the tutorial starts through the actual menu")
	old.me.f.release("R")
	menu._toggle_pause()
	var retry := _pause_action(menu, "Retry step")
	t.check(retry != null, "tutorial offers retry in Pause")
	if retry:
		retry.pressed.emit()
	else:
		menu._toggle_pause()
	t.check(not get_tree().paused and menu.match_ != old and menu.match_.tut.step().id == "look", "the menu rebuilt only this exercise")
	t.check(menu.match_.me.f.weapons.R and menu.match_.me.f.weapons.L, "restored the two original weapons")
	await _steps(3)
	menu._toggle_pause()
	var leave := _pause_action(menu, "Leave the fight")
	if leave:
		leave.pressed.emit()
	else:
		menu._toggle_pause()
	t.check(menu.match_ == null and not Save.get_value("tutorial_done", false), "exit before victory is never completion")
	menu.start({"mode": "training", "training": {"enemy": "none"}, "props": false})
	menu._toggle_pause()
	t.check(_pause_action(menu, "Retry step") == null, "ordinary Training has no lesson action")
	menu._toggle_pause()
	menu._end_match()
	menu.world_root.queue_free()
	menu.queue_free()
	await get_tree().process_frame
