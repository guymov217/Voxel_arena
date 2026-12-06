extends Node
## Leaving the forge after a trial in the arena (the owner: "when I left the forge back to the main menu the main menu was invisible; it happened, if I remember right, from the forge in Training").
## The trial puts the menu's panel away while the forge is shown again (Menu.back_to_forge), and the forges of Training and of the Arena's kit never brought it back when they went; the smith's and
## the workshop's did (their `tree_exited`).

var t

func _forge_of(menu) -> Node:
	for c in menu.get_children():
		if c.has_method("show_try_result"):
			return c
	return null

func _steps(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _leave_after_a_trial(which: String) -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await _steps(2)
	match which:
		"training":
			menu.show_screen("training")
			menu._training_forge()
		"endless":
			menu.show_screen("endless")
			menu._endless_forge("R")
		_:
			menu._workshop_forge()
	await _steps(2)
	var f = _forge_of(menu)
	t.check(f != null, "%s: the forge is open" % which)
	if f == null:
		menu.queue_free()
		return
	menu.try_from_forge(f, Data.preset("gladius").duplicate(true), "gladiator", false, "A gladiator")
	for i in 10:
		await get_tree().physics_frame
	t.check(menu.match_ != null and not f.visible, "%s: tried in the arena, the forge put by" % which)
	menu.back_to_forge()
	await _steps(2)
	t.check(f.visible and not menu.panel.visible, "%s: back at the forge, the menu's panel is under it" % which)
	# the forge's own way out (what its Back does): the screen it was opened from comes back, and with it the panel
	f.done.call(null, 0)
	await _steps(3)
	t.check(not is_instance_valid(f) or f.is_queued_for_deletion() or not f.is_inside_tree(), "%s: the forge is gone" % which)
	t.check(menu.panel.visible, "%s: and the menu is to be seen" % which)
	t.check(menu.panel.get_child_count() > 0 and menu.visible, "%s: with its buttons in it (%s)" % [which, menu.screen])
	menu.queue_free()
	await _steps(2)
	get_tree().paused = false

func test_the_menu_is_seen_after_the_forge_of_training_is_left() -> void:
	await _leave_after_a_trial("training")

func test_the_menu_is_seen_after_the_forge_of_the_arenas_kit_is_left() -> void:
	await _leave_after_a_trial("endless")

func test_the_menu_is_seen_after_the_workshop_forge_is_left() -> void:
	await _leave_after_a_trial("workshop")
