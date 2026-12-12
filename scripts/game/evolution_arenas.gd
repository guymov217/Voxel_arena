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
		"half": Vector2(17, 14), "sky": "evening", "ground": Color("#434233"), "edge": Color("#334b3c"), "moss": Color("#737b46"),
		"light": Color("#ffcf90"), "ambient": Color("#a1b6cd"), "fog": Color("#b3b7b1"), "depth": 0.008,
		"rotation": Vector3(-23, 46, 0), "energy": 1.7, "fill": 0.72, "exposure": 0.91,
		"zenith": Color("#284562"), "middle": Color("#7391b2"), "horizon": Color("#f3c791"), "cover": 0.38,
	},
	"marsh": {
		"name": "The Marsh", "rules": "Shallow water slows ground movement. The two dry causeways stay firm underfoot.",
		"half": Vector2(16, 14), "sky": "overcast", "ground": Color("#5c523d"), "edge": Color("#515844"), "moss": Color("#78886d"),
		"light": Color("#fff3da"), "ambient": Color("#b8cfda"), "fog": Color("#adbdba"), "depth": 0.008,
		"rotation": Vector3(-45, 109, 0), "energy": 1.10, "fill": 0.73, "exposure": 0.77,
		"zenith": Color("#536e7d"), "middle": Color("#91afbf"), "horizon": Color("#e4e1cf"), "cover": 0.72,
	},
	"ruined_temple": {
		"name": "The Shattered Temple", "rules": "Three marked columns can fall. Two stone arches stay standing. Leave the marked fall path.",
		"half": Vector2(17, 13), "sky": "evening", "ground": Color("#3e3833"), "edge": Color("#9d8465"), "moss": Color("#b49c80"),
	},
	"lava_cave": {
		"name": "The Lava Cave", "rules": "A marked circle warns of falling rock. Hot ground briefly slows anyone who crosses it.",
		"half": Vector2(18, 14), "sky": "evening", "ground": Color("#3b3836"), "edge": Color("#4b3837"), "moss": Color("#876151"),
		"light": Color("#e9e5dc"), "ambient": Color("#a4b4c3"), "fog": Color("#494952"), "depth": 0.008,
		"rotation": Vector3(-58, 38, 0), "energy": 1.24, "fill": 0.71, "exposure": 0.95,
		"zenith": Color("#243344"), "middle": Color("#677f90"), "horizon": Color("#9eaab2"), "cover": 0.58,
	},
	"frozen_lake": {
		"name": "The Frozen Lake", "rules": "Two strips of smooth ice weaken braking. Cracks form a rough patch you can use for grip.",
		"half": Vector2(18, 15), "sky": "overcast", "ground": Color("#7b848a"), "edge": Color("#6e8d9f"), "moss": Color("#bccbd1"),
		"light": Color("#e9f1ff"), "ambient": Color("#a8b8cf"), "fog": Color("#94a5b2"), "depth": 0.01,
		"rotation": Vector3(-28, 106, 0), "energy": 0.76, "fill": 0.74, "exposure": 0.74,
		"zenith": Color("#304e67"), "middle": Color("#6688a5"), "horizon": Color("#aebec9"), "cover": 0.60,
	},
	"dragon_lair": {
		"name": "The Dragon's Lair", "rules": "The central stone is open for landing. Take shelter behind the flank rocks when the dragon draws breath.",
		"half": Vector2(24, 20), "sky": "evening", "ground": Color("#514739"), "edge": Color("#403c41"), "moss": Color("#766457"),
		"light": Color("#ffdb9d"), "ambient": Color("#a1b5ca"), "fog": Color("#9f9589"), "depth": 0.004,
		"rotation": Vector3(-27, 49, 0), "energy": 1.36, "fill": 0.72, "exposure": 0.85,
		"zenith": Color("#285176"), "middle": Color("#6b94b3"), "horizon": Color("#e4d7be"), "cover": 0.38,
	},
}

static var _resolved := {}
static var _voxel_box: BoxMesh
static var _trees := {}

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
	}
	if id == "ruined_temple":
		# The same sanctuary at the same hour. Keep the original sky,
		# exposure and torch colours without bringing over its fire game.
		layout.look = ArenaMap.MAPS.temple.look.duplicate(true)
		layout.look.ambient_energy = 1.08
	else:
		# The sky provides cool indirect light. Direct sun and local
		# fires supply their own colour instead of tinting the entire sky.
		layout.look = {
			"sun_rot": spec.rotation, "sun_color": spec.light, "sun_energy": spec.energy,
			"ambient_color": spec.ambient, "ambient_energy": spec.fill, "exposure": spec.exposure,
			"fog_color": spec.fog, "fog_density": spec.depth, "vol_density": 0.0024,
			"vol_aniso": 0.62, "vol_albedo": spec.fog, "glow": 0.64,
			"ground": spec.ground, "contrast": 1.065, "saturation": 1.01,
			"sky": {"top_color": spec.zenith, "mid_color": spec.middle, "horizon_color": spec.horizon,
				"ground_color": spec.ground, "cloud_light": spec.light, "cloud_shade": spec.middle.darkened(0.18),
				"glow_color": spec.light, "cover": spec.cover, "glow_amount": 0.32,
				"stars_amount": 0.0, "moon": 0.0, "rays": 0.18, "cirrus": 0.48, "haze": 0.37},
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
	if id == "ruined_temple":
		var floor_model := _scenery_model(holder, "temple_floor", Vector3.ZERO, 0.0,
				Vector3((h.x + 0.5) / 15.5, 1.0, (h.y + 0.5) / 11.5))
		if floor_model != null:
			floor_model.name = "CourtFloor"
			return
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
		surface.set_shader_parameter("court_kind", IDS.find(id) + 1)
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
	var arena := holder.get_parent() as Arena
	if arena:
		ArenaMap._backdrop_temple(arena, holder, h)
		for side in [-1.0, 1.0]:
			# Perimeter lights stay behind the physical boundary. The
			# centre remains open and only actual falling props do damage.
			for sign_ in [-1.0, 1.0]:
				var p := Vector3(side * (h.x + 0.37), 1.64, sign_ * 3.54)
				ArenaMap._brazier(arena, holder, p, 143 + arena.torches.size())
			var statue := Vector3(side * (h.x + 2.65), 0.0, side * 8.5)
			_scenery_model(holder, "colossus", statue, atan2(-statue.x, -statue.z), Vector3.ONE * 0.91, true)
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
		var rubble := []
		var r := RandomNumberGenerator.new()
		r.seed = 725
		var arena := holder.get_parent() as Arena
		for arch in TEMPLE_ARCHES:
			for x in TEMPLE_PIER_X:
				var centre: Vector3 = arch + Vector3.RIGHT * x
				if arena:
					ArenaMap._brazier(arena, holder, centre + Vector3.UP * 4.52, 209 + arena.torches.size())
					var light: OmniLight3D = arena.torches.back()
					light.omni_range = 11.0
					light.omni_attenuation = 0.82
				# Split drums shed chips onto the tessellated pavement.
				for i in 44:
					var size := r.randf_range(0.035, 0.19)
					var offset := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * r.randf_range(0.51, 1.24)
					stone(rubble, centre + offset, Vector3(size, size * 0.86, size * 0.74), spec.moss.darkened(r.randf_range(0.04, 0.41)), r.randf() * PI)
		for i in 320:
			var at := Vector3(r.randf_range(-16.7, 16.7), 0.016, r.randf_range(11.77, 12.98) * (-1.0 if i % 2 else 1.0))
			var width := r.randf_range(0.04, 0.26)
			stone(rubble, at, Vector3(width, width * 0.64, width * 0.91), spec.edge.darkened(r.randf() * 0.4), r.randf() * PI)
		batch(holder, "FallenMarble", rubble, false)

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
		for side in [-1.0, 1.0]:
			stone(blocks, p + Vector3(0, 4.30, 0.75 * side), Vector3(5.34, 0.13, 0.19), Color("#dcb979"))
			stone(blocks, p + Vector3(0, 3.99, 0.79 * side), Vector3(5.04, 0.33, 0.10), Color("#76272a"))
			for n in range(-10, 11):
				if n == 6 and p.z * side < 0.0:
					continue
				stone(blocks, p + Vector3(0.231 * n, 4.00, 0.86 * side), Vector3(0.08, 0.18 if n % 2 == 0 else 0.09, 0.045), Color("#daa356"))
		batch(holder, "ArchLintel", blocks)

## Bronze votive lamps sit inside the collision footprint. Their light moves
## with the marked column, including during the warning and the fall.
static func _votive_lamp(column: Node3D, boxes: Array, sign_: float) -> void:
	var seat := Vector3(0, 1.28, 0.45 * sign_)
	var bronze := Color("#aa723a")
	stone(boxes, seat + Vector3(0, -0.10, -sign_ * 0.07), Vector3(0.24, 0.30, 0.12), bronze.darkened(0.45))
	stone(boxes, seat, Vector3(0.34, 0.06, 0.22), bronze)
	for side in [-1.0, 1.0]:
		stone(boxes, seat + Vector3(0.124 * side, 0.16, 0.076 * sign_), Vector3(0.036, 0.28, 0.046), bronze)
	stone(boxes, seat + Vector3.UP * 0.30, Vector3(0.37, 0.062, 0.234), bronze)
	stone(boxes, seat + Vector3.UP * 0.355, Vector3(0.20, 0.062, 0.16), bronze.darkened(0.32))
	var glow := MeshInstance3D.new()
	var core := BoxMesh.new()
	core.size = Vector3(0.22, 0.24, 0.14)
	var mat := _mat(Color("#ffd398"))
	mat.emission_enabled = true
	mat.emission = Color("#ffae50")
	mat.emission_energy_multiplier = 3.0
	core.material = mat
	glow.mesh = core
	glow.position = seat + Vector3.UP * 0.148
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.add_child(glow)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffb15d")
	lamp.light_energy = 2.4
	lamp.omni_range = 7.8
	lamp.omni_attenuation = 1.15
	lamp.position = glow.position + Vector3(0, 0, 0.26 * sign_)
	column.add_child(lamp)

static func _column(node: Node3D, col: Color, h: float, marked := false) -> void:
	var boxes := []
	var girth := 1.22 if marked else 1.32
	var pillar := _scenery_model(node, "column", Vector3.ZERO, 0.0, Vector3(girth, h / 6.0, girth), true)
	if pillar == null:
		stone(boxes, Vector3(0, 0.5 * h, 0), Vector3(0.84, h, 0.84), col)
	if marked:
		_votive_lamp(node, boxes, -1.0)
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
		var variant := 10 + int(p.x > 0.0)
		preload("res://scripts/game/forest_tree.gd").new().setup(b, variant)
		if vis:
			_tree(b.visual, 5.6, spec, true, variant)
	if not vis:
		return
	var ferns := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 431
	for side in [-1, 1]:
		for i in 12:
			var x := -15.7 + i * 2.82 + rng.randf_range(-0.85, 0.85)
			var z: float = side * rng.randf_range(11.55, 13.10)
			_forest_fern(ferns, Vector3(x, 0, z), rng.randf_range(0.52, 1.03), spec, rng)
	for p: Vector3 in FOREST_FIXED + FOREST_MARKED:
		var a := rng.randf() * TAU
		var verge := Vector3(cos(a), 0, sin(a))
		_forest_fern(ferns, p + verge * 0.66, 0.67, spec, rng)
		for j in 9:
			var angle := a + j * 0.53
			var d := rng.randf_range(0.43, 1.17)
			var at := p + Vector3(cos(angle) * d, 0.052, sin(angle) * d)
			var size := rng.randf_range(0.11, 0.27)
			var moss: Color = spec.edge.lerp(spec.moss, rng.randf_range(0.22, 0.72))
			stone(ferns, at, Vector3(size * 1.7, size * 0.36, size), moss, angle)
			if j % 4 == 0:
				var cap := Color("#c29769").lerp(Color("#976b4b"), rng.randf())
				stone(ferns, at + Vector3.UP * 0.043, Vector3(0.047, 0.095, 0.05), Color("#9c8f68"))
				stone(ferns, at + Vector3.UP * 0.094, Vector3(0.11, 0.038, 0.1), cap)
	batch(holder, "ForestUndergrowth", ferns, false)
	_forest_litter(holder, spec)

static func _forest_fern(boxes: Array, at: Vector3, size: float, spec: Dictionary, rng: RandomNumberGenerator) -> void:
	var rotation := rng.randf() * TAU
	var green: Color = spec.edge.lerp(spec.moss, rng.randf_range(0.52, 0.91))
	for j in 5:
		var a := rotation + j * TAU / 5.0 + rng.randf_range(-0.31, 0.31)
		var leaf := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.74, 1.19)
		stone(boxes, at + size * (leaf * 0.14 + Vector3.UP * 0.09), Vector3(0.34, 0.11, 0.16) * size, green.darkened(0.22), -a)
		stone(boxes, at + size * (leaf * 0.31 + Vector3.UP * 0.16), Vector3(0.29, 0.085, 0.13) * size, green, -a)
		stone(boxes, at + size * (leaf * 0.46 + Vector3.UP * 0.20), Vector3(0.18, 0.065, 0.082) * size, green.lightened(0.13), -a)

static func _forest_litter(holder: Node3D, spec: Dictionary) -> void:
	var flakes := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5153
	var clusters: Array[Vector3] = []
	for i in 45:
		var c := Vector3(rng.randf_range(-13.8, 13.8), 0.027, rng.randf_range(-12.0, 12.0))
		if absf(c.x) <= 12.7 or absf(c.z) >= 4.0:
			clusters.append(c)
	for p: Vector3 in FOREST_FIXED + FOREST_MARKED:
		var a := rng.randf() * TAU
		clusters.append(p + Vector3(cos(a) * 0.81, 0.027, sin(a) * 0.81))
		clusters.append(p + Vector3(-cos(a) * 1.02, 0.027, -sin(a) * 1.02))
	for c in clusters:
		var spread := rng.randf_range(0.21, 0.71)
		var tint: Color = (spec.ground as Color).lerp(Color("#534735"), rng.randf_range(0.26, 0.68))
		stone(flakes, c - Vector3.UP * 0.004, Vector3(spread * 1.07, 0.016, spread * 0.62), tint, rng.randf() * TAU)
		for leaf in rng.randi_range(4, 8):
			var a := rng.randf() * TAU
			var d := rng.randf_range(0.06, spread)
			var at := c + Vector3(cos(a) * d, float(leaf % 3) * 0.003, sin(a) * d)
			var shade: Color = spec.moss.lerp(Color("#ad784a"), rng.randf_range(0.12, 0.88))
			stone(flakes, at, Vector3(rng.randf_range(0.075, 0.18), 0.018, rng.randf_range(0.06, 0.13)), shade, a)
			if leaf == 0:
				stone(flakes, at + Vector3.UP * 0.018, Vector3(0.28, 0.046, 0.055), Color("#6c5037"), a + 0.28)
	batch(holder, "ForestLitter", flakes, false)

static func _tree(node: Node3D, h: float, spec: Dictionary, marked: bool, variant: int) -> void:
	# Each of the six fixed and two marked trees has its own variant.
	# Only the immutable geometry is shared, not the falling tree's node.
	if _trees.has(variant):
		_draw_batch(node, "TrunkAndCanopy", _trees[variant], true)
		return
	var boxes := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4181 + variant * 97
	var bark := Color("#604b39").lerp(Color("#795c43"), rng.randf_range(0.12, 0.70))
	var yaw := rng.randf() * TAU
	var wind := Vector3(cos(yaw), 0.0, sin(yaw))
	var step := h * 0.82 / 14.0
	for i in 14:
		var y := (i + 0.5) * step
		var k := float(i) / 13.0
		var width := lerpf(0.88, 0.35, smoothstep(0.12, 1.0, k)) + rng.randf_range(-0.04, 0.045)
		var bend := wind * (0.32 * k * k) + Vector3(-wind.z, 0.0, wind.x) * sin(k * TAU) * 0.052
		var at := bend.snapped(Vector3.ONE * 0.035) + Vector3.UP * y
		var wood := bark.lerp(Color("#967451"), k * 0.22).darkened(rng.randf_range(0.0, 0.14))
		stone(boxes, at, Vector3(width * 0.94, step + 0.025, width * 0.72), wood)
		stone(boxes, at, Vector3(width * 0.72, step + 0.021, width * 0.99), wood.darkened(0.09))
		for face in 4:
			var angle := face * PI * 0.5
			var radial := Vector3(cos(angle), 0.0, sin(angle))
			var tangent := Vector3(-radial.z, 0.0, radial.x)
			var strip := at + radial * width * 0.46 + tangent * width * rng.randf_range(-0.29, 0.29)
			strip.y += rng.randf_range(-0.04, 0.039)
			var relief := rng.randf_range(0.045, 0.098)
			var color := wood.lerp(Color("#a17b52"), rng.randf_range(0.09, 0.40)) if (i + face) % 3 != 0 else wood.darkened(0.25)
			stone(boxes, strip, Vector3(relief, step * rng.randf_range(0.55, 1.32), width * rng.randf_range(0.12, 0.34)), color, -angle)
	for i in 5:
		var a := yaw + i * TAU / 5.0 + rng.randf_range(-0.26, 0.23)
		var d := Vector3(cos(a), 0.0, sin(a))
		for root_step in 3:
			var y := 0.23 - root_step * 0.064
			var at := d * (0.29 + root_step * 0.16) + Vector3.UP * y
			stone(boxes, at, Vector3(0.39, y * 2.0, 0.27 - 0.042 * root_step), bark.darkened(0.12 + root_step * 0.06), -a)
	var crown: Dictionary[Vector3i, int] = {}
	var unit := 0.15 if marked else 0.165
	for i in 5:
		var a := yaw + i * TAU / 5.0 + rng.randf_range(-0.44, 0.44)
		var d := Vector3(cos(a), 0.0, sin(a))
		var stem_y := maxf(3.06, h * rng.randf_range(0.51, 0.72))
		var stem := Vector3.UP * stem_y + wind * 0.12
		var reach := rng.randf_range(1.05, 1.83) * (1.07 if variant % 3 == 0 else 0.89)
		var tip := stem + d * reach + Vector3.UP * rng.randf_range(0.59, 1.38)
		_forest_bough(boxes, stem, tip, bark, 0.38, 6)
		var fork := stem.lerp(tip, 0.59)
		var twig := tip - d * 0.28 + Vector3(-d.z, 0.0, d.x) * rng.randf_range(0.37, 0.61) + Vector3.UP * 0.46
		_forest_bough(boxes, fork, twig, bark.lightened(0.055), 0.23, 4)
		_forest_leaves(crown, tip + d * 0.17 + Vector3.UP * 0.27, Vector3(1.01, 0.71, 0.95) * rng.randf_range(0.78, 1.10), unit, rng)
		_forest_leaves(crown, twig + Vector3.UP * 0.24, Vector3(0.53, 0.51, 0.64), unit, rng)
	var top := wind * 0.41 + Vector3.UP * (h * 0.94)
	_forest_bough(boxes, wind * 0.22 + Vector3.UP * (h * 0.74), top, bark, 0.30, 5)
	_forest_leaves(crown, top + Vector3.UP * 0.13, Vector3(0.88, 0.73, 0.85), unit, rng)
	if marked:
		for face in [-1.0, 1.0]:
			stone(boxes, Vector3(0.03, 1.45, face * 0.438), Vector3(0.91, 0.14, 0.045), Color("#dfb778"))
			stone(boxes, Vector3(face * 0.456, 1.45, 0), Vector3(0.045, 0.14, 0.91), Color("#dfb778"))
	var foliage_start := boxes.size()
	_forest_leaf_shell(boxes, crown, unit, spec, variant)
	_trees[variant] = _make_batch(boxes)
	if marked:
		preload("res://scripts/game/forest_wood.gd").remember(variant, boxes, foliage_start)
	_draw_batch(node, "TrunkAndCanopy", _trees[variant], true)

static func _forest_bough(boxes: Array, base: Vector3, tip: Vector3, bark: Color, girth: float, pieces: int) -> void:
	var rise := (tip - base) / float(pieces)
	var spine := Vector3(rise.x, 0.0, rise.z)
	var yaw := -atan2(spine.z, spine.x)
	for i in pieces:
		var p := base + rise * (i + 0.5)
		var thickness := lerpf(girth, girth * 0.46, float(i) / maxi(1, pieces - 1))
		stone(boxes, p.snapped(Vector3.ONE * 0.04), Vector3(spine.length() + thickness * 0.88, absf(rise.y) + thickness, thickness), bark.darkened(0.06 + 0.02 * (i % 3)), yaw)

static func _forest_leaves(cells: Dictionary[Vector3i, int], center: Vector3, radii: Vector3, unit: float, rng: RandomNumberGenerator) -> void:
	var lo := Vector3i(((center - radii * 1.12) / unit).floor())
	var hi := Vector3i(((center + radii * 1.12) / unit).ceil())
	for y in range(lo.y, hi.y + 1):
		if y * unit < 3.02:
			continue
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				var q := Vector3i(x, y, z)
				var relative := ((Vector3(q) + Vector3.ONE * 0.5) * unit - center) / radii
				var distance := relative.length_squared()
				var ragged := sin(x * 0.74 + z * 0.45) * 0.16 + cos(z * 0.81 + y * 0.55) * 0.14
				if distance > 0.96 + ragged or (distance > 0.81 and rng.randf() < 0.10):
					continue
				var shade := clampi(int(round(2.4 + relative.y * 1.6 + ragged * 2.9 + rng.randf_range(-0.72, 0.74))), 0, 5)
				cells[q] = maxi(cells.get(q, 0), shade)

static func _forest_leaf_shell(boxes: Array, cells: Dictionary[Vector3i, int], unit: float, spec: Dictionary, variant: int) -> void:
	var fill := Color("#234337").lerp(spec.edge, 0.3)
	var tip: Color = (spec.moss as Color).lerp(Color("#93a363"), 0.47 + 0.12 * (variant % 3))
	var shell: Dictionary[Vector3i, int] = {}
	for cell in cells:
		if cells.has(cell + Vector3i.UP) and cells.has(cell + Vector3i.DOWN) \
				and cells.has(cell + Vector3i.RIGHT) and cells.has(cell + Vector3i.LEFT) \
				and cells.has(cell + Vector3i.FORWARD) and cells.has(cell + Vector3i.BACK):
			continue
		shell[cell] = cells[cell]
	# Merge level runs of the same shade. Splintered silhouettes remain cube-sized.
	for cell in shell:
		var shade: int = shell[cell]
		if shell.get(cell + Vector3i.LEFT, -1) == shade:
			continue
		var width := 1
		while shell.get(cell + Vector3i(width, 0, 0), -1) == shade:
			width += 1
		var p := (Vector3(cell) + Vector3(float(width) * 0.5, 0.5, 0.5)) * unit
		var tint := fill.lerp(tip, float(shade) / 5.0)
		stone(boxes, p, Vector3(width, 1, 1) * unit, tint)
		# Clusters of smaller leaves break the contour of the outer twigs.
		if not cells.has(cell + Vector3i.UP) and posmod(hash(cell), 5) == 1:
			stone(boxes, p + Vector3(unit * 0.21, unit * 0.60, 0), Vector3(0.11, 0.072, 0.086), tint.lightened(0.065))

static func _marsh(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in MARSH_ROCKS:
		_rock(holder, obs, p, MARSH_ROCK_SIZE, spec, vis, "marsh")
	if not vis:
		return
	var fx := preload("res://scripts/game/marsh_fx.gd").new()
	fx.name = "MarshFX"
	holder.add_child(fx)
	var zones := water_zones()
	fx.build(zones, MARSH_ROCKS, MARSH_ROCK_SIZE)
	var pollen := []
	var pads := []
	var reeds := []
	var shore := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7097
	for zone in zones:
		for side in [-1.0, 1.0]:
			var bank_z: float = zone.get_center().y + side * zone.size.y * 0.5
			var bank_x: float = zone.get_center().x + side * zone.size.x * 0.5
			# Low, broken stone lips and floating rosettes keep both paths readable.
			for i in 32:
				var x := zone.position.x + zone.size.x * (i + rng.randf()) / 32.0
				if rng.randf() < 0.67:
					var edge := Vector3(x, 0.018, bank_z + rng.randf_range(-0.07, 0.07))
					var size := Vector3(rng.randf_range(0.28, 0.89), rng.randf_range(0.041, 0.08), rng.randf_range(0.17, 0.40))
					stone(shore, edge, size, Color("#697563").lerp(Color("#94876a"), rng.randf()), rng.randf_range(-0.18, 0.18))
				if rng.randf() > 0.25:
					continue
				var at := Vector3(x, 0.040, bank_z - side * rng.randf_range(0.46, 0.9))
				pollen.append(at + Vector3(0.1, 0.36 + 0.11 * cos(i), 0))
				for leaf in rng.randi_range(5, 13):
					var angle := leaf * 2.4
					var center := at + Vector3(cos(angle), 0, sin(angle) * 0.49) * sqrt(leaf) * 0.21
					var r := rng.randf_range(0.074, 0.175) if leaf > 0 else 0.185
					var olive := Color("#476339").lerp(Color("#afba66"), rng.randf())
					stone(pads, center, Vector3(r * 1.96, 0.011, r * 1.24), olive, angle)
					stone(pads, center, Vector3(r * 1.24, 0.013, r * 1.94), olive, angle)
				if i % 2 == 1:
					for petal in 6:
						var a := petal * TAU / 6.0
						stone(pads, at + Vector3(cos(a) * 0.058, 0.041, sin(a) * 0.058), Vector3(0.087, 0.058, 0.057), Color("#ffdbce"), -a)
					stone(pads, at + Vector3.UP * 0.069, Vector3(0.068, 0.061, 0.068), Color("#ffc05c"))
			# Taller cattails grow just along the outer banks and in the lee of cover.
			var clumps := []
			for i in 7:
				var z := zone.position.y + zone.size.y * (i + rng.randf()) / 7.0
				clumps.append(Vector3(bank_x + rng.randf_range(-0.34, 0.34), 0, z))
			for rock: Vector3 in MARSH_ROCKS:
				if zone.has_point(Vector2(rock.x, rock.z)):
					clumps.append(rock + Vector3(side * 0.93, 0.0, 0.48))
			for clump: Vector3 in clumps:
				pollen.append(clump + Vector3(0.12, 0.68, -0.24))
				pollen.append(clump + Vector3(-0.3, 0.46, 0.21))
				for chip in 8:
					var width := rng.randf_range(0.13, 0.37)
					var pos := clump + Vector3(rng.randf_range(-0.46, 0.46), 0.024, rng.randf_range(-0.53, 0.53))
					stone(shore, pos, Vector3(width, width * 0.27, width * 0.67), Color("#657359").lerp(Color("#96897a"), rng.randf()), rng.randf() * TAU)
				for j in rng.randi_range(12, 21):
					var tall := j % 6 == 0
					var h := rng.randf_range(0.56, 0.86) if tall else rng.randf_range(0.18, 0.53)
					var at := clump + Vector3(rng.randf_range(-0.31, 0.31), 0.5 * h, rng.randf_range(-0.38, 0.38))
					var color := Color("#52693e").lerp(Color("#b4ae58"), rng.randf())
					var basis := Basis(Vector3.FORWARD, rng.randf_range(-0.53, 0.53) if not tall else 0.0)
					reeds.append([Transform3D(basis.scaled_local(Vector3(0.042, h, 0.035)), at), color])
					if tall:
						stone(reeds, at + Vector3.UP * (h * 0.5 + 0.07), Vector3(0.063, 0.16, 0.065), Color("#a76636"))
						stone(reeds, at + Vector3.UP * (h * 0.5 + 0.17), Vector3(0.031, 0.065, 0.032), Color("#ebc67c"))
	batch(holder, "WaterLilies", pads, false)
	batch(holder, "BankReeds", reeds, false)
	batch(holder, "BankStones", shore, false)
	var wind := ShaderMaterial.new()
	wind.shader = preload("res://shaders/marsh_reeds.gdshader")
	holder.get_node("BankReeds").material_override = wind
	var arena := holder.get_parent() as Arena
	if arena and Save.get_value("settings", {}).get("quality", "high") != "low":
		arena._specks("MarshPollen", pollen, Color(1.0, 0.93, 0.64, 0.67), 0.0, 6.0, 0.19, 0.021, 714)
	for z in [-DRY_Z, DRY_Z]:
		_patch(holder, "DryCauseway", Vector2(0, z), Vector2(29.0, 2.40), Color("#857665"), 0.038)

static func water_zones() -> Array[Rect2]:
	return [Rect2(-13.4, -12.2, 26.8, 6.35), Rect2(-13.4, -3.35, 26.8, 6.7), Rect2(-13.4, 5.85, 26.8, 6.35)]

static func _lava(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in LAVA_ROCKS:
		_rock(holder, obs, p, LAVA_ROCK_SIZE, spec, vis, "basalt")
	if not vis:
		return
	var fx := preload("res://scripts/game/lava_fx.gd").new()
	fx.name = "LavaFX"
	holder.add_child(fx)
	fx.build(LAVA_VENTS, VENT_RADIUS)
	var cinders := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 58419
	for p in LAVA_VENTS:
		# Broken lips and windblown chips sit flush with the paving.
		for i in 64:
			var a := float(i) * TAU / 22.0 + rng.randf_range(-0.1, 0.10)
			var r := 0.52 + 0.10 * sin(a * 3.0) + rng.randf_range(-0.11, 0.11)
			var w := rng.randf_range(0.12, 0.27)
			if i >= 22:
				r += rng.randf_range(0.07, 0.45)
				w *= rng.randf_range(0.15, 0.55)
			var y := w * rng.randf_range(0.12, 0.37)
			var pos := Vector3(p.x + cos(a) * r, y * 0.47 + 0.023, p.y + sin(a) * r)
			var size := Vector3(w, y, w * rng.randf_range(0.55, 1.31))
			var color := Color("#373039").lerp(Color("#916254"), rng.randf())
			stone(cinders, pos, size, color, -a + rng.randf_range(-0.33, 0.33))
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
		_patch(holder, "SmoothIce", p, strip.size, Color("#475f70"), 0.024)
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
	# A split, sloping crown over a broad foot. Sample the surface in
	# centimetres, keeping all three damage bands at their physics heights.
	var nx := ceili(s.x / 0.105)
	var nz := ceili(s.z / 0.105)
	var dx := s.x / nx
	var dz := s.z / nz
	var heights := [0.0, 0.46, 0.72, 1.0]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi_range(1, 999999)
	noise.frequency = 0.13
	noise.fractal_octaves = 3
	var pitch := rng.randf_range(-0.16, 0.16)
	var skew := rng.randf_range(-0.37, 0.37)
	var fault := rng.randf_range(-0.54, 0.54)
	for x in nx:
		for z in nz:
			var px := (x + 0.5) * dx - 0.5 * s.x
			var pz := (z + 0.5) * dz - 0.5 * s.z
			var u := 2.0 * px / s.x
			var v := 2.0 * pz / s.z
			var grain := noise.get_noise_2d(x, z)
			var cut := u + v * skew + grain * 0.17 - fault
			var grade := 1.045 + pitch * u - 0.12 * v + 0.17 * grain
			grade -= 0.32 * pow(u * u + v * v, 1.64)
			grade -= 0.12 * (1.0 - smoothstep(0.012, 0.11, absf(cut)))
			var crest := clampf(snappedf(grade * s.y, 0.065), 0.12 * s.y, s.y)
			var vein := 0.5 + 0.5 * sin(4.1 * px + pz * 1.5 + grain * 2.1)
			for layer in 3:
				var lo: float = heights[layer] * s.y
				var hi := minf(heights[layer + 1] * s.y, crest)
				if hi <= lo:
					break
				var base: Color = palette[layer]
				var color := base.lerp(spec.moss, 0.04 + 0.12 * vein).darkened(0.12 - 0.14 * grain)
				if absf(cut) < 0.05:
					color = color.darkened(0.25)
				var top := hi >= crest
				var crust := 0.0
				if top and finish in ["marsh", "frost"]:
					crust = minf((hi - lo) * 0.68, 0.035 + 0.06 * vein)
				var pos := Vector3(px, 0.5 * (lo + hi - crust), pz)
				stone(layers[layer], pos, Vector3(dx, hi - lo - crust, dz), color)
				if crust > 0.0:
					var coat := Color("#d2e1e7") if finish == "frost" else Color("#7b894c")
					stone(layers[layer], Vector3(px, hi - crust * 0.5, pz), Vector3(dx, crust, dz), coat.darkened(0.14 * vein))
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
	_draw_batch(holder, title, _make_batch(boxes), shadows)

static func _make_batch(boxes: Array) -> MultiMesh:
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
	return mm

static func _draw_batch(holder: Node3D, title: String, mm: MultiMesh, shadows: bool) -> void:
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
