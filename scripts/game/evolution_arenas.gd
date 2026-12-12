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
		"half": Vector2(17, 13), "sky": "golden", "ground": Color("#82705b"), "edge": Color("#9d8465"), "moss": Color("#b49c80"),
		"light": Color("#ffe0a6"), "ambient": Color("#8eabd0"), "fog": Color("#bc9b81"), "depth": 0.006,
	},
	"lava_cave": {
		"name": "The Lava Cave", "rules": "A marked circle warns of falling rock. Hot ground briefly slows anyone who crosses it.",
		"half": Vector2(18, 14), "sky": "evening", "ground": Color("#483c3a"), "edge": Color("#4b3837"), "moss": Color("#876151"),
		"light": Color("#ff9462"), "ambient": Color("#8e826a"), "fog": Color("#926344"), "depth": 0.01,
	},
	"frozen_lake": {
		"name": "The Frozen Lake", "rules": "Two strips of smooth ice weaken braking. Cracks form a rough patch you can use for grip.",
		"half": Vector2(18, 15), "sky": "overcast", "ground": Color("#a2b3b9"), "edge": Color("#6e8d9f"), "moss": Color("#bccbd1"),
		"light": Color("#f0e6ce"), "ambient": Color("#9dbde5"), "fog": Color("#a8becb"), "depth": 0.006,
	},
	"dragon_lair": {
		"name": "The Dragon's Lair", "rules": "The central stone is open for landing. Take shelter behind the flank rocks when the dragon draws breath.",
		"half": Vector2(24, 20), "sky": "evening", "ground": Color("#544940"), "edge": Color("#403c41"), "moss": Color("#766457"),
		"light": Color("#ffc193"), "ambient": Color("#9d9fb8"), "fog": Color("#786b69"), "depth": 0.007,
	},
}

static var _resolved := {}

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
			"sun_rot": Vector3(-32, -118, 0), "sun_color": spec.light, "sun_energy": 1.1 if id in ["twilight_forest", "lava_cave", "dragon_lair"] else 1.4,
			"ambient_color": spec.ambient, "ambient_energy": 0.96, "fog_color": spec.fog, "fog_density": spec.depth,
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
		_ground(holder, h, spec.ground)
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

static func _ground(holder: Node3D, h: Vector2, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "CourtFloor"
	var plane := PlaneMesh.new()
	plane.size = (h + Vector2.ONE) * 2.0
	mi.mesh = plane
	mi.position.y = -0.016
	mi.material_override = _mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)

static func _border(holder: Node3D, spec: Dictionary, id: String) -> void:
	var h: Vector2 = spec.half
	var stones := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var cliff: bool = id in ["lava_cave", "dragon_lair"]
	for side in [-1, 1]:
		for n in range(-int(h.x), int(h.x) + 1, 2):
			var tall := rng.randf_range(3.3, 9.0) if cliff else rng.randf_range(1.9, 3.2)
			stone(stones, Vector3(n, tall * 0.5, side * (h.y + 0.9)), Vector3(2.35, tall, rng.randf_range(1.7, 2.6)), spec.edge, rng.randf_range(-0.12, 0.12))
			stone(stones, Vector3(n + 0.7, tall * 0.55, side * (h.y + 2.1)), Vector3(2.6, tall * 1.35, 2.6), spec.edge.darkened(0.18), rng.randf_range(-0.2, 0.2))
		for n in range(-int(h.y), int(h.y) + 1, 2):
			var tall := rng.randf_range(3.6, 9.5) if cliff else rng.randf_range(2.0, 3.15)
			stone(stones, Vector3(side * (h.x + 0.95), tall * 0.5, n), Vector3(rng.randf_range(1.8, 2.8), tall, 2.4), spec.edge, rng.randf_range(-0.14, 0.14))
		var gate_x: float = side * (h.x + 0.06)
		for z in [-2.1, 2.1]:
			stone(stones, Vector3(gate_x, 1.65, z), Vector3(1.05, 3.3, 0.65), spec.moss)
		stone(stones, Vector3(gate_x, 3.1, 0.0), Vector3(1.13, 0.58, 4.65), spec.moss)
		for z in range(-3, 4):
			stone(stones, Vector3(gate_x, 1.38, z * 0.48), Vector3(0.21, 2.75, 0.45), Color("#463b2d").lightened(absf(z) * 0.025))
	batch(holder, "CourtBoundary", stones)

static func _ruin(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for arch in TEMPLE_ARCHES:
		_arch(holder, obs, arch, spec, vis)
	for spot in TEMPLE_MARKED:
		var b := _breakable(holder, obs, spot, TEMPLE_MARKED_SIZE, "marble", vis)
		b.set_meta("map_fall", {"length": 4.25, "warning": 1.5, "radius": 0.8, "directions": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]})
		if vis:
			_column(b.visual, spec.moss, 4.25)
	if vis:
		var tiles := []
		var r := RandomNumberGenerator.new()
		r.seed = 725
		for x in range(-8, 9):
			for z in range(-6, 7):
				stone(tiles, Vector3(x * 1.95, -0.016, z * 1.95), Vector3(1.89, 0.036, 1.89), spec.ground.lightened(r.randf_range(0.0, 0.22)))
		for z in [-5.9, 5.9]:
			stone(tiles, Vector3(0, 0.008, z), Vector3(31, 0.016, 0.17), Color("#ba8b59"))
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

static func _column(node: Node3D, col: Color, h: float) -> void:
	var boxes := []
	stone(boxes, Vector3(0, 0.13, 0), Vector3(1.08, 0.26, 1.08), col.darkened(0.12))
	stone(boxes, Vector3(0, 0.36, 0), Vector3(0.95, 0.2, 0.95), col)
	for i in 6:
		var y := 0.48 + (float(i) + 0.5) * (h - 0.94) / 6.0
		stone(boxes, Vector3(0, y, 0), Vector3(0.84, (h - 0.94) / 6.0 - 0.025, 0.84), col.lerp(Color("#e5d3b7"), float(i) * 0.075))
		for z in [-0.43, 0.43]:
			stone(boxes, Vector3(-0.18, y, z), Vector3(0.04, (h - 0.94) / 6.0 - 0.04, 0.03), col.darkened(0.22))
			stone(boxes, Vector3(0.18, y, z), Vector3(0.04, (h - 0.94) / 6.0 - 0.04, 0.03), col.darkened(0.22))
	stone(boxes, Vector3(0, h - 0.25, 0), Vector3(1.0, 0.44, 1.0), col.lightened(0.18))
	batch(node, "StoneCourses", boxes)

static func _forest(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for i in FOREST_FIXED.size():
		var tr := _cover(holder, obs, FOREST_FIXED[i], FOREST_FIXED_SIZE)
		if vis:
			_tree(tr, 6.1 + float(i % 3), spec, false)
	for p in FOREST_MARKED:
		var b := _breakable(holder, obs, p, FOREST_MARKED_SIZE, "wood", vis)
		b.set_meta("map_fall", {"length": 5.6, "warning": 1.2, "radius": 1.15, "directions": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]})
		if vis:
			_tree(b.visual, 5.6, spec, true)
	if not vis:
		return
	var ferns := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 431
	for side in [-1, 1]:
		for i in 16:
			var x := rng.randf_range(-16.4, 16.4)
			var z: float = side * rng.randf_range(11.7, 13.2)
			stone(ferns, Vector3(x, 0.12, z), Vector3(0.5, rng.randf_range(0.2, 0.45), 0.42), spec.moss, rng.randf() * TAU)
		for i in 9:
			var out := Node3D.new()
			holder.add_child(out)
			out.position = Vector3(-18.6 + i * 4.7, 0, side * rng.randf_range(16.0, 24.0))
			_tree(out, rng.randf_range(7.0, 11.8), spec, false)
	batch(holder, "Ferns", ferns, false)

static func _tree(node: Node3D, h: float, spec: Dictionary, marked: bool) -> void:
	var boxes := []
	var bark := Color("#655044") if marked else Color("#584439")
	stone(boxes, Vector3(0, h * 0.43, 0), Vector3(0.85, h * 0.86, 0.82), bark)
	stone(boxes, Vector3(0, 0.21, 0), Vector3(1.13, 0.42, 1.07), bark.darkened(0.15))
	for i in range(1, 5):
		var span := 3.5 - i * 0.55
		stone(boxes, Vector3(0.13 * i, h * (0.54 + 0.105 * i), 0), Vector3(span, h * 0.19, span * 0.85), spec.edge.lerp(spec.moss, float(i) * 0.16), i * 0.22)
	if marked:
		stone(boxes, Vector3(0, 1.4, 0), Vector3(0.92, 0.18, 0.91), Color("#dfb778"))
	batch(node, "TrunkAndCanopy", boxes)

static func _marsh(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in MARSH_ROCKS:
		_rock(holder, obs, p, MARSH_ROCK_SIZE, spec, vis)
	if not vis:
		return
	var eddies := []
	for zone in water_zones():
		var p := zone.get_center()
		_patch(holder, "ShallowWater", p, zone.size, Color("#56787b"), 0.028, 0.16)
		for i in 9:
			var x := zone.position.x + zone.size.x * (float(i) + 0.6) / 9.0
			var z := zone.position.y + zone.size.y * (0.15 + 0.20 * float(i % 4))
			stone(eddies, Vector3(x, 0.035, z), Vector3(0.75, 0.015, 0.045), Color("#8dafac"), z * 0.7)
	batch(holder, "WaterRipples", eddies, false)
	for z in [-DRY_Z, DRY_Z]:
		_patch(holder, "DryCauseway", Vector2(0, z), Vector2(29.0, 2.40), Color("#9a8464"), 0.038)

static func water_zones() -> Array[Rect2]:
	return [Rect2(-13.4, -12.2, 26.8, 6.35), Rect2(-13.4, -3.35, 26.8, 6.7), Rect2(-13.4, 5.85, 26.8, 6.35)]

static func _lava(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in LAVA_ROCKS:
		_rock(holder, obs, p, LAVA_ROCK_SIZE, spec, vis)
	if not vis:
		return
	var cinders := []
	for p in LAVA_VENTS:
		for i in 7:
			var a := float(i) * TAU / 7.0
			stone(cinders, Vector3(p.x + cos(a) * 0.6, 0.035, p.y + sin(a) * 0.6), Vector3(0.62, 0.10, 0.11), Color("#ad5b44"), a)
		_patch(holder, "Vent", p, Vector2(0.8, 0.8), Color("#9f5350"), 0.035, 0.35)
	batch(holder, "BasaltFissures", cinders, false)

static func _frozen(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in ICE_ROCKS:
		_rock(holder, obs, p, ICE_ROCK_SIZE, spec, vis)
	if not vis:
		return
	for strip in ICE_STRIPS:
		var p: Vector2 = strip.get_center()
		_patch(holder, "SmoothIce", p, strip.size, Color("#6a9db7"), 0.024, 0.13)
		_patch(holder, "IceEdge", p + Vector2(0, -strip.size.y * 0.5), Vector2(strip.size.x, 0.11), Color("#cce5e9"), 0.026)
		_patch(holder, "IceEdge", p + Vector2(0, strip.size.y * 0.5), Vector2(strip.size.x, 0.11), Color("#cce5e9"), 0.026)

static func _dragon(holder: Node3D, obs: Array, spec: Dictionary, vis: bool) -> void:
	for p in LAIR_FIXED:
		_rock(holder, obs, p, LAIR_FIXED_SIZE, spec, vis)
	for p in LAIR_MARKED:
		var b := _breakable(holder, obs, p, LAIR_MARKED_SIZE, "stone", vis, 1.4)
		b.set_meta("map_rock", true)
		if vis:
			_rock_art(b.visual, LAIR_MARKED_SIZE, spec, true)
	if vis:
		var ring := []
		for i in 26:
			var a := float(i) * TAU / 26.0
			stone(ring, Vector3(LANDING_RADIUS * cos(a), 0.005, LANDING_RADIUS * sin(a)), Vector3(0.13, 0.018, 2.3), spec.moss, -a)
		batch(holder, "LandingRing", ring, false)

static func _rock(holder: Node3D, obs: Array, p: Vector3, size: Vector3, spec: Dictionary, vis: bool) -> void:
	var b := _cover(holder, obs, p, size)
	if vis:
		_rock_art(b, size, spec)

static func _rock_art(node: Node3D, s: Vector3, spec: Dictionary, sectional := false) -> void:
	var boxes := []
	stone(boxes, Vector3(0, s.y * 0.22, 0), Vector3(s.x, 0.47 * s.y, s.z), spec.edge)
	stone(boxes, Vector3(-0.10 * s.x, s.y * 0.56, -0.04 * s.z), Vector3(s.x * 0.8, s.y * 0.34, s.z * 0.9), spec.edge.lightened(0.13), 0.06)
	stone(boxes, Vector3(-0.13 * s.x, s.y * 0.86, -0.09 * s.z), Vector3(s.x * 0.59, s.y * 0.28, s.z * 0.74), spec.moss, -0.08)
	if sectional:
		batch(node, "RockBase", [boxes[0]])
		batch(node, "RockMiddle", [boxes[1]])
		batch(node, "RockCap", [boxes[2]])
	else:
		batch(node, "RockStrata", boxes)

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
	var material := _mat(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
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
