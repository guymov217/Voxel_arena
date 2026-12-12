class_name LobbyScreen
extends VBoxContainer
## The waiting room of a multiplayer room, for the host and for every guest. A card for each of the eight places (a medallion with
## the first letter of the name, a crown on the host's, the connection in bars, Mute and, for the host, Remove); the places still
## free are dashed rings, and to the host a ring is a button that gives a friend the way in (the address to copy, or Steam's
## invite); under them the few buttons there are: the host opens the yard (a campaign room's host begins the campaign there), everyone can leave.
## No instructions: a button does what it says. The screen follows the room by itself: a friend who comes or goes, a connection
## that changes.
##
## It is also what the pause menu opens over the yard ("The room"), so the host sees who is there, invites and removes from
## anywhere. `acts` are the menu's doings, so that this stays a picture of the room and nothing more:
##   enter (the host opens the yard: for a campaign room that is how the campaign begins), gate (the host to the gate, over the yard),
##   back (close this screen over the game), leave (out of the room), cap_text (why the campaign cannot begin), slot (the host opens
##   one of his campaigns kept for the groups of friends he plays with: its run), new_slot (a campaign for a new group), and two facts:
##   overlay (opened over a running game) and in_yard (that game is the yard).
## Buttons keep names the tests (and a tester's script) find them by: LobbyEnter, LobbyCampaign, LobbyYard, LobbyGate,
## LobbyBack, LobbyLeave, LobbyWait, LobbyInvite0 (the first free place), and for a guest in place n: Mute<n>, Remove<n>; a campaign
## room's host also has LobbySaves (the row of his campaigns), LobbySave<run> for each and LobbyNewSave.
## (LobbyCampaign is the campaign room's way into the yard; LobbyYard is gone.)

## (The places a room has: four in a campaign room, eight in an Arena room: Net.room_cap.)
## The medallions' colours, one for each place (cloth dyes: crimson, indigo, olive, purple, ochre, teal, rust, slate).
const RoomUI := preload("res://scripts/ui/room_browser.gd")
const TINTS := [Color(0.62, 0.17, 0.12), Color(0.17, 0.29, 0.58), Color(0.3, 0.44, 0.17), Color(0.45, 0.22, 0.52), Color(0.74, 0.54, 0.16), Color(0.12, 0.44, 0.44), Color(0.72, 0.34, 0.12), Color(0.36, 0.39, 0.44)]
const CARD := Vector2(262, 232)   # (262 wide: four of them and their gaps leave room for the places' scroll bar in a room of four)
const CARD_SMALL := Vector2(262, 176)   # (a room of eight: two rows of these and the talk under them, on a screen 900 high)
## What the screen leaves a room: what the plate takes round the lobby (its margins and frame), the air to keep above and below the plate (the plate is centred on the
## screen; less of it on a short screen), and the least of the places to show (a row, cut) before the room is allowed to be taller than the screen.
const FIT_PLATE := 108.0
const FIT_AIR := 64.0
const FIT_LEAST := 100.0
const SAVE_COINS := 3           # (the friends of a saved campaign shown on its card: a campaign room has places for three besides the host)

var acts := {}
var _compact := false
var _slim := false
var _title: Label
var _grid: GridContainer
var _grid_scroll: ScrollContainer   # (the places scroll between the head and the talk if the screen leaves them too little room: _fit)
var _count: Label
var _cap: Label
var _saves: HBoxContainer        # (the host's campaigns, in a campaign room's lobby)
var _start: Button
var _plan: Label                # (what the room is about to play: a campaign room's bout and how death is dealt with)
var _ready_lbl: Label           # (how many are ready)
var _ready_btn: Button          # (a guest's: ready, or not yet)
var _chat_log: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat_in: LineEdit
var _away := {}                 # id -> the label of a kept place's time left
var _t := 1.0
var _sig := ""
var _shown := {}                # id -> true: who was on the cards (a new one fades in)
var _live := {}                 # id -> {bars, ms}: what the next ping refresh moves

## How good a round trip is, in bars of four (0: not known yet).
static func bars_of(ping: float) -> int:
	if ping < 0.0:
		return 0
	if ping <= 60.0:
		return 4
	if ping <= 110.0:
		return 3
	if ping <= 180.0:
		return 2
	return 1

static func bars_colour(n: int) -> Color:
	if n >= 3:
		return Color(0.5, 0.8, 0.4)
	if n == 2:
		return Color(0.92, 0.72, 0.26)
	if n == 1:
		return Color(0.86, 0.3, 0.24)
	return Color(UIStyle.BRONZE_DARK, 0.6)

static func tint_of(slot: int) -> Color:
	return TINTS[posmod(slot, TINTS.size())]

static func initial_of(who: String) -> String:
	var t := who.strip_edges()
	return t.substr(0, 1).to_upper() if t != "" else "?"

static func ping_text(ping: float) -> String:
	return "—" if ping < 0.0 else "%d ms" % int(roundf(ping))

## The medallion of a place: a coin of cloth colour with the first letter of the name, a gold ring and a crown if he is the host;
## a free place is a dashed ring with a plus in it.
class Medallion extends Control:
	var tint := Color.WHITE
	var letter := ""
	var host := false
	var empty := false
	var k := 1.0   # (its size: the cards of a room of eight are drawn smaller, so that the room is no taller than the screen)
	var _font: Font

	func _init(size_k := 1.0) -> void:
		k = size_k
		custom_minimum_size = Vector2(90, 98) * k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = UIStyle.serif(0, 700)

	func _draw() -> void:
		var r := 37.0 * k
		var c := Vector2(size.x * 0.5, size.y - r - 3.0)
		if empty:
			var n := 18
			for i in n:
				var a := TAU * float(i) / float(n)
				draw_arc(c, r - 1.0, a, a + TAU / float(n) * 0.55, 6, Color(UIStyle.BRONZE_DARK, 0.8), 2.0, true)
			var col := Color(UIStyle.BRONZE, 0.55)
			draw_line(c + Vector2(-12, 0) * k, c + Vector2(12, 0) * k, col, 3.0, true)
			draw_line(c + Vector2(0, -12) * k, c + Vector2(0, 12) * k, col, 3.0, true)
			return
		draw_circle(c, r, tint.darkened(0.4))
		draw_circle(c, r - 3.0, tint)
		draw_arc(c, r - 6.0, PI * 1.05, PI * 1.62, 14, Color(1, 1, 1, 0.24), 2.5, true)   # (the light on a struck coin)
		draw_arc(c, r - 0.5, 0.0, TAU, 48, UIStyle.GOLD if host else UIStyle.BRONZE_DARK.lightened(0.3), 3.5 if host else 2.5, true)
		var fs := roundi(40.0 * k)
		var ts := _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(_font, Vector2(c.x - ts.x * 0.5, c.y + fs * 0.34), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.82))
		if host:
			# A crown on the ring's top: a band and three points.
			var w := 38.0 * k
			var by := c.y - r + 6.0 * k
			var ty := by - 18.0 * k
			var pts := PackedVector2Array([Vector2(c.x - w * 0.5, by), Vector2(c.x - w * 0.5, ty + 4.0 * k), Vector2(c.x - w * 0.25, ty + 10.0 * k), Vector2(c.x, ty), Vector2(c.x + w * 0.25, ty + 10.0 * k), Vector2(c.x + w * 0.5, ty + 4.0 * k), Vector2(c.x + w * 0.5, by)])
			draw_colored_polygon(pts, UIStyle.GOLD)
			draw_polyline(pts + PackedVector2Array([pts[0]]), UIStyle.INK, 1.5, true)
			for p in [pts[1], pts[3], pts[5]]:
				draw_circle(p, 2.6, UIStyle.GOLD_LIGHT)

## A connection's four bars.
class Bars extends Control:
	var level := 0

	func _init() -> void:
		custom_minimum_size = Vector2(24, 18)
		mouse_filter = Control.MOUSE_FILTER_PASS   # (so that its tooltip shows)

	func set_level(n: int) -> void:
		if n != level:
			level = n
			queue_redraw()

	func _draw() -> void:
		var col := LobbyScreen.bars_colour(level)
		for i in 4:
			var h := 6.0 + float(i) * 4.0
			draw_rect(Rect2(float(i) * 6.0, size.y - h, 4.0, h), col if i < level else Color(UIStyle.BRONZE_DARK, 0.5))

## A saved campaign's face: the friends who play it as small coins of their cloth colours (overlapped; one dashed coin while none has
## played it yet), and the bout it has reached in digits. The card for a new campaign is a dashed ring with a plus.
class SaveMark extends Control:
	var names: Array = []
	var stage := 1
	var plus := false
	var _font: Font

	func _init() -> void:
		custom_minimum_size = Vector2(150, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = UIStyle.serif(0, 700)

	func _draw() -> void:
		var r := 19.0
		var cy := size.y * 0.5
		if plus:
			var c0 := Vector2(size.x * 0.5, cy)
			var n := 14
			for i in n:
				var a := TAU * float(i) / float(n)
				draw_arc(c0, r - 1.0, a, a + TAU / float(n) * 0.55, 5, Color(UIStyle.BRONZE_DARK, 0.8), 2.0, true)
			var col := Color(UIStyle.BRONZE, 0.7)
			draw_line(c0 + Vector2(-9, 0), c0 + Vector2(9, 0), col, 3.0, true)
			draw_line(c0 + Vector2(0, -9), c0 + Vector2(0, 9), col, 3.0, true)
			return
		var shown := names.slice(maxi(0, names.size() - LobbyScreen.SAVE_COINS))
		if shown.is_empty():
			var c1 := Vector2(r + 3.0, cy)
			for i in 14:
				var a := TAU * float(i) / 14.0
				draw_arc(c1, r - 1.0, a, a + TAU / 14.0 * 0.55, 5, Color(UIStyle.BRONZE_DARK, 0.8), 2.0, true)
		for i in shown.size():
			var who := String(shown[i])
			var c := Vector2(r + 3.0 + float(i) * r * 1.6, cy)   # (overlapped, a letter of each still whole)
			var tint := LobbyScreen.tint_of(absi(hash(who)))
			draw_circle(c, r, tint.darkened(0.4))
			draw_circle(c, r - 2.0, tint)
			draw_arc(c, r - 0.5, 0.0, TAU, 32, UIStyle.BRONZE_DARK.lightened(0.3), 2.0, true)
			var fs := 22
			var letter := LobbyScreen.initial_of(who)
			var ts := _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string(_font, Vector2(c.x - ts.x * 0.5, c.y + fs * 0.34), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.82))
		var fs2 := 28
		var digits := str(stage)
		var ds := _font.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2)
		draw_string(_font, Vector2(size.x - ds.x - 4.0, cy + fs2 * 0.34), digits, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, UIStyle.GOLD_LIGHT)

func _init(acts_ := {}) -> void:
	acts = acts_
	name = "Lobby"

func _ready() -> void:
	var canvas := get_viewport_rect().size
	_slim = canvas.x < 1200.0
	_compact = _slim or canvas.y < 760.0
	add_theme_constant_override("separation", 6 if _compact else 12)
	var arena := Net.room_kind == Net.KIND_ARENA
	var host := Net.is_host()
	var list := Net.room_list()
	var host_name := ""
	for r in list:
		if r.host:
			host_name = String(r.name)
	# The head: whose room it is, what it is for, how many are in it.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10 if _compact else 18)
	add_child(head)
	head.add_child(RoomUI.mark("arena" if arena else "shield", 29 if _compact else 40))
	_title = UIStyle.title(_title_of(arena, host_name), 27 if _compact else 37)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_title)
	head.add_child(_kind_chip(arena))
	head.add_child(RoomUI.mark("people", 21 if _compact else 25))
	_count = Label.new()
	_count.add_theme_font_override("font", UIStyle.serif(2, 700))
	_count.add_theme_font_size_override("font_size", 22)
	_count.add_theme_color_override("font_color", UIStyle.GOLD)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_count)
	_ready_lbl = UIStyle.label("", 16 if _compact else 19, Color("a6d380"))
	_ready_lbl.name = "LobbyReadyCount"
	_ready_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF   # (a label that may wrap asks the row for no width at all, and "1 of 8 ready" came down the screen a letter a line)
	_ready_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_ready_lbl)
	_plan = UIStyle.label("", 15, UIStyle.MUTED)
	_plan.name = "LobbyPlan"
	_plan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_plan)
	var number_row := _number_row()
	if number_row != null:
		add_child(number_row)
	# The eight places.
	_grid = GridContainer.new()
	_grid.columns = 4 if canvas.x >= 990 else (3 if canvas.x >= 810 else 2)
	_grid.add_theme_constant_override("h_separation", 8 if _slim else 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_scroll = ScrollContainer.new()
	_grid_scroll.name = "LobbyPlaces"
	_grid_scroll.follow_focus = true
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_grid_scroll.add_child(_grid)
	add_child(_grid_scroll)
	# The host's campaigns, one for each group of friends he plays with (the lobby before the campaign, not the pause menu's room).
	if host and not arena and not bool(acts.get("overlay", false)):
		add_child(_saves_row())
	# What is said in the room.
	add_child(_chat_panel())
	# The buttons.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8 if _compact else 14)
	add_child(bar)
	var first := _build_bar(bar, arena, host)
	_sig = _signature(list)
	_rebuild(list)
	_refresh_lines(list)
	_fit()
	_fit.call_deferred()
	if first != null:
		# A room change can remove this lobby before the frame ends.
		(func():
			if is_instance_valid(first) and first.is_inside_tree():
				first.grab_focus()).call_deferred()

## The room's number (a Steam room has one), for whoever is in it to give a friend, and its password beside it for its host if it has one: what a friend types to come in, with the password
## (user, #432: "a player who opens a room gets a number that the other player types, and a password if there is one"). A button copies the number.
func _number_row() -> Control:
	var n := Net.room_number()
	if n <= 0:
		return null
	var row := HBoxContainer.new()
	row.name = "LobbyNumberRow"
	row.add_theme_constant_override("separation", 8 if _compact else 14)
	row.add_child(RoomUI.mark("steam", 19 if _compact else 24))
	row.add_child(_row_word("Room number", "LobbyNumberWord"))
	row.add_child(_row_figure(Net.number_text(n), "LobbyNumber", 19 if _compact else 24))
	var copy := RoomUI.action("Copy", "copy", func(): pass, false, _compact)
	copy.name = "LobbyNumberCopy"
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(str(n))
		copy.text = Loc.t("Copied")
		get_tree().create_timer(1.6).timeout.connect(copy.set_text.bind(Loc.t("Copy"))))
	row.add_child(copy)
	if Net.is_host() and Net.room_password != "":
		row.add_child(RoomUI.mark("lock", 17 if _compact else 23))
		row.add_child(_row_word("Password", "LobbyPasswordWord"))
		row.add_child(_row_figure(Net.room_password, "LobbyPassword", 18))
	if Net.is_host() and Net.transport == "steam":
		row.add_child(_spacer())
		row.add_child(_visibility_box())
	return row

## A word of the number's row (it may not wrap: a label that may asks its row for no width at all).
func _row_word(text: String, node_name: String) -> Label:
	var l := UIStyle.label(text, 15, UIStyle.MUTED)
	l.name = node_name
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## The number, or the password, of the number's row, in gold.
func _row_figure(text: String, node_name: String, size: int) -> Label:
	var l := Label.new()
	l.name = node_name
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if node_name == "LobbyPassword":
		l.custom_minimum_size.x = 84 if _compact else 144
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = text
	l.add_theme_font_override("font", UIStyle.body("bold") if node_name == "LobbyPassword" else UIStyle.serif(2, 700))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.GOLD)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## Whether the cards are the small ones: the places are eight (an Arena room), not four.
static func small_cards() -> bool:
	return Net.room_cap() > 4

## The room is never taller than the screen it is on: what is above the places and below them is kept, and the places scroll between them if there is not room for
## all (the phrases of the talk in a longer language, a campaign host's row of saves, a window made small by the UI scale). It was 1038 high on a screen 900 high, and its
## buttons below the edge.
func _fit() -> void:
	if _grid_scroll == null or not is_inside_tree():
		return
	var screen_h := get_viewport_rect().size.y
	var room := screen_h - clampf(screen_h * 0.07, 12.0, FIT_AIR) - FIT_PLATE
	var others := 0.0
	var shown := 0
	for c in get_children():
		if c == _grid_scroll or not (c is Control) or not (c as Control).visible:
			continue
		others += (c as Control).get_combined_minimum_size().y
		shown += 1
	others += float(get_theme_constant("separation")) * float(shown)   # (a gap under each of the others, and the one above the places)
	var want := _grid.get_combined_minimum_size().y
	_grid_scroll.custom_minimum_size.y = clampf(room - others, minf(want, FIT_LEAST), want)

## Whose room it is, by what it is for.
static func _title_of(arena: bool, host_name: String) -> String:
	return (Loc.t("%s's arena") if arena else Loc.t("%s's party")) % host_name

## What the room is for, as a badge at the head of the screen.
func _kind_chip(arena: bool) -> Control:
	var chip := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.2, 0.14, 0.05, 0.9) if arena else Color(0.3, 0.08, 0.06, 0.9)
	s.border_color = UIStyle.GOLD
	s.set_border_width_all(1)
	s.border_width_left = 4
	s.set_corner_radius_all(3)
	s.content_margin_left = 16; s.content_margin_right = 16; s.content_margin_top = 8; s.content_margin_bottom = 8
	chip.add_theme_stylebox_override("panel", s)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.name = "KindChip"
	var k := Label.new()
	k.text = (Loc.t("Arena") if arena else Loc.t("Campaign")).to_upper()
	k.add_theme_font_override("font", UIStyle.serif(2, 700))
	k.add_theme_font_size_override("font_size", 17)
	k.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	chip.add_child(k)
	return chip

## One of the screen's big buttons: the title screen's plates (the one to press gilded).
func _action(text: String, cb: Callable, button_name: String, primary: bool) -> Button:
	var icons := {"LobbyEnter": "door", "LobbyGate": "door", "LobbyCampaign": "shield",
		"LobbyReady": "check", "LobbyBack": "back", "LobbyLeave": "exit"}
	var b := RoomUI.action(text, icons[button_name], cb, primary, _compact)
	b.text = Loc.t(text).to_upper()
	b.name = button_name
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2((218 if primary else 160) if _compact else (335 if primary else 248), 41 if _compact else 56)
	b.size_flags_horizontal = Control.SIZE_FILL
	return b

func _spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s

## The row of buttons under the cards, by who he is and where: the host opens the yard (or starts the campaign), a guest waits,
## and over a game it is the way back or on to the gate. The one to press is returned (it has the focus).
func _build_bar(bar: HBoxContainer, arena: bool, host: bool) -> Button:
	var first: Button = null
	var over := bool(acts.get("overlay", false))
	var in_yard := bool(acts.get("in_yard", false))
	if over:
		# Over the game (the pause menu's "The room"): the yard has its own way back at the top of the screen.
		if host and in_yard and acts.has("gate"):
			first = _action("Go to the gate", acts.gate, "LobbyGate", true)
		elif not in_yard:
			first = _action("Back to the fight", acts.get("back", func(): pass), "LobbyBack", true)
		if first != null:
			bar.add_child(first)
	elif host:
		if arena:
			first = _action("Enter the yard", acts.enter, "LobbyEnter", true)
			bar.add_child(first)
		else:
			first = _campaign_bar(bar)
	else:
		var wait := Label.new()
		wait.text = Loc.t("Waiting for the host...")
		wait.name = "LobbyWait"
		wait.add_theme_font_override("font", UIStyle.serif(2, 700))
		wait.add_theme_font_size_override("font_size", 16 if _compact else 20)
		wait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wait.add_theme_color_override("font_color", UIStyle.GOLD)
		wait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_child(wait)
		var tw := wait.create_tween().set_loops()
		tw.tween_property(wait, "modulate:a", 0.4, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(wait, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
		_ready_btn = _action("I'm ready", func(): Net.set_ready(not Net.my_ready), "LobbyReady", false)
		_ready_btn.custom_minimum_size.x = 220
		bar.add_child(_ready_btn)
	if host and Net.transport == "steam" and Net.room_number() <= 0:
		bar.add_child(_visibility_box())
	var leave := _action("Close the room" if host else "Leave the room", acts.get("leave", func(): pass), "LobbyLeave", false)
	bar.add_child(leave)
	bar.move_child(leave, 0)
	var gap := _spacer()
	bar.add_child(gap)
	bar.move_child(gap, 1)
	return first

## Who can find the room, for the host of a Steam room: everyone (the list of public rooms), his Steam friends, or only those he invites. Changed at once.
func _visibility_box() -> Control:
	var box := HBoxContainer.new()
	box.name = "LobbyVisibilityBox"
	box.add_theme_constant_override("separation", 8)
	var l := UIStyle.label("Who can find this room", 14, UIStyle.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF   # (a label that may wrap asks its row for no width at all: the Steam host's bar had this line a letter to a line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.visible = not _compact
	box.add_child(l)
	var ob := OptionButton.new()
	ob.name = "LobbyVisibility"
	var order := [Net.VIS_PUBLIC, Net.VIS_FRIENDS, Net.VIS_PRIVATE]
	for t in ["Public (listed for everyone)", "Friends only", "Invite only"]:
		ob.add_item(Loc.t(t))
	ob.select(maxi(0, order.find(Net.room_visibility)))
	ob.item_selected.connect(func(i): Net.set_room_visibility(order[i]))
	ob.tooltip_text = l.text
	_selector(ob, 218 if _compact else 275)
	box.add_child(ob)
	return box

func _selector(ob: OptionButton, w: int) -> void:
	ob.custom_minimum_size = Vector2(w, 40 if _compact else 48)
	ob.fit_to_longest_item = false
	ob.clip_text = true
	ob.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	StationKit.shrink(ob, 15 if _compact else 18, 9, 6)

func _campaign_bar(bar: HBoxContainer) -> Button:
	var cs := int(Save.get_value("coop_stage", 1))
	if cs <= 1:
		var mo := OptionButton.new()
		for m in ["legionary", "ironman"]:
			mo.add_item(Loc.t(String(CampaignRun.MODES[m].name)))
		mo.select(1 if CampaignRun.mode(true) == "ironman" else 0)
		mo.tooltip_text = "%s\n%s" % [Loc.t(String(CampaignRun.MODES.legionary.desc)), Loc.t(String(CampaignRun.MODES.ironman.desc))]
		mo.item_selected.connect(func(i):
			CampaignRun.begin(["legionary", "ironman"][i], true)
			Net.set_plan({"st": cs, "md": CampaignRun.mode(true)}))
		_selector(mo, 138 if _compact else 174)
		mo.name = "LobbyDeath"
		bar.add_child(mo)
	var enter: Callable = acts.enter
	if cs == 1 and int(Save.get_value("coop_lap", 1)) == 1 and not Save.data.has("coop_evolution"):
		var rules := preload("res://scripts/ui/menu_page.gd").campaign_rules(true)
		_selector(rules, 145 if _compact else 198)
		bar.add_child(rules)
		enter = func():
			if not Save.data.has("coop_evolution"):
				Save.new_rules(rules.selected == 0, true)
			acts.enter.call()
	_start = _action("Begin the campaign" if cs <= 1 else "Continue the campaign", enter, "LobbyCampaign", true)
	bar.add_child(_start)
	_cap = Label.new()
	_cap.text = Loc.t("%d at most") % Net.CAMPAIGN_PLAYERS
	_cap.add_theme_font_size_override("font_size", 16)
	_cap.add_theme_color_override("font_color", Color(1, 0.62, 0.5))
	_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cap.visible = false
	bar.add_child(_cap)
	return _start

## The row of the host's campaigns: a scrolling strip, one card for each (filled by _fill_saves).
func _saves_row() -> Control:
	var sc := ScrollContainer.new()
	sc.name = "LobbySaves"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 70 if _compact else 92)
	sc.follow_focus = true
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_saves = HBoxContainer.new()
	_saves.add_theme_constant_override("separation", 12)
	sc.add_child(_saves)
	return sc

## One card for each campaign kept (the open one ringed in gold: its friends are those in the room now, and those who have played it
## before) and a plus for a campaign of a new group. A card opens its campaign for the room.
func _fill_saves(list: Array) -> void:
	if _saves == null:
		return
	for c in _saves.get_children():
		c.queue_free()
		_saves.remove_child(c)
	var here := []
	for r in list:
		if not r.host:
			here.append(String(r.name))
	var open_card: Control = null
	for sv in Save.coop_slots():
		var names: Array = (sv.members as Array).duplicate()
		if bool(sv.active):
			for n in here:
				if not names.has(n):
					names.append(n)
		var card := _save_card(int(sv.run), names, int(sv.stage), bool(sv.active))
		_saves.add_child(card)
		if bool(sv.active):
			open_card = card
	var nb := _save_button("LobbyNewSave", _card_style("guest"), func(): _act("new_slot"))
	nb.tooltip_text = Loc.t("Begin a new run")
	nb.accessibility_name = nb.tooltip_text
	var pm := SaveMark.new()
	pm.plus = true
	_in_button(nb, pm)
	_saves.add_child(nb)
	var legend := StationKit.kicker("Begin a new run", UIStyle.BRONZE, 14 if _compact else 16)
	legend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_saves.add_child(legend)
	if open_card != null:
		_show_card.call_deferred(open_card)

## The strip scrolled to the card of the campaign that is open (the strip is laid out a frame after it is filled).
func _show_card(card: Control) -> void:
	if is_instance_valid(card) and card.get_parent() != null and card.get_parent().get_parent() is ScrollContainer:
		(card.get_parent().get_parent() as ScrollContainer).ensure_control_visible(card)

func _save_card(run: int, names: Array, stage: int, active: bool) -> Button:
	var b := _save_button("LobbySave%d" % run, _card_style("host" if active else "guest"), func(): _act("slot", run))
	var mk := SaveMark.new()
	mk.names = names
	mk.stage = stage
	_in_button(b, mk)
	b.tooltip_text = ", ".join(PackedStringArray(names))
	b.accessibility_name = (Loc.t("The co-op campaign · bout %d (all of you)") % stage) + " · " + b.tooltip_text
	return b

func _save_button(button_name: String, base: StyleBoxFlat, cb: Callable) -> Button:
	var b := Button.new()
	b.name = button_name
	b.custom_minimum_size = Vector2(176, 56 if _compact else 80)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, base)
	for st in ["hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, _card_style("free_hover"))
	b.pressed.connect(cb)
	return b

func _in_button(b: Button, mk: Control) -> void:
	mk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mk.offset_left = 12
	mk.offset_right = -12
	b.add_child(mk)

## The menu's doing named `what`, with its arguments (nothing happens if the menu has none).
func _act(what: String, arg = null) -> void:
	var cb = acts.get(what)
	if cb is Callable and (cb as Callable).is_valid():
		if arg == null:
			(cb as Callable).call()
		else:
			(cb as Callable).call(arg)

func _small_button(text: String, cb: Callable) -> Button:
	var b := UIStyle.button(text, cb)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UIStyle.body("bold"))
	b.add_theme_font_size_override("font_size", 13 if _compact else 16)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var base: StyleBox = UIStyle.theme().get_stylebox(st, "Button")
		var sm := base.duplicate()
		if sm is StyleBoxFlat:
			sm.content_margin_left = 7
			sm.content_margin_right = 7
			sm.content_margin_top = 4
			sm.content_margin_bottom = 4
		b.add_theme_stylebox_override(st, sm)
	return b

## What the cards show, in a line: who is there, in what order, and what room it is (so that a change is noticed).
func _signature(list: Array) -> String:
	return "%s|%s|%s" % [Net.room_kind, Net.campaign_full(), str(list.map(func(r): return [r.id, r.name, r.ready, r.kit, r.away]))]

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.25:
		return
	_t = 0.0
	if Net.is_host() and Net.room_kind == Net.KIND_CAMPAIGN:
		# (A campaign room tells its guests what it is about to play: the bout and how a fall is dealt with.)
		Net.set_plan({"st": int(Save.get_value("coop_stage", 1)), "md": CampaignRun.mode(true)})
	var list := Net.room_list()
	var sig := _signature(list)
	if sig != _sig:
		_sig = sig
		_rebuild(list)
	else:
		_update_pings(list)
	_refresh_lines(list)
	_fit()

## The eight places, again: those who are in the room, then the places kept for friends to come.
func _rebuild(list: Array) -> void:
	for c in _grid.get_children():
		c.queue_free()
		_grid.remove_child(c)
	_live.clear()
	_away.clear()
	var now := {}
	var free := 0
	var slots := Net.room_cap()
	for i in slots:
		var card: Control
		if i < list.size():
			var r: Dictionary = list[i]
			card = _card(i, r)
			now[int(r.id)] = true
			if not _shown.is_empty() and not _shown.has(int(r.id)):
				# A friend who has just come in: his card comes up, and a tick tells the host who is not looking.
				card.modulate.a = 0.0
				card.create_tween().tween_property(card, "modulate:a", 1.0, 0.35)
				if not r.you:
					Sfx.ui("tick", 0.6)
		else:
			card = _free_card(free)
			free += 1
		if _slim:
			card.custom_minimum_size = Vector2(181, 96)
		elif _compact:
			card.custom_minimum_size.x = 210
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(card)
	_shown = now
	_fill_saves(list)
	_count.text = "%d / %d" % [list.size(), slots]
	for r in list:
		if r.host:
			_title.text = _title_of(Net.room_kind == Net.KIND_ARENA, String(r.name))   # (a guest learns the host's name from the first roster)
	if _cap != null:
		var full := Net.campaign_full()
		_cap.visible = full
		if _start != null:
			_start.disabled = full
			_start.tooltip_text = String(acts.get("cap_text", Callable()).call()) if full and acts.get("cap_text") is Callable else ""

func _card_style(kind: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(4)
	s.set_border_width_all(1)
	match kind:
		"host":
			s.bg_color = Color(0.18, 0.125, 0.06, 0.93)
			s.border_color = UIStyle.GOLD
			s.set_border_width_all(2)
		"you":
			s.bg_color = Color(0.145, 0.108, 0.07, 0.93)
			s.border_color = UIStyle.BRONZE
		"free":
			s.bg_color = Color(0.05, 0.04, 0.03, 0.4)
			s.border_color = Color(UIStyle.BRONZE_DARK, 0.45)
		"free_hover":
			s.bg_color = Color(0.1, 0.075, 0.045, 0.6)
			s.border_color = UIStyle.GOLD
		_:
			s.bg_color = Color(0.11, 0.085, 0.06, 0.93)
			s.border_color = UIStyle.BRONZE_DARK
	s.content_margin_left = 6 if _slim else 12
	s.content_margin_right = s.content_margin_left
	s.content_margin_top = 4 if _slim else (5 if small_cards() else 8)
	s.content_margin_bottom = s.content_margin_top
	return s

## A place not taken: a dashed ring. To the host it is a button that gives a friend the way in: the address on this network,
## copied (the first free place shows it), or Steam's invite window.
func _free_card(n: int) -> Control:
	var steam := Net.transport == "steam"
	var addrs := [] if steam else Net.lan_addresses()
	var can := Net.is_host() and (steam or not addrs.is_empty())
	var caption := ""
	if can:
		caption = Loc.t("Invite") if steam else (String(addrs[0]) if n == 0 else Loc.t("Copy"))
	var holder: Control
	if can:
		var b := Button.new()
		b.name = "LobbyInvite%d" % n
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = caption
		b.tooltip_text = Loc.t("Invite") if steam else "%s · %s" % [Loc.t("Copy"), addrs[0]]
		b.custom_minimum_size = CARD_SMALL if small_cards() else CARD
		for st in ["normal", "disabled"]:
			b.add_theme_stylebox_override(st, _card_style("free"))
		for st in ["hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, _card_style("free_hover"))
		holder = b
	else:
		var p := PanelContainer.new()
		p.custom_minimum_size = CARD_SMALL if small_cards() else CARD
		p.add_theme_stylebox_override("panel", _card_style("free"))
		holder = p
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3 if small_cards() else 6)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	if can:
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_top = 4 if _slim else (14 if small_cards() else 29)
	holder.add_child(col)
	var med := Medallion.new(0.5 if _slim else (0.8 if small_cards() else 1.0))
	med.empty = true
	med.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(med)
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_override("font", UIStyle.serif(2, 700))
	cap.add_theme_font_size_override("font_size", 15 if _slim else 17)
	cap.add_theme_color_override("font_color", UIStyle.GOLD)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.custom_minimum_size = Vector2(0, 24)
	if can:
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(RoomUI.mark("invite" if steam else "copy", 18))
		line.add_child(cap)
		col.add_child(line)
	else:
		col.add_child(cap)
	if can:
		(holder as Button).pressed.connect(func():
			if steam:
				Net.invite_friends()
				return
			DisplayServer.clipboard_set(String(addrs[0]))
			cap.text = Loc.t("Copied")
			get_tree().create_timer(1.6).timeout.connect(cap.set_text.bind(caption)))
	return holder

## At large UI scale the name and equipment sit alongside a smaller portrait.
## The entire place, including its actions, fits the minimum scroll viewport.
func _identity(col: VBoxContainer, i: int, who: String, host: bool) -> VBoxContainer:
	var portrait: BoxContainer = col
	var labels := col
	if _slim:
		portrait = HBoxContainer.new()
		col.add_child(portrait)
		labels = VBoxContainer.new()
		labels.add_theme_constant_override("separation", 0)
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var med := Medallion.new(0.38 if _slim else (0.8 if small_cards() else 1.0))
	med.tint = tint_of(i)
	med.letter = initial_of(who)
	med.host = host
	med.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.add_child(med)
	if _slim:
		portrait.add_child(labels)
	var nl := Label.new()
	nl.text = who
	nl.add_theme_font_override("font", UIStyle.serif(1, 700))
	nl.add_theme_font_size_override("font_size", 16 if _slim else 21)
	nl.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if host else UIStyle.TEXT)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.custom_minimum_size = Vector2(72 if _slim else 120, 0)
	nl.tooltip_text = who
	labels.add_child(nl)
	return labels

func _card(i: int, r: Dictionary) -> Control:
	if bool(r.get("away", false)):
		return _away_card(i, r)
	var who := String(r.name)
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SMALL if small_cards() else CARD
	card.name = "Slot%d" % i
	var frame := _card_style("host" if r.host else ("you" if r.you else "guest"))
	var accent := UIStyle.GOLD if r.host else (Color("95b86d") if r.ready else tint_of(i))
	if r.ready and not r.host:
		frame.border_color = Color("71894e")
	frame.border_width_top = 3
	card.add_theme_stylebox_override("panel", frame)
	var wash := Control.new()
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(wash)
	UIStyle.gradient(wash, [Color(accent, 0.15), Color(accent, 0.0)], [0.0, 0.82], true)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1 if _slim or small_cards() else 4)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	card.add_child(col)
	var labels := _identity(col, i, who, bool(r.host))
	var status: BoxContainer = col
	if _slim:
		status = HBoxContainer.new()
		status.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(status)
	var role := PackedStringArray()
	if r.host:
		role.append(Loc.t("HOST"))
	if r.you:
		role.append(Loc.t("YOU"))
	var ready_now: bool = bool(r.get("ready", false)) and not bool(r.host)
	if ready_now:
		role.append(Loc.t("READY"))
	var rl := UIStyle.label(" · ".join(role), 12 if _compact else 14, Color(0.5, 0.8, 0.4) if ready_now else Color(UIStyle.BRONZE, 0.9))
	rl.autowrap_mode = TextServer.AUTOWRAP_OFF
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.custom_minimum_size = Vector2(0, 16)
	rl.clip_text = _slim
	if _slim and not role.is_empty():
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rl.tooltip_text = rl.text
	status.add_child(rl)
	var kt := kit_text(r.get("kit", []))
	var kl := UIStyle.label(kt, 12 if _compact else 14, UIStyle.MUTED)
	kl.name = "Kit%d" % i
	kl.autowrap_mode = TextServer.AUTOWRAP_OFF
	kl.clip_text = true
	kl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.custom_minimum_size = Vector2(0, 16)
	kl.tooltip_text = kt
	labels.add_child(kl)
	if not r.host:
		var sig := HBoxContainer.new()
		sig.alignment = BoxContainer.ALIGNMENT_CENTER
		sig.add_theme_constant_override("separation", 8)
		status.add_child(sig)
		var bars := Bars.new()
		bars.tooltip_text = Loc.t("The round trip to the host: under 60 ms is smooth, over 180 ms will feel late.")
		sig.add_child(bars)
		var ms := UIStyle.label("", 13, UIStyle.MUTED)
		ms.autowrap_mode = TextServer.AUTOWRAP_OFF
		sig.add_child(ms)
		_live[int(r.id)] = {"bars": bars, "ms": ms}
		_set_ping(int(r.id), float(r.ping))
	if not r.you:
		# Mute (his voice not played here) for everyone, and Remove for the host.
		var btns := HBoxContainer.new()
		btns.alignment = BoxContainer.ALIGNMENT_CENTER
		btns.add_theme_constant_override("separation", 4 if _slim else 8)
		col.add_child(btns)
		var pid := int(r.id)
		var mb := _small_button(Loc.t("Unmute") if VoiceChat.muted.has(pid) else Loc.t("Mute"), func(): pass)
		mb.icon = UIStyle.glyph("mic" if VoiceChat.muted.has(pid) else "mute", 14)
		mb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mb.custom_minimum_size.x = 72 if _slim else 82
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.name = "Mute%d" % i
		mb.tooltip_text = Loc.t("Stop hearing this player's voice (only for you)")
		mb.pressed.connect(func():
			if VoiceChat.muted.has(pid):
				VoiceChat.muted.erase(pid)
			else:
				VoiceChat.muted[pid] = true
			mb.icon = UIStyle.glyph("mic" if VoiceChat.muted.has(pid) else "mute", 14)
			mb.text = Loc.t("Unmute") if VoiceChat.muted.has(pid) else Loc.t("Mute"))
		btns.add_child(mb)
		if Net.is_host():
			var kb := _small_button(Loc.t("Remove"), func(): pass)
			kb.name = "Remove%d" % i
			kb.icon = UIStyle.glyph("exit", 14)
			kb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			kb.custom_minimum_size.x = 72 if _slim else 82
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.tooltip_text = Loc.t("Send this player out of the room: they cannot come back until you open a new one")
			kb.pressed.connect(func():
				if not kb.has_meta("armed"):
					kb.set_meta("armed", true)
					kb.text = Loc.t("Sure?")
					kb.icon = UIStyle.glyph("check", 14)
					kb.add_theme_color_override("font_color", Color("ffc19c"))
					return
				Net.kick(pid))
			btns.add_child(kb)
	return card

## What a man carries, in a line: his weapons and his armour.
static func kit_text(kit) -> String:
	if not (kit is Array) or kit.size() < 3:
		return ""
	var parts := PackedStringArray()
	for i in 2:
		var n := String(kit[i])
		if n != "":
			parts.append(Loc.t(n))
	var a := int(kit[2])
	if a > 0:
		parts.append((Loc.t("%d pieces of armour") % a) if a != 1 else Loc.t("1 piece of armour"))
	return " · ".join(parts)

## "1:48": seconds as minutes and seconds.
static func clock_text(sec: float) -> String:
	var n := maxi(0, int(ceilf(sec)))
	return "%d:%02d" % [n / 60, n % 60]

## A place kept for a friend whose line dropped: his name, that he is coming back and for how long, and to the host a button to give the place up.
func _away_card(i: int, r: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SMALL if small_cards() else CARD
	card.name = "Slot%d" % i
	card.modulate.a = 0.75
	card.add_theme_stylebox_override("panel", _card_style("free_hover"))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1 if _slim or small_cards() else 4)
	card.add_child(col)
	var labels := _identity(col, i, String(r.name), false)
	var al := UIStyle.label(Loc.t("Connection lost: the place is kept"), 12, Color(0.92, 0.72, 0.26))
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(al)
	var tl := UIStyle.label(clock_text(float(r.get("left", 0.0))), 18, UIStyle.GOLD)
	tl.name = "Away%d" % i
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labels.add_child(tl)
	_away[int(r.id)] = tl
	if Net.is_host() and String(r.get("token", "")) != "":
		var token := String(r.token)
		var fb := _small_button(Loc.t("Give the place up"), func():
			Net.seats.drop(token)
			Net.send_roster())
		fb.name = "FreeSeat%d" % i
		fb.icon = UIStyle.glyph("exit", 14)
		fb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(fb)
		col.add_child(row)
	return card

## The room's lines that change without a card changing: how many are ready, the plan, the ready button, the time a kept place has left.
func _refresh_lines(list: Array) -> void:
	var here := 0
	var ready := 0
	for r in list:
		if bool(r.get("away", false)):
			var w = _away.get(int(r.id))
			if w != null and is_instance_valid(w):
				(w as Label).text = clock_text(float(r.get("left", 0.0)))
			continue
		here += 1
		if bool(r.get("ready", false)):
			ready += 1
	if _ready_lbl != null:
		_ready_lbl.text = (Loc.t("%d of %d ready") % [ready, here]) if here > 1 else ""
	if _plan != null:
		_plan.text = _plan_text()
		_plan.visible = _plan.text != ""
	if _ready_btn != null:
		_ready_btn.text = Loc.t("Not ready") if Net.my_ready else Loc.t("I'm ready")

## What the room is about to play, for a campaign room: the bout the party is at and how a fall is dealt with.
func _plan_text() -> String:
	var pl: Dictionary = Net.room_plan
	if Net.room_kind != Net.KIND_CAMPAIGN or pl.is_empty():
		return ""
	var md := String(pl.get("md", ""))
	var mode_name := Loc.t(String(CampaignRun.MODES[md].name)) if CampaignRun.MODES.has(md) else ""
	return Loc.t("Campaign · bout %d · %s") % [int(pl.get("st", 1)), mode_name]

## The waiting room's talk: the last lines, a line to type, and the quick phrases.
func _chat_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.name = "LobbyChat"
	_chat_scroll = ScrollContainer.new()
	var talk := HBoxContainer.new()
	talk.add_theme_constant_override("separation", 12)
	box.add_child(talk)
	_chat_scroll.custom_minimum_size = Vector2(0, 44 if _compact else (62 if small_cards() else 74))
	_chat_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_scroll.size_flags_stretch_ratio = 1.4
	_chat_scroll.add_theme_stylebox_override("panel", StationKit.plate(UIStyle.BRONZE_DARK, 1, 8, 2, Color("140f0ca8")))
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chat_log = VBoxContainer.new()
	_chat_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_log.add_theme_constant_override("separation", 2)
	_chat_scroll.add_child(_chat_log)
	talk.add_child(_chat_scroll)
	_chat_in = LineEdit.new()
	_chat_in.name = "LobbyChatIn"
	_chat_in.placeholder_text = Loc.t("Say something to the room")
	_chat_in.max_length = LobbyChat.MAX_LEN
	_chat_in.text_submitted.connect(func(t):
		var c := LobbyChat.clean_text(t)
		if c != "":
			Net.say({"t": c})
		_chat_in.clear())
	_chat_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_in.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	talk.add_child(RoomUI.field(_chat_in, "chat", _compact))
	var phrases := HBoxContainer.new()
	phrases.add_theme_constant_override("separation", 6)
	var strip := ScrollContainer.new()
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	strip.custom_minimum_size.y = 42 if _compact else 47
	strip.follow_focus = true
	strip.add_child(phrases)
	for i in LobbyChat.PHRASES.size():
		var q := i
		var b := _small_button(Loc.t(LobbyChat.PHRASES[i]), func(): Net.say({"q": q}))
		b.name = "LobbyPhrase%d" % i
		phrases.add_child(b)
	box.add_child(strip)
	for e in Net.chat_log:
		_chat_line(e)
	Net.chat_received.connect(_chat_line)
	return box

func _chat_line(e: Dictionary) -> void:
	if _chat_log == null or not is_instance_valid(_chat_log) or VoiceChat.muted.has(int(e.get("from", 0))):
		return
	var l := Label.new()
	l.text = "%s: %s" % [String(e.get("name", "")), LobbyChat.text_of(e)]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 14 if _compact else 17)
	_chat_log.add_child(l)
	while _chat_log.get_child_count() > 40:
		var old := _chat_log.get_child(0)
		_chat_log.remove_child(old)
		old.queue_free()
	_scroll_chat.call_deferred()

func _scroll_chat() -> void:
	if not is_inside_tree() or _chat_scroll == null or not is_instance_valid(_chat_scroll):
		return   # (a screen that was drawn again meanwhile has gone from the tree)
	await get_tree().process_frame
	if is_inside_tree() and is_instance_valid(_chat_scroll):
		_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)

func _set_ping(id: int, ping: float) -> void:
	var w: Dictionary = _live.get(id, {})
	if w.is_empty():
		return
	var n := bars_of(ping)
	(w.bars as Bars).set_level(n)
	(w.ms as Label).text = ping_text(ping)
	(w.ms as Label).add_theme_color_override("font_color", bars_colour(n) if n > 0 else UIStyle.MUTED)

func _update_pings(list: Array) -> void:
	for r in list:
		_set_ping(int(r.id), float(r.ping))
