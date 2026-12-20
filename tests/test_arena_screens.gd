extends Node
## The Arena's native pages must keep the selection, room restrictions and
## actual match settings in sync across redraws. Use an isolated viewport.

const Menu := preload("res://scripts/ui/menu.gd")
const Equipment := preload("res://scripts/ui/arena_loadout.gd")
var t

func _menu(dimensions := Vector2i(1600, 900)) -> Menu:
	var vp := SubViewport.new()
	vp.size = dimensions
	vp.disable_3d = true
	add_child(vp)
	var m := Menu.new()
	m.backdrop_off = true
	vp.add_child(m)
	return m

func _find(m: Menu, key: String) -> Button:
	for b: Button in m.panel.find_children("*", "Button", true, false):
		if b.get_meta("key", "") == key or b.text == key:
			return b
	return null

func _steps() -> void:
	for i in 8:
		await get_tree().process_frame

func test_mode_cards_follow_groups_and_actual_rules() -> void:
	var before: Dictionary = Save.get_value("settings", {}).duplicate(true)
	var forced = Edition.forced
	Edition.forced = false
	var m := _menu()
	m.show_screen("fights")
	t.check(_find(m, "mode:bo3").is_visible_in_tree(), "Duel in the first group")
	t.check(_find(m, "mode:forgefight") == null, "Forge and Fight only in rooms")
	_find(m, "group:The melee").pressed.emit()
	t.check(not _find(m, "mode:bo3").is_visible_in_tree(), "tabs switch cards")
	var melee := _find(m, "mode:ffa")
	t.check(melee.is_visible_in_tree(), "the melee tab reaches Free for all")
	m._set_fight_opt("ffa", "time", 0)
	m._set_fight_opt("ffa", "bots", 0)
	melee.pressed.emit()
	t.eq(m.screen, "fight_setup", "opens the actual setup")
	t.check(_find(m, "Begin").disabled, "a single player needs an opponent")
	t.check(_find(m, "rounds:1") != null, "rounds available without a clock")
	_find(m, "time:1").pressed.emit()
	t.eq(int(m._fight_begin_opts("ffa").time_n), 3, "stepping sets game duration")
	t.check(_find(m, "rounds:1") == null, "rounds vanish for timed modes")
	_find(m, "bots:1").pressed.emit()
	t.check(not _find(m, "Begin").disabled, "adding an opponent activates Begin")
	_find(m, "Back").pressed.emit()
	t.check(_find(m, "mode:ffa").is_visible_in_tree(), "retains group on return")
	_find(m, "group:Beasts and waves").pressed.emit()
	_find(m, "mode:hunt").pressed.emit()
	for n in Series.choices("hunt"):
		_find(m, "waves:%d" % n).pressed.emit()
		t.eq(int(m._fight_begin_opts("hunt").rounds), n, "hunt shortcut for %d waves" % n)
	m._fight_press("tourney")
	t.check(m.tourney == null, "preview does not start or save a tournament")
	t.check(m.panel.find_child("ArenaPreview", true, false) != null, "has a preview")
	Edition.forced = true
	m.show_screen("fights")
	for g in Menu.FIGHT_GROUPS:
		for k in g[1]:
			t.eq(_find(m, "mode:" + k) != null, Edition.mode_open(k, false) and k != "forgefight", "edition gate for " + k)
	Edition.forced = forced
	Save.set_value("settings", before)
	m.get_parent().queue_free()

func test_multiplayer_duel_selection_and_forge_limits() -> void:
	var old := Net.transport
	var peers := Net.peers.duplicate(true)
	Net.transport = "test"
	Net.peers[9] = {"name": "Albus"}
	Net.peers[10] = {"name": "Crispus"}
	var m := _menu()
	m._fight_press("bo3")
	t.check(_find(m, "Choose your gear") == null, "room uses yard equipment")
	var selectors := m.panel.find_children("*", "OptionButton", true, false)
	t.eq(selectors.size(), 2, "two duellists can be selected")
	if selectors.size() == 2:
		selectors[1].item_selected.emit(m._room_peers().find(10))
		t.eq(m._duel_peers(), [1, 10], "saved duellists")
		m.panel.find_children("*", "OptionButton", true, false)[0].item_selected.emit(m._room_peers().find(10))
		t.eq(m._duel_peers(), [10, 1], "never the same opponent twice")
	m.ff_setup()
	var go := _find(m, "To the forges!")
	t.check(go and not go.disabled, "host and guests can enter contest")
	_find(m, "ff:weapons:8").pressed.emit()
	t.eq(m.ff_times.weapons, 8, "selected forge time")
	t.eq(_find(m, "ff:armour:1") != null, Armory.plate_bench_open, "bench availability")
	Net.peers.clear()
	m.ff_setup()
	t.check(_find(m, "To the forges!").disabled, "no solo session")
	Net.peers.merge(peers, true)
	Net.transport = old
	m.get_parent().queue_free()

func test_native_pages_fit_large_and_small_viewports() -> void:
	var lang := Loc.code()
	for dim in [Vector2i(1000, 562), Vector2i(1600, 900)]:
		var m := _menu(dim)
		Loc.apply("de" if dim.x == 1000 else "en")
		for k in ["fights", "ffa", "tourney", "endless", "ff_setup"]:
			if k in ["ffa", "tourney"]:
				m._fight_press(k)
			else:
				m.show_screen(k)
			await _steps()
			var bounds := m.panel.get_viewport_rect().grow(1)
			t.check(bounds.encloses(m.panel.get_global_rect()), "%s fits %s at %s" % [k, dim, m.panel.get_global_rect()])
			for sc: ScrollContainer in m.panel.find_children("*", "ScrollContainer", true, false):
				# Ignore OptionButton's closed native popup, whose internal
				# scroller is managed by Godot.
				if sc.get_viewport() != m.get_viewport():
					continue
				t.check(sc.follow_focus, "keyboard scroll in %s: %s" % [k, sc.get_path()])
				if sc.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
					t.check(sc.get_child(0).size.x <= sc.size.x + 1.0, "%s no horizontal truncation in %s at %s" % [k, sc.name, dim])
		m.get_parent().queue_free()
	Loc.apply(lang)

func test_resizing_open_pages_keeps_navigation_and_typed_address() -> void:
	var m := _menu()
	var vp := m.get_parent() as SubViewport
	for page in ["mp", "fights", "fight_setup", "endless", "ff_setup"]:
		m.fight_pick = "bo3"
		m.show_screen(page)
		await _steps()
		var address := m.panel.find_child("RoomNumber", true, false) as LineEdit
		if page == "mp":
			address.text = "127.0.0.1"
		for dim in [Vector2i(1066, 600), Vector2i(1600, 900)]:
			vp.size = dim
			await _steps()
			var bounds := vp.get_visible_rect().grow(1)
			t.check(bounds.encloses(m.panel.get_global_rect()), "%s fits after resize to %s" % [page, dim])
			if page == "mp":
				t.check(is_instance_valid(address) and address.text == "127.0.0.1", "the address is not lost during a resize")
				if not Net.steam_available() and Loc.code() == "en":
					var area := m.panel.find_child("MpScroll", true, false) as ScrollContainer
					for action in ["Host by address", "Join"]:
						var button := _find(m, action)
						t.check(button != null and area.get_global_rect().grow(1).encloses(button.get_global_rect()), "%s fully visible after resize to %s" % [action, dim])
			for button: Button in m.panel.find_children("*", "Button", true, false):
				if button.is_visible_in_tree() and button.text in ["Back", "Begin", "To the forges!"]:
					t.check(bounds.encloses(button.get_global_rect()), "%s: %s on screen at %s" % [page, button.text, dim])
	vp.queue_free()

func test_rewards_and_duel_decision_use_real_controls() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var calls := []
	for i in 3:
		Equipment.reward(row, Endless.card(["bind", "mend", "armour"][i], "helmet"), i, func(): calls.append(i))
		var b: Button = row.get_child(i)
		t.eq(b.shortcut.events[0].physical_keycode, KEY_1 + i, "number key")
		b.pressed.emit()
	t.eq(calls, [0, 1, 2], "each choice has its own callback")
	row.queue_free()
	var bout := Match.new()
	bout.mode = "bo3"
	bout.modes = Modes.new(bout, "bo3")
	bout.modes.bo3 = {"pause": 8.0, "stake": 30, "loser": {"kind": "local"}}
	var hud := Hud.new(bout)
	add_child(hud)
	hud.set_process(false)
	hud.show_banner("Duel", "")
	t.check(hud.duel_choice.visible and hud.duel_choice.cost.text.contains("60"), "local choice shows doubled stake")
	hud.duel_choice.tick(2.2)
	t.check(hud.duel_choice.seconds.text.contains("3"), "whole seconds remaining")
	bout.modes.bo3.loser.kind = "bot"
	hud.show_banner("Duel", "Spectating")
	t.check(not hud.duel_choice.visible, "no local keys for another fighter")
	hud.free()
	bout.free()

func test_mode_names_and_live_rules_need_no_decorative_icons() -> void:
	var forced = Edition.forced
	Edition.forced = false
	var m := _menu()
	m.show_screen("fights")
	await _steps()
	var names := {}
	var preview: Label = m.panel.find_child("ArenaSummary", true, false)
	for group in Menu.FIGHT_GROUPS:
		_find(m, "group:" + group[0]).pressed.emit()
		for k in group[1]:
			if k == "forgefight":
				continue
			var button := _find(m, "mode:" + k)
			t.check(button.is_visible_in_tree() and button.icon == null, "visible type-led choice for " + k)
			t.check(not names.has(button.accessibility_name), "unique name for " + k)
			names[button.accessibility_name] = true
			t.check(button.find_children("*", "TextureRect", true, false).is_empty(), "no badge for " + k)
			button.focus_entered.emit()
			var opts := m._fight_opts_of(k)
			if k == "endless":
				t.eq(preview.text, Loc.t("A boss every fifth wave"), "wave rule")
			else:
				var key := "time" if int(opts.get("time", 0)) > 0 else "rounds"
				t.eq(preview.text, FightOpts.label(k, key, opts[key]), "focus reads the saved rule for " + k)
	Edition.forced = forced
	m.get_parent().queue_free()
