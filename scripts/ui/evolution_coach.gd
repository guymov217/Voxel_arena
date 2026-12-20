extends Control
## Two views of one authoritative profile. Inspecting a node or highlighting
## an offer never changes the profile. Only explicit actions call the session.
const Standard = preload("res://scripts/ui/skill_standard.gd")
const Skills = preload("res://scripts/game/evolution_skills.gd")
const Runtime = preload("res://scripts/game/evolution_skill_runtime.gd")
const CANVAS := Vector2(1600, 900)
const IVORY := Color("fff1d5")
const GOLD := Color("ffcf82")
const SAND := Color("d9bd9b")
const WARN := Color("ffbc96")
const RULE := Color("ac7d4070")
const FAMILY_HINTS := {
	"guard": "Blocking and stamina",
	"duelist": "Footwork and precise hits",
	"berserker": "Low health and finishing blows",
	"hunter": "Boss openings and weak points",
}
const BENEFITS := {
	"shield_breath": "+%d stamina", "cover": "+%d%% stamina recovery", "brace": "−%d%% stagger",
	"light_step": "−%d%% sprint cost", "spacing": "+%d%% stamina recovery", "precision": "+%d stamina",
	"resolve": "+%d stamina", "momentum": "+%d%% stamina recovery", "pressure": "+%d%% melee damage",
	"read_signs": "%.1f s highlight", "approach": "−%d%% sprint cost", "reset_stance": "+%d stamina",
}
const COPY := {
	"shield_breath": ["Block with a shield", "Actively block an enemy hit with a working shield.", "Once every 5 seconds"],
	"cover": ["Low vitality", "Stand near an ally below half vitality. In solo fights, drop below half vitality yourself.", ""],
	"brace": ["Hold your ground", "Stand still for a second with a working shield.", ""],
	"light_step": ["Diagonal sprint", "Sprint diagonally with at least as much sideways input as forward input.", ""],
	"spacing": ["Keep your distance", "Go one second without sprinting or having an active enemy within 4 m.", ""],
	"precision": ["Two hits in 3 seconds", "Land two direct hits on the same enemy within 3 seconds.", "Once every 7 seconds"],
	"resolve": ["Below 40% vitality", "Drop below 40% vitality for the first time in a bout.", "Once per bout"],
	"momentum": ["Defeat an enemy", "Defeat an active enemy yourself. Recovery lasts 4 seconds.", "Once every 10 seconds"],
	"pressure": ["Below 35% vitality", "While standing with less than 35% vitality.", "Direct hits only · before impact limits"],
	"read_signs": ["Boss weak points", "Spot a visible weak point when a boss signals an attack.", "Maximum highlight time"],
	"approach": ["Close the distance", "Sprint toward a visible beast or boss from over 5 m away.", ""],
	"reset_stance": ["Boss openings", "Hit a boss during an opening. Recover stamina when it closes.", "Once every 8 seconds"],
}

var menu
var personal: Dictionary
var shield := false
var slots := 0
var receipt := {}
var selected := ""
var inspected := ""
var exit_button: Button
var page := Control.new()
var reward: Control
var tree := Control.new()
var preview: Control
var inspector := Control.new()
var offers := {}
var nodes := {}
var reward_wash: TextureRect
var tree_wash: TextureRect

static func _has_shield(host) -> bool:
	if not host.in_yard() or not host.match_.me or not is_instance_valid(host.match_.me.f):
		return false
	var f = host.match_.me.f
	var runtime := Runtime.new({})
	return runtime.working_shield(f, "L") or runtime.working_shield(f, "R")

static func _inactive(id: String, has_shield: bool) -> bool:
	return not has_shield and id in ["shield_breath", "brace"]

static func _effect(id: String, level: int) -> String:
	var spec: Array = Skills.SKILLS[id]
	return Loc.t(String(spec[2])) % spec[3][level - 1]

static func _benefit(id: String, rank: int) -> String:
	return Loc.t(BENEFITS[id]) % Skills.value(id, rank)

static func _skill_name(id: String) -> String:
	return Loc.t(Skills.SKILLS[id][1])

static func _rank(n: int) -> String:
	return "II" if n == 2 else "I"

static func build(host, v: VBoxContainer) -> void:
	var coach := new()
	coach.name = "Coach"
	coach.size_flags_vertical = SIZE_EXPAND_FILL
	coach.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(coach)
	coach._open(host, v)

func _open(host, v: VBoxContainer) -> void:
	menu = host
	personal = menu.evo_skill_session.profile()
	shield = _has_shield(menu)
	slots = Skills.slots(personal.receipts.size())
	if not personal.pending.is_empty():
		receipt = personal.pending[0]
	var bookmark: Dictionary = menu.panel.get_meta("coach_bookmark", {})
	if menu.panel.has_meta("coach_bookmark"):
		menu.panel.remove_meta("coach_bookmark")
	if bookmark.get("run") != personal.run:
		bookmark = {}
	var same_reward: bool = bookmark.get("receipt") == receipt.get("id")
	var show_tree: bool = receipt.is_empty() or (same_reward and bookmark.get("tree", false))
	selected = bookmark.get("pick", "") if same_reward else ""
	reward_wash = UIStyle.gradient(self, [Color("190d08d6"), Color("110b07b8"), Color("0c0906ef")], [0.0,0.26,0.9], true)
	tree_wash = UIStyle.gradient(self, [Color("160e09ef"), Color("170f0af2"), Color("28170be8")], [0.0,0.68,1.0])
	page.size = CANVAS
	add_child(page)
	resized.connect(_fit)
	_fit()
	for child in v.get_children():
		if child.has_meta("leave"):
			exit_button = child
			exit_button.reparent(page, false)
			break
	if not exit_button:
		exit_button = UIStyle.button("", menu._close_overlay)
		exit_button.set_meta("leave", true)
		page.add_child(exit_button)
	exit_button.name = "CoachExit"
	if not receipt.is_empty():
		_build_rewards()
	if show_tree:
		# Preparing the hidden reward also previews its offer. A host reply
		# must leave the player on the node they were managing in the tree.
		inspected = bookmark.get("inspect", "")
	_build_tree()
	page.move_child(exit_button, -1)
	_show_tree(show_tree, false)

func _fit() -> void:
	var factor := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	page.scale = Vector2.ONE * factor
	page.position = ((size - CANVAS * factor) * 0.5).round()

func _show_tree(show_tree: bool, focus := true) -> void:
	tree.visible = show_tree
	tree_wash.visible = show_tree
	if reward:
		reward.visible = not show_tree
	reward_wash.visible = not show_tree
	exit_button.text = Loc.t("Return to the yard" if show_tree else "Choose later")
	_style(exit_button, Rect2(1260,816,264,58) if show_tree else Rect2(76,818,254,62), false, show_tree)
	exit_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT if show_tree else HORIZONTAL_ALIGNMENT_LEFT
	if focus and StationKit.keys_on:
		var target = nodes.get(inspected) if show_tree else offers.get(selected)
		if target and target.is_visible_in_tree():
			target.grab_focus()

func _request(op: String, data: Dictionary) -> void:
	# The local result or the co-op host response redraws the menu. Restore
	# just the cursor, never a cached profile, on that next draw.
	menu.panel.set_meta("coach_bookmark", {"run": personal.run, "inspect": inspected,
		"pick": selected, "receipt": receipt.get("id"), "tree": tree.visible and op != "choose"})
	menu.evo_skill_session.request(op, data)

static func _clear(container: Control) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

static func _line(parent: Control, rect: Rect2, ink: Color) -> ColorRect:
	var line := ColorRect.new()
	line.color = ink
	line.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(line)
	line.position = rect.position
	line.size = rect.size
	return line

static func _spaced() -> Font:
	var font := FontVariation.new()
	font.base_font = UIStyle.body("bold")
	font.spacing_glyph = 2
	return font

## Fit each translated line to its allotted space. Text may wrap, and long
## labels scale independently without pushing adjacent controls off screen.
static func _label(parent: Control, rect: Rect2, text: String, px: int, ink := IVORY, font: Font = null, left := false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override("font", font if font else UIStyle.body())
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_shadow_color", Color("120703dd"))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("line_spacing", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	l.position = rect.position
	l.size = rect.size
	l.add_theme_font_size_override("font_size", px)
	while px > 12 and l.get_minimum_size().y > rect.size.y:
		px -= 1
		l.add_theme_font_size_override("font_size", px)
	l.size = rect.size
	return l

static func _style(b: Button, rect: Rect2, primary := false, link := true) -> void:
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.focus_mode = FOCUS_ALL
	b.custom_minimum_size = Vector2.ZERO
	b.add_theme_color_override("font_color", IVORY if primary or not link else GOLD)
	b.add_theme_color_override("font_hover_color", Color("ffdfa1"))
	b.add_theme_color_override("font_focus_color", Color("fff0ce"))
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var focus: bool = state == "focus"
		var active: bool = state in ["hover","hover_pressed","pressed"]
		var st := StyleBoxFlat.new()
		st.bg_color = Color("a9301b" if active else "861f14") if primary else Color.TRANSPARENT
		st.draw_center = not focus
		st.border_color = Color("ffe29d") if focus or active else Color("d9994a")
		if primary or focus:
			st.set_border_width_all(2)
		elif link:
			st.border_width_bottom = 1
		if focus:
			st.set_expand_margin_all(4)
		if primary and not focus:
			st.shadow_color = Color("150501ad")
			st.shadow_offset = Vector2(0, 5)
			st.shadow_size = 3
		b.add_theme_stylebox_override(state, st)
	var font: Font = UIStyle.serif(0, 700) if primary else UIStyle.body("bold" if link else "regular")
	var px := 23 if primary else 24
	b.add_theme_font_override("font", font)
	while px > 13 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > rect.size.x - 14:
		px -= 1
	b.add_theme_font_size_override("font_size", px)
	b.position = rect.position
	b.size = rect.size

static func _action(parent: Control, rect: Rect2, title: String, key: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = title
	b.set_meta("key", key)
	b.pressed.connect(cb)
	_style(b, rect, primary)
	parent.add_child(b)
	return b

func _replacement(reward_choice: bool, id: String) -> MenuButton:
	var b := MenuButton.new()
	b.flat = false
	b.text = Loc.t("Choose" if reward_choice else "Equip") + "…"
	b.tooltip_text = Loc.t("Choose a skill to replace")
	var popup := b.get_popup()
	if reward_choice:
		popup.add_item(Loc.t("Save for later"))
		popup.set_item_metadata(0, "")
	for active in personal.equipped:
		popup.add_item(Loc.t("Replace %s") % _skill_name(active))
		popup.set_item_metadata(popup.item_count - 1, active)
	popup.index_pressed.connect(func(index: int):
		var replace: String = popup.get_item_metadata(index)
		if reward_choice:
			_claim(id, replace)
		else:
			_equip(id, replace))
	return b

func _claim(id: String, replace := "") -> void:
	if selected != id or receipt.is_empty():
		return
	if Skills.SKILLS.has(id):
		inspected = id
	_request("choose", {"id": id, "receipt": receipt.id, "replace": replace})

func _equip(id: String, replace := "") -> void:
	_request("equip", {"id": id, "replace": replace, "equipped": not personal.equipped.has(id)})

func _lesson(parent: Control, rect: Rect2) -> void:
	if menu._can_evo_lesson():
		_action(parent, rect, Loc.t("Try the yard lesson"), "CoachLesson", menu._start_evo_lesson)

# Boss reward ---------------------------------------------------------
func _build_rewards() -> void:
	reward = Control.new()
	preview = Control.new()
	page.add_child(reward)
	reward.size = CANVAS
	reward.name = "BossReward"
	var bout := Ladder.bout(int(receipt.bout))
	var boss := Ladder.foe_name(bout.get("foes", []))
	var eyebrow: String = boss + "   ·   " + Loc.t("Boss defeated")
	if personal.pending.size() > 1:
		eyebrow += "   ·   " + Loc.t("%d pending. You can return to the coach when you are ready.") % personal.pending.size()
	_label(reward, Rect2(82,40,1436,46), eyebrow.to_upper(), 20, Color("f4be76"), _spaced())
	var cosmetic: bool = receipt.offer.any(func(id): return Skills.FINISHES.has(id))
	_label(reward, Rect2(80,75,1440,80), Loc.t("Choose one reward" if cosmetic else "Choose one skill"), 55, Color("fff0c6"), UIStyle.serif(0,800))
	var rod := Control.new()
	reward.add_child(rod)
	rod.position = Vector2(108,239)
	rod.size = Vector2(1384,12)
	rod.mouse_filter = MOUSE_FILTER_IGNORE
	UIStyle.gradient(rod, [Color("d59449"), Color("775132"), Color("502910")], [0.0,0.53,1.0], true)
	for x in [108,1474]:
		var end := _line(reward, Rect2(x,234,18,22), Color("e5a74a"))
		UIStyle.gradient(end, [Color("ffdb87"), Color("b57333"), Color("804019")], [0.0,0.6,1.0], true)
	var group := ButtonGroup.new()
	var first := ""
	for id in receipt.offer:
		var card := _offer_card(id)
		card.position = Vector2(164 + offers.size() * 439, 244)
		card.button_group = group
		reward.add_child(card)
		offers[id] = card
		if not card.disabled:
			if first.is_empty():
				first = id
			card.pressed.connect(_pick.bind(id))
			card.focus_entered.connect(func():
				if StationKit.keys_on:
					_pick(id))
	_line(reward, Rect2(76,798,1448,1), RULE)
	var view := _action(reward, Rect2(636,822,207,51), Loc.t("View skill tree"), "CoachCollection", _show_tree.bind(true))
	view.name = "CoachCollection"
	_lesson(reward, Rect2(910,822,261,51))
	reward.add_child(preview)
	preview.size = CANVAS
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	if not first.is_empty():
		_pick(selected if offers.has(selected) and not offers[selected].disabled else first)

func _offer_card(id: String) -> Standard:
	var card := Standard.new(Standard.Kind.REWARD)
	card.name = "Reward_" + id
	card.set_meta("key", "reward:" + id)
	card.size = Vector2(394,473)
	var skill := Skills.SKILLS.has(id)
	var rank := mini(2, 1 + int(personal.ranks.get(id, 0)))
	card.disabled = int(personal.ranks.get(id, 0)) >= 2
	if card.disabled:
		card.modulate.a = 0.65
	var name_ := _skill_name(id) if skill else Loc.t(Skills.FINISHES[id])
	var title := Loc.t("%s · rank %s") % [Loc.t(Skills.STYLES[Skills.SKILLS[id][0]]), _rank(rank)] if skill else Loc.t("The trophy wall")
	var condition := Loc.t(COPY[id][1]) if skill else Loc.t("A cosmetic finish for this boss and campaign lap.")
	var note: String = Loc.t(COPY[id][2]) if skill and not COPY[id][2].is_empty() else ""
	var warning: String = Loc.t("Inactive · needs a working shield") if _inactive(id, shield) else ""
	card.accessibility_name = name_ + " · " + title
	card.accessibility_description = (_effect(id, rank) if skill else condition) + (" · " + warning if warning else "")
	_label(card.body, Rect2(17,36,360,44), title.to_upper(), 18, Color("efc588"), _spaced())
	_label(card.body, Rect2(16,77,362,61), name_, 32, IVORY, UIStyle.serif(0,750))
	if skill:
		_label(card.body, Rect2(14,160,366,55), _benefit(id, rank), 34, Color("ffdc91"), UIStyle.body("bold"))
	_label(card.body, Rect2(31,216,332,98), condition, 24).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if card.disabled:
		note = Loc.t("Maximum rank")
	if note:
		_label(card.body, Rect2(20,310 if warning else 323,354,39), note, 20, SAND)
	if warning:
		_label(card.body, Rect2(14,347,366,33), warning, 18, WARN, UIStyle.body("bold"))
	return card

func _pick(id: String) -> void:
	if not offers.has(id) or offers[id].disabled:
		return
	if selected == id and preview.get_child_count() > 0:
		return
	selected = id
	var card: Button = offers[id]
	card.button_pressed = true
	var skill := Skills.SKILLS.has(id)
	if skill:
		if nodes.has(id):
			_inspect(id)
		else:
			inspected = id
	var rank := mini(2, int(personal.ranks.get(id, 0)) + 1)
	var active: bool = personal.equipped.has(id)
	var full: bool = not active and personal.equipped.size() >= slots
	var heading := Loc.t("Your choice fills the open slot and activates automatically in campaign fights.")
	if not skill:
		heading = Loc.t("A cosmetic finish for this boss and campaign lap.")
	elif active:
		heading = Loc.t("Upgrade %s") % _skill_name(id) + "    ·    " + _benefit(id, 1) + "   →   " + _benefit(id, 2)
	elif full:
		heading = Loc.t("All slots are full. Choose which skill to replace.")
	elif personal.receipts.size() == 2 and personal.pending.size() == 1 and personal.equipped.size() == 1:
		heading = Loc.t("You unlocked a second slot. Your new skill will equip automatically.")
	_clear(preview)
	_label(preview, Rect2(92,148,1416,60), heading, 25, Color("f0d7b4"))
	var before := PackedStringArray()
	for other in personal.equipped:
		if other != id:
			before.append(_skill_name(other) + " " + _rank(personal.ranks[other]))
	if skill and not full:
		var lead := Loc.t("Equipped after your choice") + "    "
		if not before.is_empty():
			lead += "   +   ".join(before) + "   +   "
		var next: String = _skill_name(id) + " " + _rank(rank)
		var plain := UIStyle.body()
		var bold := UIStyle.body("bold")
		var a := plain.get_string_size(lead, 0, -1, 25).x + 3
		var b := bold.get_string_size(next, 0, -1, 25).x + 3
		var ratio := minf(1.0, 1430.0 / (a + b))
		var x := (1600 - (a + b) * ratio) * 0.5
		_label(preview, Rect2(x,728,a*ratio,54), lead, 25, IVORY, plain, true)
		_label(preview, Rect2(x + a*ratio,728,b*ratio,54), next, 25, GOLD, bold, true)
	elif skill:
		_label(preview, Rect2(90,729,1420,52), Loc.t("Equipped") + "    " + "   +   ".join(before), 24, GOLD)
	else:
		_label(preview, Rect2(90,729,1420,52), Loc.t(Skills.FINISHES[id]), 24, GOLD)
	var area := Rect2(1247,818,277,64)
	var action: Button
	if skill and full:
		action = _replacement(true, id)
		_style(action, area, true)
		preview.add_child(action)
	else:
		var caption := Loc.t("Choose")
		if skill:
			caption = Loc.t("Upgrade %s") % _skill_name(id) if active else Loc.t("Learn & equip")
		action = _action(preview, area, caption, "confirm:" + id, _claim.bind(id), true)
	action.name = "RewardConfirm"
	action.accessibility_name = action.text + " · " + card.accessibility_name
	for option in offers.values():
		if option.has_meta("start"):
			option.remove_meta("start")
		option.focus_neighbor_bottom = option.get_path_to(action)
	card.set_meta("start", true)
	action.focus_neighbor_top = action.get_path_to(card)

# Skill tree ----------------------------------------------------------
func _build_tree() -> void:
	page.add_child(tree)
	tree.name = "SkillTree"
	tree.size = CANVAS
	_label(tree, Rect2(80,18,660,46), (Loc.t("Training yard") + "   ·   " + Loc.t("Coach")).to_upper(), 20, Color("f4be76"), _spaced(), true)
	_label(tree, Rect2(80,52,651,68), Loc.t("Combat skills"), 48, Color("fff0c6"), UIStyle.serif(0,800), true)
	_label(tree, Rect2(721,44,236,61), Loc.t("%d of %d equipped") % [personal.equipped.size(), slots], 24, GOLD, UIStyle.body("bold"))
	_line(tree, Rect2(963,58,1,34), Color("8b6945"))
	_label(tree, Rect2(978,44,306,61), Loc.t("Only equipped skills are active"), 24)
	if slots < 3:
		_line(tree, Rect2(1295,58,1,34), Color("8b6945"))
		var next := [Loc.t("First slot after boss 1"), Loc.t("Second slot after boss 2"), Loc.t("Third slot after boss 4")]
		var milestone := _label(tree, Rect2(1308,44,225,61), next[slots], 24, SAND)
		milestone.mouse_filter = MOUSE_FILTER_PASS
		milestone.tooltip_text = Loc.t("Slots unlock at your first, second, and fourth boss wins.")
	if slots == 0:
		_label(tree, Rect2(88,106,1424,37), Loc.t("Defeat a boss and choose one reward. Equipped skills trigger automatically in campaign fights."), 21, SAND)
	_line(tree, Rect2(242,158,1117,2), Standard.BRASS)
	for radius in [12,7]:
		var ornament := _line(tree, Rect2(800-radius,159-radius,radius*2,radius*2), Color("76472c") if radius == 12 else GOLD)
		ornament.pivot_offset = ornament.size * 0.5
		ornament.rotation = PI / 4
	var families := ButtonGroup.new()
	var group := ButtonGroup.new()
	for style in Skills.STYLES:
		var col := Skills.STYLES.keys().find(style)
		var x: int = 84 + col * 372
		_line(tree, Rect2(x+158,158,2,28), Standard.BRASS)
		_line(tree, Rect2(x+16,252,2,235), Standard.BRASS)
		var banner := Standard.new(Standard.Kind.FAMILY)
		banner.name = "Family_" + style
		banner.set_meta("key", "family:" + style)
		banner.button_group = families
		banner.button_pressed = style == personal.style
		banner.accessibility_name = Loc.t(Skills.STYLES[style])
		banner.accessibility_description = Loc.t(FAMILY_HINTS[style])
		banner.tooltip_text = banner.accessibility_description + "\n" + Loc.t("Specialization affects future reward choices only. It grants no bonus by itself.")
		banner.position = Vector2(x,185)
		banner.size = Vector2(316,81)
		_label(banner.body, Rect2(12,5,292,55), banner.accessibility_name, 26, Color("ffe3aa"), UIStyle.serif(0,700))
		banner.pressed.connect(_prefer.bind(style))
		tree.add_child(banner)
		var row := 0
		for id in Skills.SKILLS:
			if Skills.SKILLS[id][0] != style:
				continue
			var node := _node(id)
			nodes[id] = node
			node.position = Vector2(x+28,276 + row * 84)
			node.size = Vector2(288,84)
			node.button_group = group
			tree.add_child(node)
			row += 1
	_line(tree, Rect2(80,558,1440,1), RULE)
	_line(tree, Rect2(858,578,1,161), Color("85623a"))
	_line(tree, Rect2(76,787,1448,1), RULE)
	_preferences()
	tree.add_child(inspector)
	inspector.size = CANVAS
	inspector.mouse_filter = MOUSE_FILTER_IGNORE
	if not nodes.has(inspected):
		inspected = personal.equipped.back() if not personal.equipped.is_empty() else (personal.ranks.keys()[0] if not personal.ranks.is_empty() else Skills.SKILLS.keys()[0])
	_inspect(inspected)

func _available(id: String) -> bool:
	return not receipt.is_empty() and receipt.offer.has(id) and int(personal.ranks.get(id,0)) < 2

func _node(id: String) -> Standard:
	var node := Standard.new(Standard.Kind.NODE)
	node.acquired = personal.ranks.has(id)
	node.equipped = personal.equipped.has(id)
	node.name = "Skill_" + id
	node.set_meta("key", "inspect:" + id)
	var rank: int = int(personal.ranks.get(id,0))
	var note: String = Loc.t(COPY[id][0])
	var ink := SAND
	if node.acquired:
		note = Loc.t("Equipped" if node.equipped else "In reserve") + "   ·   " + _rank(rank)
		ink = GOLD if node.equipped else SAND
		if node.equipped and _inactive(id, shield):
			note = Loc.t("Inactive · needs a working shield")
			ink = WARN
	elif _available(id):
		note = Loc.t("Available now")
		ink = GOLD
	node.accessibility_name = _skill_name(id) + " · " + note
	node.accessibility_description = _effect(id, maxi(1,rank))
	var name_ := _label(node.body, Rect2(52,5,236,39), _skill_name(id), 25, IVORY, UIStyle.body("bold"), true)
	_label(node.body, Rect2(52,42,236,31), note, 19, ink, null, true)
	node.toggled.connect(func(active): name_.add_theme_color_override("font_color", GOLD if active else IVORY))
	node.pressed.connect(_inspect.bind(id))
	node.focus_entered.connect(func():
		if StationKit.keys_on:
			_inspect(id))
	return node

func _inspect(id: String) -> void:
	if inspected == id and inspector.get_child_count() > 0:
		return
	inspected = id
	_clear(inspector)
	for item in nodes.values():
		if item.has_meta("start"):
			item.remove_meta("start")
	var node: Button = nodes[id]
	node.button_pressed = true
	node.set_meta("start", true)
	var rank: int = int(personal.ranks.get(id, 0))
	var active: bool = personal.equipped.has(id)
	var note: String = Loc.t(COPY[id][2]) if not COPY[id][2].is_empty() else ""
	if _inactive(id, shield):
		note += ("   ·   " if note else "") + Loc.t("Inactive · needs a working shield")
	_label(inspector, Rect2(80,588,733,63), _skill_name(id), 34, Color("ffe2a0"), UIStyle.serif(0,750), true)
	var trigger := _label(inspector, Rect2(80,650,736,63), Loc.t(COPY[id][1]), 24, IVORY, null, true)
	trigger.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var note_y := 650 + maxf(38, trigger.get_minimum_size().y + 5)
	_label(inspector, Rect2(80,note_y,736,770-note_y), note, 21, WARN if _inactive(id, shield) else SAND, null, true).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label(inspector, Rect2(905,580,322,44), Loc.t("Rank II" if rank == 2 else "Rank I"), 23, SAND, null, true)
	_label(inspector, Rect2(905,621,322,46), _benefit(id,maxi(rank,1)), 29, GOLD, UIStyle.body("bold"), true)
	if rank == 2:
		_label(inspector, Rect2(905,670,322,56), Loc.t("Maximum rank"), 23, SAND, null, true)
	else:
		_label(inspector, Rect2(905,663,322,42), Loc.t("Rank II") + "   " + _benefit(id,2), 23, SAND, null, true)
		if rank == 1:
			_label(inspector, Rect2(905,703,322,41), Loc.t("Pick it again to upgrade."), 20, SAND, null, true)
	var rect := Rect2(1243,627,277,64)
	if rank:
		var action: Button
		if not active and personal.equipped.size() >= slots:
			action = _replacement(false, id)
			_style(action, rect, true)
			inspector.add_child(action)
		else:
			action = _action(inspector, rect, Loc.t("Unequip" if active else "Equip"), "", _equip.bind(id), true)
		action.set_meta("key", "skill:" + id + ":" + action.text)
		action.name = "SkillAction"
		if _available(id):
			_action(inspector, Rect2(1243,702,277,45), Loc.t("Review reward"), "ReviewSkill", _review.bind(id))
	elif _available(id):
		_action(inspector, rect, Loc.t("Review reward"), "ReviewSkill", _review.bind(id), true)
	else:
		_label(inspector, Rect2(1230,590,290,134), Loc.t("Win a boss fight for a chance to learn this skill."), 23, SAND, null, true)

func _review(id: String) -> void:
	_pick(id)
	_show_tree(false)

func _prefer(style: String) -> void:
	if style != personal.style:
		_request("style", {"id":style})

func _preferences() -> void:
	var choice := OptionButton.new()
	choice.name = "CoachPreference"
	choice.set_meta("key", "CoachPreference")
	choice.accessibility_name = Loc.t("Preferred family")
	choice.fit_to_longest_item = false
	choice.clip_text = true
	choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var family_font := UIStyle.body("bold")
	choice.add_theme_font_override("font", family_font)
	choice.add_theme_color_override("font_color", GOLD)
	choice.add_item(Loc.t("No preference"))
	choice.set_item_metadata(0, "")
	for style in Skills.STYLES:
		choice.add_item(Loc.t(Skills.STYLES[style]))
		choice.set_item_metadata(choice.item_count - 1, style)
		if personal.style == style:
			choice.select(choice.item_count - 1)
	var px := 23
	for i in choice.item_count:
		while px > 13 and family_font.get_string_size(choice.get_item_text(i), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 181:
			px -= 1
	choice.add_theme_font_size_override("font_size", px)
	choice.item_selected.connect(func(i): _prefer(choice.get_item_metadata(i)))
	choice.position = Vector2(76,820)
	choice.size = Vector2(223,48)
	tree.add_child(choice)
	_label(tree, Rect2(315,807,590,42), Loc.t("Preferred family"), 25, IVORY, UIStyle.body("bold"), true)
	_label(tree, Rect2(315,842,590,46), Loc.t("Changes future offers only. You can mix all four families."), 20, SAND, null, true)
	if not receipt.is_empty():
		var to_reward := _action(tree, Rect2(955,817,269,55), Loc.t("Claim boss reward"), "CoachReward", _show_tree.bind(false))
		to_reward.name = "CoachReward"
	else:
		_lesson(tree, Rect2(955,817,269,55))
	if not personal.trophies.is_empty():
		var trophies := MenuButton.new()
		trophies.name = "CoachTrophies"
		trophies.text = Loc.t("Trophy finishes: %d") % personal.trophies.size()
		_style(trophies, Rect2(1237,109,287,37))
		var popup := trophies.get_popup()
		for key in personal.trophies.keys().slice(-16):
			var bits := String(key).split("/")
			var boss := Ladder.foe_name(Ladder.bout(bits[2].to_int()).get("foes", []))
			popup.add_item("%s · %s · %s" % [boss, Loc.t(Skills.FINISHES[personal.trophies[key]]), bits[1]])
		tree.add_child(trophies)
