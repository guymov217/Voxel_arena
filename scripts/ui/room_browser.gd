extends RefCounted
## The two ways into a room share a page. The Steam browser is present only
## when the transport is available. Menu retains the network state and actions.

const Page := preload("res://scripts/ui/menu_page.gd")

static func mark(kind: String, px: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = UIStyle.glyph(kind, px)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

static func action(text: String, kind: String, cb: Callable, primary: bool, compact: bool) -> Button:
	var b := StationKit.button(text, cb, primary)
	b.icon = UIStyle.glyph(kind, 18 if compact else 22)
	b.add_theme_constant_override("h_separation", 9)
	b.add_theme_font_override("font", UIStyle.body("bold"))
	StationKit.shrink(b, 16 if compact else 20, 10 if compact else 15, 7 if compact else 10)
	b.custom_minimum_size.y = 37 if compact else 46
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

static func field(e: LineEdit, kind: String, compact: bool) -> LineEdit:
	e.right_icon = UIStyle.glyph(kind, 17 if compact else 21)
	e.custom_minimum_size = Vector2(100, 38) if compact else Vector2(160, 48)
	e.accessibility_name = e.placeholder_text
	e.add_theme_font_size_override("font_size", 17 if compact else 20)
	e.add_theme_color_override("font_placeholder_color", Color("c4b6a4"))
	e.add_theme_stylebox_override("normal", StationKit.plate(Color("795c3a"), 1, 10, 3, Color("110e0bc9")))
	e.add_theme_stylebox_override("focus", StationKit.plate(UIStyle.GOLD, 2, 10, 3, Color.TRANSPARENT))
	return e

static func kind_card(menu, k: String) -> Button:
	var compact: bool = menu.get_viewport_rect().size.y < 760
	var arena := k == Net.KIND_ARENA
	var selected: bool = menu._mp_kind() == k
	var b := Button.new()
	b.name = "RoomKind_" + k
	b.set_meta("key", "kind:" + k)
	b.set_meta("ui_hooked", true)
	b.toggle_mode = true
	b.button_pressed = selected
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = Loc.t("Arena" if arena else "Campaign")
	b.accessibility_description = Loc.t("Fights, tournaments, teams and the endless arena. Everyone has a gladiator of his own here and money is no object; your campaign is never touched." if arena else "The co-op campaign, bout after bout. The party's purse is the host's, so money is limited as in the campaign.")
	b.tooltip_text = b.accessibility_description
	for state in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var edge := UIStyle.GOLD_LIGHT if state in ["hover", "hover_pressed", "focus"] else (UIStyle.GOLD if active else UIStyle.BRONZE_DARK)
		var box := StationKit.plate(edge, 2 if active else 1, 0, 2, Color("211910"))
		if state == "focus":
			box.draw_center = false
			box.set_expand_margin_all(3)
		b.add_theme_stylebox_override(state, box)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture = Arena.load_texture("res://art/training/" + ("colosseum.jpg" if arena else "temple.jpg"))
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 3)
	art.modulate.a = 1.0 if selected else 0.68
	UIStyle.gradient(art, [Color("0a060502"), Color("120b09ef"), Color("110d0b")], [0.0, 0.58, 1.0], true)
	var pad := MarginContainer.new()
	b.add_child(pad)
	pad.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 12 if compact else 17)
	var stack := VBoxContainer.new()
	pad.add_child(stack)
	var top := HBoxContainer.new()
	stack.add_child(top)
	top.add_child(mark("arena" if arena else "shield", 23 if compact else 34))
	top.add_child(StationKit.spacer())
	var capacity := UIStyle.label(Loc.t("%d at most") % (Net.MAX_PLAYERS if arena else Net.CAMPAIGN_PLAYERS), 16 if compact else 18)
	capacity.autowrap_mode = TextServer.AUTOWRAP_OFF
	capacity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	capacity.add_theme_stylebox_override("normal", StationKit.plate(Color("826436"), 1, 5, 4, Color("160e09df")))
	top.add_child(capacity)
	var air := Control.new()
	air.custom_minimum_size.y = 8 if compact else 32
	air.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(air)
	var line := HBoxContainer.new()
	stack.add_child(line)
	var title := StationKit.heading(b.accessibility_name, 21 if compact else 27)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var check := mark("check", 24)
	line.add_child(check)
	check.visible = selected
	var summary := UIStyle.label("Fights · teams · endless · money is no object" if arena else "Co-op · bout after bout", 16 if compact else 19, Color("e6d8c3"))
	summary.custom_minimum_size.y = 39 if compact else 46
	stack.add_child(summary)
	var fit := func():
		b.custom_minimum_size.y = maxf(146 if compact else 202, pad.get_combined_minimum_size().y)
	pad.minimum_size_changed.connect(fit)
	fit.call()
	b.toggled.connect(func(on):
		check.visible = on
		art.modulate.a = 1.0 if on else 0.68)
	b.pressed.connect(func():
		b.button_pressed = true
		menu._set_mp_kind(k)
		Sfx.ui("tick"))
	return b

static func fill(menu, v: VBoxContainer) -> void:
	var canvas: Vector2 = menu.get_viewport_rect().size
	var compact := canvas.y < 760 or canvas.x < 1200
	var steam := Net.steam_available()
	var inset := 76 if canvas.x < 1220 else 144
	var width := minf(1490, canvas.x - inset)
	menu.panel.custom_minimum_size = Vector2(width, minf(850, canvas.y - 82))
	v.add_theme_constant_override("separation", 8 if compact else 18)
	var head := Page.heading(v, "Multiplayer", "people", 30 if compact else 46)
	head.add_child(mark("steam" if steam else "network", 21 if compact else 25))
	head.add_child(StationKit.kicker("Steam" if steam else "Host by address", UIStyle.GOLD, 15 if compact else 19))
	head.add_child(Page.link("Back", func(): menu.show_screen("main")))
	v.add_child(HSeparator.new())
	var body := Page.scroll(v, "MpScroll")
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var split := width >= (1050 if steam else 834)
	var columns := GridContainer.new()
	columns.columns = 2 if split else 1
	columns.add_theme_constant_override("h_separation", 28)
	columns.add_theme_constant_override("v_separation", 22)
	body.add_child(columns)
	var host := VBoxContainer.new()
	var join := VBoxContainer.new()
	for col in [host, join]:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 9 if compact else 14)
		columns.add_child(col)
	Page.heading(host, "OPEN A ROOM", "host", 21 if compact else 27)
	Page.heading(join, "JOIN A ROOM", "door", 21 if compact else 27)
	var kinds := HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 12)
	host.add_child(kinds)
	var group := ButtonGroup.new()
	for kind in [Net.KIND_ARENA, Net.KIND_CAMPAIGN]:
		var b: Button = menu._kind_card(kind)
		b.button_group = group
		kinds.add_child(b)
		if b.button_pressed and StationKit.keys_on:
			b.grab_focus.call_deferred()
	menu.room_pw_edit = field(menu._line_edit("RoomPassword", Loc.t("Room password (optional)"), menu.room_pw, func(t): menu.room_pw = t), "lock", compact)
	menu.room_pw_edit.secret = true
	if steam:
		host.add_child(field(menu._line_edit("RoomName", Loc.t("Room name (optional)"), menu.room_title, func(t): menu.room_title = t), "people", compact))
	host.add_child(menu.room_pw_edit)
	if steam:
		menu._flow(host, [
			action("Public room", "globe", func(): menu._host_room(func(): Net.host_steam(true, menu.room_pw, false, menu.room_title)), true, compact),
			action("Friends only", "people", func(): menu._host_room(func(): Net.host_steam(false, menu.room_pw, false, menu.room_title)), false, compact),
			action("Invite only", "invite", func(): menu._host_room(func(): Net.host_steam(false, menu.room_pw, true, menu.room_title)), false, compact)])
		var why := UIStyle.label("Public: everyone who plays this version finds the room in the list. Friends only: your Steam friends can join it. Invite only: only those you invite.", 16 if compact else 18, UIStyle.MUTED)
		why.name = "RoomVisibilityNote"
		host.add_child(why)
	else:
		var status := UIStyle.label("Steam multiplayer is not in this build" if Net.steam_problem.begins_with("Steam is running") else "Steam is not running", 16 if compact else 19, UIStyle.GOLD)
		join.add_child(status)
		var note := UIStyle.label("Public rooms are listed through Steam. Without it, give your friends the address (Host by address).", 16 if compact else 19, UIStyle.MUTED)
		note.name = "NoPublicRoomsNote"
		join.add_child(note)
	var direct := action("Host by address", "server", func():
		menu._host_room(func():
			var err := Net.host_enet(Net.PORT, menu.room_pw)
			if err != OK:
				menu.show_screen("mp", Loc.t("Could not open port %d") % Net.PORT)), not steam, compact)
	host.add_child(direct)
	menu.join_pw_edit = field(menu._line_edit("JoinPassword", Loc.t("Password of the room, if it has one"), menu.join_pw, func(t): menu.join_pw = t), "lock", compact)
	menu.join_pw_edit.secret = true
	join.add_child(menu.join_pw_edit)
	var addr := LineEdit.new()
	addr.name = "RoomNumber"
	addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr.placeholder_text = Loc.t("Room number" if steam else "Host address")
	addr.text_submitted.connect(func(_t): menu._join_typed(addr.text))
	join.add_child(field(addr, "link", compact))
	var how := UIStyle.label("The room number is shown at the top of the host's room. Type it here, and the password above if the room has one." if steam else "Type the address the host's room shows.", 16 if compact else 19, UIStyle.MUTED)
	how.name = "JoinHow"
	if split and not steam:
		how.size_flags_vertical = Control.SIZE_EXPAND_FILL
	join.add_child(how)
	join.add_child(action("Join", "door", func(): menu._join_typed(addr.text), not steam, compact))
	if steam:
		join.add_child(HSeparator.new())
		var browser := Page.heading(join, "PUBLIC ROOMS", "globe", 18 if compact else 21)
		browser.add_child(action("Refresh rooms", "refresh", Net.list_steam_lobbies, false, compact))
		join.add_child(menu._lobby_filters())
		var sc := ScrollContainer.new()
		sc.name = "RoomListScroll"
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size.y = 120 if compact else 144
		sc.follow_focus = true
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		join.add_child(sc)
		menu.room_list = VBoxContainer.new()
		menu.room_list.name = "RoomList"
		menu.room_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(menu.room_list)
		var quick := HBoxContainer.new()
		quick.add_theme_constant_override("separation", 16)
		join.add_child(quick)
		var hint := UIStyle.label("Quick play joins an open Arena room.", 16 if compact else 18, UIStyle.MUTED)
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		quick.add_child(hint)
		quick.add_child(action("Quick play", "play", menu._quick_play, true, compact))
		var tw: Tween = menu.room_list.create_tween().set_loops()
		tw.tween_interval(menu.ROOMS_REFRESH_S)
		tw.tween_callback(Net.list_steam_lobbies)
		Net.list_steam_lobbies()

static func reconnect(v: VBoxContainer, format_time: Callable) -> void:
	var icon := mark("reconnect", 64)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	var title := UIStyle.title("Connection lost", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var clock := StationKit.heading("", 51)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(clock)
	var bar := StationKit.Bar.new(6)
	v.add_child(bar)
	var info := UIStyle.label("", 20, UIStyle.TEXT)
	info.name = "ReconnectInfo"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var upd := func():
		var time: String = format_time.call(Net.reconnect_left)
		clock.text = time
		bar.set_value(Net.reconnect_left / Net.RECONNECT_S, false)
		info.text = Loc.t("Trying to come back into the room (%s left)") % time
	upd.call()
	var tw := info.create_tween().set_loops()
	tw.tween_interval(0.5)
	tw.tween_callback(upd)
	var b := action("Leave the room", "exit", Net.cancel_reconnect, false, false)
	b.name = "ReconnectCancel"
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
