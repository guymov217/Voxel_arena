extends RefCounted
## Equipment for solo Arena bouts and Endless. Both use Menu's existing
## kit, bag limits and forge callbacks. The preview follows the actual slot.
const ArenaPage := preload("res://scripts/ui/arena_screens.gd")
const Page := preload("res://scripts/ui/menu_page.gd")
const Stats := preload("res://scripts/ui/armour_stats.gd")

static func _hand(m, left: Control, k: Dictionary, main: bool) -> void:
	var key := "main" if main else "off"
	var side := "R" if main else "L"
	var col := ArenaPage.section(left, 14)
	var title := StationKit.heading("Main hand" if main else "Off hand", 19)
	col.add_child(title)
	var slot := Page.HandSlot.new(key, 83)
	col.add_child(slot)
	var controls := slot.controls
	var keys: Array = m.kit_mains() if main else m.kit_offs()
	var o := OptionButton.new()
	o.name = "ArenaMain" if main else "ArenaOff"
	o.fit_to_longest_item = false
	o.accessibility_name = Loc.t(title.text)
	o.add_theme_font_size_override("font_size", 19)
	var choices := []
	for id in keys:
		match String(id):
			"built":
				var d: Dictionary = Save.get_value("endless_weapon" if main else "endless_off_weapon", {})
				choices.append(d)
				o.add_item(Loc.t("Forged: %s") % String(d.get("name", Loc.t("none yet"))))
			"fists", "none":
				choices.append({})
				o.add_item(Loc.t("Bare hands" if id == "fists" else "Nothing"))
			_:
				choices.append(id)
				o.add_item(Loc.t(String(Data.preset(id).get("name", id))))
	Thumbs.weapon_choices(o, choices)
	var selected := maxi(0, keys.find(k.get(key)))
	k[key] = keys[selected]
	o.select(selected)
	controls.add_child(o)
	Page.show_hand(slot.stage, m._endless_arm(side), key)
	o.item_selected.connect(func(i):
		k[key] = keys[i]
		m._endless_keep()
		Page.show_hand(slot.stage, m._endless_arm(side), key))
	var forge := Page.link("Forge main hand" if main else "Forge off hand", func(): m._endless_forge(side))
	forge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	forge.alignment = HORIZONTAL_ALIGNMENT_LEFT
	controls.add_child(forge)

static func build(m, v: VBoxContainer) -> void:
	var k: Dictionary = m._endless_kit()
	var own: bool = m.kit_for == "endless"
	var head := ArenaPage.header(m, v, "The endless arena" if own else "Your gear")
	if own:
		var rec: Dictionary = Save.get_value("endless", {})
		var best := int(rec.get("best", 0))
		var today: Dictionary = rec.get("daily", {})
		var lines := []
		if best > 0:
			lines.append(Loc.t("Best: wave %d") % best)
		if String(today.get("day", "")) == Time.get_date_string_from_system(true) and int(today.get("best", 0)) > 0:
			lines.append(Loc.t("Today's challenge: wave %d") % int(today.best))
		if not lines.is_empty():
			var records := UIStyle.label("\n".join(lines), 19, UIStyle.GOLD)
			records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			records.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			records.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			head.add_child(records)
		if Net.active():
			v.add_child(UIStyle.label("Friends fight beside you with this kit." if not Net.peers.is_empty() else "Friends who come in later join the next run.", 18))
		else:
			v.add_child(UIStyle.label(Loc.t("A boss every fifth wave") + "    " + Loc.t("Choose a reward between waves."), 19, UIStyle.MUTED))
	else:
		v.add_child(UIStyle.label("Your choices carry over to future solo Arena fights.", 18, UIStyle.MUTED))
	var cols := ArenaPage.split(v)
	var left := Page.scroll(cols, "ArenaLoadout")
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.5 if m.panel.custom_minimum_size.x >= 1320 else 1.04
	right.add_theme_constant_override("separation", 13)
	cols.add_child(right)
	_hand(m, left, k, true)
	_hand(m, left, k, false)
	var plate := ArenaPage.section(left, 14)
	var worn := Armory.sanitize(k.get("armor", []))
	var kg := 0.0
	for id in worn:
		kg += Armory.kg(id)
	var armour_text := Loc.t("Armour: none")
	if worn.size() == 1:
		armour_text = Loc.t("%s · %.1f kg") % [Loc.t("1 piece of armour"), kg]
	elif worn.size() > 1:
		armour_text = Loc.t("Armour: %d pieces · %.1f kg") % [worn.size(), kg]
	plate.add_child(UIStyle.label(armour_text, 19))
	var armour := Page.link("Pick your armour", func(): m.show_screen("endless_armour"))
	armour.alignment = HORIZONTAL_ALIGNMENT_LEFT
	plate.add_child(armour)
	if own:
		var daily := CheckBox.new()
		daily.text = "Today's challenge: the same waves for everyone"
		daily.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		daily.add_theme_font_size_override("font_size", 19)
		daily.button_pressed = bool(k.get("daily", false))
		daily.toggled.connect(func(x):
			k.daily = x
			m._endless_keep())
		left.add_child(daily)
	# Keep the shared picker in charge of quantities, hotkeys and old saves.
	m._kit_bag()
	m._bag_picker(right, k, m._endless_keep, "YOUR BAG · keys 1 to 9 · %d of %d kinds", 0.0)
	var bag_title: Label = right.get_child(0)
	bag_title.add_theme_font_size_override("font_size", 19)
	bag_title.add_theme_color_override("font_color", UIStyle.GOLD)
	var bag: ScrollContainer = right.get_child(1)
	bag.follow_focus = true
	bag.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid: GridContainer = bag.get_child(0)
	grid.columns = 2 if m.panel.custom_minimum_size.x >= 1320 else 1
	for tile in grid.get_children():
		for label: Label in tile.find_children("*", "Label", true, false):
			if label.custom_minimum_size.x > 50:
				label.custom_minimum_size.x = 0
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label.add_theme_font_size_override("font_size", 17)
		for button: Button in tile.find_children("*", "Button", true, false):
			StationKit.shrink(button, 18, 5, 4)
	if own:
		ArenaPage.footer(v, UIStyle.button("Into the arena", m._start_endless, true), Page.back(func(): m.show_screen(m.endless_back)))
	else:
		var done := UIStyle.button("Done", func(): m.show_screen(m.endless_back), true)
		done.name = "PageBack"
		ArenaPage.footer(v, done)

static func reward(row: HBoxContainer, rw: Dictionary, i: int, take: Callable) -> void:
	var b := UIStyle.button("", take)
	b.set_meta("key", "reward:%d" % i)
	b.custom_minimum_size = Vector2(248, 206)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = "%d   %s" % [i + 1, Loc.t(String(rw.title))]
	b.accessibility_description = Loc.t(String(rw.text))
	b.add_theme_stylebox_override("normal", ArenaPage._card_style(false))
	b.add_theme_stylebox_override("hover", ArenaPage._card_style(true))
	var key := InputEventKey.new()
	key.physical_keycode = [KEY_1, KEY_2, KEY_3][mini(i, 2)]
	b.shortcut = Shortcut.new()
	b.shortcut.events = [key]
	b.shortcut_in_tooltip = false
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 18
	col.offset_right = -18
	col.offset_top = 16
	col.offset_bottom = -16
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var shortcut := StationKit.heading(str(i + 1), 30)
	shortcut.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	shortcut.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shortcut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(shortcut)
	match rw.get("id", ""):
		"blade": Thumbs.preview_weapon(top, Data.preset(rw.arg), 74)
		"pot": Thumbs.preview_item(top, rw.arg, 74)
		"armour": Stats.preview(top, rw.arg, 74)
	var line := HSeparator.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(line)
	ArenaPage._center(col, StationKit.heading(Loc.t(String(rw.title)), 20))
	ArenaPage._center(col, UIStyle.label(b.accessibility_description, 18))
	col.minimum_size_changed.connect(func():
		b.custom_minimum_size.y = maxf(206.0, col.get_combined_minimum_size().y + 32.0))
	row.add_child(b)

static func _time(key: String, n: int) -> String:
	return (Loc.t("%d min") % n) if n > 0 else Loc.t("No armour" if key == "armour" else "To the death")

static func forge_setup(m, v: VBoxContainer) -> void:
	ArenaPage.header(m, v, "Forge and Fight")
	var cols := ArenaPage._columns(v)
	var summary := ArenaPage.section(cols[1])
	summary.add_child(StationKit.heading(m._forge_fight_line(), 28))
	summary.add_child(HSeparator.new())
	if not Armory.plate_bench_open:
		m.ff_times["armour"] = 0
	for spec in [["weapons", "Time to forge the weapons", ForgeFight.WEAPON_MIN, "Weapons"], ["armour", "Time to make the armour", ForgeFight.ARMOUR_MIN, "Armour"], ["fight", "Time limit on the fight", ForgeFight.FIGHT_MIN, "Fight"]]:
		var key: String = spec[0]
		if key == "armour" and not Armory.plate_bench_open:
			continue
		var block := ArenaPage.section(cols[0], 14)
		block.add_child(StationKit.heading(spec[1], 18))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		block.add_child(row)
		var selected := int(m.ff_times[key])
		for n in spec[2]:
			var b := UIStyle.button(_time(key, n), func():
				m.ff_times[key] = int(n)
				m.show_screen("ff_setup"))
			Page.mark_tab(b, n == selected)
			b.set_meta("key", "ff:%s:%d" % [key, n])
			row.add_child(b)
		var pair := HBoxContainer.new()
		var title := UIStyle.label(spec[3], 20, UIStyle.MUTED)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(title)
		var value := UIStyle.label(_time(key, selected), 20, UIStyle.GOLD_LIGHT)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pair.add_child(value)
		summary.add_child(pair)
	summary.add_child(HSeparator.new())
	summary.add_child(UIStyle.label(ArenaPage._objective("forgefight", {}), 19))
	if m.row_note_needed():
		v.add_child(UIStyle.label("Wait for at least one friend in the room: it is a fight between players.", 18, Color("ffa58f")))
	var go := UIStyle.button("To the forges!", func(): m._ff_begin(m.ff_times.duplicate(), true), true)
	go.disabled = m.row_note_needed()
	ArenaPage.footer(v, go, Page.back(func(): m.show_screen("fights")))

static func forge_contest(m, v: VBoxContainer) -> void:
	var ff: Dictionary = m.ff
	ArenaPage.header(m, v, "Forge and Fight")
	if ff.is_empty():
		v.add_child(UIStyle.label("Forge and Fight is over.", 20))
		v.add_child(Page.back(func(): m.show_screen("main")))
		return
	var body := Page.scroll(v, "ContestLoadout")
	match String(ff.phase):
		"weapons":
			body.add_child(UIStyle.label(Loc.t("Forge your weapons: %d min. When the time is up, everyone fights with what is on his anvil.") % int(ff.times.weapons), 20, UIStyle.MUTED))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 20)
			body.add_child(grid)
			for side in ["main", "off"]:
				var col := ArenaPage.section(grid)
				col.add_child(StationKit.heading("Main hand" if side == "main" else "Off hand", 21))
				var frame := CenterContainer.new()
				col.add_child(frame)
				Page.show_hand(frame, ff.kit[side], side, 125)
				ArenaPage._center(col, UIStyle.label(m._ff_name(ff.kit[side]), 20))
				col.add_child(UIStyle.button("Keep forging" if ff.kit[side] is Dictionary else "Forge it", func(): m._ff_forge(side), true))
				if side == "off":
					var row := HFlowContainer.new()
					row.alignment = FlowContainer.ALIGNMENT_CENTER
					col.add_child(row)
					row.add_child(UIStyle.button("Round shield", func():
						ff.kit.off = "roundShield"
						m._ff_changed()))
					row.add_child(UIStyle.button("Empty hand", func():
						ff.kit.off = ""
						m._ff_changed()))
		"armour":
			body.add_child(UIStyle.label(Loc.t("Make your armour at the bench: %d min. A piece counts once it is made.") % int(ff.times.armour), 20, UIStyle.MUTED))
			var worn: Array = Armory.sanitize(ff.kit.armor)
			if worn.is_empty():
				body.add_child(UIStyle.label("No armour made yet.", 19))
			for id in worn:
				var row := HBoxContainer.new()
				ArenaPage.section(body, 10).add_child(row)
				Stats.preview(row, id, 46)
				var nm := UIStyle.label(Loc.t("%s · %.1f kg") % [Loc.t(String(Data.armor[id].get("name", id))), Armory.kg(id)], 20)
				nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				row.add_child(nm)
				row.add_child(UIStyle.button("Take off", func():
					ff.kit.armor = (ff.kit.armor as Array).filter(func(o): return o != id)
					m._ff_changed()))
			if Armory.plate_bench_open:
				body.add_child(UIStyle.button("Make a piece at the bench", func():
					m.bench_mode = "contest"
					m._plate_bench(Armory.design_piece(m.bench.region, m.bench.mat, m.bench.y0, m.bench.y1, m.bench.front, m.bench.cap, ""), m._bench_worn_kg()), true))
		_:
			body.add_child(UIStyle.label("The forges go cold. To the sand!", 20, UIStyle.GOLD))
			return
	var ready := UIStyle.button("Not ready yet" if ff.ready else "I'm ready", func(): m._ff_ready(not ff.ready), not ff.ready)
	var footer := ArenaPage.footer(v, ready)
	if Net.is_host():
		var waiting := Net.peers.keys().filter(func(id): return not bool(ff.readies.get(id, false))).size()
		if waiting > 0:
			var note := UIStyle.label(Loc.t("%d still forging") % waiting, 18, UIStyle.MUTED)
			note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			footer.add_child(note)
			footer.move_child(note, 0)
