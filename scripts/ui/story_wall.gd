extends RefCounted
## One fixed place for each authored boss, even when the gate shuffles them.
const Page = preload("res://scripts/ui/menu_page.gd")
const Story = preload("res://scripts/game/campaign_story.gd")
const Skills = preload("res://scripts/game/evolution_skills.gd")
const FINISH_TONES := {
	"bronze": [Color("e3a67a"), Color("98563d")],
	"silver": [Color("d6e5ec"), Color("879baa")],
	"gold": [Color("ffe68a"), Color("d9a048")],
}
const ORIGINAL_TONES := [Color("ffcd70"), Color("d68635")]
const GLYPHS := [
	["01110", "10001", "10101", "10001", "01110"], # eye
	["10101", "11111", "11111", "01110", "01010"], # lion
	["10001", "10001", "10101", "11111", "00100"], # tusks
	["00100", "01110", "10101", "01110", "00100"],
	["10001", "11011", "01110", "00100", "01110"], # wings
	["10101", "11111", "01110", "00100", "00100"],
	["01110", "11111", "10101", "10101", "10001"], # helm
	["10001", "10001", "01110", "01110", "00100"], # horns
	["00100", "11111", "01110", "11111", "00100"],
	["01110", "01110", "11111", "01110", "11011"],
	["00101", "10110", "11111", "11111", "01110"], # flame
	["10101", "01010", "10101", "01110", "00100"], # snakes
	["01111", "10000", "01110", "00001", "11110"],
	["10001", "11011", "01110", "00101", "01110"],
	["10101", "10101", "01010", "01110", "00100"],
	["10010", "11111", "01101", "01110", "11000"],
]

static func _block(cubes: Array, p: Vector3, size: Vector3, tint: Color) -> void:
	cubes.append([Transform3D(Basis.IDENTITY.scaled(size), p), tint])

static func latest_finishes(receipts: Dictionary) -> Dictionary:
	var selected := {}
	var latest_lap := {}
	for receipt in receipts:
		var key := String(receipt).split("/")
		if key.size() != 4 or not FINISH_TONES.has(receipts[receipt]):
			continue
		var lap := key[1].to_int()
		var bout := key[2].to_int()
		if bout in range(4, Ladder.BOUTS.size() + 1, 4) and lap > int(latest_lap.get(bout, 0)):
			latest_lap[bout] = lap
			selected[bout] = receipts[receipt]
	return selected

static func personal_finishes() -> Dictionary:
	if Save.arena() or not Save.evolution_active(Save.coop()):
		return {}
	return latest_finishes(Skills.state(Save.get_value("evo_skills"), Save.evolution_run(Save.coop())).trophies)

static func build(parent: Node, position: Vector3, trophies: Dictionary, finishes: Dictionary = personal_finishes()) -> Node3D:
	var root := Node3D.new()
	root.name = "TrophyWall"
	parent.add_child(root)
	root.position = position
	var cubes := []
	var wood := Color("44251c")
	var bronze := Color("ab7146")
	_block(cubes, Vector3(0, 1.05, 0), Vector3(4.28, 2.1, 0.15), wood)
	for x in [-2.14, 2.14]:
		_block(cubes, Vector3(x, 1.1, 0.07), Vector3(0.12, 2.2, 0.23), bronze)
	for y in [0.42, 1.15, 1.88, 2.10]:
		_block(cubes, Vector3(0, y, 0.08), Vector3(4.36, 0.055, 0.18), bronze)
	for i in GLYPHS.size():
		var slot := Vector3((i % 8 - 3.5) * 0.52, 1.28 - (i / 8) * 0.73, 0.15)
		var count := int(trophies.get(str((i + 1) * 4), {}).get("count", 0))
		var tones: Array = FINISH_TONES.get(finishes.get((i + 1) * 4, ""), ORIGINAL_TONES)
		_block(cubes, slot, Vector3(0.44, 0.12, 0.17), bronze if count > 0 else Color("654838"))
		for y in 5:
			for x in 5:
				if GLYPHS[i][y][x] != "1":
					continue
				var at := slot + Vector3((x - 2) * 0.07, 0.46 - y * 0.07, 0.0 if count else -0.07)
				_block(cubes, at, Vector3(0.07, 0.07, 0.10 if count else 0.012), tones[0 if x + y < 5 else 1] if count else Color("261713"))
		if count > 1:
			var n := Label3D.new()
			n.text = "×%d" % count
			n.font_size = 32
			n.pixel_size = 0.003
			n.position = slot + Vector3(0, 0, 0.092)
			root.add_child(n)
	# One mesh and material for the case and all its voxel pieces.
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mesh.mesh.material = mat
	mesh.instance_count = cubes.size()
	for i in cubes.size():
		mesh.set_instance_transform(i, cubes[i][0])
		mesh.set_instance_color(i, cubes[i][1])
	var display := MultiMeshInstance3D.new()
	display.multimesh = mesh
	root.add_child(display)
	return root

## The emblem on the shelf, repeated on the matching row.
class Emblem extends Control:
	var index: int
	var earned: bool
	var tones: Array

	func _init(slot: int, won: bool, finish: String) -> void:
		index = slot
		earned = won
		tones = FINISH_TONES.get(finish, [UIStyle.GOLD_LIGHT, UIStyle.GOLD])
		custom_minimum_size = Vector2(20, 20)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for y in 5:
			for x in 5:
				if GLYPHS[index][y][x] == "1":
					draw_rect(Rect2(x * 4, y * 4, 4, 4), tones[0 if x + y < 5 else 1] if earned else UIStyle.BRONZE_DARK)

## Keep the stall exit outside the scrolling area. The menu centres its panel
## at minimum size, so size the viewport to the actual rows up to the space left.
class WallScroll extends ScrollContainer:
	var body := VBoxContainer.new()
	var grid := GridContainer.new()
	var profile := GridContainer.new()
	var actions := GridContainer.new()

	func _init() -> void:
		name = "WallScroll"
		horizontal_scroll_mode = SCROLL_MODE_DISABLED
		follow_focus = true
		body.size_flags_horizontal = SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 10)
		add_child(body)
		for row in [profile, actions, grid]:
			row.columns = 2
			row.add_theme_constant_override("h_separation", 12)
			row.add_theme_constant_override("v_separation", 5)
		grid.name = "TrophyGrid"

	func _ready() -> void:
		body.resized.connect(_columns)
		body.minimum_size_changed.connect(_fit)
		get_viewport().size_changed.connect(_fit)
		_fit()

	func _columns() -> void:
		# Wrapping labels report almost no intrinsic width. Both columns must
		# expand, and on narrow panels names get the full row.
		var columns := 2 if body.size.x >= 540 else 1
		for row in [profile, actions, grid]:
			if row.columns != columns:
				row.columns = columns

	func _fit() -> void:
		if not is_inside_tree():
			return
		var outer := get_parent() as VBoxContainer
		var panel := outer.get_parent() as PanelContainer
		var room := get_viewport_rect().size
		if panel:
			# The menu reserves 72 px on the left, 40 above and below.
			panel.custom_minimum_size.x = minf(1080.0, maxf(0.0, room.x - 124.0))
			room.y -= 80.0 + panel.get_theme_stylebox("panel").get_minimum_size().y
		for sibling in outer.get_children():
			if sibling != self and sibling is Control and sibling.visible:
				room.y -= sibling.get_combined_minimum_size().y + outer.get_theme_constant("separation")
		custom_minimum_size.y = minf(body.get_combined_minimum_size().y, maxf(room.y, 1.0))

static func _button(text: String, cb: Callable, primary := false) -> Button:
	var button := StationKit.button(text, cb, primary)
	StationKit.shrink(button, 15, 12, 7)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button

static func _trophy(i: int, wins: int, finish: String) -> Control:
	var earned := wins > 0
	var tile := StationKit.card(Color(UIStyle.BRONZE_DARK, 0.7 if earned else 0.32), 1, 6, 4,
		StationKit.CARD_BG if earned else StationKit.INSET_BG)
	tile.name = "Trophy%d" % (i + 1)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border := tile.get_theme_stylebox("panel") as StyleBoxFlat
	border.border_width_left = 4 if earned else 1
	if earned:
		border.border_color = FINISH_TONES.get(finish, ORIGINAL_TONES)[1]
	tile.custom_minimum_size.y = 47
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	tile.add_child(row)
	row.add_child(Emblem.new(i, earned, finish))
	if earned and Skills.FINISHES.has(finish):
		tile.tooltip_text = Loc.t(Skills.FINISHES[finish])
	var boss := UIStyle.label(Story.boss_title((i + 1) * 4), 17, UIStyle.TEXT if earned else UIStyle.MUTED)
	boss.name = "Boss"
	boss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(boss)
	if earned:
		var count := UIStyle.label("×%d" % wins, 15, UIStyle.GOLD_LIGHT)
		count.name = "Wins"
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var badge := StationKit.plate(UIStyle.BRONZE_DARK, 0, 0, 4, Color("432e18"))
		badge.content_margin_left = 7
		badge.content_margin_right = 7
		count.add_theme_stylebox_override("normal", badge)
		row.add_child(count)
	return tile

static func show_wall(menu, v: VBoxContainer) -> void:
	var state := Story.personal()
	var coop: bool = Save.coop()
	var card := Story.rival(coop) if not Net.active() or Net.is_host() else {}
	var wall := WallScroll.new()
	var body := wall.body
	Page.heading(body, Loc.t("The trophy wall"), "trophy", 30)
	body.add_child(HSeparator.new())
	if not card.is_empty():
		var invitation := StationKit.card(UIStyle.BRONZE_DARK, 1, 12, 4, Color("291f1644"))
		invitation.name = "RivalInvitation"
		var content := VBoxContainer.new()
		invitation.add_child(content)
		body.add_child(invitation)
		var message := Page.heading(content, Story.line_for(card), "hero", 17)
		var caption := message.get_child(-1) as Label
		caption.add_theme_font_override("font", UIStyle.body("medium"))
		caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if not card.get("invited", false):
			content.add_child(UIStyle.label("Going into the next fight without an invitation means parting ways.", 16, UIStyle.MUTED))
			for accept in [true, false]:
				var decision := _button("Invite a rematch" if accept else "Part ways", func():
					Story.decide(coop, accept)
					menu.show_screen("trophies"), accept)
				decision.icon = UIStyle.glyph("redo" if accept else "exit", 19)
				wall.actions.add_child(decision)
	wall.actions.visible = wall.actions.get_child_count() > 0
	body.add_child(wall.actions)
	var rank := Yard.rank_of(int(Save.get_value("rep", 0)))
	var title := Loc.t(String(rank.name))
	if not state.get("hidden", false) and state.has("nickname"):
		title += "  ·  " + Loc.t(String(state.nickname))
	var nickname := UIStyle.label(title, 19, UIStyle.GOLD)
	nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nickname.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_child(wall.profile)
	wall.profile.add_child(nickname)
	var toggle := _button("Show nickname" if state.get("hidden", false) else "Hide nickname", func():
		var updated := Story.personal()
		updated.hidden = not updated.get("hidden", false)
		Save.set_value(Story.PERSONAL, updated)
		menu.refresh_trophy_wall()
		menu.show_screen("trophies"))
	toggle.icon = UIStyle.glyph("eye", 19)
	wall.profile.add_child(toggle)
	var trophies: Dictionary = state.get("trophies", {})
	var finishes := personal_finishes()
	var completed := 0
	for i in GLYPHS.size():
		if int(trophies.get(str((i + 1) * 4), {}).get("count", 0)) > 0:
			completed += 1
	Page.heading(body, Loc.t("Boss trophies · %d / 16") % completed, "laurel", 19)
	Page.progress(body, completed, GLYPHS.size())
	body.add_child(wall.grid)
	for i in 16:
		var bout := (i + 1) * 4
		var wins := int(trophies.get(str(bout), {}).get("count", 0))
		wall.grid.add_child(_trophy(i, wins, finishes.get(bout, "")))
	v.add_child(wall)
