extends Control
## Campaign results. Keep the arena visible beside the short account of the bout.
## Both views share the same feedback, practice and continue controls.

const PAPER := Color("fff1d7")
const CAPTION := Color("d0c1a9")
const RULE := Color("edc38459")
const COLUMN := 626

func build(info: Dictionary, rep: Dictionary, me: String, practice: VBoxContainer, verdict: Control, go: Button) -> void:
	name = "BoutSummary"
	size_flags_vertical = SIZE_EXPAND_FILL
	var compact := get_viewport_rect().size.y < 810 or get_viewport_rect().size.x < 1360
	# Bright arenas still need contrast behind the feedback and practice links.
	UIStyle.gradient(self, [Color("0b080700"), Color("0b0807dd")], [0.60, 1.0], true)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(margins)
	for side in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + side, 32 if compact else 76)
	margins.add_theme_constant_override("margin_top", 22 if compact else 70)
	margins.add_theme_constant_override("margin_bottom", 22 if compact else 42)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12 if compact else 20)
	margins.add_child(page)
	var head := _row(page, 14)
	var crest := _icon("laurel" if rep.get("won", false) else "skull", 32)
	crest.name = "ResultCrest"
	head.add_child(crest)
	var title := _line(Loc.t("Campaign"), 28, PAPER)
	title.add_theme_font_override("font", UIStyle.serif(2))
	head.add_child(title)

	var book := _link("FullReport", "Full report")
	var back := _link("CloseReport", "Back")
	var overview := ScrollContainer.new()
	overview.name = "ReportOverview"
	overview.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overview.size_flags_vertical = SIZE_EXPAND_FILL
	overview.follow_focus = true
	page.add_child(overview)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = minf(COLUMN, get_viewport_rect().size.x - 88)
	column.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.size_flags_vertical = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	overview.add_child(column)
	if not compact:
		var gap := Control.new()
		gap.custom_minimum_size.y = 28
		column.add_child(gap)
	_summary(column, info, rep, me)
	var more := _row(column, 12)
	more.add_child(_icon("scroll", 27))
	more.add_child(book)
	more.add_child(_icon("chev", 17))

	# Construct the detailed report once, on demand, so the medals and bars
	# play when the player actually opens it. Keep its scroll position on return.
	var detail := _detail(page, back)
	book.pressed.connect(func():
		var focused := book.has_focus() and StationKit.keys_on
		overview.hide()
		detail.show()
		if not detail.find_child("ReportDetails", true, false):
			var stats := ReportScreen.new(rep, me)
			stats.name = "ReportDetails"
			stats.size_flags_vertical = SIZE_EXPAND_FILL
			detail.get_child(0).add_child(stats)
		if focused:
			back.grab_focus())
	back.pressed.connect(func():
		var focused := back.has_focus() and StationKit.keys_on
		detail.hide()
		overview.show()
		if focused:
			book.grab_focus())
	_rule(page)
	_footer(page, practice, verdict, go, compact)

func _summary(col: VBoxContainer, info: Dictionary, rep: Dictionary, me: String) -> void:
	var time := BoutReport.clock(float(rep.get("secs", 0.0))).lpad(5, "0")
	var context := PackedStringArray()
	if info.has("arena"):
		context.append(Loc.t(ArenaMap.name_of(info.arena)))
	if info.has("stage"):
		context.append(Loc.t("Bout %d") % int(info.stage))
	context.append(time)
	var meta := _row(col, 12)
	meta.add_child(_icon("clock", 20))
	var kicker := UIStyle.label("  ·  ".join(context).to_upper(), 18, Color("edc384"))
	var tracked := FontVariation.new()
	tracked.base_font = UIStyle.body("bold")
	tracked.spacing_glyph = 2
	kicker.add_theme_font_override("font", tracked)
	kicker.size_flags_horizontal = SIZE_EXPAND_FILL
	meta.add_child(kicker)

	var headline := UIStyle.label(str(info.get("title", "")), 92, Color("ffe1a5"))
	var face := UIStyle.serif(1)
	headline.add_theme_font_override("font", face)
	var width := face.get_string_size(headline.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x
	var upper := 62 if get_viewport_rect().size.y < 810 else 88
	headline.add_theme_font_size_override("font_size", clampi(floori(92 * col.custom_minimum_size.x / maxf(1, width)), 36, upper))
	col.add_child(headline)
	var rows: Array = rep.rows if rep.get("rows") is Array else []
	var lines: Array = rep.get("story_lines", []) if rep.get("story_lines") is Array else []
	# Older unread reports only have the original three lines.
	var note := str(info.get("advice", lines[0] if lines.size() == 3 and not rep.get("won", false) else ""))
	if not note.is_empty():
		var split := maxi(note.rfind(". "), note.rfind("。"))
		var advice := _row(col, 12)
		advice.name = "CauseAndAdvice"
		advice.add_child(_icon("wound", 27))
		var lines_box := VBoxContainer.new()
		lines_box.size_flags_horizontal = SIZE_EXPAND_FILL
		advice.add_child(lines_box)
		lines_box.add_child(UIStyle.label(note.left(split + 1) if split >= 0 else note, 25, PAPER))
		if split >= 0 and split < note.length() - 1:
			lines_box.add_child(UIStyle.label(note.substr(split + 1).strip_edges(), 22, CAPTION))
	var purse: Dictionary = rep.purse if rep.get("purse") is Dictionary else {}
	if rep.get("won", false) and int(purse.get("each", 0)) > 0:
		var award := Loc.t("%d denarii to each of you") if rows.size() > 1 else Loc.t("%d denarii")
		var prize := _row(col, 12)
		prize.name = "PurseAward"
		prize.add_child(_icon("coin", 28))
		var pay := UIStyle.label(award % int(purse.each), 30, UIStyle.GOLD_LIGHT)
		pay.size_flags_horizontal = SIZE_EXPAND_FILL
		pay.add_theme_font_override("font", UIStyle.body("bold"))
		prize.add_child(pay)
	if info.has("balance"):
		var balance := HFlowContainer.new()
		balance.name = "Settlement"
		balance.add_theme_constant_override("h_separation", 12)
		col.add_child(balance)
		balance.add_child(_line(Loc.t("Estimated balance"), 22, CAPTION))
		var money := _line(Loc.t("%d denarii") % int(info.balance), 22, PAPER)
		money.add_theme_font_override("font", UIStyle.body("bold"))
		balance.add_child(money)
		var gain := int(info.get("rep_gain", 0))
		if gain > 0:
			balance.add_child(_icon("star", 20))
			balance.add_child(_line(Loc.t("+%d reputation") % gain, 22, Color("b5d79d")))
	if not rows.is_empty():
		var player: Dictionary = rows[0]
		if rows.size() > 1:
			for row in rows:
				if row.get("name", "") == me:
					player = row
					break
			col.add_child(UIStyle.label(str(player.name), 22, UIStyle.GOLD_LIGHT))
		_ledger(col, player)

func _ledger(col: VBoxContainer, player: Dictionary) -> void:
	var padding := MarginContainer.new()
	padding.name = "Performance"
	var compact := get_viewport_rect().size.y < 810
	padding.add_theme_constant_override("margin_top", 6 if compact else 18)
	padding.add_theme_constant_override("margin_bottom", 4 if compact else 10)
	col.add_child(padding)
	var band := VBoxContainer.new()
	band.add_theme_constant_override("separation", 8 if compact else 17)
	padding.add_child(band)
	_rule(band)
	var stats := _row(band, 0)
	for measure in BoutReport.MEASURES:
		var key: String = measure[0]
		if key not in ["dmg", "hurt", "fav"]:
			continue
		var stat := VBoxContainer.new()
		stat.size_flags_horizontal = SIZE_EXPAND_FILL
		stat.add_theme_constant_override("separation", 0)
		stats.add_child(stat)
		var score := _row(stat, 11)
		score.add_child(_icon({"dmg":"gladius", "hurt":"shield", "fav":"people"}[key], 22 if compact else 30))
		var val := _line(str(int(player.get(key, 0))), 32 if compact else 43, Color("ffe8b9"))
		val.name = "Stat_" + key
		val.add_theme_font_override("font", UIStyle.serif(0))
		score.add_child(val)
		stat.add_child(UIStyle.label(Loc.t(measure[1]), 21, CAPTION))
	_rule(band)

func _detail(page: VBoxContainer, back: LinkButton) -> PanelContainer:
	var box := PanelContainer.new()
	box.size_flags_vertical = SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("110f0cdb")
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.content_margin_top = 12
	bg.content_margin_bottom = 16
	box.add_theme_stylebox_override("panel", bg)
	page.add_child(box)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	box.add_child(body)
	var top := _row(body, 8)
	top.add_child(_icon("back", 24))
	top.add_child(back)
	top.add_child(StationKit.spacer())
	top.add_child(_icon("scroll", 23))
	top.add_child(_line(Loc.t("Full report"), 21, UIStyle.GOLD_LIGHT))
	box.hide()
	return box

func _footer(page: VBoxContainer, practice: VBoxContainer, verdict: Control, go: Button, compact: bool) -> void:
	# The saved verdict is applied by Menu. Keep a fixed outline so changing
	# the vote never moves the practice or continue actions.
	for i in BoutFeedback.LABELS.size():
		var b := verdict.find_child("Verdict%d" % i, true, false) as Button
		if not b:
			continue
		b.icon = UIStyle.glyph(["speed", "check", "wound"][i], 18)
		b.add_theme_constant_override("h_separation", 6)
		for state in ["pressed", "hover_pressed"]:
			var selected := StationKit.plate(UIStyle.GOLD, 1, 10, 3, Color("51391d"))
			selected.content_margin_top = 8
			selected.content_margin_bottom = 8
			b.add_theme_stylebox_override(state, selected)
		b.add_theme_color_override("font_pressed_color", UIStyle.GOLD_LIGHT)
	var stacked := compact and practice.get_child_count() > 0
	if stacked:
		verdict.size_flags_horizontal = SIZE_SHRINK_CENTER
		page.add_child(verdict)
	var actions := _row(page, 24)
	practice.size_flags_horizontal = SIZE_EXPAND_FILL
	practice.size_flags_vertical = SIZE_SHRINK_CENTER
	for child in practice.get_children():
		if child is HFlowContainer:
			child.alignment = FlowContainer.ALIGNMENT_BEGIN
			for b in child.get_children():
				UIStyle.quiet(b)
				b.icon = UIStyle.glyph("redo" if b.get_index() == 0 else "training", 25)
				b.add_theme_font_override("font", UIStyle.body("medium"))
				b.add_theme_font_size_override("font_size", 21)
		elif child is Label:
			# Keep wrapping stable while a new locale changes the footer's widths.
			child.custom_minimum_size.x = 340
			child.size.x = 400
			child.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			child.add_theme_font_size_override("font_size", 18)
	actions.add_child(practice)
	if not stacked:
		verdict.size_flags_vertical = SIZE_SHRINK_CENTER
		actions.add_child(verdict)
	go.icon = UIStyle.glyph("arrow", 26)
	go.set_meta("start", true)
	go.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	go.add_theme_constant_override("h_separation", 14)
	go.add_theme_font_size_override("font_size", 21)
	go.custom_minimum_size = Vector2(292, 64)
	go.size_flags_horizontal = SIZE_SHRINK_END if stacked else SIZE_EXPAND | SIZE_SHRINK_END
	go.size_flags_vertical = SIZE_SHRINK_CENTER
	actions.add_child(go)

func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _rule(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = RULE
	parent.add_child(rule)

func _line(value: String, px: int, color: Color) -> Label:
	var line := UIStyle.label(value, px, color)
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_theme_font_override("font", UIStyle.body("medium"))
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return line

func _icon(kind: String, px: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = UIStyle.glyph(kind, px)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon

func _link(id: String, label_text: String) -> LinkButton:
	var link := LinkButton.new()
	link.name = id
	link.focus_mode = FOCUS_ALL
	link.text = Loc.t(label_text)
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.add_theme_font_override("font", UIStyle.body("medium"))
	link.add_theme_font_size_override("font_size", 23)
	link.add_theme_color_override("font_color", UIStyle.TEXT)
	link.add_theme_color_override("font_hover_color", UIStyle.GOLD_LIGHT)
	return link
