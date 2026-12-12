extends RefCounted
## One fixed place for each authored boss, even when the gate shuffles them.
const Story = preload("res://scripts/game/campaign_story.gd")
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

static func build(parent: Node, position: Vector3, trophies: Dictionary) -> Node3D:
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
		_block(cubes, slot, Vector3(0.44, 0.12, 0.17), bronze if count > 0 else Color("654838"))
		for y in 5:
			for x in 5:
				if GLYPHS[i][y][x] != "1":
					continue
				var gold := Color("ffcd70") if x + y < 5 else Color("d68635")
				var at := slot + Vector3((x - 2) * 0.07, 0.46 - y * 0.07, 0.0 if count else -0.07)
				_block(cubes, at, Vector3(0.07, 0.07, 0.10 if count else 0.012), gold if count else Color("261713"))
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

static func show_wall(menu, v: VBoxContainer) -> void:
	var state := Story.personal()
	var coop: bool = Save.coop()
	var card := Story.rival(coop) if not Net.active() or Net.is_host() else {}
	v.add_child(UIStyle.title("The trophy wall", 32))
	if not card.is_empty():
		v.add_child(UIStyle.label(Story.line_for(card), 16, UIStyle.GOLD_LIGHT))
		if not card.get("invited", false):
			v.add_child(UIStyle.label("Going into the next fight without an invitation means parting ways.", 14, UIStyle.MUTED))
			var actions := HBoxContainer.new()
			v.add_child(actions)
			for accept in [true, false]:
				actions.add_child(UIStyle.button("Invite a rematch" if accept else "Part ways", func():
					Story.decide(coop, accept)
					menu.show_screen("trophies"), not accept))
	var rank := Yard.rank_of(int(Save.get_value("rep", 0)))
	var title := Loc.t(String(rank.name))
	if not state.get("hidden", false) and state.has("nickname"):
		title += "  ·  " + Loc.t(String(state.nickname))
	v.add_child(UIStyle.label(title, 20, UIStyle.GOLD))
	v.add_child(UIStyle.button("Show nickname" if state.get("hidden", false) else "Hide nickname", func():
		var updated := Story.personal()
		updated.hidden = not updated.get("hidden", false)
		Save.set_value(Story.PERSONAL, updated)
		menu.show_screen("trophies")))
	var trophies: Dictionary = state.get("trophies", {})
	v.add_child(UIStyle.label(Loc.t("Boss trophies · %d / 16") % trophies.size(), 18, UIStyle.GOLD_LIGHT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 7)
	v.add_child(grid)
	for i in 16:
		var bout := (i + 1) * 4
		var wins := int(trophies.get(str(bout), {}).get("count", 0))
		var text := ("◆ " if wins > 0 else "◇ ") + Story.boss_title(bout)
		if wins > 1:
			text += " ×%d" % wins
		grid.add_child(UIStyle.label(text, 15, UIStyle.GOLD if wins > 0 else UIStyle.MUTED))
