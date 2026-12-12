extends Node
## Confirm the trainer's preview and purchase use the same saved rules.
var t
var menu
var yard: Match

func _open() -> void:
	Save.data.coins = 250
	Save.data.stage = 13
	Save.data.trainer = {"vis": 12, "ictus": 9, "spiritus": 6, "corium": 12, "sanguis": 6, "firmitas": 9}
	menu = preload("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	yard = Match.new()
	yard.mode = "yard"
	menu.match_ = yard
	menu.show_screen("trainer")

func _screen() -> TrainerScreen:
	for control in menu.panel.find_children("*", "VBoxContainer", true, false):
		if control is TrainerScreen:
			return control
	return null

func _close() -> void:
	for i in 3:
		await get_tree().process_frame
	menu.match_ = null
	yard.free()
	menu.queue_free()

func _tab(id: String) -> Button:
	for b in _screen().tabs.get_children():
		if b.get_meta("key") == "tab:" + id:
			return b
	return null

func test_choose_first_pay_once_and_restore_selection() -> void:
	var previous := StationKit.keys_on
	StationKit.keys_on = false
	_open()
	var s := _screen()
	t.eq(s.selected, "vis", "strength is initially selected")
	t.eq(s.entries.size(), 6, "all normal abilities")
	var first_action := s.cta
	for id in Training.ORDER:
		s.entries[id].button.pressed.emit()
		t.eq(s.selected, id, "row selects " + id)
		t.eq(s.cta.get_meta("key"), "train:" + id, "the single action applies to that row")
		t.eq(s.radar.ghost[Training.ORDER.find(id)], Training.level(s.st, id) + Training.step(id), "radar projects the next level")
		t.eq(s.entries[id].bar.cap, float(Training.cap(id, 13)) / Training.ABILITIES[id].max, "bar shows the actual limit")
	s.entries.spiritus.button.pressed.emit()
	first_action.pressed.emit()
	t.check(s.effect.text.contains("+11%") and s.projected.text.contains("+15%"), "preview shows the effect rather than raw level")
	s.entries.ictus.button.mouse_entered.emit()
	t.eq(s.radar.selected, 1, "hover can inspect a second axis")
	t.eq(s.selected, "spiritus", "moving the mouse cannot redirect payment")
	s.entries.ictus.button.mouse_exited.emit()
	t.eq(s.radar.selected, 2, "the selected session returns")
	t.eq(menu.coins(), 250, "browsing never charges")
	t.eq(s.cta.text, Loc.t("Train · %d denarii") % 110, "Wind session cost")
	t.check(s.foot.find_child("ProjectedBalance", true, false).text.contains("140"), "post-payment purse")
	t.eq(menu.training_stats().spiritus, 6, "preview preserves saved stats")
	var pay := s.cta
	pay.pressed.emit()
	pay.pressed.emit()
	t.eq(menu.coins(), 140, "a duplicate signal never charges twice")
	t.eq(menu.training_stats().spiritus, 9, "one session")
	t.eq(_screen().selected, "spiritus", "the row remains selected")
	t.check(_screen().cta.disabled, "next session now costs more than the remaining balance")
	await _close()
	StationKit.keys_on = previous

func test_pad_focus_follows_the_selected_session_through_payment() -> void:
	var previous := StationKit.keys_on
	StationKit.keys_on = true
	_open()
	Save.data.coins = 900
	menu.show_screen("trainer")
	for frame in 8:
		await get_tree().process_frame
	var s := _screen()
	t.check(s.entries.vis.button.has_focus(), "the initial focus is the first ability")
	s.entries.ictus.button.grab_focus()
	t.eq(s.selected, "ictus", "the pad can preview another session")
	s.cta.grab_focus()
	s.cta.pressed.emit()
	for frame in 8:
		await get_tree().process_frame
	t.eq(menu.training_stats().ictus, 12, "the selected session is taught")
	t.check(_screen().cta.has_focus(), "focus returns to the same affordable action")
	await _close()
	StationKit.keys_on = previous

func test_limits_stale_balance_and_mastered_state() -> void:
	_open()
	var s := _screen()
	Save.data.coins = 5
	s.cta.pressed.emit()
	t.eq(menu.coins(), 5, "check the balance again at confirmation")
	t.eq(menu.training_stats().vis, 12, "insufficient funds")
	Save.data.coins = 1000
	Save.data.stage = 7
	menu.show_screen("trainer")
	s = _screen()
	t.check(s.cta.disabled and s.radar.ghost.is_empty(), "at the bout cap the trainer stops")
	t.eq(s.cta.text, Loc.t("Wait for bout %d") % Training.bout_for(15), "name the actual unlock bout")
	Save.data.stage = 28
	Save.data.trainer = {"vis": 30}
	menu.show_screen("trainer")
	s = _screen()
	t.check(s.cta.disabled and s.cta.text == Loc.t("Mastered"), "no purchase over the ability limit")
	await _close()

func test_unbroken_virtus_and_personal_skills_membership() -> void:
	_open()
	t.check(_tab("virtus") == null and _tab("skills") == null, "no inaccessible tabs in a fresh classic campaign")
	Save.data.ironman_won = true
	Save.data.evolution = true
	Save.data.evolution_run = 17
	menu.show_screen("trainer")
	_tab("virtus").pressed.emit()
	t.eq(_screen().selected, "virtus", "permanent training is separate")
	t.eq(_screen().entries.size(), 1, "virtus has its own action")
	_screen().cta.pressed.emit()
	t.eq(Save.data.virtus, 2, "permanent value saved separately")
	t.check(not Save.data.trainer.has("virtus"), "outside the mortal training table")
	t.eq(menu.coins(), 100, "one Virtus payment")
	_tab("sessions").pressed.emit()
	t.eq(_screen().entries.size(), 6, "return to sessions")
	_tab("skills").pressed.emit()
	t.eq(menu.screen, "evo_skills", "open the actual coach")
	await _close()

func test_compact_and_localized_trainer_actions_stay_visible() -> void:
	_open()
	Save.data.ironman_won = true
	Save.data.evolution = true
	Save.data.evolution_run = 17
	var window := get_tree().root
	var original := window.content_scale_size
	var aspect := window.content_scale_aspect
	var language := Loc.code()
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var sizes := {"en": Vector2i(1600, 900), "de": Vector2i(1067, 600), "ru": Vector2i(960, 540)}
	for locale in sizes:
		Loc.apply(locale)
		window.content_scale_size = sizes[locale]
		await get_tree().process_frame
		menu.show_screen("trainer")
		var s := _screen()
		s.entries.spiritus.button.pressed.emit()
		for i in 24:
			await get_tree().process_frame
		var view := s.get_viewport_rect().grow(1)
		t.check(view.encloses(menu.panel.get_global_rect()), "%s trainer fits %s inside %s" % [locale, menu.panel.get_global_rect(), view])
		t.check(view.encloses(s.cta.get_global_rect()), "%s payment visible" % locale)
		t.check(s.body.size.y >= 120, "%s sessions and radar scroll independently" % locale)
		for row in s.entries.values():
			t.check(row.button.focus_mode == Control.FOCUS_ALL, "keyboard can select every row")
			t.eq(row.button.get_node(row.button.focus_neighbor_right), s.cta, "right reaches the action")
		t.check(s.limit.text.contains("31%"), "%s displayed cap uses Training.shown" % locale)
	window.content_scale_size = original
	window.content_scale_aspect = aspect
	Loc.apply(language)
	await _close()
