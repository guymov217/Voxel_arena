class_name ReportScreen
extends ScrollContainer
## The bout's report on the menu's panel (user, #346: an eye-catching statistics report at the end of every fight): what BoutReport made of the bout, drawn in the menus' imperial look.
## A party (two men or more): the awards with the most valuable player first, then a table, a column to a man and a row to each measure, every figure a bar that fills and
## counts up, the leader of each row in gold, the money each won from the crowd at the foot. Alone: a tile to each measure, the figures counting up. The purse under it.
## Drawing only: the numbers are BoutReport's. The screen plays itself (rows come up one after another) when it enters the tree.

## A colour to each man of the party, in the order they are listed (not gold: that is the leader's).
const COLORS := [Color("d9675f"), Color("5fa8d9"), Color("78c97f"), Color("b58ad9"), Color("e08f5a"), Color("5fcfc4"), Color("d96fb0"), Color("a9a59a")]
const ALWAYS := ["kills", "dmg", "hurt"]   # (the rows kept when nobody did any of it: the rest are left out)
const LABEL_W := 200
const ROW_GAP := 0.08    # (s) between one row's coming up and the next's
const MEDAL_GAP := 0.07  # (s) and one medal's and the next's
const FILL_S := 0.85     # (s) a bar takes to fill

const RESERVE := 330.0   # (px of the window's height left to the rest of the screen: the title, the button, the panel's margins)

var _fit_pending := false
var outer_height := 0.0   # Optional menu margins outside the title, report and actions.
var report: Dictionary = {}
var me := ""
var body := VBoxContainer.new()   # everything on the report; it scrolls when the window is too low for it
var _rows: Array = []     # [control, ...] each revealed in turn (the table's rows, the tiles, the purse)
var _medal_rows: Array = []   # the medals, each revealed in turn beside the table's rows
var _bars: Array = []     # the StatBars, filled as their row comes up
var _counts: Array = []   # the CountLabels

func _init(rep: Dictionary, my_name := "") -> void:
	report = rep
	me = my_name
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(body)
	_build()

func _ready() -> void:
	_play()
	# In the full-screen report the parent already reserves space for the
	# fixed header and actions. Let the comparison table scroll on both axes.
	if size_flags_vertical & Control.SIZE_EXPAND:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		return
	get_viewport().size_changed.connect(_fit)
	_fit()

## As high as what is on it, or as high as the window leaves room for (and then it scrolls): once the rows have their width and their lines are counted.
func _fit() -> void:
	if _fit_pending or not is_inside_tree():
		return
	_fit_pending = true
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	_fit_pending = false
	if not is_inside_tree():
		return
	# Measure the other rows after translation and wrapping. Only the stats
	# scroll, so a long party report always leaves Continue in reach.
	var reserve := RESERVE
	var column := get_parent() as VBoxContainer
	if column != null and outer_height > 0:
		reserve = outer_height + column.get_combined_minimum_size().y - get_combined_minimum_size().y
	var room := maxf(100.0, get_viewport_rect().size.y - reserve)
	custom_minimum_size.y = minf(body.get_combined_minimum_size().y + 4.0, room)

# ---------- Building ----------

func _build() -> void:
	var rows: Array = report.get("rows", []) if report.get("rows") is Array else []
	var purse: Dictionary = report.get("purse", {}) if report.get("purse") is Dictionary else {}
	if rows.is_empty():
		return
	for message in report.get("story_lines", []):
		var label := UIStyle.label(message, 16, UIStyle.GOLD_LIGHT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	var line := UIStyle.label(Loc.t("Bout time %s") % BoutReport.clock(float(report.get("secs", 0.0))), 15, UIStyle.MUTED)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(line)
	if rows.size() >= 2:
		_party(rows)
	else:
		_alone(rows[0])
	if bool(report.get("won", false)) and int(purse.get("each", 0)) > 0:
		var p := UIStyle.label(_purse_text(purse, rows.size()), 18, UIStyle.GOLD_LIGHT)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(p)
		_rows.append(p)

## What every man takes home, and what it is made of (as the banner said it at the bout's end).
func _purse_text(purse: Dictionary, men: int) -> String:
	var s := (Loc.t("%d denarii to each of you") if men > 1 else Loc.t("%d denarii")) % int(purse.get("each", 0))
	if int(purse.get("crowd", 0)) > 0:
		s += Loc.t(", %d of them the crowd's") % int(purse.crowd)
	if int(purse.get("ring", 0)) > 0:
		s += Loc.t(" · Hold the centre +%d") % int(purse.ring)
	if int(purse.get("fav", 0)) > 0 and String(purse.get("favourite", "")) != "":
		s += Loc.t(", %d for its favourite, %s") % [int(purse.fav), String(purse.favourite)]
	return s

## Which measures are shown: every one somebody has any of, and the ALWAYS ones.
func _shown(rows: Array) -> Array:
	var out := []
	for m in BoutReport.MEASURES:
		var any := false
		for r in rows:
			if int(r.get(m[0], 0)) > 0:
				any = true
		if any or ALWAYS.has(m[0]):
			out.append(m)
	return out

func _color_of(i: int) -> Color:
	return COLORS[i % COLORS.size()]

# ---------- A party: medals, then the table ----------

func _party(rows: Array) -> void:
	var mvp := BoutReport.mvp(rows)
	var awards := BoutReport.awards(rows)
	if mvp != "" or not awards.is_empty():
		body.add_child(_medals(mvp, awards))
	var shown := _shown(rows)
	var n := rows.size()
	var g := GridContainer.new()
	g.name = "TeamComparison"
	g.columns = n + 1
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	# Align short party tables with the awards and payout above and below.
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(g)
	var col_w := clampi(int(820.0 / float(n)), 96, 210)
	# The men's names along the top.
	g.add_child(Control.new())
	for i in n:
		g.add_child(_header(rows[i], i, col_w, String(rows[i].name) == mvp))
	# A row to each measure: its name, then a bar for each of them.
	for m in shown:
		var key: String = m[0]
		var top := 1.0
		for r in rows:
			top = maxf(top, float(r.get(key, 0)))
		var lead := BoutReport.leaders(rows, key)
		var label := _measure_label(m[1])
		g.add_child(label)
		var cells := [label]
		for i in n:
			var v := float(rows[i].get(key, 0))
			var bar := StatBar.new(v, top, _color_of(i), lead.has(String(rows[i].name)), "+" if key == "earned" else "")
			bar.custom_minimum_size = Vector2(col_w, 28)
			g.add_child(bar)
			_bars.append(bar)
			cells.append(bar)
		_rows.append(cells)

func _measure_label(text: String) -> Label:
	var label := UIStyle.label(Loc.t(text), 17, UIStyle.MUTED)
	label.custom_minimum_size = Vector2(LABEL_W, 28)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

## A man's name over his column: a stripe of his colour, his name, whether he is still standing; the most valuable name in bold.
func _header(r: Dictionary, i: int, w: int, crowned: bool) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(w, 50)
	box.add_theme_constant_override("separation", 2)
	var stripe := ColorRect.new()
	stripe.color = _color_of(i)
	stripe.custom_minimum_size = Vector2(w, 4)
	box.add_child(stripe)
	var name_l := UIStyle.label(String(r.name), 17, UIStyle.TEXT if String(r.name) != me else UIStyle.GOLD_LIGHT)
	name_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_l.tooltip_text = String(r.name)
	name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.custom_minimum_size.x = w
	if crowned:
		name_l.add_theme_font_override("font", UIStyle.body("bold"))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(name_l)
	var st := UIStyle.label(Loc.t("Standing") if bool(r.get("alive", false)) else Loc.t("Fallen"), 13, UIStyle.MUTED if bool(r.get("alive", false)) else Color(0.85, 0.45, 0.4))
	st.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(st)
	return box

## The awards: MVP first, then a figure and name for the leader of each measure.
func _medals(mvp: String, awards: Array) -> Control:
	var flow := HFlowContainer.new()
	flow.name = "TeamAwards"
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var items := []
	if mvp != "":
		items.append(Medal.new(Loc.t("MVP"), [mvp], true))
	for a in awards:
		var medal := Medal.new(Loc.t(String(a[1])), a[2])
		medal.name = "Award_" + String(a[0])
		var amount := UIStyle.label(str(a[3]), 20, UIStyle.GOLD_LIGHT)
		amount.name = "Contribution"
		amount.add_theme_font_override("font", UIStyle.body("bold"))
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		medal.add_child(amount)
		for measure in BoutReport.MEASURES:
			if measure[0] == a[0]:
				medal.tooltip_text = Loc.t(measure[1]) + " · " + str(a[3])
				medal.accessibility_description = medal.tooltip_text
				break
		items.append(medal)
	for it in items:
		flow.add_child(it)
		_medal_rows.append([it])
	return flow

# ---------- Alone: a tile to each measure ----------

func _alone(r: Dictionary) -> void:
	var name_l := UIStyle.label(String(r.name), 22, UIStyle.GOLD_LIGHT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(name_l)
	var shown := _shown([r])
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(g)
	for m in shown:
		var key: String = m[0]
		var tile := _tile(Loc.t(m[1]), float(r.get(key, 0)), "+" if key == "earned" else "")
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(tile)
		_rows.append([tile, _counts[_counts.size() - 1]])

func _tile(text: String, value: float, prefix: String) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.045)
	sb.border_color = Color(UIStyle.BRONZE_DARK, 0.9)
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.border_color = UIStyle.GOLD
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var num := CountLabel.new(value, prefix)
	num.add_theme_font_override("font", UIStyle.serif(1, 700))
	num.add_theme_font_size_override("font_size", 34)
	num.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	num.add_theme_color_override("font_outline_color", UIStyle.INK)
	num.add_theme_constant_override("outline_size", 4)
	v.add_child(num)
	_counts.append(num)
	var cap := UIStyle.label(text, 17, UIStyle.MUTED)
	cap.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(cap)
	pc.add_child(v)
	return pc

# ---------- The playing of it ----------

## The medals come up one after another, and beside them the rows of the table; the bars fill and count up as their row comes.
func _play() -> void:
	if _rows.is_empty() and _medal_rows.is_empty():
		return
	var tw := create_tween().set_parallel(true)
	var tm := 0.1
	for cells in _medal_rows:
		_reveal(tw, cells, tm)
		tm += MEDAL_GAP
	var t := 0.25
	for cells in _rows:
		_reveal(tw, cells, t)
		t += ROW_GAP

func _reveal(tw: Tween, cells, at: float) -> void:
	var list: Array = cells if cells is Array else [cells]
	for c in list:
		if c is CanvasItem and not (c is CountLabel):
			(c as CanvasItem).modulate.a = 0.0
			tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(at)
		if c is StatBar or c is CountLabel:
			tw.tween_property(c, "progress", 1.0, FILL_S).set_delay(at + 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## At once, whole: the report as it ends (a click on it, a hurry).
func finish() -> void:
	for b in _bars:
		(b as StatBar).progress = 1.0
	for k in _counts:
		(k as CountLabel).progress = 1.0
	for cells in _rows + _medal_rows:
		for c in (cells if cells is Array else [cells]):
			if c is CanvasItem:
				(c as CanvasItem).modulate.a = 1.0

# ---------- Drawn things ----------

## A figure that counts up to its value as `progress` goes to 1.
class CountLabel extends Label:
	var value := 0.0
	var prefix := ""
	var progress := 0.0:
		set(v):
			progress = clampf(v, 0.0, 1.0)
			text = prefix + str(int(round(value * progress)))
	func _init(v := 0.0, pre := "") -> void:
		value = v
		prefix = pre
		text = pre + "0"

## A bar of a table: a slab, filled in his colour to `value` of `top` (gold when he leads), the figure on it.
class StatBar extends Control:
	var value := 0.0
	var top := 1.0
	var color := Color.WHITE
	var lead := false
	var prefix := ""
	var progress := 0.0:
		set(v):
			progress = clampf(v, 0.0, 1.0)
			queue_redraw()
	func _init(v := 0.0, t := 1.0, c := Color.WHITE, l := false, pre := "") -> void:
		value = v
		top = maxf(1.0, t)
		color = c
		lead = l
		prefix = pre
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(1, 1, 1, 0.055))
		draw_rect(r, Color(UIStyle.BRONZE_DARK, 0.55), false, 1.0)
		var frac := clampf(value / top, 0.0, 1.0) * progress
		if frac > 0.0:
			var f := Rect2(r.position + Vector2(1, 1), Vector2(maxf(0.0, (r.size.x - 2.0) * frac), r.size.y - 2.0))
			var base := UIStyle.GOLD if lead else color.darkened(0.18)
			draw_rect(f, Color(base, 0.92 if lead else 0.78))
			draw_rect(Rect2(f.position, Vector2(f.size.x, f.size.y * 0.42)), Color(1, 1, 1, 0.16 if lead else 0.09))
			if lead:
				draw_rect(Rect2(f.position + Vector2(f.size.x - 3.0, 0), Vector2(3.0, f.size.y)), Color(UIStyle.GOLD_LIGHT, 1.0))
		var font := UIStyle.body("bold")
		var txt := prefix + str(int(round(value * progress)))
		var at := Vector2(10.0, size.y * 0.5 + 7.0)
		draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 4, UIStyle.INK)
		draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1.0, 0.96, 0.86))

## One award in the summary. The rule and type distinguish the MVP from
## the individual measures, which also display the winning value.
class Medal extends VBoxContainer:
	func _init(title: String, names: Array, mvp := false) -> void:
		add_theme_constant_override("separation", 5)
		custom_minimum_size.x = 122
		var rule := ColorRect.new()
		rule.color = UIStyle.GOLD_LIGHT if mvp else Color(UIStyle.GOLD, 0.44)
		rule.custom_minimum_size.y = 2
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rule)
		var t := UIStyle.label(title, 14, UIStyle.GOLD_LIGHT if mvp else UIStyle.GOLD)
		t.add_theme_font_override("font", UIStyle.serif(1, 700))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(t)
		var n := UIStyle.label(" & ".join(PackedStringArray(names)), 20 if mvp else 17, UIStyle.TEXT)
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		n.add_theme_font_override("font", UIStyle.body("bold" if mvp else "medium"))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(n)
