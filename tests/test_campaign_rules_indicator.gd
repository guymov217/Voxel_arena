extends Node

var t

func test_continue_shows_active_rules_within_the_menu_width() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	Save.data.stage = 64
	Save.data.campaign_mode = "legionary"
	var previous := Loc.code()
	for language in Loc.LANGS:
		Loc.apply(language[0])
		for evolution in [false, true]:
			Save.data.evolution = evolution
			menu.show_screen("main")
			var expected := Loc.t("Evolution" if evolution else "Original rules")
			var hero: Button
			for button in menu.panel.find_children("*", "Button", true, false):
				if button.text == Loc.t("Continue the campaign").to_upper():
					hero = button
					break
			if not t.check(hero != null, "Continue still appears in " + language[0]):
				continue
			var status_row := hero.get_parent().get_child(hero.get_index() + 1) as MarginContainer
			var caption := status_row.get_child(0) as Label
			t.eq(caption.text, expected, "campaign rules shown in %s" % language[0])
			var font := caption.get_theme_font("font")
			var width := font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x
			t.check(width + status_row.get_theme_constant("margin_left") <= hero.custom_minimum_size.x, "caption fits in %s (%0.1f px)" % [language[0], width])
			if language[0] == "en" and not evolution:
				await get_tree().process_frame
				await get_tree().process_frame
				var next_action := hero.get_parent().get_child(status_row.get_index() + 1) as Control
				var status_rect := caption.get_global_rect()
				t.check(not status_rect.intersects(hero.get_global_rect()), "status clears the Continue button")
				t.check(not status_rect.intersects(next_action.get_global_rect()), "status clears the next action")
				t.check(get_viewport().get_visible_rect().encloses(status_rect), "status stays inside the viewport")
		await get_tree().process_frame
	Loc.apply(previous)

func test_yard_uses_host_rules_and_leaves_training_and_friends_yard_alone() -> void:
	var match_ := Match.new()
	add_child(match_)
	var hud := Hud.new(match_)
	add_child(hud)
	hud.set_process(false)
	match_.mode = "yard"
	match_.role = "guest"
	Save.data.evolution = false
	match_.party_rules = true
	hud._place()
	t.check(hud.campaign_rules_label.visible, "campaign yard always shows the active rules")
	t.eq(hud.campaign_rules_label.text, Loc.t("Evolution"), "guest yard uses the rules sent from the host")
	await get_tree().process_frame
	await get_tree().process_frame
	var rules_rect := hud.campaign_rules_label.get_global_rect()
	t.check(not rules_rect.intersects(hud.place_label.get_global_rect()), "rules line clears the yard title")
	t.check(not rules_rect.intersects(hud.place_sub.get_global_rect()), "rules line clears the yard prompt")
	t.check(get_viewport().get_visible_rect().encloses(rules_rect), "rules line stays inside the viewport")
	match_.party_rules = false
	Save.data.evolution = true
	hud._place()
	t.eq(hud.campaign_rules_label.text, Loc.t("Original rules"), "an Evolution solo save cannot relabel the party")
	Save.box_begin({}, "arena")
	hud._place()
	t.check(not hud.campaign_rules_label.visible, "friends' Arena yard hides the campaign rules")
	Save.box_end()
	match_.mode = "training"
	hud._place()
	t.check(not hud.campaign_rules_label.visible, "training HUD stays unchanged")

func test_a_fresh_solo_evolution_visit_names_the_first_destination() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame   # Menu attaches its 3D world on the next frame.
	menu.show_screen("campaign_mode")
	for button in menu.panel.find_children("*", "Button", true, false):
		if button.text == "Begin as a legionary":
			button.pressed.emit()
			break
	if not t.check(menu.in_yard(), "a fresh solo campaign starts in the yard"):
		return
	await get_tree().process_frame
	t.eq(menu.hud.banner_label.text, Loc.t("Go to the gate"), "the player has a destination even during the boss preview")
	t.check(menu.hud.banner_sub.text.contains(Loc.t("Legionary")), "the selected death rules are still visible")
	menu._end_match()
