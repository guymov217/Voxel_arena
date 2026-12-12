extends RefCounted
## Campaign layouts. The play space and its colliders are built identically with and without rendering.

const IDS := ["twilight_forest", "marsh", "ruined_temple", "lava_cave", "frozen_lake", "dragon_lair"]
const MARSH_SLOW := 0.88
const ICE_BRAKE := 0.85
const DRY_Z := 4.6
const ICE_STRIPS := [Rect2(-13.0, -8.0, 26.0, 3.8), Rect2(-13.0, 4.2, 26.0, 3.8)]
const LAVA_VENTS := [Vector2(-7.0, -6.6), Vector2(6.6, 6.2), Vector2(0.0, -7.8), Vector2(5.7, -5.0)]
const VENT_RADIUS := 2.5
const LANDING_RADIUS := 13.3
const FOREST_FIXED := [Vector3(-8.7, 0, -7.0), Vector3(-8.2, 0, 6.5), Vector3(8.6, 0, -6.9), Vector3(8.6, 0, 6.5), Vector3(-4.0, 0, 9.2), Vector3(4.4, 0, -9.1)]
const FOREST_MARKED := [Vector3(-5.4, 0, -3.2), Vector3(5.4, 0, 3.2)]
const FOREST_FIXED_SIZE := Vector3(1.05, 5.3, 1.05)
const FOREST_MARKED_SIZE := Vector3(1.08, 5.6, 1.08)
const TEMPLE_ARCHES := [Vector3(0, 0, -8.6), Vector3(0, 0, 8.6)]
const TEMPLE_PIER_X := [-2.1, 2.1]
const TEMPLE_PIER_SIZE := Vector3(1.32, 3.68, 1.62)
const TEMPLE_MARKED := [Vector3(-5.4, 0, -4.9), Vector3(4.7, 0, 4.9), Vector3(0.6, 0, -3.4)]
const TEMPLE_MARKED_SIZE := Vector3(1.15, 4.25, 1.15)
const MARSH_ROCKS := [Vector3(-7.7, 0, 10.2), Vector3(7.2, 0, -10.2), Vector3(-7.4, 0, -0.8), Vector3(7.6, 0, 0.8)]
const MARSH_ROCK_SIZE := Vector3(2.1, 1.02, 1.25)
const LAVA_ROCKS := [Vector3(-10.8, 0, -9), Vector3(10.7, 0, 8.6), Vector3(-5.4, 0, 8.8), Vector3(9.7, 0, -8.6)]
const LAVA_ROCK_SIZE := Vector3(2.35, 1.75, 1.78)
const ICE_ROCKS := [Vector3(-9.6, 0, -10.2), Vector3(9.6, 0, 10.2), Vector3(-7.0, 0, 10.4), Vector3(7.0, 0, -10.4)]
const ICE_ROCK_SIZE := Vector3(2.6, 1.18, 1.35)
const LAIR_FIXED := [Vector3(-14.6, 0, -9.6), Vector3(14.6, 0, 9.6)]
const LAIR_MARKED := [Vector3(-14.6, 0, 9.6), Vector3(14.6, 0, -9.6)]
const LAIR_FIXED_SIZE := Vector3(3.9, 3.95, 2.5)
const LAIR_MARKED_SIZE := Vector3(3.75, 3.4, 2.40)
const MAPS := {
	"twilight_forest": {
		"name": "Twilight Forest", "rules": "Trunks block sight. A marked tree creaks before it falls. Keep clear of its marked path.",
		"half": Vector2(17, 14), "sky": "evening", "ground": Color("#37483a"), "edge": Color("#334b3c"), "moss": Color("#737b46"),
		"light": Color("#ffcf99"), "ambient": Color("#818bb5"), "fog": Color("#577077"), "depth": 0.011,
	},
	"marsh": {
		"name": "The Marsh", "rules": "Shallow water slows ground movement. The two dry causeways stay firm underfoot.",
		"half": Vector2(16, 14), "sky": "overcast", "ground": Color("#665b49"), "edge": Color("#515844"), "moss": Color("#78886d"),
		"light": Color("#dfd9b5"), "ambient": Color("#9bbbc3"), "fog": Color("#869a94"), "depth": 0.008,
	},
	"ruined_temple": {
		"name": "The Shattered Temple", "rules": "Three marked columns can fall. Two stone arches stay standing. Leave the marked fall path.",
		"half": Vector2(17, 13), "sky": "golden", "ground": Color("#3e3833"), "edge": Color("#9d8465"), "moss": Color("#b49c80"),
		"light": Color("#ffe0a6"), "ambient": Color("#8eabd0"), "fog": Color("#bc9b81"), "depth": 0.006,
	},
	"lava_cave": {
		"name": "The Lava Cave", "rules": "A marked circle warns of falling rock. Hot ground briefly slows anyone who crosses it.",
		"half": Vector2(18, 14), "sky": "evening", "ground": Color("#352d32"), "edge": Color("#4b3837"), "moss": Color("#876151"),
		"light": Color("#ff9462"), "ambient": Color("#8e826a"), "fog": Color("#926344"), "depth": 0.01,
	},
	"frozen_lake": {
		"name": "The Frozen Lake", "rules": "Two strips of smooth ice weaken braking. Cracks form a rough patch you can use for grip.",
		"half": Vector2(18, 15), "sky": "overcast", "ground": Color("#687a88"), "edge": Color("#6e8d9f"), "moss": Color("#bccbd1"),
		"light": Color("#f0e6ce"), "ambient": Color("#9dbde5"), "fog": Color("#a8becb"), "depth": 0.006,
	},
	"dragon_lair": {
		"name": "The Dragon's Lair", "rules": "The central stone is open for landing. Take shelter behind the flank rocks when the dragon draws breath.",
		"half": Vector2(24, 20), "sky": "evening", "ground": Color("#413937"), "edge": Color("#403c41"), "moss": Color("#766457"),
		"light": Color("#ffc193"), "ambient": Color("#9d9fb8"), "fog": Color("#786b69"), "depth": 0.007,
	},
}

static var _resolved := {}
static var _voxel_box: BoxMesh

static func info(id: String) -> Dictionary:
	if not MAPS.has(id):
		return {}
	if _resolved.has(id):
		return _resolved[id]
	var spec: Dictionary = MAPS[id]
	var half: Vector2 = spec.half
	var layout := {
		"name": spec.name, "rules": spec.rules, "sky": spec.sky, "half": half, "bowl": false,
		"spawn": _spawns(half, id == "dragon_lair"),
		"look": {
			"sun_rot": Vector3(-32, -118, 0), "sun_color": spec.light, "sun_energy": 1.20 if id == "marsh" else 1.1,
			"ambient_color": spec.ambient, "ambient_energy": 0.84 if id in ["ruined_temple", "frozen_lake"] else 0.96, "fog_color": spec.fog, "fog_density": spec.depth,
			"vol_density": 0.001, "glow": 0.65, "ground": spec.ground, "contrast": 1.06,
			"sky": {"top_color": spec.ambient.darkened(0.55), "mid_color": spec.fog.darkened(0.35), "horizon_color": spec.light.darkened(0.18),
				"ground_color": spec.ground, "cloud_light": spec.light.lightened(0.25), "cloud_shade": spec.fog.darkened(0.3), "haze": 0.3},
		},
	}
	_resolved[id] = layout
	return layout

static func _spawns(h: Vector2, dragon: bool) -> Dictionary:
	var a := []
	var b := []
	for z in [-1.55, 1.55, -4.6, 4.6, -7.5, 7.5, -10.0, 10.0]:
		a.append(Vector2(-h.x + 2.15, z))
		b.append(Vector2(h.x - 2.15, -z))
	var ax := h.x - 4.5
	var bx := 13.6 if dragon else ax
	return {
		"a": a, "b": b, "big_a": [Vector2(-ax, 0), Vector2(-ax, 4)], "big_b": [Vector2(bx, 0), Vector2(bx, -4)],
		"ring": [a[0], b[0], Vector2(-h.x * 0.45, -h.y + 2), Vector2(h.x * 0.45, h.y - 2),
			Vector2(h.x * 0.45, -h.y + 2), Vector2(-h.x * 0.45, h.y - 2), a[7], b[7]],
		"hill": Vector2.ZERO,
	}

## Shared with the gate's flat preview. Draw no scene or physics objects to get these footprints.
static func preview_cover(id: String) -> Array:
	var out := []
	match id:
		"twilight_forest":
			_preview_group(out, FOREST_FIXED, FOREST_FIXED_SIZE)
			_preview_group(out, FOREST_MARKED, FOREST_MARKED_SIZE, true)
		"ruined_temple":
			for p in TEMPLE_ARCHES:
				_preview_group(out, [p + Vector3(TEMPLE_PIER_X[0], 0, 0), p + Vector3(TEMPLE_PIER_X[1], 0, 0)], TEMPLE_PIER_SIZE)
			_preview_group(out, TEMPLE_MARKED, TEMPLE_MARKED_SIZE, true)
		"marsh": _preview_group(out, MARSH_ROCKS, MARSH_ROCK_SIZE)
		"lava_cave": _preview_group(out, LAVA_ROCKS, LAVA_ROCK_SIZE)
		"frozen_lake": _preview_group(out, ICE_ROCKS, ICE_ROCK_SIZE)
		"dragon_lair":
			_preview_group(out, LAIR_FIXED, LAIR_FIXED_SIZE)
			_preview_group(out, LAIR_MARKED, LAIR_MARKED_SIZE, true)
	return out

static func _preview_group(out: Array, positions: Array, dimensions: Vector3, breakable := false) -> void:
	var footprint := Vector2(dimensions.x, dimensions.z)
	for at: Vector3 in positions:
		out.append({"box": Rect2(Vector2(at.x, at.z) - footprint * 0.5, footprint), "breakable": breakable})

static func build(holder: Node3D, obs: Array, id: String, visuals: bool) -> void:
	var spec: Dictionary = MAPS[id]
	var h: Vector2 = spec.half
	if visuals:
		_ground(holder, h, id, spec.ground)
		_border(holder, spec, id)
	match id:
		"ruined_temple":
			_ruin(holder, obs, spec, visuals)
		"twilight_forest":
			_forest(holder, obs, spec, visuals)
		"marsh":
			_marsh(holder, obs, spec, visuals)
		"lava_cave":
			_lava(holder, obs, spec, visuals)
		"frozen_lake":
			_frozen(holder, obs, spec, visuals)
		"dragon_lair":
			_dragon(holder, obs, spec, visuals)

static func _ground(holder: Node3D, h: Vector2, id: String, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "CourtFloor"
	var plane := PlaneMesh.new()
	plane.size = (h + Vector2.ONE) * 2.0
	mi.mesh = plane
	# Reuse the arena's fine voxel grain, with a different palette and no
	# raked circular rim. Keep the mesh level with the physics ground.
	var base := "floor_earth" if id in ["twilight_forest", "marsh", "frozen_lake"] else "floor_slab"
	var surface := ArenaMap._floor_material(base, "floor_earth")
	if surface:
		surface.set_shader_parameter("radius", h.length() + 3.0)
		surface.set_shader_parameter("court_ground", col)
		mi.material_override = surface
	else:
		mi.material_override = _mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)

static func _border(holder: Node3D, spec: Dictionary, id: String) -> void:
	var h: Vector2 = spec.half
	if id == "ruined_temple":
		_sanctuary(holder, spec)
		return
	var stones := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var cliff := id in ["lava_cave", "dragon_lair"]
	for side in [-1.0, 1.0]:
		_gate_art(holder, stones, h, spec, id, side)
		if cliff:
			continue
		for n in range(-int(h.x), int(h.x) + 1, 2):
			_retaining_wall(stones, Vector3(n, 0, side * (h.y + 1.0)), 0.0, side, spec, rng, id == "frozen_lake")
		for n in range(-int(h.y), int(h.y) + 1, 2):
			if absf(n) >= 2.7:
				_retaining_wall(stones, Vector3(side * (h.x + 1.04), 0, n), PI * 0.5, side, spec, rng, id == "frozen_lake")
	batch(holder, "CourtBoundary", stones)
	if cliff:
		preload("res://scripts/game/court_caldera.gd").build(holder, spec, id)
	else:
		preload("res://scripts/game/court_wilderness.gd").build(holder, spec, id)

static func _gate_art(holder: Node3D, stones: Array, half: Vector2, spec: Dictionary, id: String, side: float) -> void:
	var x := side * (half.x + 0.80)
	var yaw := -side * PI * 0.5
	var gate := _scenery_model(holder, "ludus_gate", Vector3(x, 0, 0), yaw, Vector3(1.23, 0.99, 1.08), true)
	if gate == null:
		stone(stones, Vector3(x, 1.63, 0), Vector3(1.17, 3.26, 4.75), spec.moss)
	for sign_ in [-1.0, 1.0]:
		var pier := Vector3(side * (half.x + 1.16), 0, sign_ * 2.93)
		var accent: Color = spec.edge.lerp(spec.moss, 0.35)
		stone(stones, pier + Vector3.UP, Vector3(1.9, 1.98, 1.64), accent.darkened(0.1))
		stone(stones, pier + Vector3.UP * 2.15, Vector3(1.43, 0.41, 1.47), accent)
		if id == "ruined_temple" or id == "dragon_lair":
			_scenery_model(holder, "stele", pier + Vector3(side * 0.04, 0, sign_ * 0.22), yaw, Vector3(0.85, 0.97, 0.86))
		elif id == "frozen_lake":
			stone(stones, pier + Vector3.UP * 2.38, Vector3(1.23, 0.11, 1.36), Color("#bdd1d7"))

## Reuse the precinct's actual carved stonework. Break up the skyline with
## damaged stretches of wall and leave the two entrances unobstructed.
static func _sanctuary(holder: Node3D, spec: Dictionary) -> void:
	var h: Vector2 = spec.half
	var trim := []
	for side in [-1.0, 1.0]:
		_gate_art(holder, trim, h, spec, "ruined_temple", side)
		for i in 12:
			var panel: String = ArenaMap.TEMPLE_S[(i + (4 if side < 0 else 0)) % ArenaMap.TEMPLE_S.size()]
			var p := Vector3((i - 5.5) * 3.0, 0.0, side * (h.y + 0.51))
			_scenery_model(holder, "tc_wall_" + panel, p, PI if side > 0 else 0.0, Vector3.ONE, true)
		for sign_ in [-1.0, 1.0]:
			var panels: Array = ["torch", "niche", "panel", "breach"] if side * sign_ > 0 else ["trophy", "window", "plain", "niche"]
			for j in 4:
				var p := Vector3(side * (h.x + 0.5), 0.0, sign_ * (3.9 + 3.0 * j))
				_scenery_model(holder, "tc_wall_" + panels[j], p, -side * PI * 0.5, Vector3.ONE, true)
			var corner := Vector3(side * (h.x + 0.66), 0.0, sign_ * (h.y + 0.63))
			_scenery_model(holder, "column_broken", corner, side, Vector3(1.5, 1.9, 1.5), true)
			var pedestal := Vector3(side * (h.x + 1.25), 0.0, sign_ * 6.1)
			stone(trim, pedestal + Vector3.UP * 1.25, Vector3(2.1, 2.5, 2.4), spec.edge)
			stone(trim, pedestal + Vector3.UP * 2.58, Vector3(2.4, 0.23, 2.6), spec.moss)
			_scenery_model(holder, "statue_marble", pedestal + Vector3.UP * 2.69, -side * 1.35, Vector3.ONE * 1.57, true)
	batch(holder, "SanctuaryPlinths", trim)
	ArenaMap._backdrop_temple(holder, h)
	_scenery_model(holder, "aqueduct", Vector3(-4.0, 0, -h.y - 12.0), 0.18, Vector3(1.25, 0.59, 0.85))
	_scenery_model(holder, "temple_front2", Vector3(1.2, -0.8, h.y + 6.3), PI, Vector3.ONE * 0.87, true)

## Split courses, broken corners and a dark foot in the damp earth.
static func _retaining_wall(boxes: Array, at: Vector3, yaw: float, side: float, spec: Dictionary,
		rng: RandomNumberGenerator, snowy: bool) -> void:
	var axis := Vector3(cos(yaw), 0.0, -sin(yaw))
	var back := Vector3(sin(yaw), 0.0, cos(yaw)) * side
	var color: Color = spec.edge
	var rows := rng.randi_range(4, 7)
	var h := rows * 0.32
	stone(boxes, at + back * 0.32 + Vector3.UP * h * 0.48, Vector3(2.1, h, 2.04), color.darkened(0.27), yaw)
	for row in rows:
		var count := 2 + row % 2
		var width := 2.0 / count
		for j in count:
			var centre := at + axis * (-1.0 + (j + 0.5) * width)
			var tone := color.lerp(spec.moss, rng.randf_range(0.05, 0.36))
			var p := centre - back * rng.randf_range(0.63, 0.71) + Vector3.UP * (0.16 + row * 0.32)
			stone(boxes, p, Vector3(width - 0.013, 0.31, 0.59), tone.darkened(0.19 / (row + 1)), yaw)
			if row == rows - 1:
				var cap: Color = Color("#afc3cd") if snowy else spec.moss.darkened(rng.randf_range(0.0, 0.24))
				stone(boxes, centre + Vector3.UP * (h + 0.039), Vector3(width, rng.randf_range(0.09, 0.21), 2.06), cap, yaw)

static func _scenery_model(holder: Node3D, name_: String, at: Vector3, yaw: float, scale_: Vector3, shadows := false) -> Node3D:
	var model := VoxelArt.place(holder, name_, at, yaw)
	if model != null:
		model.scale = scale_
		if not shadows:
			ArenaMap._no_shadow(model)
	return model

static func _ruin(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for arch in TEMPLE_ARCHES:
		_arch(holder, obs, arch, spec, vis)
	for spot in TEMPLE_MARKED:
		var b := _breakable(holder, obs, spot, TEMPLE_MARKED_SIZE, "marble", vis)
		b.set_meta("map_fall", {"length": 4.25, "warning": 1.5, "radius": 0.8, "directions": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]})
		if vis:
			_column(b.visual, spec.moss, 4.25, true)
	if vis:
		var tiles := []
		var r := RandomNumberGenerator.new()
		r.seed = 725
		# Worn ashlar courses. The stagger breaks up long, straight grout lines.
		for row in 22:
			var z := (row - 10.5) * 1.2
			for i in 19:
				var x := (i - 9) * 1.88 + (row % 2 - 0.5) * 0.94
				var tone: Color = Color("#74604f").lerp(Color("#ae9372"), r.randf())
				stone(tiles, Vector3(x, -0.013, z), Vector3(1.86, 0.036, 1.18), tone)
		# Tessellated terracotta border, outside the fighting lanes.
		for side in [-1.0, 1.0]:
			for offset in [0.0, 0.63]:
				stone(tiles, Vector3(0, 0.008, side * (10.94 + offset)), Vector3(32, 0.014, 0.086), Color("#542f27"))
			for n in 64:
				var pos := Vector3((n - 31.5) * 0.50, 0.008, side * 11.25)
				stone(tiles, pos, Vector3(0.30, 0.014, 0.30), Color("#99502f") if n % 2 == 0 else Color("#bc934c"), PI * 0.25)
		for i in 275:
			var at := Vector3(r.randf_range(-16.7, 16.7), 0.016, r.randf_range(11.77, 12.98) * (-1.0 if i % 2 else 1.0))
			var width := r.randf_range(0.04, 0.28)
			stone(tiles, at, Vector3(width, width * 0.64, width * 0.91), spec.edge.darkened(r.randf() * 0.4), r.randf() * PI)
		batch(holder, "MarblePaving", tiles, false)

static func _arch(holder: Node3D, obs: Array, p: Vector3, spec: Dictionary, vis: bool) -> void:
	for x in TEMPLE_PIER_X:
		var s := p + Vector3(x, 0, 0)
		var b := _cover(holder, obs, s, TEMPLE_PIER_SIZE)
		if vis:
			_column(b, spec.moss, 3.68)
	# Fighter AI routes around the piers. The physical lintel leaves standing fighters and large bodies room.
	_solid(holder, p + Vector3(0, 4.02, 0), Vector3(5.3, 0.68, 1.62))
	if vis:
		var blocks := []
		stone(blocks, p + Vector3(0, 4.03, 0), Vector3(5.3, 0.65, 1.62), spec.moss.lightened(0.12))
		for x in range(-4, 5):
			stone(blocks, p + Vector3(x * 0.55, 4.47 - absf(x) * 0.055, 0), Vector3(0.55, 0.32, 1.35), spec.edge)
		batch(holder, "ArchLintel", blocks)

static func _column(node: Node3D, col: Color, h: float, marked := false) -> void:
	var boxes := []
	var girth := 1.22 if marked else 1.32
	var pillar := _scenery_model(node, "column", Vector3.ZERO, 0.0, Vector3(girth, h / 6.0, girth), true)
	if pillar == null:
		stone(boxes, Vector3(0, 0.5 * h, 0), Vector3(0.84, h, 0.84), col)
	if marked:
		for key in [-1.0, 1.0]:
			stone(boxes, Vector3(0, 1.18, key * 0.38), Vector3(0.78, 0.12, 0.035), Color("#b38c52"))
			stone(boxes, Vector3(key * 0.38, 1.18, 0), Vector3(0.035, 0.12, 0.78), Color("#b38c52"))
	batch(node, "StoneCourses", boxes)

static func _forest(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for i in FOREST_FIXED.size():
		var tr := _cover(holder, obs, FOREST_FIXED[i], FOREST_FIXED_SIZE)
		if vis:
			_tree(tr, 6.1 + float(i % 3), spec, false, i)
	for p in FOREST_MARKED:
		var b := _breakable(holder, obs, p, FOREST_MARKED_SIZE, "wood", vis)
		b.set_meta("map_fall", {"length": 5.6, "warning": 1.2, "radius": 1.15, "directions": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]})
		if vis:
			_tree(b.visual, 5.6, spec, true, 10 + int(p.x > 0.0))
	if not vis:
		return
	var ferns := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 431
	for side in [-1, 1]:
		for i in 16:
			var x := rng.randf_range(-16.4, 16.4)
			var z: float = side * rng.randf_range(11.7, 13.2)
			var rotation := rng.randf() * TAU
			var green: Color = spec.edge.lerp(spec.moss, rng.randf_range(0.38, 0.9))
			for j in 5:
				var a := rotation + j * TAU / 5.0
				var leaf := Vector3(cos(a), 0.0, sin(a))
				stone(ferns, Vector3(x, 0.08, z) + leaf * 0.17, Vector3(0.36, 0.15, 0.12), green, -a)
				stone(ferns, Vector3(x, 0.16, z) + leaf * 0.29, Vector3(0.19, 0.10, 0.085), green.lightened(0.11), -a)
	batch(holder, "Ferns", ferns, false)
	_forest_litter(holder, spec)

static func _forest_litter(holder: Node3D, spec: Dictionary) -> void:
	var flakes := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5153
	for i in 64:
		var c := Vector3(rng.randf_range(-13.8, 13.8), 0.027, rng.randf_range(-12.0, 12.0))
		if absf(c.x) > 12.7 and absf(c.z) < 4.0:
			continue
		var spread := rng.randf_range(0.19, 0.53)
		for leaf in rng.randi_range(4, 9):
			var a := rng.randf() * TAU
			var d := rng.randf_range(0.06, spread)
			var shade: Color = spec.moss.lerp(Color("#866542"), rng.randf_range(0.06, 0.84))
			stone(flakes, c + Vector3(cos(a) * d, float(leaf % 3) * 0.002, sin(a) * d),
				Vector3(rng.randf_range(0.07, 0.12), 0.018, rng.randf_range(0.04, 0.12)), shade, a)
	batch(holder, "ForestLitter", flakes, false)

static func _tree(node: Node3D, h: float, spec: Dictionary, marked: bool, variant: int) -> void:
	var boxes := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4181 + variant * 97
	var bark := Color("#765a41").lerp(Color("#503e32"), rng.randf_range(0.15, 0.68))
	var yaw := rng.randf_range(-0.7, 0.7)
	for i in 4:
		var width := 0.91 - 0.065 * i
		var at := Vector3(0.025 * i, (float(i) + 0.5) * h * 0.20, -0.012 * i)
		stone(boxes, at, Vector3(width, h * 0.203, width), bark.lerp(Color("#9b7350"), 0.08 * i))
		for face in [-1.0, 1.0]:
			var offset := width * rng.randf_range(-0.26, 0.21)
			stone(boxes, at + Vector3(offset, 0, face * width * 0.5), Vector3(0.052, h * 0.184, 0.025), bark.darkened(0.29))
			stone(boxes, at + Vector3(face * width * 0.5, 0, -offset), Vector3(0.025, h * 0.158, 0.062), bark.lightened(0.13))
	for i in 4:
		var a := yaw + i * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		stone(boxes, d * 0.43 + Vector3.UP * 0.14, Vector3(0.55, 0.28, 0.31), bark.darkened(0.15), -a)
	var planted := false
	if variant % 3 != 1:
		# Existing authored umbrella pine canopy, compressed horizontally to keep sightlines open.
		var original := _scenery_model(node, "umbrella_pine", Vector3.ZERO, yaw,
			Vector3(rng.randf_range(0.44, 0.58), h / 8.6, rng.randf_range(0.47, 0.60)), true)
		planted = original != null
	if not planted:
		var green: Color = spec.edge.lerp(Color("#294d35"), 0.5)
		for tier in 4:
			var branch_radius := 1.50 - tier * 0.29
			var y := h * (0.53 + tier * 0.11)
			for q in 4:
				var a := yaw + q * PI * 0.5 + tier * 0.41
				var d := Vector3(cos(a), 0.0, sin(a))
				var at := d * branch_radius * rng.randf_range(0.58, 0.95) + Vector3.UP * y
				var leaves := green.lerp(spec.moss, rng.randf_range(0.04, 0.31))
				stone(boxes, at, Vector3(1.02 - 0.13 * tier, h * 0.102, 0.89 - 0.12 * tier), leaves, -a)
				var normal := Vector3(-d.z, 0, d.x)
				for leaf in 7:
					var outward := rng.randf_range(-0.30, 0.46) * (1.0 - tier * 0.15)
					var sideways := rng.randf_range(-0.43, 0.43) * (1.0 - tier * 0.15)
					var loft := rng.randf_range(-0.13, 0.28)
					var span := rng.randf_range(0.21, 0.36) * (1.0 - tier * 0.10)
					stone(boxes, at + d * outward + normal * sideways + Vector3.UP * loft,
						Vector3(span, span * 0.76, span * 0.91), leaves.lightened(rng.randf_range(-0.1, 0.27)), -a)
		stone(boxes, Vector3(0.04, h * 0.96, 0.07), Vector3(0.53, h * 0.13, 0.54), green.lightened(0.16))
	if marked:
		for face in [-1.0, 1.0]:
			stone(boxes, Vector3(0.03, 1.45, face * 0.438), Vector3(0.91, 0.14, 0.045), Color("#dfb778"))
			stone(boxes, Vector3(face * 0.456, 1.45, 0), Vector3(0.045, 0.14, 0.91), Color("#dfb778"))
	batch(node, "TrunkAndCanopy", boxes)

static func _marsh(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in MARSH_ROCKS:
		_rock(holder, obs, p, MARSH_ROCK_SIZE, spec, vis, "marsh")
	if not vis:
		return
	var pads := []
	var reeds := []
	var shore := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7097
	for zone in water_zones():
		var p := zone.get_center()
		_patch(holder, "ShallowWater", p, zone.size, Color("#486e70"), 0.028, 0.09)
		for i in 9:
			var x := zone.position.x + zone.size.x * (float(i) + 0.6) / 9.0
			var z := zone.position.y + zone.size.y * (0.15 + 0.20 * float(i % 4))
			# Small clusters at the water's edge break up the flat reflection.
			var bank_z := zone.position.y + (0.31 if i % 2 == 0 else zone.size.y - 0.31)
			for leaf in rng.randi_range(3, 9):
				var radius := rng.randf_range(0.064, 0.16)
				var center := Vector3(x + rng.randf_range(-0.77, 0.77), 0.032, bank_z + rng.randf_range(-0.17, 0.17))
				var olive := Color("#495f32").lerp(Color("#98a45c"), rng.randf())
				stone(pads, center, Vector3(radius * 1.96, 0.008, radius * 1.21), olive)
				stone(pads, center, Vector3(radius * 1.24, 0.009, radius * 1.94), olive)
				if leaf == 0 and i % 3 == 1:
					stone(pads, center + Vector3.UP * 0.018, Vector3(0.094, 0.035, 0.101), Color("#e4ccce"))
					stone(pads, center + Vector3.UP * 0.044, Vector3(0.041, 0.031, 0.046), Color("#e9b165"))
			var edge := zone.position.x + (0.15 if i % 2 == 0 else zone.size.x - 0.15)
			for chip in 6:
				var pebble := rng.randf_range(0.08, 0.23)
				var bank := Vector3(edge + rng.randf_range(-0.42, 0.42), 0.034, z + rng.randf_range(-0.66, 0.66))
				var gray := Color("#687665").lerp(Color("#928879"), rng.randf())
				stone(shore, bank, Vector3(pebble, 0.024, pebble * 0.64), gray, rng.randf() * TAU)
			for j in 5:
				var height := rng.randf_range(0.20, 0.52)
				var at := Vector3(edge + rng.randf_range(-0.23, 0.23), 0.5 * height, z + rng.randf_range(-0.32, 0.32))
				stone(reeds, at, Vector3(0.043, height, 0.046), Color("#727849").lightened(rng.randf_range(0.0, 0.2)))
				if j % 2 == 0:
					stone(reeds, at + Vector3.UP * height * 0.51, Vector3(0.065, 0.08, 0.067), Color("#634b35"))
	batch(holder, "WaterLilies", pads, false)
	batch(holder, "BankReeds", reeds, false)
	batch(holder, "BankStones", shore, false)
	for z in [-DRY_Z, DRY_Z]:
		_patch(holder, "DryCauseway", Vector2(0, z), Vector2(29.0, 2.40), Color("#9a8464"), 0.038)

static func water_zones() -> Array[Rect2]:
	return [Rect2(-13.4, -12.2, 26.8, 6.35), Rect2(-13.4, -3.35, 26.8, 6.7), Rect2(-13.4, 5.85, 26.8, 6.35)]

static func _lava(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in LAVA_ROCKS:
		_rock(holder, obs, p, LAVA_ROCK_SIZE, spec, vis, "basalt")
	if not vis:
		return
	var cinders := []
	for p in LAVA_VENTS:
		_patch(holder, "Scoria", p, Vector2(1.46, 1.27), Color("#34222b"), 0.032)
		for i in 7:
			var a := float(i) * TAU / 7.0
			var f := 0.52 + 0.08 * sin(a * 4.0)
			stone(cinders, Vector3(p.x + cos(a) * f, 0.04, p.y + sin(a) * f), Vector3(0.53, 0.085 + 0.025 * cos(a * 3.0), 0.14), Color("#5c3c3b").lightened(i * 0.031), -a + PI * 0.5)
		_patch(holder, "Vent", p, Vector2(0.67, 0.63), Color("#c4583a"), 0.036, 0.53)
	batch(holder, "BasaltFissures", cinders, false)

static func _frozen(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in ICE_ROCKS:
		_rock(holder, obs, p, ICE_ROCK_SIZE, spec, vis, "frost")
	if not vis:
		return
	var glaze := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4539
	for strip: Rect2 in ICE_STRIPS:
		var p: Vector2 = strip.get_center()
		_patch(holder, "SmoothIce", p, strip.size, Color("#5791ab"), 0.024)
		# Drifted snow on the hard shoulder. The icy side of the line
		# follows the actual braking zone to within one ground voxel.
		for side in [-1.0, 1.0]:
			var z: float = p.y + strip.size.y * 0.5 * side
			for i in 104:
				var x: float = strip.position.x + (i + 0.5) * 0.25
				var wind := sin(x * 1.7 + z) * 0.13 + cos(x * 0.84) * 0.12
				var width := maxf(0.08, 0.27 + wind + rng.randf_range(-0.1, 0.1))
				var pos := Vector3(x, 0.011, z + side * (0.5 * width - 0.043))
				var snow := Color("#9db2c0").lerp(Color("#d1dee4"), rng.randf())
				stone(glaze, pos, Vector3(0.25, rng.randf_range(0.037, 0.056), width), snow)
	batch(holder, "IceGlaze", glaze, false)

static func _dragon(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in LAIR_FIXED:
		_rock(holder, obs, p, LAIR_FIXED_SIZE, spec, vis, "lair")
	for p in LAIR_MARKED:
		var b := _breakable(holder, obs, p, LAIR_MARKED_SIZE, "stone", vis, 1.4)
		b.set_meta("map_rock", true)
		if vis:
			_rock_art(b.visual, LAIR_MARKED_SIZE, spec, "lair", true)
	if vis:
		var ring := []
		for i in 26:
			var a := float(i) * TAU / 26.0
			stone(ring, Vector3(LANDING_RADIUS * cos(a), 0.005, LANDING_RADIUS * sin(a)), Vector3(0.13, 0.018, 2.3), spec.moss, -a)
		batch(holder, "LandingRing", ring, false)

static func _rock(holder: Node3D, obs: Array, p: Vector3, size: Vector3, spec: Dictionary, vis: bool, finish: String) -> void:
	var b := _cover(holder, obs, p, size)
	if vis:
		_rock_art(b, size, spec, finish)

static func _rock_art(node: Node3D, s: Vector3, spec: Dictionary, finish: String, sectional := false) -> void:
	var layers := [[], [], []]
	var profiles := {
		"marsh": [Color("#384c42"), Color("#63715c"), Color("#7e8966")],
		"frost": [Color("#4e6977"), Color("#829ba7"), Color("#c2d2d7")],
		"basalt": [Color("#362b2e"), Color("#624647"), Color("#825951")],
		"lair": [Color("#39363f"), Color("#6c5b61"), Color("#968279")],
	}
	var palette: Array = profiles[finish]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([node.global_position.snapped(Vector3.ONE * 0.1), finish])
	var width := s.x / 6.0
	var depth := s.z / 5.0
	var heights := [0.0, 0.46, 0.72, 1.00]
	stone(layers[0], Vector3(0, s.y * 0.15, 0), Vector3(s.x, s.y * 0.30, s.z), palette[0])
	for x in 6:
		for z in 5:
			var nx := (x - 2.5) / 3.0
			var nz := (z - 2.0) / 2.5
			var distance := nx * nx + nz * nz
			var height := clampf(1.12 - 0.58 * distance + rng.randf_range(-0.17, 0.14) + 0.09 * nx, 0.31, 1.0)
			for layer in 3:
				var low: float = heights[layer]
				var high := minf(heights[layer + 1], height)
				if high < low + 0.05:
					continue
				var base: Color = palette[layer]
				var color := base.lerp(spec.moss, 0.10 + 0.12 * cos(float(z) * 1.7)).lightened(rng.randf_range(-0.09, 0.12))
				var at := Vector3(width * (x - 2.5), s.y * (low + high) * 0.5, depth * (z - 2.0))
				stone(layers[layer], at, Vector3(width * 1.006, s.y * (high - low), depth * 1.005), color)
	if sectional:
		batch(node, "RockBase", layers[0])
		batch(node, "RockMiddle", layers[1])
		batch(node, "RockCap", layers[2])
	else:
		batch(node, "RockStrata", layers[0] + layers[1] + layers[2])

static func _cover(holder: Node3D, obs: Array, p: Vector3, size: Vector3) -> Node3D:
	_footprint(obs, p, size)
	var b := _solid(holder, p + Vector3(0, size.y * 0.5, 0), size)
	var art := Node3D.new()
	b.add_child(art)
	art.position.y = -0.5 * size.y
	return art

static func _solid(holder: Node3D, p: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	b.add_child(shape)
	holder.add_child(b)
	b.position = p
	return b

static func _footprint(obs: Array, p: Vector3, s: Vector3) -> void:
	var c := Vector2(p.x, p.z)
	var h := Vector2(s.x, s.z) * 0.5
	obs.append({"min": c - h, "max": c + h})

static func _breakable(holder: Node3D, obs: Array, p: Vector3, size: Vector3, kind: String, vis: bool, hp_mul := 1.0) -> Breakable:
	_footprint(obs, p, size)
	var box := BoxShape3D.new()
	box.size = size
	var b := Breakable.make(holder, "", kind, p, 0.0, box, Vector3(0, size.y * 0.5, 0), obs, obs.back(), false, hp_mul)
	b.set_meta("map_sectional", true)
	b.set_meta("map_size", size)
	if vis:
		b.visual = Node3D.new()
		b.add_child(b.visual)
	return b

static func _patch(holder: Node3D, title: String, p: Vector2, s: Vector2, color: Color, y: float, glow := 0.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = title
	var plane := PlaneMesh.new()
	plane.size = s
	n.mesh = plane
	const SURFACES := {"ShallowWater": 1, "SmoothIce": 2, "DryCauseway": 3, "Vent": 4}
	if SURFACES.has(title):
		var surface := ShaderMaterial.new()
		surface.shader = preload("res://shaders/court_surface.gdshader")
		surface.set_shader_parameter("surface_id", SURFACES[title])
		surface.set_shader_parameter("base_color", color)
		surface.set_shader_parameter("metres", s)
		n.material_override = surface
	else:
		var mat := _mat(color)
		if glow > 0.0:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = glow
		n.material_override = mat
	n.position = Vector3(p.x, y, p.y)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(n)
	return n

static func stone(boxes: Array, p: Vector3, s: Vector3, c: Color, yaw := 0.0) -> void:
	boxes.append([Transform3D(Basis(Vector3.UP, yaw).scaled_local(s), p), c])

static func batch(holder: Node3D, title: String, boxes: Array, shadows := true) -> void:
	if boxes.is_empty():
		return
	if _voxel_box == null:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/court_stone.gdshader")
		_voxel_box = BoxMesh.new()
		_voxel_box.size = Vector3.ONE
		_voxel_box.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _voxel_box
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.97
	return m
