extends Node
## The end of a run can contain a full career and all eight names that
## appeared during a party's run. The only way out must stay on screen.
const Menu := preload("res://scripts/ui/menu.gd")
var t

func _check_page(m: Menu, route: String, actions: Array) -> void:
	m.show_screen(route)
	for i in 8:
		await get_tree().process_frame
	var canvas := m.panel.get_viewport_rect()
	var reason := "%s %s %s" % [route, Loc.code(), canvas.size]
	t.check(canvas.grow_individual(1, 1 - Menu.PANEL_MARGIN_Y, 1, 1 - Menu.PANEL_MARGIN_Y).encloses(m.panel.get_global_rect()), "%s fits panel %s" % [reason, m.panel.get_global_rect()])
	var buttons := m.panel.find_children("*", "Button", true, false)
	for text in actions:
		var matching := buttons.filter(func(b): return b.text == text and b.is_visible_in_tree())
		if t.eq(matching.size(), 1, "%s has %s" % [reason, text]):
			var action: Button = matching[0]
			t.check(canvas.grow(1).encloses(action.get_global_rect()), "%s shows %s at %s" % [reason, text, action.get_global_rect()])
			t.check(not action.disabled and not action.pressed.get_connections().is_empty(), "%s can use %s" % [reason, text])
	var body: ScrollContainer = m.panel.find_child("RunDetails", true, false)
	if t.check(body != null, "%s has a scrollable record" % reason):
		t.check(body.size.y >= 70 and body.follow_focus, "%s has room to read the record" % reason)
		var content: Control = body.get_child(0)
		t.check(content.size.x <= body.size.x + 1, "%s fits every column" % reason)
		if route == "rudis" and m.rudis_mine.is_empty() and canvas.size.y <= 600:
			var last_action: Button = buttons.back()
			var before := last_action.get_global_rect()
			body.scroll_vertical = ceili(content.size.y)
			await get_tree().process_frame
			await get_tree().process_frame
			t.check(body.scroll_vertical > 0, "%s scrolls a full party record" % reason)
			t.check(content.get_global_rect().end.y <= body.get_global_rect().end.y + 1, "%s can read the last row" % reason)
			t.eq(last_action.get_global_rect(), before, "%s keeps the host control in place" % reason)
		for button in buttons:
			t.check(not body.is_ancestor_of(button), "%s keeps actions fixed" % reason)

func test_campaign_scroll_and_rudis_actions_fit_at_largest_ui_scale() -> void:
	var language := Loc.code()
	var old_transport := Net.transport
	var old_peers := Net.peers.duplicate(true)
	for dimensions in [Vector2i(1067, 600), Vector2i(1000, 562), Vector2i(1600, 900)]:
		Loc.apply("de" if dimensions.x == 1000 else "en")
		var vp := SubViewport.new()
		vp.size = dimensions
		vp.disable_3d = true
		add_child(vp)
		var m := Menu.new()
		m.backdrop_off = true
		vp.add_child(m)
		m.run_shown = {"bouts": 64, "kills": 103, "cut": 67, "limbs": 6, "falls": 0, "weapons": {"Gladius": 56}}
		Save.set_value("unbroken_news", true)
		await _check_page(m, "campaign_end", ["Back to the ludus"])
		await _check_page(m, "scroll", ["Back to the yard"])
		for i in PartyGlory.MOST:
			m.scroll_shown["Maximilianus Augustus %d" % i] = {"bouts": 64, "kills": i + 1, "lifts": 6, "limbs": 8, "fav": 29}
		await _check_page(m, "scroll", ["Back to the yard"])
		Net.transport = "test"
		Net.peers[9] = {"name": "Albus"}
		Net.peers[10] = {"name": "Crispus"}
		m.rudis_votes = {9: "fight"}
		await _check_page(m, "rudis", ["Share the glory", "Fight for it", "Settle it with those who have spoken"])
		m.rudis_mine = "share"
		m.rudis_count = [2, 3]
		await _check_page(m, "rudis", ["Settle it with those who have spoken"])
		Net.peers.clear()
		Net.peers.merge(old_peers, true)
		Net.transport = old_transport
		vp.queue_free()
	Loc.apply(language)

func test_open_pages_follow_viewport_changes_without_losing_choices() -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = Vector2i(1600, 900)
	add_child(vp)
	var m := Menu.new()
	m.backdrop_off = true
	vp.add_child(m)
	Save.set_value("circus_run", Circus.new_run(m.ludus()))
	for i in PartyGlory.MOST:
		m.scroll_shown["Maximilianus Augustus %d" % i] = {"bouts": 64, "kills": i + 1, "lifts": 6, "limbs": 8, "fav": 29}
	for route in ["campaign_mode", "missions", "scroll", "campaign_end", "rudis", "circus", "circus_market"]:
		m.show_screen(route)
		var rules := m.panel.find_child("CampaignRules", true, false) as OptionButton
		if rules:
			rules.select(1)
		for size in [Vector2i(1600, 900), Vector2i(1066, 600), Vector2i(1600, 900)]:
			vp.size = size
			for i in 8:
				await get_tree().process_frame
			var canvas := m.panel.get_viewport_rect().grow(1)
			t.check(canvas.encloses(m.panel.get_global_rect()), "%s at %s fits %s" % [route, size, m.panel.get_global_rect()])
			if rules:
				t.check(rules.is_inside_tree() and rules.selected == 1, "resizing keeps the chosen rules")
			for b: Button in m.panel.find_children("*", "Button", true, false):
				if not b.is_visible_in_tree():
					continue
				var parent := b.get_parent()
				while parent != m.panel and not parent is ScrollContainer:
					parent = parent.get_parent()
				if parent is ScrollContainer:
					parent.ensure_control_visible(b)
					await get_tree().process_frame
					t.check(parent.get_global_rect().grow(1).encloses(b.get_global_rect()), "%s scroll reaches %s" % [route, b.text])
				else:
					t.check(canvas.encloses(b.get_global_rect()), "%s keeps %s on screen" % [route, b.text])
