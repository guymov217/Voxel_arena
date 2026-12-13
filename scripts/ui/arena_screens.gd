extends RefCounted
## The Arena menu and rules. Gameplay remains in Menu/FightOpts; every
## summary is built from the same options that Begin will use.

const Page := preload("res://scripts/ui/menu_page.gd")
const EDGE := Color("705537")
const WASH := Color("1d1711c9")

static func header(m, v: VBoxContainer, title: String) -> HBoxContainer:
	var vp: Vector2 = m.get_viewport_rect().size
	var inset := 26 if vp.x < 1220 else 62
	m.menu_side.add_theme_constant_override("margin_left", inset)
	m.panel.custom_minimum_size = Vector2(minf(1430.0, vp.x - inset * 2), minf(802.0, vp.y - 80))
	v.add_theme_constant_override("separation", 10 if vp.y < 710 else 17)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 15)
	v.add_child(bar)
	var px := 34 if vp.y < 710 else 46
	var label := StationKit.heading(title, px)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(label)
	return bar

static func section(parent: Control, pad := 18) -> VBoxContainer:
	var plate := StationKit.plate(EDGE, 0, pad, 1, WASH)
	plate.border_width_top = 1
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", plate)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	box.add_child(body)
	return body

static func split(v: VBoxContainer) -> HBoxContainer:
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 25)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	return body

static func _columns(v: VBoxContainer) -> Array:
	var body := split(v)
	var rules := Page.scroll(body, "ArenaRules")
	var preview := Page.scroll(body, "ArenaPreview")
	rules.get_parent().size_flags_stretch_ratio = 1.38
	rules.add_theme_constant_override("separation", 10)
	return [rules, preview]

static func _summary(k: String, mine: Dictionary) -> String:
	if k == "endless":
		return Loc.t("A boss every fifth wave")
	if k == "forgefight":
		return Loc.t("Forge, then fight.")
	var choice := "time" if int(mine.get("time", 0)) > 0 else "rounds"
	return FightOpts.label(k, choice, int(mine.get(choice, 1)))

static func _objective(k: String, mine: Dictionary) -> String:
	match k:
		"ffa", "teams":
			if int(mine.get("time", 0)) > 0:
				return Loc.t("Most kills wins.") + "  " + Loc.t("Respawn after %d s.") % int(Modes.RESPAWN_S)
			return Loc.t("Last team standing" if k == "teams" else "Last one standing") + ("\n" + Loc.t("Return next round.") if int(mine.get("rounds", 1)) > 1 else "")
		"bo3":
			var custom = Save.get_value("settings", {}).get("bindings")
			var code := String(custom.get("throw", "KeyF")) if custom is Dictionary else "KeyF"
			return "[Y]  " + Loc.t("Yield") + "       [" + PlayerInput.label_of(code) + "]  " + Loc.t("Fight on")
		"king": return Loc.t("Win in a row. Lose once and your reign ends.")
		"tourney": return Loc.t("Win each pairing to reach the final.")
		"hunt": return Loc.t("Clear the waves or survive as long as you can.")
		"hill": return Loc.t("Hold the circle alone for 20 s. After 5 minutes the longest hold wins.")
		"lastLimb": return Loc.t("Every 15 s, each survivor loses a random limb.")
		"endless": return Loc.t("Choose a reward between waves.")
		"forgefight": return Loc.t("When the timer ends, you fight with what you made.")
	return ""

static func _blurb(m, k: String) -> String:
	if k in FightOpts.TIMED_MODES and int(m._fight_opts_of(k).get("time", 0)) == 0:
		return Loc.t("Last team standing" if k == "teams" else "Last one standing")
	return Loc.t(m._forge_fight_line() if k == "forgefight" else m.FIGHT_BLURBS.get(k, ""))

static func _center(parent: Control, label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

static func _focus(parent: Control) -> Dictionary:
	var col := section(parent, 25)
	col.add_theme_constant_override("separation", 16)
	var title := UIStyle.label("", 22, UIStyle.MUTED)
	title.add_theme_font_override("font", UIStyle.body("medium"))
	col.add_child(title)
	var summary := StationKit.heading("", 35)
	summary.name = "ArenaSummary"
	col.add_child(summary)
	col.add_child(HSeparator.new())
	var description := UIStyle.label("", 21)
	col.add_child(description)
	return {"title": title, "summary": summary, "description": description}

## The active rule and colour track the card whose rules are in the preview.
static func _card_style(active: bool) -> StyleBoxFlat:
	var plate := StationKit.plate(UIStyle.GOLD if active else EDGE, 0, 0, 1, Color("54221bce") if active else WASH)
	plate.border_width_left = 4 if active else 0
	plate.border_width_bottom = 1
	return plate

static func modes(m, v: VBoxContainer) -> void:
	var head := header(m, v, "The Arena")
	var room := Net.active()
	if not m.in_yard():
		if room and Net.is_host():
			head.add_child(Page.back(func(): m.enter_yard(), "Back to the yard, all of you"))
		else:
			head.add_child(Page.back(func(): m.show_screen("main")))
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 12)
	v.add_child(tabs)
	var cols := _columns(v)
	var cards: VBoxContainer = cols[0]
	cards.get_parent().name = "ArenaModes"
	var focus := _focus(cols[1])
	var active := _card_style(true)
	var idle := _card_style(false)
	var groups := []
	var group_buttons := ButtonGroup.new()
	var first := ""
	for g in m.FIGHT_GROUPS:
		var keys: Array = (g[1] as Array).filter(func(k): return (k != "forgefight" or room) and Edition.mode_open(k, room))
		if keys.is_empty():
			continue
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 8)
		cards.add_child(stack)
		var preview := func(k: String):
			var options: Dictionary = m._fight_opts_of(k)
			focus.title.text = Loc.t(Modes.TITLES[k]).trim_suffix("!")
			focus.summary.text = _summary(k, options)
			focus.description.text = _objective(k, options)
			for item in stack.get_children():
				var current: bool = item.get_meta("key") == "mode:" + k
				item.add_theme_stylebox_override("normal", active if current else idle)
		for k in keys:
			var card: Button = m._fight_card(k)
			card.focus_entered.connect(preview.bind(k))
			card.mouse_entered.connect(preview.bind(k))
			stack.add_child(card)
		var choose := func():
			m.set_meta("arena_group", g[0])
			for pair in groups:
				pair[1].visible = pair[1] == stack
			cards.get_parent().scroll_vertical = 0
			preview.call(keys.front())
		var tab := UIStyle.button(g[0], choose)
		Page.mark_tab(tab, false)
		tab.button_group = group_buttons
		tab.set_meta("key", "group:" + String(g[0]))
		tabs.add_child(tab)
		groups.append([tab, stack])
		if first.is_empty() or m.get_meta("arena_group", "") == g[0]:
			first = g[0]
	if not groups.is_empty():
		for entry in groups:
			if entry[0].get_meta("key") == "group:" + first:
				entry[0].button_pressed = true
				entry[0].pressed.emit()
				break
	if not (room and Net.room_kind == Net.KIND_ARENA):
		cols[1].add_child(UIStyle.label("Your yard arms stay home.", 18, UIStyle.MUTED))

static func card(m, k: String) -> Button:
	var b := UIStyle.button("", func():
		if k == "forgefight":
			m.ff_setup()
		else:
			m._fight_press(k))
	b.set_meta("key", "mode:" + k)
	b.accessibility_name = Loc.t(Modes.TITLES[k])
	b.tooltip_text = _blurb(m, k)
	b.custom_minimum_size = Vector2(262, 104)
	b.add_theme_stylebox_override("normal", _card_style(false))
	b.add_theme_stylebox_override("hover", _card_style(true))
	var text := VBoxContainer.new()
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left = 24
	text.offset_right = -20
	text.add_theme_constant_override("separation", 5)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(text)
	var title := StationKit.heading(b.accessibility_name.trim_suffix("!"), 25)
	title.add_theme_color_override("font_color", UIStyle.TEXT)
	text.add_child(title)
	text.add_child(UIStyle.label(b.tooltip_text, 19, UIStyle.MUTED))
	text.minimum_size_changed.connect(func():
		b.custom_minimum_size.y = maxf(104.0, text.get_combined_minimum_size().y + 20.0))
	return b

static func _option(m, rules: Control, k: String, mine: Dictionary, key: String) -> void:
	var choices := FightOpts.choices(k, key)
	var select := func(value: int):
		m._set_fight_opt(k, key, value)
		m.show_screen("fight_setup")
	var step := func(d: int):
		var i := choices.find(int(m._fight_opts_of(k)[key]))
		select.call(choices[posmod(i + d, choices.size())])
	var col := section(rules, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	col.add_child(row)
	var name := UIStyle.label(FightOpts.title(key), 20, UIStyle.MUTED)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name)
	for d in [-1, 1]:
		var arrow := UIStyle.button("◀" if d < 0 else "▶", step.bind(d))
		arrow.tooltip_text = Loc.t("Fewer" if d < 0 else "More")
		arrow.set_meta("key", "%s:%d" % [key, d])
		arrow.accessibility_name = arrow.tooltip_text + " " + name.text
		var symbols := SystemFont.new()
		symbols.font_names = PackedStringArray(["DejaVu Sans", "Segoe UI Symbol", "Apple Symbols"])
		arrow.add_theme_font_override("font", symbols)
		StationKit.shrink(arrow, 17, 12, 7)
		row.add_child(arrow)
		if d < 0:
			var value := UIStyle.label(FightOpts.label(k, key, int(mine[key])), 21, UIStyle.GOLD_LIGHT)
			value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			value.size_flags_stretch_ratio = 1.8
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(value)
	if k == "hunt":
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 7)
		col.add_child(flow)
		for n in choices:
			var wave := UIStyle.button(FightOpts.label(k, key, n), select.bind(n))
			Page.mark_tab(wave, int(mine[key]) == n)
			wave.set_meta("key", "waves:%d" % n)
			flow.add_child(wave)

static func _duellists(m, rules: Control, humans: int) -> void:
	var pr: Array = m._duel_peers()
	var col := section(rules)
	col.add_child(StationKit.heading("Duellists", 18))
	if humans < 3:
		col.add_child(UIStyle.label("%s %s %s" % [m._room_entrant(int(pr[0])).name, Loc.t("against"), m._room_entrant(int(pr[1])).name], 21))
		return
	var peers: Array = m._room_peers()
	var row := HBoxContainer.new()
	col.add_child(row)
	for which in 2:
		if which == 1:
			var against := UIStyle.label("against", 17, UIStyle.MUTED)
			against.autowrap_mode = TextServer.AUTOWRAP_OFF
			row.add_child(against)
		var o := OptionButton.new()
		o.fit_to_longest_item = false
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for p in peers:
			o.add_item(String(m._room_entrant(int(p)).name))
		o.select(peers.find(pr[which]))
		o.item_selected.connect(func(i):
			var cur: Array = m._duel_peers()
			if cur[1 - which] == int(peers[i]):
				cur[1 - which] = cur[which]
			cur[which] = int(peers[i])
			m.duel_pair = cur
			m.show_screen("fight_setup"))
		row.add_child(o)

static func _preview(m, parent: Control, k: String, mine: Dictionary, humans: int, bots: int) -> void:
	var col := section(parent)
	var preview := k == "tourney" and humans + bots >= 2
	if preview:
		_center(col, StationKit.heading("Bracket preview", 20))
		var list := [m._room_entrant(1)]
		if Net.active():
			for id in Net.peers:
				list.append(m._room_entrant(int(id)))
		for i in bots:
			list.append({"key": "b%d" % i, "name": Loc.t("Bot %d") % (i + 1), "peer": -1, "bot": true})
		# Preview the shape only; no tournament or random seed is stored.
		var view := BracketView.new()
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		view.set_state(Tourney.make(list, 1, int(mine.rounds)), Series.human_key(1), false)
		if m.panel.custom_minimum_size.x < 1240 and list.size() > 4:
			var sc := ScrollContainer.new()
			sc.follow_focus = true
			sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			col.add_child(sc)
			sc.add_child(view)
		else:
			col.add_child(view)
	if k == "teams" and not Net.active() and humans + bots >= 2:
		var n := humans + bots
		var sides := HBoxContainer.new()
		col.add_child(sides)
		for i in 2:
			var team := UIStyle.label("%s   %d" % [Loc.t("Red" if i == 0 else "Blue"), (n + 1 - i) / 2], 23, Color("ff9c84" if i == 0 else "9bc6f5"))
			team.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_center(sides, team)
	var summary := StationKit.heading(_summary(k, mine), 28 if preview else 34)
	summary.name = "ArenaSummary"
	col.add_child(summary)
	col.add_child(HSeparator.new())
	col.add_child(UIStyle.label(_objective(k, mine), 21))
	if k == "hill":
		col.add_child(UIStyle.label(Loc.t("Respawn after %d s.") % int(Modes.RESPAWN_S), 18, UIStyle.GOLD))
	if k == "teams" and Net.active():
		col.add_child(UIStyle.label("Choose your team", 18, UIStyle.GOLD))

static func footer(v: VBoxContainer, primary: Button, secondary: Button = null) -> HBoxContainer:
	v.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	if secondary != null:
		row.add_child(secondary)
	row.add_child(StationKit.spacer())
	primary.custom_minimum_size.x = 236
	row.add_child(primary)
	return row

static func setup(m, v: VBoxContainer) -> void:
	var k: String = m.fight_pick
	header(m, v, Loc.t(String(Modes.TITLES.get(k, k))).trim_suffix("!"))
	var mine: Dictionary = m._fight_opts_of(k)
	var cols := _columns(v)
	var rules: VBoxContainer = cols[0]
	var humans := 1 + (Net.peers.size() if Net.active() else 0)
	var bots: int = m._bots_of(k, humans)
	var lonely := mine.has("bots") and humans + bots < 2
	if k == "bo3" and humans >= 2:
		_duellists(m, rules, humans)
	else:
		var count := FightOpts.fighters_text(humans, 0 if k == "king" and humans >= 2 else bots)
		if k == "teams" and Net.active() and int(mine.bots) == FightOpts.FILL:
			count = FightOpts.fighters_text(humans, 0) + "    " + Loc.t("Fill the sides")
		rules.add_child(UIStyle.label(count, 21, UIStyle.GOLD))
	for key in FightOpts.offers(k, mine):
		_option(m, rules, k, mine, key)
	if not Net.active():
		var gear := section(rules, 12)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		gear.add_child(row)
		var pair := HBoxContainer.new()
		pair.name = "ArenaHands"
		row.add_child(pair)
		Page.hand_pair(pair, [m._endless_arm("R"), m._endless_arm("L")], 54)
		var summary := UIStyle.label(Loc.t("Your gear") + ":  " + m._kit_summary(), 18)
		summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(summary)
		var change := Page.link("Choose your gear", func():
			m.kit_for = k
			m.endless_back = "fight_setup"
			m.show_screen("endless"))
		change.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		gear.add_child(change)
	_preview(m, cols[1], k, mine, humans, bots)
	if lonely:
		v.add_child(UIStyle.label("A fight needs at least two: add a bot.", 18, Color("ffa58f")))
	var go := UIStyle.button("Begin", func(): m._fight_go(k), true)
	go.disabled = lonely
	footer(v, go, Page.back(func(): m.show_screen("fights")))
