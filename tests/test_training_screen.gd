extends Node
## Training's screen (Menu._training): the bag of things to try in the arena is changed in place, so a + or a − does not build the screen again and the list stays where the player had
## scrolled it to (user: every pick put it back at the top).

var t

func _all(n: Node, pred: Callable, out: Array) -> void:
	if pred.call(n):
		out.append(n)
	for c in n.get_children():
		_all(c, pred, out)

func test_picking_for_the_bag_leaves_the_list_where_it_was() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.show_screen("training")
	var equipment: Button = menu.panel.find_child("TrainingEquipment", true, false)
	equipment.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var pluses := []
	_all(menu, func(n): return n is Button and (n as Button).text == "+", pluses)
	var minuses := []
	_all(menu, func(n): return n is Button and (n as Button).text == "−", minuses)
	t.check(pluses.size() == (Data.shop.throwables as Dictionary).size() and minuses.size() == pluses.size(), "a tile for every kind of thing on sale (%d)" % pluses.size())
	var plus: Button = pluses.back()
	var minus: Button = minuses.back()
	var scroll: ScrollContainer = null
	var up: Node = plus
	while up != null and scroll == null:
		up = up.get_parent()
		if up is ScrollContainer:
			scroll = up
	t.check(scroll != null, "the bag's list scrolls")
	if scroll == null:
		menu.queue_free()
		return
	scroll.scroll_vertical = 100000
	await get_tree().process_frame
	var at := scroll.scroll_vertical
	t.check(at > 0, "the list is scrolled down to the last tile (%d)" % at)
	var row: Node = plus.get_parent()
	var count: Label = row.find_child("BagCount", true, false)
	t.eq(count.text, "0", "none of it in the bag")
	plus.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(is_instance_valid(scroll) and scroll.is_inside_tree(), "the list is the very one: the screen was not built again")
	t.eq(scroll.scroll_vertical, at, "and it stands where it stood")
	t.eq(count.text, "1", "the tile counts one")
	t.eq((menu.training.bag as Dictionary).size(), 1, "and the bag has one kind in it")
	t.check(not minus.disabled, "it can be taken out again")
	minus.pressed.emit()
	await get_tree().process_frame
	t.eq(count.text, "0", "taken out: none")
	t.check(minus.disabled and (menu.training.bag as Dictionary).is_empty(), "and the bag is empty")
	t.eq(scroll.scroll_vertical, at, "the list has not moved")
	menu.queue_free()
	await get_tree().process_frame

## The bag takes nine kinds at the most: once it has them every + but those of the kinds in it is off, and a − makes room again.
func test_a_full_bag_closes_the_other_pluses_in_place() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.show_screen("training")
	var equipment: Button = menu.panel.find_child("TrainingEquipment", true, false)
	equipment.pressed.emit()
	await get_tree().process_frame
	var pluses := []
	_all(menu, func(n): return n is Button and (n as Button).text == "+", pluses)
	var minuses := []
	_all(menu, func(n): return n is Button and (n as Button).text == "−", minuses)
	for i in Throwables.BAG_KINDS:
		(pluses[i] as Button).pressed.emit()
	await get_tree().process_frame
	t.eq((menu.training.bag as Dictionary).size(), Throwables.BAG_KINDS, "the bag is full of kinds")
	t.check((pluses[Throwables.BAG_KINDS] as Button).disabled, "a tenth kind cannot be added")
	t.check(not (pluses[0] as Button).disabled, "one of the kinds in it can have more")
	(minuses[0] as Button).pressed.emit()
	await get_tree().process_frame
	t.check(not (pluses[Throwables.BAG_KINDS] as Button).disabled, "one kind out, and the tenth can come in")
	menu.queue_free()
	await get_tree().process_frame

func test_equipment_previews_and_hotkeys_follow_the_actual_loadout() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.show_screen("training")
	var panel: Control = menu.panel
	t.check(panel.find_child("Preview_main", true, false) == null, "equipment pictures are lazy")
	panel.find_child("TrainingEquipment", true, false).pressed.emit()
	var page := panel.find_child("Panel_equipment", true, false)
	var primary := page.find_child("Pick_my_main", true, false) as OptionButton
	var secondary := page.find_child("Pick_my_off", true, false) as OptionButton
	primary.select(3)
	primary.item_selected.emit(3)
	var hand := page.find_child("Preview_main", true, false)
	# Queue multiple changes in one frame, before a thumbnail can be rendered.
	primary.select(2)
	primary.item_selected.emit(2)
	t.check(page.find_child("Preview_main", true, false) == null, "bare hands have no decorative placeholder")
	for index in [3, 4]:
		primary.select(index)
		primary.item_selected.emit(index)
	t.check(not hand.is_inside_tree(), "a stale thumbnail cannot override the latest selection")
	secondary.select(1)
	secondary.item_selected.emit(1)
	var gear: Dictionary = menu.training_opts().loadout_override
	for key in ["main", "off"]:
		var pic := page.find_child("Preview_" + key, true, false)
		t.eq(pic.get_parent().get_meta("stamp"), Data.preset(gear[key]).hash(), "preview matches the arena loadout for " + key)
	var belt := page.find_child("TrainingBelt", true, false)
	var plus := []
	_all(page, func(n): return n is Button and n.text == "+", plus)
	for i in [3, 1, 2, 3]:
		plus[i].pressed.emit()
		t.eq(belt.get_child_count(), 1, "quantity changes keep a single hotbar")
		t.eq(belt.get_child(0).get_meta("order"), Throwables.hotbar_of(menu.training_opts().inventory_override), "preview order matches the fight")
	page.find_child("Close_equipment", true, false).pressed.emit()
	panel.find_child("TrainingEquipment", true, false).pressed.emit()
	t.eq(menu.training_opts().loadout_override, gear, "reopening equipment preserves both hands")
	menu.queue_free()
	await get_tree().process_frame

func test_standard_arrows_native_lists_and_summaries_stay_in_sync() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	Save.set_value("training", {"arena": ArenaMap.COLOSSEUM, "enemy": "gladiator",
		"difficulty": 0.5, "my_main": "gladius", "my_off": "none", "armor": ["helmet"]})
	menu.show_screen("training")
	await get_tree().process_frame
	var page = menu.panel.find_child("TrainingScreen", true, false)
	t.check(page.duel == null, "no preview physics or render target when backdrops are disabled")
	var foes: OptionButton = page.find_child("Pick_enemy", true, false)
	var difficulty: OptionButton = page.find_child("Pick_difficulty", true, false)
	page.find_child("Previous_enemy", true, false).pressed.emit()
	t.eq(menu.training.enemy, "none", "the previous enemy is nobody")
	t.eq(page.rules.text, Loc.t("Nobody"), "no group shown against nobody")
	page.find_child("Next_enemy", true, false).pressed.emit()
	t.eq(foes.get_item_text(foes.selected), Loc.t("Gladiator"), "native opponent list follows the arrows")
	page.find_child("Next_difficulty", true, false).pressed.emit()
	t.eq(difficulty.selected, 2, "native level list follows the arrows")
	t.eq(menu.training_opts().training.difficulty, 0.75, "level reaches the bout")
	page.find_child("Previous_arena", true, false).pressed.emit()
	t.eq(page.arena_pick.selected, page.cards.size() - 1, "the rail wraps onto the last arena")
	t.check(page.cards.back().button_pressed, "selection ring follows previous arena")
	page.find_child("Next_arena", true, false).pressed.emit()
	t.eq(page.arena_pick.selected, 0, "the next arena wraps onto the first")
	t.eq(menu.training_opts().training.arena, ArenaMap.COLOSSEUM, "rail selection reaches the bout")
	t.check(page.summary.text.contains(Loc.t("1 armour piece")), "the summary includes worn armour")
	page.options.pressed.emit()
	for key in ["count", "behaviour"]:
		var list: OptionButton = page.find_child("Pick_" + key, true, false)
		list.select(1)
		list.item_selected.emit(1)
	page.find_child("Close_options", true, false).pressed.emit()
	t.eq(page.rules.text, Loc.t("Two opponents") + " · " + Loc.t("Defends only"), "count and behaviour stay visible")
	menu.queue_free()
	await get_tree().process_frame

func test_duel_keeps_a_held_weapon_with_its_owner_and_retires_both() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.training.merge({"enemy": "gladiator", "my_main": "gladius", "my_off": "roundShield"}, true)
	# Deliberately exercise the isolated physics stage even without a display.
	var duel := preload("res://scripts/ui/training_duel.gd").new()
	# Exercise the real opponent rig used when baking the menu portraits.
	duel.render_opponents = true
	add_child(duel)
	duel.show_pair(menu)
	for step in 600:
		await get_tree().physics_frame
		if duel.actors.all(func(f): return f and f.is_visible_in_tree()):
			break
	var hero := duel.actors[0]
	var partner := duel.actors[1]
	if t.check(hero and partner and hero.is_visible_in_tree() and partner.is_visible_in_tree(), "both fighters have a finished pose"):
		var axe: Weapon = partner.weapons.R
		t.check(axe and axe.get_parent() == partner.get_parent(), "weapon is held and removed with the fighter")
		t.check(not duel.is_physics_processing(), "the assembly stops simulating after settling")
		t.eq(hero.weapons.R.design.name, Data.preset("gladius").name, "preview uses the selected weapon")
		t.eq(hero.weapons.L.design.name, Data.preset("roundShield").name, "preview carries the selected shield")
		if axe:
			var grip := axe.global_transform * axe.grip_main
			t.check(grip.distance_to(partner.hand_world("R")) < 0.12, "weapon remains at his hand")
		menu.training.enemy = "none"
		duel.show_pair(menu)
		await get_tree().process_frame
		t.check(not is_instance_valid(partner) and not is_instance_valid(axe), "nobody leaves no loose weapons")
		t.eq(duel.actors[0], hero, "removing a partner does not rebuild the player")
		menu.training.my_main = "zweihander"
		menu.training.my_off = "none"
		duel.show_pair(menu)
		for step in 600:
			await get_tree().physics_frame
			if duel.actors[0] and duel.actors[0].is_visible_in_tree():
				break
		hero = duel.actors[0]
		if t.check(hero and hero.is_visible_in_tree() and hero.two_handed, "the preview uses both hands for a greatsword"):
			var blade: Weapon = hero.weapons.R
			var bounds := blade.local_box()
			var frame := Rect2(Vector2.ZERO, Vector2(duel.view.size))
			for i in 8:
				var point := blade.global_transform * bounds.get_endpoint(i)
				t.check(frame.has_point(duel.camera.unproject_position(point)), "the full blade stays in the solo preview")
	duel.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_baked_rig_frames_long_weapons_and_keeps_the_player_still() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.training.merge({"enemy":"foe:medusa", "my_main":"executionerAxe", "my_off":"none", "armor":[]}, true)
	var duel := preload("res://scripts/ui/training_duel.gd").new()
	# Exercise the real opponent rig used when baking the menu portraits.
	duel.render_opponents = true
	add_child(duel)
	var first := Transform3D.IDENTITY
	var zoom := 0.0
	for who in ["foe:medusa", "foe:talos", "foe:titan", "foe:troll", "foe:giant"]:
		menu.training.enemy = who
		duel.show_pair(menu)
		for i in 600:
			await get_tree().physics_frame
			if duel.actors.all(func(f): return f and f.is_visible_in_tree()):
				break
		if not t.check(duel.actors.all(func(f): return f and f.is_visible_in_tree()), who + " settled"):
			break
		if zoom == 0:
			first = duel.camera.transform
			zoom = duel.camera.size
		t.check(duel.camera.transform == first and duel.camera.size == zoom, "no player jump for " + who)
		t.check(duel.panels[1].modulate == Color.WHITE, "new opponent fully visible")
		if who in ["foe:titan", "foe:troll", "foe:giant"]:
			# Look through the actual arena lens used by the opening clip.
			# The near hand and shield must leave the centre of the face visible.
			var foe: Fighter = duel.actors[1]
			var shot := preload("res://scripts/ui/training_stage.gd").shot_for(foe)
			var eye: Vector3 = shot.view.origin
			for piece in [foe.arm.L.fore, foe.weapons.L]:
				if not is_instance_valid(piece):
					continue
				var local: Transform3D = piece.global_transform.affine_inverse()
				var box: AABB = piece.local_box() if piece is Weapon else AABB(-piece.half_ext, 2 * piece.half_ext)
				t.check(box.intersects_segment(local * eye, local * foe.head.global_position) == null, who + " face clear of " + piece.name)
		for slot in 2:
			var actor := duel.actors[slot]
			var rect := Rect2()
			var solids: Array = actor.parts.duplicate()
			solids.append_array(actor.weapons.values())
			for solid in solids:
				if not is_instance_valid(solid):
					continue
				var box: AABB = solid.local_box() if solid is Weapon else AABB(-solid.half_ext, solid.half_ext * 2)
				for corner in 8:
					var p: Vector2 = duel.cameras[slot].unproject_position(solid.global_transform * box.get_endpoint(corner))
					p += duel.panels[slot].position
					rect = Rect2(p, Vector2.ZERO) if rect == Rect2() else rect.expand(p)
			t.check(rect.position.y > 45 and rect.end.y < 660, "clear of title and rail " + who)
			t.check(rect.position.x > 12 and rect.end.x < 1068, "silhouette stays on stage " + who)
			t.check(rect.end.x < 530 if slot == 0 else rect.position.x > 550, "clear gap between weapons " + who)
	menu.training.enemy = "foe:medusa"
	duel.show_pair(menu)
	menu.training.enemy = "none"
	duel.show_pair(menu)
	for i in 18:
		await get_tree().physics_frame
	t.check(duel.actors[1] == null and not duel.panels[1].visible and not duel.shadows[1].visible, "no stale opponent after rapid scrolling")
	duel.queue_free()
	menu.queue_free()
	await get_tree().process_frame

func test_every_training_opponent_switches_synchronously() -> void:
	var menu = load("res://scripts/ui/menu.gd").new()
	menu.backdrop_off = true
	add_child(menu)
	await get_tree().process_frame
	menu.training.merge({"enemy":"gladiator", "my_main":"gladius", "my_off":"none", "armor":[]}, true)
	var duel := preload("res://scripts/ui/training_duel.gd").new()
	add_child(duel)
	duel.show_pair(menu)
	for i in 600:
		await get_tree().physics_frame
		if duel.actors[0] and duel.actors[0].is_visible_in_tree():
			break
	var player := duel.actors[0]
	var frame := duel.camera.transform
	var roster := ["gladiator"]
	for key in Data.campaign.enemies:
		roster.append("foe:" + key)
	roster.append_array(Data.beasts.keys())
	var old := Physique.forced
	var panel := duel.panels[1]
	t.eq(duel.views.size(), 1, "only the custom player needs live rendering")
	for style in Physique.OFFERED:
		Physique.forced = style
		var times := PackedInt64Array()
		var previous: Texture2D
		for who in roster:
			menu.training.enemy = who
			var start := Time.get_ticks_usec()
			duel.show_pair(menu)
			times.append(Time.get_ticks_usec() - start)
			var label: String = style + " " + who
			var path := duel.portrait_path(who, style)
			t.check(panel.visible and panel.texture != null and panel.texture != previous, label + " replaced immediately")
			t.check(duel._portraits.get(path) == panel.texture, label + " correct portrait")
			t.check(panel.modulate.a == 1 and panel.self_modulate.a == 1, label + " full opacity")
			t.check(duel.actors[1] == null and not duel.is_physics_processing(), label + " no staging")
			t.check(duel.actors[0] == player and duel.camera.transform == frame, label + " stable player")
			t.check(duel._portraits.size() <= duel.CACHE_SIZE, label + " bounded cache")
			if panel.texture:
				t.eq(panel.texture.get_size(), duel.PANEL, label + " framed")
			previous = panel.texture
		times.sort()
		print("SWITCH ",style," n=",times.size()," median_us=",times[times.size()/2]," max_us=",times[-1])
		duel.light("marsh")
		t.check(panel.texture == previous and panel.self_modulate.a == 1, "arena change keeps current opponent")
	Physique.forced = old
	menu.training.enemy = "none"
	duel.show_pair(menu)
	t.check(not panel.visible and panel.texture == null and not duel.shadows[1].visible, "solo has no stale portrait")
	menu.training.enemy = "foe:talos"
	duel.show_pair(menu)
	t.check(panel.visible and panel.texture != null and duel.actors[0] == player, "back from solo immediately")
	duel.queue_free()
	menu.queue_free()
	await get_tree().process_frame

# Opening textures contain the fighter silhouette only. The arena projects
# the moving cast shadow. An old soft contact patch in the texture itself
# used to appear across a giant's waist or float below an elephant's feet.
func test_opponent_openings_leave_the_floor_to_the_arena() -> void:
	var duel := preload("res://scripts/ui/training_duel.gd")
	var roster := ["gladiator"]
	for key in Data.campaign.enemies:
		roster.append("foe:" + key)
	roster.append_array(Data.beasts.keys())
	for style in Physique.OFFERED:
		for who in roster:
			var path: String = duel.portrait_path(who, style)
			var clip := load(duel.clip_path(path)) as Resource
			var img := Image.new()
			if not t.check(img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, path):
				continue
			t.eq(img.detect_alpha(), Image.ALPHA_BIT, path + " clean cutout")
			t.eq(float(img.get_used_rect().end.y), clip.get_meta("shot").ground, path + " casts from feet")
			var poses: Array = clip.get_meta("frames")
			for frame in [poses.front(), poses.back()]:
				t.check(img.load_webp_from_buffer(frame) == OK and img.detect_alpha() == Image.ALPHA_BIT, path + " clean motion")
