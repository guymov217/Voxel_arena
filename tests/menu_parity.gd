extends Node
## Compare player-facing choices across menu revisions. Run via tools/menu_parity.sh.
## This is a probe, so Save uses its test profile. No network connection or 3D match.
const Menu := preload("res://scripts/ui/menu.gd")
const Skills := preload("res://scripts/game/evolution_skills.gd")
const Lesson := preload("res://scripts/game/story_lesson.gd")
var menu: Menu
var failures: Array[String] = []
var choices := {}
var visits := {}
var checks := 0

func _ready() -> void:
	var out := OS.get_environment("MENU_REPORT")
	if out.is_empty():
		print("Set MENU_REPORT or run tools/menu_parity.sh")
		get_tree().quit(2)
		return
	Save.reset()
	Loc.apply("en")
	var vp := SubViewport.new()
	vp.size = Vector2i(1067, 600) if OS.get_environment("MENU_COMPACT") == "1" else Vector2i(1600, 900)
	vp.disable_3d = true
	add_child(vp)
	menu = Menu.new()
	menu.backdrop_off = true
	vp.add_child(menu)
	await _settle()
	var shops_only := OS.get_environment("MENU_STORES") == "1"
	if not shops_only:
		await _home()
		await _training()
	await _forge()
	if not shops_only:
		await _reports()
		await _coach()
		await _general()
	await _stores()
	var baseline := OS.get_environment("MENU_BASELINE")
	if not baseline.is_empty():
		var reference = JSON.parse_string(FileAccess.get_file_as_string(baseline))
		if _check(reference is Dictionary and reference.get("choices") is Dictionary and reference.get("failures") == [], "valid passing baseline"):
			for key in reference.choices:
				_compare(key, reference.choices[key], choices.get(key))
	var file := FileAccess.open(out, FileAccess.WRITE)
	if file == null:
		print("Could not write ", out)
		get_tree().quit(2)
		return
	file.store_string(JSON.stringify({"choices": choices, "visits": visits, "failures": failures, "checks": checks}, "  "))
	file.close()
	print("MENU PARITY checks=", checks, " visits=", visits.size(), " choice groups=", choices.size(), " failures=", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

# Compare the old directional tooltips to their labels on the same axes.
# Keep each action distinct so a missing direction or menu entry still fails.
const SELECTION_LABELS := {
	"Button move the picked blocks left [←] shift: five blocks at a time": "Button x−",
	"Button move the picked blocks right [→] shift: five blocks at a time": "Button x+",
	"Button move the picked blocks up [↑] shift: five blocks at a time": "Button y+",
	"Button move the picked blocks down [↓] shift: five blocks at a time": "Button y−",
	"Button move the picked blocks to the front [page down] shift: five blocks at a time": "Button z+",
	"Button move the picked blocks to the back [page up] shift: five blocks at a time": "Button z−",
	'MenuButton turn ▾["turn ↻", "roll", "tilt"]': 'MenuButton turn ▾["turn", "roll", "tilt"]',
	'MenuButton flip ▾["flip ⟷", "flip ⇕", "flip ⇅"]': 'MenuButton flip ▾["x flip the picked blocks left for right", "y flip the picked blocks upside down", "z flip the picked blocks front for back"]',
}

static func _signature(key: String, value) -> String:
	var label := str(value).replace("Button ◆ ", "Button ").replace("Button ◀ leave ", "Button leave ")
	return SELECTION_LABELS.get(label, label) if key == "forge/selection" else label

# Count repeated controls (for example two sliders with identical ranges).
# Additions are allowed. The maps from a displayed choice to the selected
# game value must retain every earlier pairing, even after a reorder.
func _compare(key: String, expected, actual) -> void:
	if not _check(typeof(expected) == typeof(actual), "missing group " + key):
		return
	var missing := []
	if expected is Array:
		var signature := func(value): return _signature(key, value)
		var remaining: Array = actual.map(signature)
		for item in expected:
			var token: String = signature.call(item)
			if remaining.has(token):
				remaining.erase(token)
			else:
				missing.append(item)
	else:
		for item in expected:
			var value = expected[item]
			# The old "none yet" placeholder launched fallback gear. Compare
			# its presence; a real saved design is exercised separately.
			if key in ["training/my_main", "training/my_off"] and str(value).ends_with("none yet"):
				if not actual.values().has(value):
					missing.append(value)
			elif actual.get(item) != value:
				missing.append(value)
	_check(missing.is_empty(), "%s missing or remapped %s" % [key, missing])

func _check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		print("MENU FAIL ", what)
		failures.append(what)
	return ok

func _settle() -> void:
	for i in 5:
		await get_tree().process_frame

func _normal(label: String) -> String:
	return " ".join(label.to_lower().replace("\n", " ").split(" ", false))

func _controls(parent: Node, type := "BaseButton") -> Array:
	return parent.find_children("*", type, true, false).filter(func(n): return n.is_visible_in_tree() and not n.is_queued_for_deletion())

func _find(parent: Node, label: String):
	for b in _controls(parent):
		if b.name == label or b.get_meta("key", "") == label or (b is Button and _normal(b.text) == _normal(label)):
			return b
	return null

func _click(parent: Node, label: String) -> bool:
	return await _activate(_find(parent, label), label)

func _activate(b: BaseButton, label: String) -> bool:
	if not _check(b != null and not b.disabled and b.size.x > 0 and b.size.y > 0, "active button %s on %s" % [label, menu.screen]):
		return false
	# Bring offscreen stock or skill cards into view like keyboard focus.
	var clip: Rect2 = b.get_viewport_rect()
	var ancestor: Node = b.get_parent()
	while ancestor is Control:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(b)
			# Scrollbar values change immediately, layout on the next frame.
			await get_tree().process_frame
			await get_tree().process_frame
			clip = clip.intersection(ancestor.get_global_rect())
		ancestor = ancestor.get_parent()
	if not clip.has_point(b.get_global_rect().get_center()):
		await _settle()
	_check(clip.has_point(b.get_global_rect().get_center()), "reachable %s %s inside %s, panel %s" % [label, b.get_global_rect(), clip, menu.panel.get_global_rect()])
	b.pressed.emit()
	await _settle()
	return true

func _items(b) -> Array:
	var items := []
	for i in b.item_count:
		items.append(_normal(b.get_item_text(i)) + (" [disabled]" if b.is_item_disabled(i) else ""))
	return items

# An inventory for every state, separate from the behavioural contracts. Only
# compare stable groups directly. Page boundaries, arrangement and case may change.
func _visit(key: String, parent: Node, compare := false) -> void:
	var controls := []
	for b in _controls(parent):
		var label: String = b.text if b is Button or b is LinkButton else ""
		if key == "mp" and str(b.get_meta("key", "")).begins_with("kind:"):
			# The selected badge moved from the text to the toggle.
			label = ("● " if b.button_pressed else "○ ") + b.accessibility_name
		elif b is OptionButton:
			label = str(_items(b))
		elif b is MenuButton:
			label += str(_items(b.get_popup()))
		elif label.is_empty():
			var labels := _controls(b, "Label")
			label = labels[0].text if labels else b.tooltip_text
		# Keep action identity through the icon-to-caption change. Check the
		# mirror values sent by each option separately in _forge().
		if key.begins_with("forge/"):
			label = {"take back the last change [ctrl+z]":"Undo", "put back what was taken back [ctrl+y]":"Redo"}.get(_normal(label), label)
			if b is OptionButton and _items(b) in [["mirror: off", "mirror ⟷", "mirror ⇅", "mirror ⟷ ⇅"], ["off", "left and right", "front and back", "both directions"]]:
				label = "mirror off / x / z / both"
		controls.append(b.get_class() + " " + _normal(label) + (" [disabled]" if b.disabled else ""))
	for slider in _controls(parent, "Slider"):
		controls.append("Slider %s..%s/%s" % [slider.min_value, slider.max_value, slider.step])
	for entry in _controls(parent, "LineEdit"):
		controls.append("LineEdit " + _normal(entry.placeholder_text))
	controls.sort()
	visits[key] = controls
	print("MENU ", key, " controls=", controls.size())
	if compare:
		choices[key] = controls

func _home() -> void:
	menu.show_screen("main")
	await _settle()
	_visit("main/new", menu.panel, true)
	var links := {"Begin the campaign":"campaign_mode", "Training":"training", "Your gladiator":"gladiator", "Arena":"fights", "Settings":"options", "Credits":"credits", "Multiplayer":"mp"}
	for link in links:
		if await _click(menu.panel, link):
			_check(menu.screen == links[link], "route for " + link)
			_visit(links[link], menu.panel, links[link] != "training")
			if links[link] == "options":
				await _settings_shortcut("options")
			if links[link] == "fights" and _find(menu.panel, "group:Single combat"):
				# Compare all the visible cards by actually opening each section.
				choices.fights = visits.fights.filter(func(b): return b == "Button back")
				for group in Menu.FIGHT_GROUPS:
					var id := "group:" + str(group[0])
					if _find(menu.panel, id) and await _click(menu.panel, id):
						var branch := "fights/" + str(group[0])
						_visit(branch, menu.panel)
						for mode in group[1]:
							if mode == "forgefight" or not Edition.mode_open(mode, false):
								continue
							var card = _find(menu.panel, "mode:" + mode)
							if _check(card != null and not card.disabled, "active " + mode):
								var label: String = _controls(card, "Label")[0].text
								_check(label == Loc.t(Modes.TITLES[mode]).trim_suffix("!"), "title for " + mode)
								choices.fights.append("Button " + _normal(label))
			var portrait := menu.panel.find_child("PortraitEditor", true, false)
			if links[link] == "gladiator" and portrait:
				choices.gladiator = visits.gladiator.duplicate()
				for group in range(1, portrait.groups.size()):
					var tab: Button = portrait.buttons[group]
					if await _click(menu.panel, tab.name):
						var key := "gladiator/" + str(tab.name)
						_check(portrait.groups[group].is_visible_in_tree(), key + " visible")
						_visit(key, portrait.groups[group])
						choices.gladiator.append_array(visits[key])
			if links[link] == "campaign_mode" and _find(menu.panel, "ironman"):
				# The two old start actions now share a confirmation button.
				choices.campaign_mode = visits.campaign_mode.duplicate()
				for mode in ["ironman", "legionary"]:
					var card = _find(menu.panel, mode)
					card.button_pressed = true
					await _click(menu.panel, mode)
					var action := "Begin as an ironman" if mode == "ironman" else "Begin as a legionary"
					var start = _find(menu.panel, action)
					if _check(card.button_pressed and start != null and not start.disabled, "campaign confirms " + mode):
						var entry := "Button " + _normal(start.text)
						if not choices.campaign_mode.has(entry):
							choices.campaign_mode.append(entry)
					_visit("campaign/" + mode, menu.panel)
		menu.show_screen("main")
		await _settle()
	Save.data.stage = 3
	menu.show_screen("main")
	await _settle()
	_visit("main/resume", menu.panel, true)
	Save.data.stage = 1

func _lesson() -> Dictionary:
	return {"version": Lesson.VERSION, "stage": 48, "bout": 48, "lap": 1, "arena": ArenaMap.COLOSSEUM,
		"signature": Lesson.signature(ArenaMap.COLOSSEUM, 48), "actor": Marshalls.variant_to_base64({"loadout": {}}, false), "phase": 3}

func _training() -> void:
	menu.show_screen("training")
	await _settle()
	var split := _find(menu, "TrainingEquipment") != null
	var names := ["arena", "enemy", "count", "behaviour", "difficulty", "my_main", "my_off"]
	var groups := {"": names}
	if split:
		groups = {"": ["enemy", "difficulty"], "options": ["arena", "count", "behaviour"], "equipment": ["my_main", "my_off"]}
		for id in ArenaMap.training_choices():
			if await _click(menu, "Arena_" + id):
				_check(menu.training_opts().training.arena == id, "arena card " + id)
	for group in groups:
		if group != "":
			await _click(menu, "Training" + group.capitalize())
			_visit("training/" + group, menu)
		for field in groups[group]:
			var pick = _find(menu, "Pick_" + field)
			if not split:
				pick = _controls(menu.panel, "OptionButton")[names.find(field)]
			if _check(pick is OptionButton, "picker " + field):
				_training_choices(pick, field)
		if not split or group == "options":
			for field in ["immortal", "respawn"]:
				var box = _find(menu, "Check_" + field if split else ("I cannot die" if field == "immortal" else "The enemy comes back"))
				if _check(box != null, "toggle " + field):
					for state in [false, true]:
						box.button_pressed = state
						_check(menu.training_opts().training[field] == state, field + " reaches the bout")
		if not split or group == "equipment":
			_bag()
			for action in ["Forge main hand", "Forge off hand", "Armour (free in training)", "Weapons from My designs"]:
				_check(_find(menu, action) != null, "gear entry " + action)
		if group != "":
			await _click(menu, "Close_" + group)
	for action in ["Tutorial", "Start training", "Back"]:
		_check(_find(menu, action) != null, "training " + action)
	Save.data[Lesson.KEY] = _lesson()
	menu.show_screen("training")
	await _settle()
	_visit("training/rematch", menu)
	for action in ["Last defeat · bout 48", "Practise where you fell"]:
		_check(_find(menu, action) != null, action)
	Save.data.erase(Lesson.KEY)
	if split:
		await _click(menu, "TrainingEquipment")
	if await _click(menu, "Armour (free in training)"):
		_visit("training/armour", menu.panel, true)
		var worn := []
		for i in Armory.SHOP.size():
			var buttons := _controls(menu.panel, "Button").filter(func(b): return b.text == "Wear" and not b.disabled)
			if not _check(buttons.size() == Armory.SHOP.size(), "all armour pieces available"):
				break
			await _activate(buttons[i], "Wear %d" % i)
			var gear: Array = menu.training_opts().loadout_override.armor
			if _check(gear.size() == 1, "wear a piece"):
				worn.append(gear[0])
			if i == 0:
				_visit("training/worn", menu.panel, true)
			await _click(menu, "Take it all off")
			_check(menu.training_opts().loadout_override.armor.is_empty(), "remove all armour")
		worn.sort()
		choices["training/armour_ids"] = worn
		await _click(menu, "Back")
		_check(menu.screen == "training", "return from armour")
	Save.data.forge_gallery = [Data.preset("gladius").duplicate(true)]
	for hand in ["Main hand", "Off hand"]:
		if split and not _find(menu, "Weapons from My designs"):
			await _click(menu, "TrainingEquipment")
		if await _click(menu, "Weapons from My designs"):
			_visit("training/designs", menu.panel, true)
			await _click(menu, hand)
			var slot := "main" if hand == "Main hand" else "off"
			_check(menu.screen == "training" and menu.training_opts().loadout_override[slot] is Dictionary, hand + " from saved gallery")
	if split and not _find(menu, "Pick_my_main"):
		await _click(menu, "TrainingEquipment")
	_visit("training/custom", menu)
	for slot in ["main", "off"]:
		var pick = _find(menu, "Pick_my_" + slot) if split else _controls(menu.panel, "OptionButton")[names.find("my_" + slot)]
		if _check(pick is OptionButton and not pick.is_item_disabled(pick.selected), slot + " saved design slot enabled"):
			var selected: int = pick.selected
			pick.select(1)
			pick.item_selected.emit(1)
			pick.select(selected)
			pick.item_selected.emit(selected)
			var design = menu.training_opts().loadout_override[slot]
			_check(design is Dictionary and design.get("name") == "Gladius", slot + " reselects the saved design")
	if split:
		await _click(menu, "Close_equipment")

func _training_choices(pick: OptionButton, key: String) -> void:
	var rows := {}
	var start := pick.selected
	for i in pick.item_count:
		var caption := _normal(pick.get_item_text(i))
		if key in ["my_main", "my_off"] and caption.ends_with("none yet"):
			rows["custom placeholder"] = caption
			continue
		pick.select(i)
		pick.item_selected.emit(i)
		var opts := menu.training_opts()
		var actual = opts.training.get(key)
		if key == "arena":
			_check(opts.get("arena", ArenaMap.COLOSSEUM) == actual, "arena launch " + str(actual))
		if key in ["my_main", "my_off"]:
			actual = [actual, opts.loadout_override[key.trim_prefix("my_")]]
		rows[str(actual)] = _normal(pick.get_item_text(i))
		_check(not pick.is_item_disabled(i), "enabled " + key + " " + str(i))
	_check(rows.size() == pick.item_count and not rows.is_empty(), "every choice distinct " + key)
	choices["training/" + key] = rows
	pick.select(start)
	pick.item_selected.emit(start)

func _bag() -> void:
	var plus := _controls(menu, "Button").filter(func(b): return b.text == "+")
	var minus := _controls(menu, "Button").filter(func(b): return b.text == "−")
	if not _check(plus.size() == Data.shop.throwables.size() and minus.size() == plus.size(), "bag adjusts every item"):
		return
	var ids := []
	for i in plus.size():
		plus[i].pressed.emit()
		var bag: Dictionary = menu.training_opts().get("inventory_override", {})
		if _check(bag.size() == 1, "add one bag item"):
			ids.append(bag.keys()[0])
		minus[i].pressed.emit()
		_check(not menu.training_opts().has("inventory_override"), "take it out")
	ids.sort()
	choices["training/bag"] = ids

func _forge() -> void:
	Save.data.forge_gallery = [Data.preset("gladius").duplicate(true)]
	menu.show_screen("main")
	await _settle()
	await _click(menu.panel, "The forge")
	var f = get_tree().get_first_node_in_group("bench")
	if not _check(f != null, "open workshop from home"):
		return
	_visit("forge/base", f)
	var bases := []
	for ware in Arms.bases() + [{"key":"silly", "name":ForgeLib.BASES.silly.label}]:
		var key: String = "silly" if ware.key == "silly" else ForgeLib.WARE_PREFIX + ware.key
		if await _click(f, ware.name):
			_check(f.base_key == key, "base " + key)
			bases.append(key)
	bases.sort()
	choices["forge/bases"] = bases
	f.rng.seed = 713
	f._pick_base("w:gladius")
	await _settle()
	if f.has_method("_toggle_twists"):
		await _click(f, "Choose twists")
	_visit("forge/twists", f)
	for key in f.dealt:
		var label: String = ForgeLib.MODIFIERS[key].label
		var option := _controls(f, "Button").filter(func(b): return _normal(b.text).begins_with(_normal(label)))
		if _check(option.size() == 1, "twist " + key):
			option[0].pressed.emit()
			await _settle()
			_check(f.picks.has(key), "added " + key)
	await _click(f, f.pin_button.text)
	_check(not f.pinned.is_empty(), "pin the selected weapon")
	await _click(f, "Unpin")
	_check(f.pinned.is_empty(), "unpin")
	if f.has_method("_toggle_details"):
		await _click(f, "Details")
		_visit("forge/details", f)
	for opt in _controls(f, "OptionButton"):
		if opt.item_count and opt.get_item_text(0) == "A gladiator":
			var targets := {}
			for i in opt.item_count:
				opt.select(i)
				opt.item_selected.emit(i)
				targets[f.dummy_pick] = opt.get_item_text(i)
			_check(targets.size() == opt.item_count, "each arena trial option selects a different target")
			choices["forge/opponents"] = targets
	var trial = _find(f, "Try it in the arena")
	if not trial:
		trial = _find(f, "Try in the arena")
	_check(choices.has("forge/opponents") and trial != null and not trial.disabled, "forge trial available")
	await _click(f, "Swing it")
	_check(f.swing_t >= 0.0, "swing preview starts")
	if f.has_method("_toggle_details") and _find(f, "Details"):
		await _click(f, "Details")
	for mode in ["gallery", "voxels"]:
		var tabs := _controls(f, "Button").filter(func(b): return b.get_meta("mode", "") == mode)
		if _check(tabs.size() == 1, "forge tab " + mode):
			tabs[0].pressed.emit()
			await _settle()
			_check(f.mode == mode, "opened " + mode)
			_visit("forge/" + mode, f)
			if mode == "gallery":
				for action in ["Load", "Pin", "Delete", "Save design"]:
					var alternate: String = {"Delete":"Delete…", "Save design":"Save current design"}.get(action, action)
					var b = _find(f, action)
					if b == null:
						b = _find(f, alternate)
					_check(b != null and not b.disabled, "gallery action " + action)
				if _find(f, "LibraryRename"):
					for action in ["LibraryRename", "LibraryDuplicate", "LibraryDelete", "LibraryLoad", "LibrarySave", "LibraryFilter"]:
						var b = _find(f, action)
						_check(b != null and not b.disabled, "usable " + action)
					_check(f.library.has_selection() and not f.library.selected_design().is_empty(), "library starts with a real selection")
	var mirrors := _controls(f.tool_bar, "OptionButton")
	if _check(mirrors.size() == 1 and mirrors[0].item_count == 4, "all four mirror options"):
		var pick: OptionButton = mirrors[0]
		var orig := pick.selected
		for i in [0, 1, 2, 3, orig]:
			pick.select(i)
			pick.item_selected.emit(i)
			_check(f.mirror == bool(i & 1) and f.mirror_z == bool(i & 2), "mirror axes " + str(i))
	for tool in f.TOOLS:
		if await _click(f, tool[1]):
			_check(f.tool == tool[0], "activate " + tool[0])
			_visit("forge/tool/" + tool[0], f.tool_bar, true)
	f._sel_all()
	await _settle()
	_visit("forge/selection", f.tool_bar, true)
	f.done.call(null, 0)
	await _settle()
	_check(menu.screen == "main" and menu.panel.visible, "return from workshop")

func _reports() -> void:
	var names := ["Gladiator", "Cassia", "Corvus", "Felix"]
	var id := 0
	for state in ["win", "loss", "stale", "party"]:
		id += 1
		var stats := {"kills":1, "dmg":274, "hurt":107, "big":141, "lifts":1, "cut":1, "limbs":1}
		var result := BoutReport.build(names if state == "party" else [names[0]], {"Gladiator": stats}, {}, {"Gladiator":68}, {}, 20.0, state == "win")
		Save.data[Lesson.KEY] = {"version": -1} if state == "stale" else _lesson()
		menu.report_info = {"title":"Result", "report":result, "practice":state != "win", "fb_id":id, "stage":48}
		menu.report_wait = true
		var old := Net.transport
		if state == "party":
			Net.transport = "test"
		menu.show_screen("report")
		Net.transport = old
		await _settle()
		_visit("report/" + state, menu.panel)
		var detailed := _find(menu, "FullReport") != null
		if detailed:
			await _click(menu, "FullReport")
			_visit("report/details/" + state, menu)
		var reports := _controls(menu, "ScrollContainer").filter(func(c): return c is ReportScreen)
		_check(reports.size() == 1 and reports[0].report.rows == result.rows, "all player statistics " + state)
		if detailed:
			await _click(menu, "CloseReport")
			_check(_find(menu, "FullReport") != null, "summary restored " + state)
		for name_ in ["Practise from the start", "Practise where you fell"]:
			_check((_find(menu, name_) != null) == (state == "loss"), "practice in " + state)
		for i in 3:
			if await _click(menu, "Verdict%d" % i):
				_check(BoutFeedback.verdict_of(Save.get_value("bout_feedback", []), id) == i - 1, "feedback " + state)
		await _click(menu, "Continue (Space)")
		_check(not menu.report_wait, "leave report " + state)
	Save.data.erase(Lesson.KEY)

func _coach() -> void:
	Save.data.evolution = true
	Save.data.evolution_run = 17
	var yard := Match.new()
	yard.mode = "yard"
	menu.match_ = yard
	var pending := Skills.award({}, 17, 1, 4, "cyclops", "a".repeat(32))
	var id: String = pending.pending[0].offer[0]
	Save.data.evo_skills = pending
	menu.show_screen("evo_skills")
	await _settle()
	_visit("skills/reward", menu)
	var split := _find(menu, "Reward_" + id) != null
	_check(_find(menu, "Try the yard lesson") != null, "first-bout lesson")
	_check(_controls(menu, "Button").any(func(b): return b.has_meta("leave") and not b.disabled), "can postpone the choice")
	for offer in pending.pending[0].offer:
		_check(_find(menu, ("Reward_" + offer) if split else "skill:" + offer + ":Choose") != null, "offered " + offer)
	if split:
		await _click(menu, "Reward_" + id)
		_check(menu.evo_skill_session.profile().pending.size() == 1, "preview keeps reward pending")
		await _click(menu, "RewardConfirm")
	else:
		await _click(menu, "skill:" + id + ":Choose")
	_check(menu.evo_skill_session.profile().equipped.has(id), "first reward auto-equipped")
	if _find(menu, "CoachCollection"):
		await _click(menu, "CoachCollection")
	_visit("skills/collection", menu)
	for action in ["Unequip", "Equip"]:
		await _click(menu, "skill:" + id + ":" + action)
		_check(menu.evo_skill_session.profile().equipped.has(id) == (action == "Equip"), action)
	_visit("skills/preferences", menu)
	for skill in Skills.SKILLS:
		if await _click(menu, "Skill_" + skill):
			_check(_find(menu, "Skill_" + skill).button_pressed, "inspect " + skill)
	for style in Skills.STYLES:
		await _click(menu, "family:" + style)
		_check(menu.evo_skill_session.profile().style == style, "set " + style)
	var preference := _find(menu, "CoachPreference") as OptionButton
	if preference:
		# The same probe can run against the previous dropdown design.
		_check(preference.item_count == 5, "four families and No preference")
		preference.item_selected.emit(0)
		await _settle()
	else:
		var key: String = "family:" + menu.evo_skill_session.profile().style
		if await _click(menu, key):
			_check(not _find(menu, key).button_pressed, "reselect removes the family highlight")
	_check(menu.evo_skill_session.profile().style.is_empty(), "clear specialization")
	# A one-slot profile with two unlocked skills exercises the replacement menu.
	var second: String = pending.pending[0].offer[1]
	var profile: Dictionary = menu.evo_skill_session.profile()
	profile.ranks[second] = 1
	Save.data.evo_skills = profile
	menu.show_screen("evo_skills")
	await _settle()
	if _find(menu, "CoachCollection"):
		await _click(menu, "CoachCollection")
	_visit("skills/full", menu)
	await _click(menu, "Skill_" + second)
	var swap = _find(menu, "skill:" + second + ":Equip…")
	if _check(swap is MenuButton, "full collection has swap menu"):
		choices["skills/replace"] = _items(swap.get_popup())
		swap.get_popup().index_pressed.emit(0)
		await _settle()
		_check(menu.evo_skill_session.profile().equipped == [second], "replace active skill")
	# A pending award on a full profile can also be saved for later.
	profile = pending.duplicate(true)
	profile.ranks[second] = 1
	profile.equipped = [second]
	Save.data.evo_skills = profile
	menu.show_screen("evo_skills")
	await _settle()
	if split:
		await _click(menu, "Reward_" + id)
	var keep = _find(menu, "RewardConfirm" if split else "skill:" + id + ":Choose…")
	if _check(keep is MenuButton, "full reward has swap and reserve choices"):
		choices["skills/reserve"] = _items(keep.get_popup())
		keep.get_popup().index_pressed.emit(0)
		await _settle()
		var saved: Dictionary = menu.evo_skill_session.profile()
		_check(saved.pending.is_empty() and saved.equipped == [second] and saved.ranks.has(id), "unlock reward without replacing equipped skill")
	menu.match_ = null
	yard.free()

func _general() -> void:
	Save.reset()
	for screen in ["controls", "missions", "trophies", "market", "trainer", "physician", "yard", "endless", "endless_armour", "ff_setup"]:
		menu.show_screen(screen)
		await _settle()
		_visit(screen, menu.panel, true)
		if screen == "market":
			await _starter_market()
		elif screen == "trainer":
			await _locked_sessions()
		elif screen == "yard":
			await _starter_smith()
	for tab in Menu.OPTION_TABS:
		menu.options_tab = tab[0]
		menu.show_screen("options")
		await _settle()
		_visit("options/" + tab[0], menu.panel, true)
		await _settings_shortcut("options/" + tab[0])
	for group in Menu.FIGHT_GROUPS:
		for mode in group[1]:
			if not FightOpts.offers(mode).is_empty() and mode != "forgefight":
				menu.fight_pick = mode
				menu.show_screen("fight_setup")
				await _settle()
				_visit("fight/" + mode, menu.panel, true)

# Keep the raw captions in visits. Only alias one enabled button in this
# exact group after exercising its action. Repeated names still count.
func _alias_button(key: String, current: String, previous: String) -> void:
	var actions: Array = choices[key].duplicate()
	var token := "Button " + _normal(current)
	if _check(actions.count(token) == 1, "unique " + token + " on " + key):
		actions[actions.find(token)] = "Button " + _normal(previous)
		actions.sort()
		choices[key] = actions

const SETTINGS_SHORTCUTS := {
	"options": "Language", "options/game": "Language",
	"options/graphics": "Graphics", "options/access": "Text and menus",
}

func _settings_shortcut(key: String) -> void:
	if not SETTINGS_SHORTCUTS.has(key):
		return
	var target: String = SETTINGS_SHORTCUTS[key]
	var sheet := menu.settings_sheet
	var picker := _find(menu.panel, "option:" + target) as OptionButton
	var choose := _find(menu.panel, "Choose") as Button
	# The earlier labelled shortcut was in the footer. Searching the entire
	# page for Graphics could click its identically named navigation tab.
	var button := choose if choose else _find(sheet.foot, target) as Button
	if not _check(picker != null and not picker.disabled, "settings field " + target):
		return
	if not await _activate(button, key + " shortcut"):
		return
	if not _check(sheet.origin == picker and sheet.picker and sheet.picker.is_visible_in_tree(), "shortcut opens " + target):
		return
	var entries := _controls(sheet.picker).filter(func(b): return b.has_meta("choice"))
	_check(entries.size() == picker.item_count, "all choices for " + target)
	await _click(sheet.picker, "Back")
	_check(sheet.picker == null and picker.is_visible_in_tree(), "return from " + target)
	if choose:
		_alias_button(key, "Choose", target)

# The early trainer shows a disabled quote for each ability, either on
# individual cards or in the shared footer. Record each result exactly once.
func _locked_sessions() -> void:
	var states := {}
	for id in Training.ORDER + ["virtus"]:
		if _find(menu, "ability:" + id):
			await _click(menu, "ability:" + id)
		var action = _find(menu, "train:" + id)
		var reason := ""
		if id == "virtus" and not action:
			var sessions = _find(menu, "tab:sessions")
			var hint := Loc.t("Only for the Unbroken (Ironman)")
			if _check(not _find(menu, "tab:virtus") and sessions and hint in sessions.tooltip_text, "locked Virtus explained"):
				reason = hint
		elif _check(action != null and action.disabled, "locked at first bout " + id):
			reason = action.text
		states[id] = reason
	_check(_find(menu, "Back") != null, "return from trainer")
	choices["trainer"] = states

# Subtitle counts were replaced by a separate catalogue. Verify exact stock
# identities and counts for each tab, including the empty starter library.
func _starter_smith() -> void:
	var actions: Array = visits.yard.duplicate()
	var sell = _find(menu, "Sell")
	if sell and sell.disabled:
		actions.erase("Button sell [disabled]")
		actions.append("Button " + _normal(sell.tooltip_text) + " [disabled]")
	for group in SmithScreen.GROUPS:
		var id: String = group[0]
		var title := "Button " + _normal(group[1])
		await _tab(id)
		_check(menu.smith_group == id, "opened starter " + id)
		var key := "starter/" + id
		_stock(key, ["row:", "tile:"], id == "designs")
		var counted := title + " " + str(choices[key].size())
		if actions.has(title):
			actions.erase(title)
			actions.append(counted)
		_check(actions.has(counted), "starter tab count reflects stock " + id)
		if id == "sale":
			var make := "Forge a new weapon from nothing"
			var create = _find(menu, make)
			if _check(create != null and not create.disabled, "new weapon from sale") and not actions.has("Button " + _normal(make)):
				actions.append("Button " + _normal(make))
	choices["yard"] = actions

# Compare stock by identity across reorganized columns and tabbed views.
func _stock(key: String, prefixes: Array, empty := false) -> void:
	_visit(key, menu.panel)
	var items := []
	for c in _controls(menu.panel, "Control"):
		var action := String(c.get_meta("key", ""))
		for prefix in prefixes:
			if action.begins_with(prefix):
				items.append(action.trim_prefix(prefix))
				_check(c.focus_mode == Control.FOCUS_ALL, "keyboard access " + action)
	items.sort()
	choices[key] = items
	_check(items.is_empty() == empty, "stock on " + key)

func _tab(id: String) -> void:
	await _click(menu, ("tab:" if _find(menu, "tab:" + id) else "pill:") + id)

# Check the trading stall at the start of a run as well as the later
# inventory below. Count each real shelf and verify its displayed unlocks.
func _starter_market() -> void:
	await _market_road(true)
	for tab in Market.TABS:
		var id: String = tab[0]
		var title: String = tab[1]
		var b := _find(menu.panel, "tab:" + id) as Button
		if not _check(b != null, "starter market tab " + id):
			continue
		# Selecting a tab rebuilds all the buttons.
		var caption := _normal(b.text)
		var hint := _normal(b.tooltip_text)
		var accessible := _normal(b.accessibility_name)
		if not await _activate(b, "starter market " + id):
			continue
		_check(menu.market_tab == id, "starter market opens " + id)
		var stock := []
		var unlocked := 0
		for tile in _controls(menu.panel, "Control"):
			var action := String(tile.get_meta("key", ""))
			if not action.begins_with("tile:"):
				continue
			var item := action.trim_prefix("tile:")
			stock.append(item)
			var locked: bool = "After the boss of bout " in tile.tooltip_text
			_check(locked != Market.is_open(item, 0), "starter availability " + item)
			if not locked:
				unlocked += 1
		stock.sort()
		var expected: Array = tab[2].duplicate()
		expected.sort()
		_check(stock == expected, "starter market stock " + id)
		var counted := _normal("%s %d/%d" % [title, unlocked, stock.size()])
		if caption == _normal(title):
			if _check(hint == counted and accessible == counted, "starter tab count " + id):
				_alias_button("market", title, counted)
		else:
			_check(caption == counted, "starter tab count " + id)

func _market_road(starter: bool) -> void:
	var b := _find(menu.panel, "market:road") as Button
	if not _check(b != null, "trader progression button"):
		return
	var market := b.get_parent()
	while market != null and not market is MarketScreen:
		market = market.get_parent()
	if not _check(market is MarketScreen, "trader progression host"):
		return
	var previous := "The trader's road · a new ware after every boss"
	var renamed := _normal(b.text) == "trader's road"
	_check(_normal(b.tooltip_text if renamed else b.text) == _normal(previous), "trader progression caption")
	if not await _activate(b, "trader progression"):
		return
	_check(market.road_host.is_visible_in_tree() and not market.bag_host.is_visible_in_tree(), "inspect trader progression")
	var milestones := []
	for entry in Market.road(market.open):
		var title := Loc.t(String(market.table[entry.id].name))
		milestones.append(title if entry.brought else title + " · after bout %d" % int(entry.bout))
	var shown := []
	for tile in _controls(market.road_host, "PanelContainer"):
		if not tile.tooltip_text.is_empty():
			shown.append(tile.tooltip_text)
	_check(not shown.is_empty() and shown == milestones, "trader progression lists each unlock in order")
	await _click(menu, "market:road")
	_check(not market.road_host.is_visible_in_tree() and market.bag_host.is_visible_in_tree(), "return to bag")
	if starter and renamed:
		_alias_button("market", "Trader's road", previous)

func _stores() -> void:
	Save.reset()
	Save.data.merge({"coins":9999, "stage":41, "evolution":true, "evolution_run":17, "ironman_won":true,
		"arms":{"main":Data.preset("gladius").duplicate(true), "off":Data.preset("dagger").duplicate(true),
			"rack":[Data.preset("axe").duplicate(true)], "wear":{"R":range(10, 25), "L":[]}},
		"forge_gallery":[Data.preset("warhammer").duplicate(true), Data.preset("axe").duplicate(true)]}, true)
	var yard := Match.new()
	yard.mode = "yard"
	menu.match_ = yard
	menu.show_screen("market")
	await _settle()
	await _market_road(false)
	for tab in Market.TABS:
		await _tab(tab[0])
		_check(menu.market_tab == tab[0], "opened " + tab[0])
		var key: String = "market/" + tab[0]
		_stock(key, ["tile:"])
		_check(choices[key].size() == tab[2].size(), "full " + key)
	menu.show_screen("yard")
	await _settle()
	for group in ["arms", "sale", "works", "designs"]:
		await _tab(group)
		_check(menu.smith_group == group, "opened smith " + group)
		_stock("smith/" + group, ["row:", "tile:"])
	for tab in ["armour", "bench", "weapons"]:
		await _tab(tab)
		_check(menu.smith_tab == tab, "opened smith " + tab)
		_visit("smith/" + tab, menu.panel)
	menu.show_screen("trainer")
	await _settle()
	_visit("trainer/open", menu.panel)
	var prices := {}
	for id in Training.ORDER + ["virtus"]:
		if id == "virtus" and _find(menu, "tab:virtus"):
			await _tab("virtus")
		if _find(menu, "ability:" + id):
			await _click(menu, "ability:" + id)
		var action = _find(menu, "train:" + id)
		if _check(action != null and not action.disabled, "available training " + id):
			var amount := Training.price({}, id)
			_check(action.text == Loc.t("Train · %d denarii") % amount, "correct session price " + id)
			prices[id] = str(amount)
	choices["trainer/sessions"] = prices
	if _find(menu, "tab:skills"):
		await _tab("skills")
	else:
		await _click(menu, "Combat skills")
	_check(menu.screen == "evo_skills", "trainer opens the coach")
	var body := Body.empty()
	body.missing = ["shinR"]
	body.eyes = {"L":"lost"}
	body.fractures = {"forearmL":2, "ribs":4}
	body.fresh = {"torso":range(0, 25)}
	menu.set_body(Body.sanitize(body))
	menu.show_screen("physician")
	await _settle()
	_visit("physician/injuries", menu.panel)
	var health := []
	for c in _controls(menu.panel, "Control"):
		if c is PhysicianScreen:
			for g in c.groups:
				for offer in g.offers:
					health.append(str(offer.id) + "/" + str(offer.price))
	_check(not health.is_empty(), "physician offers treatments")
	health.sort()
	choices["physician/treatments"] = health
	if _find(menu, "tab:supplies"):
		await _tab("supplies")
	_visit("physician/supplies", menu.panel)
	var supplies: Array = visits["physician/supplies"].filter(func(c): return c.begins_with("Button buy · "))
	_check(not supplies.is_empty(), "supplies available")
	choices["physician/stock"] = supplies
	menu.match_ = null
	yard.free()
