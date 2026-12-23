class_name GateScreen
extends Control
## The arena gate. Each offer has a live view of its actual opponents. A click
## or arrow keys select the court and reward shown on the map and the
## standard. Drag a portrait to rotate the group. Double-click, Fight, E or
## Enter commits the selection. Esc returns to the yard.
##
## In co-op each member votes for a fight. When the host commits, the party
## follows the majority (GateChoice.majority, host breaks ties). Everyone
## can see the voters below each portrait and who is still choosing.

signal chosen(i: int)   # through the gate: alone to card i; the host's pick i leads the party
signal voted(i: int)    # in a room: card i is my pick
signal closed

const VIEW := Vector2i(376, 300)
const VIEW_ALONE := Vector2i(600, 330)   # a lone card's (a boss's day): the one fight, seen bigger
const INDIVIDUALS := 3    # above this, show one fighter per type
const MOST_SHOWN := 4     # The Legion has four unique types, including its reinforcements
const SETTLE := 1.6      # seconds a foe has to take his stance before he is held still
const STAND := 0.5       # seconds a card's foes stand in their places before its gate is drawn up
const BUILD_US := 10000  # the share of a frame (us) the foes are built in while the cards are up
const FOE_R := 9.0       # how far from the arena's middle a card's foes stand
const FOV := 40.0
const PortraitStage := preload("res://scripts/ui/gate_portrait_stage.gd")
## Where in the arena a fight of each kind is shown, in degrees round it (0: under the Emperor's
## box; 90 and 270: before the gates): the ladder's bout before a gate, the crowd's fight under
## the full stands, another bout under the stands to the side, a boss under the Emperor's eyes.
const SPOTS := {"ladder": 270.0, "crowd": 180.0, "other": 135.0, "boss": 0.0}
const SPARE_SPOTS := [225.0, 315.0, 90.0]
## How a man stands while his card is forward: his weapon up, his off hand across him.
const STANCE := {"main": {"x": 0.35, "y": -0.35}, "off": {"x": -0.5, "y": -0.3}}

var offers: Array = []
var stage := 1
var players := 1
var lap := 1
var at := 0                # the selected card (click, or pick with the keys)
var mine := -1             # in a room: my pick (-1: none yet)
var shared_boss := false
var run_mode := ""
var party := false         # in a room: a pick is a vote, the host leads them through
var host := true
var previews := true       # the arena and the foes in the cards' views (the tests leave them out)
var lead_block := ""       # the host: why the party cannot be led through now (too many in the room)
var extras: Array = []     # [[text, Callable]]: where else the gate leads (the host: a mode for the room)
var refresh: Callable      # called twice a second while open (the host: the party's picks)
const Journey := preload("res://scripts/ui/gate_journey.gd")
var sheet: Journey
var cards: Array = []      # a Dictionary a card (see _card)
var world: SubViewport     # the cards' arena and their foes: a world of its own
var arena: Arena
var fade: ColorRect
var ring_requested := false
var ring_switch: CheckBox
var done := false
var lead_to := -1          # the card the party is led to (a room)
var _t := 0.0
var _refresh_t := 0.0
var _votes_shown := []
var votes_row: Label = null   # (a party's) one short line: who is still choosing
var _was_3d_off := false
var _budgeted := false
var _was_budget := 0
var _was_pace := 0

## The gate's cards over `parent` (the menu): `offers` (GateChoice) at `stage` for `players`.
## `o`: at (the card come forward first), mine, party, host, lap, previews, lead_block, extras.
static func open(parent: Node, offers_: Array, stage_: int, players_: int, o := {}) -> GateScreen:
	var g := GateScreen.new()
	g.offers = offers_.slice(0, 3)
	g.stage = maxi(1, stage_)
	g.players = clampi(players_, 1, Net.CAMPAIGN_PLAYERS)
	g.party = bool(o.get("party", false))
	g.host = bool(o.get("host", true))
	g.run_mode = CampaignRun.mode(g.party)
	if g.party and not g.host:
		# The guest's personal save can be a different campaign.
		g.run_mode = Net.room_plan.get("md", g.run_mode)
	g.shared_boss = g.offers.size() > 1 and g.offers.all(func(card):
		return card.get("kind") == "boss" and card.get("bout") == g.offers[0].get("bout"))
	g.lap = maxi(1, int(o.get("lap", 1)))
	g.previews = bool(o.get("previews", true))
	g.lead_block = String(o.get("lead_block", ""))
	g.extras = o.get("extras", []) if o.get("extras") is Array else []
	g.at = clampi(int(o.get("at", 0)), 0, maxi(0, g.offers.size() - 1))
	g.mine = clampi(int(o.get("mine", -1)), -1, g.offers.size() - 1)
	g.name = "gate_screen"
	parent.add_child(g)
	g._build()
	return g

## A fight's foes as the gate names them (YardPlay.fight_text's F lines).
static func foe_lines(text: String) -> Array:
	var out := []
	for l in text.split("\n"):
		if l.begins_with("F|"):
			out.append(l.substr(2))
	return out

## What the men of a fight carry, by name ("Gladius · Round Shield"); "" for beasts alone.
static func arms_line(specs: Array) -> String:
	var names := []
	for f in specs:
		var sp: Dictionary = f.spec
		if String(sp.get("kind", "")) == "beast" or not (sp.get("loadout") is Dictionary):
			continue
		for h in ["main", "off"]:
			var d = sp.loadout.get(h)
			var n := String(d.get("name", "")) if d is Dictionary else ""
			if n != "" and not names.has(Loc.t(n)):
				names.append(Loc.t(n))
	return " · ".join(names)

## What sets a fight apart, a word each (the chips over a card's view).
static func tags_of(o: Dictionary, specs: Array) -> Array:
	var out := []
	if o.get("survival") == true:
		out.append("Double if all survive")
	elif String(o.get("kind", "")) == "crowd":
		out.append("One more foe")
		out.append("Double prize")
	if specs.any(func(f): return bool(f.get("late", false))):
		var evolved_wave: bool = o.get("evolution") == true and o.get("diagnostic_classic_wave") != true
		out.append(Match.Pace.wave_hint(int(o.bout)) if evolved_wave else "A second wave")
	if specs.any(func(f): return bool((f.spec as Dictionary).get("boss", false))):
		out.append("A boss")
	if o.get("evolution") != true and ArenaMap.has(o.get("arena", "")):
		out.append(ArenaMap.name_of(o.arena))   # the map the card's fight is fought on (GateChoice.offers): its name only
	return out

# ---------- The screen ----------

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var bg := ColorRect.new()
	bg.color = Color("1e130c")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if previews:
		_was_3d_off = get_viewport().disable_3d
		get_viewport().disable_3d = true
		_build_world()
	sheet = Journey.new()
	add_child(sheet)
	sheet.configure(self)
	resized.connect(_fit_sheet)
	for i in offers.size():
		cards.append(_card(i, offers[i]))
	if not cards.is_empty():
		sheet.navigation(cards.front().panel, cards.back().panel)
	_prefetch_selection()
	_fit_sheet()
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	for j in cards.size():
		_style(j, false)
		var p: Control = cards[j].panel
		p.resized.connect(func(): p.pivot_offset = p.size * 0.5)
	# The cards come up one after another.
	for i in cards.size():
		var p: Control = cards[i].panel
		p.modulate.a = 0.0
		var tw := p.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		cards[i]["arrival"] = tw
		tw.tween_interval(0.05 + 0.1 * i)
		tw.tween_property(p, "modulate:a", 1.0, 0.3)
	if previews:
		_fill.call_deferred()

func _fit_sheet() -> void:
	if not is_instance_valid(sheet) or not sheet.is_inside_tree():
		return
	var room := size if size.x > 0 and size.y > 0 else get_viewport_rect().size
	sheet.fit(room)

## One total per enemy type across all waves. A rematch names the rival.
static func _roster(foes: Array) -> String:
	var counts := {}
	for f in foes:
		var unit := YardPlay.foe_label(f)
		if f.has("rival"):
			unit += " (" + String(f.rival.name) + ")"
		counts[unit] = int(counts.get(unit, 0)) + 1
	var labels := PackedStringArray()
	for unit in counts:
		labels.append(unit if counts[unit] == 1 else "%s ×%d" % [unit, counts[unit]])
	return " · ".join(labels)

## The gallery presents a sample of a large force. Only its visual list
## is reduced. The wave counts and actual match use every foe.
## Choose by authored identity, never a random personal name or translation.
static func portrait_selection(foes: Array, specs: Array) -> Dictionary:
	if specs.size() <= INDIVIDUALS:
		return {"actors": specs, "missing": 0}
	var groups := {}
	var priorities := []
	for i in foes.size():
		var f: Dictionary = foes[i]
		var key := [f.get("e", ""), f.get("beast", ""), f.get("title", f.get("name", ""))]
		var featured: bool = f.get("boss", false) == true or f.has("rival")
		if not groups.has(key):
			groups[key] = {"index": i, "count": 0}
		groups[key].count += 1
		if featured and not priorities.has(key):
			groups[key].index = i
			priorities.append(key)
	var actors := []
	var missing := 0
	var ordered := groups.keys()
	if ordered.size() > MOST_SHOWN:
		ordered = priorities + ordered.filter(func(key): return not priorities.has(key))
	for key in ordered:
		if actors.size() < MOST_SHOWN:
			actors.append(specs[groups[key].index])
		else:
			missing += int(groups[key].count)
	return {"actors": actors, "missing": missing}

static func _line(parent: Control, text: String, px: int, color: Color, serif := false) -> Label:
	var label := UIStyle.label(text, px, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UIStyle.serif(0, 700) if serif else UIStyle.body("medium"))
	parent.add_child(label)
	return label

# ---------- A card ----------

## A card: {panel, svc, vp, cam, fill, deg, dir, spot, centre, box, dist, near, look, look_to,
## turn, hover, chips, go, offer, specs, foes}.
func _card(i: int, o: Dictionary) -> Dictionary:
	var portrait_map := PortraitStage.for_offer(o, stage)
	var crowd := String(o.get("kind", "")) == "crowd"
	var bout := int(o.get("bout", stage))
	var survival: bool = crowd and o.get("survival") == true
	var data := Data.stage(stage, players, bout, crowd and not survival)
	Match.CampaignStory.place(data, o.get("rival", {}))
	var first: Array = data.rounds[0]
	var late: Array = data.late
	var specs := Match.bout_foes(stage, players, bout, crowd and not survival, lap, o.get("rival", {}))
	var actual_map := ArenaMap.clean_choice(portrait_map)
	var selection := portrait_selection(first + late, specs)
	var view := _view()
	var single: bool = offers.size() == 1 and o.get("kind") == "boss"
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sheet.add_child(panel)
	var factor := 245.0 / float(view.y)
	var w := roundf(view.x * factor)
	var step := w + 34.0
	var x := 1026.0 + (i - (offers.size() - 1) * 0.5) * step
	panel.position = Vector2(x - w * 0.5 - 5, 566)
	panel.size = Vector2(w+10, 292)
	var col := Control.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	# A single caption combines the starting roster and reinforcements.
	# Leave tactical details to the fight. The offer ID is not a stage number.
	var roster := _roster(first + late)
	var venue := Loc.t(ArenaMap.name_of(actual_map))
	var caption := venue if shared_boss else roster
	Journey.inscription(col, caption, Rect2(5,249,w-10,34), 20,Journey.IVORY,-1).name = "ArenaTitle" if shared_boss else "RosterTotal"
	panel.accessibility_name = venue + " · " + roster
	# The foes, in the arena.
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(view)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(svc)
	svc.size = Vector2(view)
	svc.position = Vector2(2,2)
	svc.scale = Vector2.ONE * factor
	var vp := SubViewport.new()
	vp.size = view
	vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(vp)
	var c := {"panel": panel, "svc": svc, "vp": vp, "near": 0.0, "hover": false, "turn": 0.0, "look": Vector2.ZERO, "look_to": Vector2.ZERO,
		"offer": o, "specs": specs, "portrait_specs": selection.actors, "foes": [], "dist": 4.4, "box": AABB(Vector3(-0.5, 0, -0.4), Vector3(1.0, 1.9, 0.8))}
	_spot(c, i)
	if world:
		var actor_parent: SubViewport = world
		if portrait_map.is_empty():
			vp.world_3d = world.find_world_3d()
		else:
			var stage := PortraitStage.build(vp, portrait_map, c.spot, c.dir)
			c["backdrop"] = stage.get_node("Landscape/CourtView")
			actor_parent = vp
		c["actor_parent"] = actor_parent
		var cam := Camera3D.new()
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cam.fov = FOV
		cam.near = 0.1
		cam.far = 200.0
		vp.add_child(cam)
		cam.current = true
		c["cam"] = cam
		# A soft light on them from the view's side (their faces, under the stands' shade).
		var fill := OmniLight3D.new()
		fill.light_color = Color(1.0, 0.9, 0.76)
		# (Brighter on a beast's dark hide, and on a boss in the shade of the Emperor's box.)
		var beasts_only := specs.all(func(f): return String((f.spec as Dictionary).get("kind", "")) == "beast")
		fill.light_energy = 3.0 if String(o.get("kind", "")) == "boss" else (2.2 if beasts_only else 0.8)
		if portrait_map.is_empty() and is_equal_approx(float(c.deg), 270.0):
			fill.light_color = Color(1.0, 0.94, 0.86)
			fill.light_energy = maxf(fill.light_energy, 3.1)
		fill.shadow_enabled = false
		actor_parent.add_child(fill)
		c["fill"] = fill
		_place(c, 0.0)
		# A new view shows whatever was in the graphics memory until it has drawn once: kept clear till then.
		svc.modulate.a = 0.0
		_reveal(svc)
	if world:
		# Till its foes are in and stand in their places the view is behind the gate's bars and the
		# dark of the passage; then the bars are drawn up (user: the men came in one after another
		# before his eyes; a gate that opens for each fight).
		var hold := Control.new()
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hold.clip_contents = true
		hold.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		svc.add_child(hold)
		var bars := Control.new()
		bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bars.draw.connect(_draw_bars.bind(bars))
		hold.add_child(bars)
		c["bars"] = bars
	# The view's edges darkened, its foot run into the card under it; over it, what sets the fight apart.
	var shade := TextureRect.new()
	shade.texture = _vignette()
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.add_child(shade)
	var foot_shade := TextureRect.new()
	foot_shade.texture = _foot_fade()
	foot_shade.stretch_mode = TextureRect.STRETCH_SCALE
	foot_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot_shade.anchor_top = 0.8
	foot_shade.anchor_right = 1.0
	foot_shade.anchor_bottom = 1.0
	svc.add_child(foot_shade)
	c["arena_id"] = actual_map
	c["roster"] = roster
	# Only the selected prize, earned checkpoint or optional stake belongs
	# on the standard. No second roster, equipment list or tactical hints.
	var detail := VBoxContainer.new()
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.add_child(detail)
	detail.size = Vector2(376, 194)
	detail.position = Vector2(63, 202)
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override("separation", 7)
	_line(detail, Loc.t("Prize"), 22, Journey.IVORY)
	# Show the guaranteed prize and the condition before anyone votes.
	var amount := Loc.t("%d denarii") % (Body.bout_pay(stage, crowd and not survival) + int(o.get("relief", 0)))
	var prize := _line(detail, amount, 32, Journey.HONEY, true)
	prize.name = "GatePrize"
	Journey.fit_text(prize, amount, 32, 368)
	if survival:
		var condition := Loc.t("Double if all survive")
		var full := Loc.t("%d denarii") % Body.bout_pay(stage, true)
		var condition_label := _line(detail, condition, 21, Journey.IVORY)
		condition_label.name = "SurvivalCondition"
		Journey.fit_text(condition_label, condition, 21, 368)
		var bonus_label := _line(detail, full, 26, Journey.HONEY, true)
		bonus_label.name = "SurvivalPrize"
		Journey.fit_text(bonus_label, full, 26, 368)
		panel.accessibility_name += " · " + amount + " · " + condition + " · " + full
	if run_mode == "legionary" and (single or CampaignRun.solo_midpoints(party)):
		var checkpoint = stage + 1 if CampaignRun.midpoint_after(stage, party) else data.get("checkpoint")
		if checkpoint != null and int(checkpoint) <= Ladder.BOUTS.size() and not Edition.demo():
			var next := HBoxContainer.new()
			next.name = "NextCheckpoint"
			next.alignment = BoxContainer.ALIGNMENT_CENTER
			_line(next, Loc.t("Next checkpoint · bout %d") % int(checkpoint), 18, Journey.HONEY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			detail.add_child(next)
	if o.get("ring_offer", false) and (not party or host):
		var accept := CheckBox.new()
		ring_switch = accept
		accept.name = "CentreChallenge"
		accept.focus_mode = Control.FOCUS_NONE
		accept.text = (Loc.t("Ask the party") if party else Loc.t("Try for the bonus")) + "   [C / Y]"
		accept.tooltip_text = Loc.t("Optional · Hold the centre for 12 of the first 20 seconds. Win for +15% base pay.")
		accept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		accept.add_theme_font_size_override("font_size", 19)
		accept.toggled.connect(func(on): ring_requested = on)
		detail.add_child(accept)
	var chips := HFlowContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 3)
	col.add_child(chips)
	# Stack the voters upwards from the lower edge of the picture. Four
	# long guest names can wrap without covering the roster below.
	chips.position = Vector2(4, 244)
	chips.size.x = w - 6
	chips.grow_vertical = Control.GROW_DIRECTION_BEGIN
	chips.minimum_size_changed.connect(func(): chips.size.y = chips.get_combined_minimum_size().y)
	chips.resized.connect(func(): chips.position.y = 244.0 - chips.size.y)
	var go := sheet.action(i)
	c["detail"] = detail
	c["chips"] = chips
	c["go"] = go
	panel.mouse_entered.connect(func(): _hover(i, true))
	panel.mouse_exited.connect(func(): _hover(i, false))
	panel.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if e.double_click:
				_press(i)
			else:
				_focus(i)
		elif e is InputEventMouseMotion:
			if (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				# (Dragged across the card: its foes turned, to be seen from the side.)
				c.turn = clampf(float(c.turn) - e.relative.x * 0.012, -1.4, 1.4)
			elif panel.size.x > 1.0:
				# (The view follows the pointer a little.)
				c.look_to = Vector2(clampf(e.position.x / panel.size.x - 0.5, -0.5, 0.5), clampf(e.position.y / panel.size.y - 0.5, -0.5, 0.5)))
	return c

## Both arenas for the final boss have room for the wide boss frame.
func _view() -> Vector2i:
	return VIEW_ALONE if offers.size() == 1 or _dragon_choice() else VIEW

func _dragon_choice() -> bool:
	return offers.size() == 2 and offers.any(func(o): return o.get("arena") == "dragon_lair")

## Where in the arena card `i`'s foes stand: its kind's place (another, if that is taken).
func _spot(c: Dictionary, i: int) -> void:
	var deg: float = float(SPOTS.get(String((c.offer as Dictionary).get("kind", "ladder")), 270.0))
	if cards.any(func(x): return is_equal_approx(float(x.deg), deg)):
		deg = float(SPARE_SPOTS[i % SPARE_SPOTS.size()])
	var a := deg_to_rad(deg)
	c["deg"] = deg
	c["dir"] = Vector3(sin(a), 0, cos(a))
	c["spot"] = (c.dir as Vector3) * FOE_R
	c["centre"] = (c.spot as Vector3) + Vector3(0, 0.95, 0)

func _chip(text: String, fg: Color, bg: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(UIStyle.GOLD, 0.7)
	s.set_border_width_all(1)
	s.set_corner_radius_all(9)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 1
	s.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", s)
	var l := UIStyle.label(text, 13, fg)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	chip.add_child(l)
	var face := l.get_theme_font("font")
	var px := 13
	while px > 9 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 276:
		px -= 1
	l.add_theme_font_size_override("font_size", px)
	return chip

static var _vig: GradientTexture2D
static func _vignette() -> GradientTexture2D:
	if _vig == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.04), Color(0.03, 0.015, 0.0, 0.5)])
		_vig = GradientTexture2D.new()
		_vig.gradient = g
		_vig.fill = GradientTexture2D.FILL_RADIAL
		_vig.fill_from = Vector2(0.5, 0.45)
		_vig.fill_to = Vector2(1.1, 1.0)
		_vig.width = 128
		_vig.height = 128
	return _vig

static var _pass: GradientTexture2D
static func _passage() -> GradientTexture2D:
	if _pass == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
		g.colors = PackedColorArray([Color(0.026, 0.019, 0.015), Color(0.05, 0.034, 0.024), Color(0.3, 0.17, 0.07)])
		_pass = GradientTexture2D.new()
		_pass.gradient = g
		_pass.fill_from = Vector2(0, 0)
		_pass.fill_to = Vector2(0, 1)
		_pass.width = 8
		_pass.height = 128
	return _pass

static var _foot: GradientTexture2D
static func _foot_fade() -> GradientTexture2D:
	if _foot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(0.07, 0.052, 0.038, 0.0), Color(0.07, 0.052, 0.038, 0.9)])
		_foot = GradientTexture2D.new()
		_foot.gradient = g
		_foot.fill_from = Vector2(0, 0)
		_foot.fill_to = Vector2(0, 1)
		_foot.width = 8
		_foot.height = 64
	return _foot

func _reveal(svc: Control) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	if is_instance_valid(svc):
		var tw := svc.create_tween()
		tw.tween_property(svc, "modulate:a", 1.0, 0.3)

# ---------- The cards' arena, and the foes in it ----------

## The unthemed portraits share an evening Colosseum, separate from the yard. Only make its
## arena when at least one card needs it. Themed portraits build their scenery in their own views.
func _build_world() -> void:
	world = SubViewport.new()
	world.name = "gate_world"
	world.own_world_3d = true
	world.size = Vector2i(2, 2)
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(world)
	if offers.all(func(o: Dictionary) -> bool: return not PortraitStage.for_offer(o, stage).is_empty()):
		return
	arena = Arena.new()
	world.add_child(arena)
	arena.build("colosseum", true, "golden")
	# Bring the light above the west stand in the preview arena. At the
	# match's sunset angle the entire first group stood in deep shade.
	if arena.sun:
		arena.sun.rotation_degrees.x = -52.0
		arena.sun.light_color = Color(1.0, 0.86, 0.70)
	arena.set_physics_process(false)   # (the crowd's noise is the yard's arena's to make)
	if arena.crowd_mat:
		arena.crowd_mat.set_shader_parameter("excitement", 0.55)
	if arena.crowd_far_mat:
		arena.crowd_far_mat.set_shader_parameter("excitement", 0.55)

## The foes, built a card after another (the one come forward first), a part a frame (staged:
## opening the gate is no stop of the game), each set down in his card's place in the arena.
func _fill() -> void:
	if done or not is_inside_tree():
		return
	var order := range(cards.size())
	order.erase(at)
	order.push_front(at)
	_budgets(true)
	for i in order:
		if done or not is_inside_tree() or i >= cards.size():
			break
		await _foes(cards[i])
		if i < cards.size():
			cards[i].built = true
	_budgets(false)

## While the cards' foes are built, a good share of every frame goes to it (Physique.budget_us,
## FineArmor.pace_us: a man in a few frames, the yard behind the cards standing about); as it was
## once they are in, or the cards gone.
func _budgets(on: bool) -> void:
	if on == _budgeted:
		return
	_budgeted = on
	if on:
		_was_budget = Physique.budget_us
		_was_pace = FineArmor.pace_us
		Physique.budget_us = BUILD_US
		FineArmor.pace_us = maxi(FineArmor.pace_us, BUILD_US)
	else:
		Physique.budget_us = _was_budget
		FineArmor.pace_us = _was_pace

func _foes(c: Dictionary) -> void:
	var list: Array = c.portrait_specs
	var actor_parent: Node = c.actor_parent
	var dir: Vector3 = c.dir
	# The camera looks out from the centre. Build left to right as
	# seen from there, in the same order as the enemy caption.
	var side := Vector3(-dir.z, 0, dir.x)
	var face := atan2(-dir.x, -dir.z)        # toward the middle of the arena: the view
	var built := []
	for k in list.size():
		var spec: Dictionary = list[k].spec
		if done or not is_instance_valid(actor_parent):
			break
		var at_first: Vector3 = (c.spot as Vector3) + Vector3(0, 0.1, 0)
		var w: Fighter
		if String(spec.get("kind", "")) == "beast":
			var b := Beast.new()
			b.visible = false
			b.process_mode = Node.PROCESS_MODE_DISABLED
			actor_parent.add_child(b)
			var sc: float = float(spec.scale) if spec.get("scale") != null else float(Data.beasts.get(spec.beast, {}).get("scale", 1.0))
			# (Half turned: a beast seen along its flank, its head toward the view.)
			# Turn the flanks in towards the middle of the pack. Single beasts
			# still show a three-quarter view of the whole body.
			var angle := 0.75
			if c.has("backdrop") and list.size() > 1:
				angle = lerpf(0.68, -0.58, float(k) / float(list.size() - 1))
			await b.build_beast(String(spec.beast), at_first, face + angle, {"name": spec.get("name", ""), "scale": sc, "boss": spec.get("boss", false), "team": 1, "seed": 1, "staged": true})
			w = b
		else:
			var f := Fighter.new()
			f.visible = false
			f.process_mode = Node.PROCESS_MODE_DISABLED
			actor_parent.add_child(f)
			# (As Match._new_fighter builds him: his face is drawn from his name and his place.)
			var fo := {"name": spec.get("name", ""), "slot": int(spec.get("slot", list[k].slot)), "team": 1, "mods": spec.get("mods", {}), "boss": spec.get("boss", false), "bot": true, "staged": true,
				"team_color": Color.hex(int(spec.color) << 8 | 0xff) if spec.get("color") != null else Color(0.19, 0.19, 0.19)}
			if spec.get("skin") != null:
				fo["skin"] = int(spec.skin)
			if spec.get("build") is String:
				fo["build"] = spec.build
			await f.build(at_first, face + (0.22 if k % 2 == 0 else -0.22), Match._resolve_loadout(spec.loadout), fo)
			if is_instance_valid(f) and spec.get("rival", false):
				GateChoice.Story.add_scar(f)
			w = f
		if not is_instance_valid(w):
			break
		if done or not is_inside_tree() or w.torso == null:
			w.queue_free()
			break
		# Whole: into the arena beside those before him, standing.
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			PortraitStage.release_hidden_shells(w)
		w.process_mode = Node.PROCESS_MODE_INHERIT
		w.visible = true
		if not built.is_empty():
			var prev := _row_box(built, side)
			var mine_ := _box_of(w, side)
			_shift(w, side * (prev.end.x + 0.35 - mine_.position.x))
		w.set_meta("anchor", w.torso.global_position)
		w.set_meta("settle", 0.0)
		built.append(w)
		c.foes = built.duplicate()
		_fit(c, side)
	if built.size() > INDIVIDUALS and not done:
		# A pack of more than three in one row was wider than the view can draw from the middle of the arena (user: of five wolves
		# the fifth was cut off the card): two rows, the second a step behind the first and half a body along, between them.
		_two_rows(built, side, dir)
	if built.size() > 1 and not done:
		# All of them in: the row's middle on the card's place.
		var all := _row_box(built, side)
		var mid := all.position.x + all.size.x * 0.5
		for w in built:
			if is_instance_valid(w):
				_shift(w, -side * mid)
				w.set_meta("anchor", (w.get_meta("anchor") as Vector3) - side * mid)
		_fit(c, side)
	if c.has("backdrop") and not done:
		for w: Fighter in built:
			if is_instance_valid(w):
				PortraitStage.shadow(w, side, _box_of(w, side))

## The foes stood in two rows (the first the larger), each row close side by side and centred on the card's place, the back row
## behind the front one by its depth and half a body along.
func _two_rows(built: Array, side: Vector3, dir: Vector3) -> void:
	var n := built.size()
	var rows := [built.slice(0, (n + 1) / 2), built.slice((n + 1) / 2)]
	var front_depth := 0.0
	var step := 0.0
	for r in rows.size():
		var cursor := 0.0
		for w in rows[r]:
			if not is_instance_valid(w):
				continue
			var bx := _box_of(w, side)
			_shift(w, side * (cursor - bx.position.x))
			cursor += bx.size.x + 0.35
			if r == 0:
				front_depth = maxf(front_depth, bx.size.z)
				step = maxf(step, bx.size.x)
		var box := _row_box(rows[r], side)
		var to_mid := -(box.position.x + box.size.x * 0.5) + (step * 0.5 if r == 1 else 0.0)
		for w in rows[r]:
			if is_instance_valid(w):
				_shift(w, side * to_mid + (dir * (front_depth + 0.3) if r == 1 else Vector3.ZERO))
	for w in built:
		if is_instance_valid(w):
			w.set_meta("anchor", w.torso.global_position)

## A foe moved where he stands by `by` (all of him: his parts, what he holds).
func _shift(w: Fighter, by: Vector3) -> void:
	for p in _bodies(w):
		(p as Node3D).global_position += by
		if p is RigidBody3D:
			(p as RigidBody3D).linear_velocity = Vector3.ZERO
			(p as RigidBody3D).angular_velocity = Vector3.ZERO
		(p as Node3D).reset_physics_interpolation()
		if p is VoxelPart:
			(p as VoxelPart).snap_drawing()

func _bodies(w: Fighter) -> Array:
	var out: Array = (w.parts as Array).filter(func(p): return is_instance_valid(p))
	for s in ["R", "L"]:
		var wp = w.weapons.get(s)
		if wp != null and is_instance_valid(wp) and not out.has(wp):
			out.append(wp)
	return out

## The box a foe fills, measured from his card's place (`side`: along the wall, x; up, y; toward
## the middle of the arena, z).
func _box_of(w: Fighter, side: Vector3) -> AABB:
	var fwd := Vector3(-side.z, 0, side.x)
	var lo := Vector3.ONE * INF
	var hi := -Vector3.ONE * INF
	var spot := Vector3.ZERO
	for p in _bodies(w):
		var he := Vector3.ONE * 0.1
		if p is VoxelPart:
			he = (p as VoxelPart).half_ext
		var xf: Transform3D = (p as Node3D).global_transform
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var q: Vector3 = xf * Vector3(he.x * sx, he.y * sy, he.z * sz) - spot
					var v := Vector3(q.dot(side), q.y, q.dot(fwd))
					lo = lo.min(v)
					hi = hi.max(v)
	lo.y = 0.0
	return AABB(lo, hi - lo)

## The box a card's foes fill together (as _box_of).
func _row_box(list: Array, side: Vector3) -> AABB:
	var all := AABB()
	var first := true
	for w in list:
		if not is_instance_valid(w):
			continue
		var bx := _box_of(w, side)
		all = bx if first else all.merge(bx)
		first = false
	return all

## The view fitted to a card's foes: far enough to hold them all, their middle its aim.
func _fit(c: Dictionary, side: Vector3) -> void:
	var list: Array = (c.foes as Array).filter(func(w): return is_instance_valid(w))
	if list.is_empty():
		return
	var fwd := Vector3(-side.z, 0, side.x)
	var all := _row_box(list, side)
	var mid := all.position + all.size * 0.5
	c.centre = side * mid.x + fwd * mid.z + Vector3(0, mid.y, 0)
	c.box = all
	var half_v := deg_to_rad(FOV * 0.5)
	var aspect := float(_view().x) / float(_view().y)
	var need_h := all.size.y * 0.5 / (0.66 * tan(half_v))
	var width_share := 0.74 if c.has("backdrop") else 0.8
	var need_w := all.size.x * 0.5 / (width_share * tan(half_v) * aspect)
	var distance := maxf(need_h, need_w) + all.size.z * 0.5
	# The dragon towers over a human and extends well beyond the usual
	# dolly limit. Keep the head and the tips of the wings below the title.
	c.dist = clampf(distance * 1.1, 2.4, 28.0) if _dragon_choice() else clampf(distance, 2.4, FOE_R + 4.0)

## The view of a card: from the arena's middle toward its foes, low (they stand over it, the
## stands and the sky behind them), swinging slowly round them; nearer while the card is forward;
## turned by a drag and a little by the pointer.
func _place(c: Dictionary, t: float) -> void:
	if not c.has("cam") or not is_instance_valid(c.cam):
		return
	var cam: Camera3D = c.cam
	var dir: Vector3 = c.dir
	var j := cards.find(c)
	var look: Vector2 = c.look
	var orbit := sin(t * 0.3 + float(j) * 1.7) * 0.16 + float(c.turn) + look.x * 0.3
	var yaw := atan2(dir.x, dir.z) + PI + orbit
	if c.has("backdrop"):
		PortraitStage.arrange(c.backdrop, Vector2((c.vp as SubViewport).size), orbit, float(c.near), look.y)
	var zoom := 0.055 if _dragon_choice() else 0.14
	var d: float = float(c.dist) * (1.0 - zoom * float(c.near))
	var ctr: Vector3 = c.centre
	var bx: AABB = c.box
	var h := maxf(0.35, ctr.y * 0.62 - look.y * 0.5)
	var aim_y := ctr.y + bx.size.y * 0.1
	if c.has("backdrop"):
		# A wide pack or a low snake needs visible ground beneath it. Anchor
		# its feet below the far wall and reveal the contact shadows.
		h = maxf(h, d * 0.17)
		aim_y = maxf(aim_y, d * 0.19)
	cam.position = Vector3(ctr.x, 0, ctr.z) + Vector3(sin(yaw), 0, cos(yaw)) * d + Vector3(0, h, 0)
	cam.look_at(Vector3(ctr.x, aim_y, ctr.z))
	if c.has("fill") and is_instance_valid(c.fill):
		var fill: OmniLight3D = c.fill
		fill.position = Vector3(ctr.x, 0, ctr.z) + Vector3(sin(yaw + 0.5), 0, cos(yaw + 0.5)) * (d * 0.45) + Vector3(0, ctr.y + bx.size.y * 0.4 + 0.6, 0)
		fill.omni_range = d * 1.6 + 2.0

## The foes of the card come forward stand as they stand in a fight (their own balance, their
## breath, a beast's restlessness); the others, once they have taken their stance, hold still.
func _physics_process(dt: float) -> void:
	if world == null:
		return
	for j in cards.size():
		var c: Dictionary = cards[j]
		for w in c.foes:
			if not is_instance_valid(w) or w.torso == null:
				continue
			var t: float = float(w.get_meta("settle", 0.0))
			var held: bool = bool(w.get_meta("held", false))
			if t < SETTLE or (j == at and not done):
				if held:
					_hold(w, false)
				w.set_meta("settle", t + dt)
				w.control(dt, STANCE)
				# He holds his mark: a soft spring on the torso (Match's champion's).
				var d: Vector3 = (w.get_meta("anchor") as Vector3) - w.torso.global_position
				var v: Vector3 = w.torso.linear_velocity
				w.torso.apply_central_force(Vector3(d.x * 600.0 - v.x * 60.0, 0, d.z * 600.0 - v.z * 60.0) * w.torso.mass)
			elif not held:
				_hold(w, true)

## A card's foes still coming in, or taking their stance.
func _settling(c: Dictionary) -> bool:
	if world == null:
		return false
	return not bool(c.get("built", false)) or (c.foes as Array).any(func(w): return is_instance_valid(w) and not bool(w.get_meta("held", false)))

## A card's foes all in, each a moment in his place on his feet (or none could be built).
func _standing(c: Dictionary) -> bool:
	return bool(c.get("built", false)) and (c.foes as Array).all(func(w): return not is_instance_valid(w) or bool(w.get_meta("held", false)) or float(w.get_meta("settle", 0.0)) >= STAND)

## The gate over a card's view drawn up: its foes stand there, ready. The dark of the passage gives
## way first, the foes seen through the bars; the portcullis jolts as the winch takes its weight,
## then rises, slow at first, swaying a little on its chains, out of sight.
func _lift(c: Dictionary) -> void:
	c.up = true
	var bars: Control = c.bars
	var put := func(v: float, k: String):
		bars.set_meta(k, v)
		bars.queue_redraw()
	var tw := bars.create_tween()
	tw.tween_method(put.bind("dark"), 1.0, 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(put.bind("jolt"), 0.0, -6.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(put.bind("jolt"), -6.0, -2.0, 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_method(put.bind("up"), 0.0, 1.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): bars.get_parent().visible = false)

## The gate's iron bars over a card's view, with the dark of the passage behind them (`dark`: 1 the
## passage, 0 the arena seen through the bars) and the sand's light at its foot; `jolt` and `up`
## (0 down, 1 drawn up out of sight) lift it, swaying on its chains as it goes.
static func _draw_bars(ci: Control) -> void:
	var sz := ci.size
	var dark_ := float(ci.get_meta("dark", 1.0))
	if dark_ > 0.0:
		ci.draw_texture_rect(_passage(), Rect2(Vector2.ZERO, sz), false, Color(1, 1, 1, dark_))
	var up := float(ci.get_meta("up", 0.0))
	var dy := -up * (sz.y + 24.0) + float(ci.get_meta("jolt", 0.0)) * (1.0 - up)
	var dx := sin(up * 31.0) * 1.2 * sin(up * PI)
	var iron := Color(0.16, 0.145, 0.13)
	var lit := Color(0.44, 0.37, 0.28)
	var dark := Color(0.055, 0.045, 0.038)
	var n := maxi(5, int(round(sz.x / 36.0)))
	var gap := sz.x / float(n)
	var foot := sz.y - 18.0
	for k in n:
		var x := gap * (k + 0.5) + dx
		ci.draw_rect(Rect2(x - 4.5, dy, 9.0, foot), iron)
		ci.draw_rect(Rect2(x - 4.5, dy, 2.0, foot), lit)
		ci.draw_rect(Rect2(x + 2.5, dy, 2.0, foot), dark)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 4.5, dy + foot), Vector2(x + 4.5, dy + foot), Vector2(x, dy + sz.y - 2.0)]), iron)
		ci.draw_line(Vector2(x - 4.5, dy + foot), Vector2(x, dy + sz.y - 2.0), lit, 1.5)
	for r in [0.17, 0.46, 0.75]:
		var y: float = dy + sz.y * float(r)
		ci.draw_rect(Rect2(dx, y - 5.0, sz.x, 10.0), iron)
		ci.draw_rect(Rect2(dx, y - 5.0, sz.x, 2.0), lit)
		ci.draw_rect(Rect2(dx, y + 3.0, sz.x, 2.0), dark)
		for k in n:
			var x := gap * (k + 0.5) + dx
			ci.draw_rect(Rect2(x - 4.0, y - 4.0, 8.0, 8.0), Color(0.3, 0.25, 0.18))
			ci.draw_rect(Rect2(x - 3.0, y - 3.0, 3.0, 3.0), Color(0.62, 0.52, 0.36))

## A foe held as he stands (every part of him kept where it is), or let go again.
func _hold(w: Fighter, on: bool) -> void:
	for b in _bodies(w):
		if b is RigidBody3D:
			(b as RigidBody3D).freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			(b as RigidBody3D).freeze = on
			(b as RigidBody3D).linear_velocity = Vector3.ZERO
			(b as RigidBody3D).angular_velocity = Vector3.ZERO
	w.set_meta("held", on)

func _process(dt: float) -> void:
	_t += dt
	for j in cards.size():
		var c: Dictionary = cards[j]
		c.near = move_toward(float(c.near), 1.0 if j == at else 0.0, dt * 2.2)
		c.look = (c.look as Vector2).lerp(c.look_to if c.hover else Vector2.ZERO, minf(1.0, dt * 5.0))
		# Only a card that is forward (or coming forward, or going back), pointed at, or whose foes
		# are still coming in or taking their stance is drawn every frame; the others keep their
		# last picture, their view still: one arena drawn a frame, not three.
		var live: bool = j == at or float(c.near) > 0.0 or bool(c.hover) or _settling(c)
		if c.has("bars") and not bool(c.get("up", false)) and _standing(c):
			_lift(c)
		var vp: SubViewport = c.vp
		if live:
			c.t = float(c.get("t", 0.0)) + dt
			_place(c, float(c.t))
			if vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
				vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		elif vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if refresh.is_valid():
		_refresh_t -= dt
		if _refresh_t <= 0.0:
			_refresh_t = 0.5
			refresh.call(self)

# ---------- Picking ----------

func _hover(i: int, on: bool) -> void:
	if i >= cards.size():
		return
	cards[i].hover = on
	# A player crossing the other portraits to reach Fight must keep
	# the choice already made. Hover turns the view, a click selects.

## Card `i` comes forward (clicked, or picked with the keys): bigger, lit in gold, its foes
## stirring; the others a little back and darker.
func _focus(i: int, sound := true) -> void:
	if cards.is_empty() or done:
		return
	var was := at
	at = clampi(i, 0, cards.size() - 1)
	if was != at:
		_prefetch_selection()
	for j in cards.size():
		_style(j)
	if sound and was != at:
		Sfx.ui("tick")

func _prefetch_selection() -> void:
	if not previews or offers.is_empty():
		return
	ArenaMap.prefetch(cards[at].arena_id)

func _style(j: int, tween := true) -> void:
	var c: Dictionary = cards[j]
	var lit: bool = j == at
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.088, 0.065, 0.047, 0.98) if lit else Color(0.07, 0.052, 0.038, 0.97)
	b.border_color = UIStyle.GOLD_LIGHT if lit else (UIStyle.GOLD if mine == j else UIStyle.BRONZE_DARK)
	b.set_border_width_all(3)
	b.set_corner_radius_all(5)
	b.shadow_color = Color(0, 0, 0, 0.55)
	b.shadow_size = 8 if lit else 4
	var p: PanelContainer = c.panel
	p.add_theme_stylebox_override("panel", b)
	p.z_index = 1 if lit else 0
	if c.has("go"):
		var go: Button = c.go
		if party and not host:
			go.text = Loc.t("Your pick") if j == mine else Loc.t("Pick this fight")
		else:
			go.text = Loc.t("Fight")
		go.modulate.a = 1.0 if lit or (party and j == mine) else 0.73
	c.detail.visible = lit
	c.go.visible = lit
	if lit:
		sheet.choose(j, c.arena_id)
	var s := 1.0 if lit else 0.975
	var v := 1.0 if lit else 0.91
	p.pivot_offset = p.size * 0.5
	if not tween or not is_inside_tree():
		p.scale = Vector2.ONE * s
		p.modulate = Color(v, v, v, p.modulate.a)
		return
	var tw := p.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "scale", Vector2.ONE * s, 0.16)
	for ch in ["r", "g", "b"]:
		tw.tween_property(p, "modulate:" + ch, v, 0.16)

## A card's button (or a double click on it): alone, through the gate to it; in a room, it is my pick, and
## the host's pick takes the party through (there is no button of its own for that).
func _press(i: int) -> void:
	if done:
		return
	_focus(i, false)
	if party:
		_vote(i)
		if host:
			if refresh.is_valid():
				refresh.call(self)   # (the card they are led to, his pick counted)
			_go(i)
		return
	_go(i)

## In a room: card `i` is my pick.
func _vote(i: int) -> void:
	if done or not party:
		return
	mine = clampi(i, 0, cards.size() - 1)
	for j in cards.size():
		_style(j)
	Sfx.ui("tick")
	voted.emit(mine)

## Through the gate (alone to card `i`; the host leads the party through, his own pick `i`): the
## horn, the other cards gone, the screen dark, then the fight.
func _go(i: int) -> void:
	if done or (party and not host):
		return
	if party and lead_block != "":
		return
	# The departure preview follows the majority. Keep i as the host's
	# vote when chosen is emitted for the authoritative tally.
	var to := lead_to if party and lead_to >= 0 and lead_to < cards.size() else i
	if at != to:
		_focus(to, false)
	done = true
	Sfx.ui("horn", 0.35)
	for j in cards.size():
		var p: Control = cards[j].panel
		var tw := p.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if j == to:
			tw.tween_property(p, "scale", Vector2.ONE * 1.08, 0.4)
		else:
			# Accepting while the cards enter must not start two opposing
			# alpha tweens. The selected card can finish appearing normally.
			var arrival: Tween = cards[j].get("arrival")
			if arrival != null and arrival.is_valid():
				arrival.kill()
			tw.tween_property(p, "modulate:a", 0.0, 0.25)
	var ft := create_tween()
	ft.tween_interval(0.15)
	ft.tween_property(fade, "color:a", 1.0, 0.35)
	ft.tween_callback(func(): chosen.emit(i))

## The party's picks on their cards (`by`: names a card), and the card the host leads them to.
## `roster`: [[name, card or -1], ...] for every one of the party (shown above the cards: who is for what, who is still choosing).
func set_votes(by: Array, lead_to_ := -1, roster := []) -> void:
	if _votes_shown == [by, lead_to_, roster]:
		return
	_votes_shown = [by.duplicate(true), lead_to_, roster.duplicate(true)]
	lead_to = lead_to_
	if votes_row != null and is_instance_valid(votes_row):
		# One short line, not a row of boxes (user: "the others' choices should not take much of the screen: small and concise"):
		# who is for which fight is on the cards (a small name on each), and here only who is still choosing.
		var waiting: Array = roster.filter(func(r): return int(r[1]) < 0 or int(r[1]) >= cards.size()).map(func(r): return String(r[0]))
		var status := ""
		if not roster.is_empty():
			status = Loc.t("Still choosing: %s") % ", ".join(PackedStringArray(waiting)) if not waiting.is_empty() else Loc.t("Everyone has voted")
		sheet.show_votes(status)
	for j in cards.size():
		var box: HFlowContainer = cards[j].chips
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
		var names: Array = by[j] if j < by.size() and by[j] is Array else []
		if j == lead_to and party and not names.is_empty():
			var leader := _chip(Loc.t("The party's pick · %d of %d") % [names.size(), maxi(names.size(), roster.size())] if not roster.is_empty() else Loc.t("The party's pick"), UIStyle.GOLD_LIGHT, Color(0.42, 0.3, 0.1))
			leader.name = "PartyLeader"
			box.add_child(leader)
		for n in names.slice(0, Net.CAMPAIGN_PLAYERS):
			box.add_child(_chip(String(n), UIStyle.TEXT, Color(0.18, 0.13, 0.09)))

## Back to the yard.
func close() -> void:
	if done:
		return
	done = true
	if previews:
		ArenaMap.prefetch("")
	closed.emit()

func _exit_tree() -> void:
	_budgets(false)
	if previews and is_instance_valid(get_viewport()):
		get_viewport().disable_3d = _was_3d_off
	if arena and is_instance_valid(arena):
		arena.crowd_mat = null   # (its going does not hush the yard's arena: Arena._exit_tree)

func _unhandled_input(e: InputEvent) -> void:
	if done:
		return
	var toggle: bool = (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_C) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_Y)
	if toggle and is_instance_valid(ring_switch) and at == 0:
		ring_switch.button_pressed = not ring_switch.button_pressed
	elif e.is_action_pressed("ui_left") or e.is_action_pressed("va_left"):
		_focus(at - 1)
	elif e.is_action_pressed("ui_right") or e.is_action_pressed("va_right"):
		_focus(at + 1)
	elif (e.is_action_pressed("ui_accept") or e.is_action_pressed("va_kick")) and not e.is_echo():
		_press(at)
	elif e.is_action_pressed("ui_cancel"):
		# (Taken before the cards close: closing takes them out of the tree, where there is no viewport to tell, and the
		# yard's own Esc would then open the pause menu on the same press.)
		get_viewport().set_input_as_handled()
		close()
		return
	else:
		return
	get_viewport().set_input_as_handled()
