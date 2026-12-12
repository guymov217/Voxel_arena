extends RefCounted
## Landscape visible from the wilderness courts. Only the authored arenas supply movement,
## line-of-sight and spawn geometry. These meshes dress the horizon and the wall-foot margins.

const SIDES := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]
const STONE := preload("res://shaders/court_stone.gdshader")
const WATER := preload("res://shaders/court_surface.gdshader")
const GRID := 0.83
const RELIEF_SIDES := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const HERBS := [Color("#364a20"), Color("#566937"), Color("#647a3d"), Color("#7d823d"), Color("#3e5a33")]

static var _brush: BoxMesh
static var _grove_meshes := {}

## Three deterministic banks, independent of gameplay. A single worker
## writes a private SurfaceTool. Only the main thread commits the result,
## after joining the job. Rapid selection changes replace the next request.
static var _banks := {}
static var _wanted := ""
static var _building := ""
static var _surface: SurfaceTool
static var _task := -1

static func prefetch(id: String) -> void:
	_wanted = id if id in ["twilight_forest", "marsh", "frozen_lake"] else ""
	if _task != -1 or _wanted == "" or _banks.has(_wanted):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_building = _wanted
	_surface = SurfaceTool.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "_wilderness")
	_task = WorkerThreadPool.add_task(_terrain.bind(_surface, ArenaMap.half_of(id), id, _noise(rng)))
	tree.process_frame.connect(_poll)
	tree.root.tree_exiting.connect(_finish)

static func _poll() -> void:
	if WorkerThreadPool.is_task_completed(_task):
		_finish(_building == _wanted)
		prefetch(_wanted)

static func _finish(keep := false) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.process_frame.disconnect(_poll)
	tree.root.tree_exiting.disconnect(_finish)
	WorkerThreadPool.wait_for_task_completion(_task)
	if keep:
		_banks[_building] = _commit(_surface)
	_task = -1
	_building = ""
	_surface = null

static func _noise(rng: RandomNumberGenerator) -> FastNoiseLite:
	var field := FastNoiseLite.new()
	field.seed = int(rng.randi() & 0x7fffffff)
	field.frequency = 0.061
	field.fractal_octaves = 4
	return field

static func _commit(surface: SurfaceTool) -> ArrayMesh:
	surface.set_material(_land_material())
	return surface.commit()

static func build(holder: Node3D, spec: Dictionary, id: String) -> void:
	var landscape := Node3D.new()
	landscape.name = "WildernessScenery"
	holder.add_child(landscape)
	var half: Vector2 = spec.half
	var edge: Color = spec.edge
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "_wilderness")
	var far_floor := PlaneMesh.new()
	far_floor.size = Vector2(250, 250)
	var floor_mat := _land_material()
	floor_mat.vertex_color_use_as_albedo = false
	floor_mat.albedo_color = edge.darkened(0.24)
	far_floor.material = floor_mat
	_set_mesh(landscape, "GroundBeyondCourt", far_floor, Vector3(0, -0.09, 0))
	var noise_ := _noise(rng)
	if _building == id:
		_finish(true)
	if not _banks.has(id):
		var surface := SurfaceTool.new()
		_terrain(surface, half, id, noise_)
		_banks[id] = _commit(surface)
	_set_mesh(landscape, "ContinuousVoxelBanks", _banks[id])
	_groves(landscape, half, id, noise_, rng)
	_landmarks(landscape, half, id, noise_, rng)
	_foot_of_wall(landscape, half, id, rng)

static func _land_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.roughness = 0.98
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material

static func _set_mesh(holder: Node3D, title: String, mesh: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var drawing := MeshInstance3D.new()
	drawing.name = title
	drawing.mesh = mesh
	drawing.position = at
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(drawing)
	return drawing

static func _outward(half: Vector2, face: Vector2) -> float:
	return half.x if face.x != 0.0 else half.y

static func _along(half: Vector2, face: Vector2) -> float:
	return half.y if face.x != 0.0 else half.x

static func _point(face: Vector2, along: float, out: float, height: float) -> Vector3:
	var tangent := Vector2(-face.y, face.x)
	var p := face * out + tangent * along
	return Vector3(p.x, height, p.y)

## One continuous heightfield wraps the court. Each cell shows only the surfaces
## that touch air, so the dark bedrock connects to the bank under its snow or sod.
static func _terrain(mesh: SurfaceTool, half: Vector2, id: String, field: FastNoiseLite) -> void:
	var bounds := half + Vector2.ONE * 36.0
	var span := Vector2i(ceili(bounds.x * 2.0 / GRID), ceili(bounds.y * 2.0 / GRID))
	var heights := PackedFloat32Array()
	heights.resize(span.x * span.y)
	for iz in span.y:
		for ix in span.x:
			var at := Vector2(ix, iz) * GRID - bounds
			heights[iz * span.x + ix] = maxf(-0.09, _relief(half, id, field, at))
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frozen := id == "frozen_lake"
	var wet := id == "marsh"
	var rock := Color("#4b5663") if frozen else Color("#4c4937")
	var cap := Color("#c1c8cd") if frozen else (Color("#687958") if wet else Color("#586c36"))
	for iz in span.y:
		for ix in span.x:
			var y := heights[iz * span.x + ix]
			if y <= -0.08:
				continue
			var at := Vector2(ix, iz) * GRID - bounds
			var corners := [Vector3(at.x, y, at.y), Vector3(at.x + GRID, y, at.y),
				Vector3(at.x + GRID, y, at.y + GRID), Vector3(at.x, y, at.y + GRID)]
			var cracks := field.get_noise_2d(at.x * 1.2 + at.y * 0.42, at.y * 3.45)
			var chips := field.get_noise_2d(at.x * 3.7, at.y * 3.7)
			var cover := clampf((0.75 if frozen else 0.68) + cracks * 1.25 + chips * 0.25, 0.05, 1.0)
			var top := rock.lerp(cap, cover).lightened(chips * 0.10)
			_quad(mesh, corners[0], corners[1], corners[2], corners[3], Vector3.UP, top)
			for side in 4:
				var delta: Vector2i = RELIEF_SIDES[side]
				var cx := ix + delta.x
				var cz := iz + delta.y
				var below := heights[cz * span.x + cx] if cx >= 0 and cz >= 0 and cx < span.x and cz < span.y else -0.09
				if below >= y - 0.01:
					continue
				var a: Vector3 = corners[side]
				var b: Vector3 = corners[(side + 1) % 4]
				var streak := sin((at.x + at.y * 0.48) * 2.3 + y * 14.0 + cracks) * 0.5 + chips * 0.5
				var dark := rock.lerp(cap, clampf(0.14 + cover * 0.32 - (y - below) * 0.24, 0.04, 0.63)).lightened(streak * 0.13)
				var outward := Vector3(delta.x, 0.0, delta.y)
				if y - below > 0.18 and cover > 0.47:
					var lip := minf(y - below, 0.09 + cover * (0.19 if frozen else 0.11))
					var lower_a := a - Vector3.UP * lip
					var lower_b := b - Vector3.UP * lip
					_quad(mesh, a, lower_a, lower_b, b, outward, top.darkened(0.06))
					a = lower_a
					b = lower_b
				if a.y > below + 0.001:
					_quad(mesh, a, Vector3(a.x, below, a.z), Vector3(b.x, below, b.z), b, outward, dark)

static func _relief(half: Vector2, id: String, field: FastNoiseLite, at: Vector2) -> float:
	var distance := maxf(absf(at.x) - half.x, absf(at.y) - half.y)
	if distance < 1.65:
		return -0.09
	var broad := field.get_noise_2dv(at)
	var drift := field.get_noise_2dv(at * 0.46 + Vector2(173.3, 24.4))
	var grain := field.get_noise_2dv(at * 3.3)
	var mantle := smoothstep(1.65, 5.2, distance) * smoothstep(40.0, 26.0, distance)
	var close := maxf(0.0, 1.0 - absf(distance - 7.0 + drift * 7.1) / 9.6)
	var middle := maxf(0.0, 1.0 - absf(distance - 18.0 + drift * 6.8) / 11.4)
	var far := maxf(0.0, 1.0 - absf(distance - 29.0 + drift * 7.8) / 15.1)
	var h := 0.0
	match id:
		"frozen_lake":
			h = 0.6 + close * (2.2 + broad * 2.9) + middle * (4.6 + broad * 5.1) + far * (6.5 + broad * 6.8)
		"marsh":
			var channel := smoothstep(2.0, 6.0, absf(at.y - 9.3 - sin(at.x * 0.26) * 1.8)) if at.x > half.x else 1.0
			h = (0.34 + close * (0.91 + broad * 1.7) + grain * 0.23) * channel + middle * 1.13 + far * (1.6 + broad * 2.5)
		_:
			h = 0.43 + close * (1.5 + broad * 2.7) + middle * (2.3 + broad * 3.5) + far * (3.7 + broad * 3.8)
	return snappedf(h * mantle + grain * 0.22 - 0.09, 0.13)

static func _terrain_cell(half: Vector2, at: Vector3) -> Vector2:
	var origin := -half - Vector2.ONE * 36.0
	return ((Vector2(at.x, at.z) - origin) / GRID).floor() * GRID + origin

static func _ground_at(half: Vector2, id: String, field: FastNoiseLite, at: Vector3) -> Vector3:
	var cell := _terrain_cell(half, at)
	at.y += maxf(-0.09, _relief(half, id, field, cell)) - 0.11
	return at

static func _quad(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		mesh.set_normal(n)
		mesh.set_color(color)
		mesh.add_vertex(v)

## The closest silhouettes reuse shipped models. Small custom meshes give the
## deep forest volume cheaply and introduce distinct snowy and broadleaf crowns.
static func _groves(holder: Node3D, half: Vector2, id: String, field: FastNoiseLite, rng: RandomNumberGenerator) -> void:
	var frozen := id == "frozen_lake"
	var wet := id == "marsh"
	var fine := "SnowPine" if frozen else "Alder"
	var distant := "DistantSnowPine" if frozen else "DistantPine"
	for face: Vector2 in SIDES:
		var places := {"cypress_a": [], "cypress_b": [], "umbrella_pine": [], "Hedge_0": [], "Hedge_1": []}
		for variant in 3:
			places[fine + "_" + str(variant)] = []
			places[distant + "_" + str(variant)] = []
		var snow_drifts := []
		var out := _outward(half, face)
		var run := _along(half, face) + 14.0
		for band in 4:
			var count := [17, 18, 25, 34][band] as int
			for i in count:
				var x := -run + (float(i) + rng.randf_range(0.02, 0.98)) * run * 2.0 / float(count)
				var off := out + [3.1, 7.5, 15.0, 24.0][band] as float + rng.randf_range(0.0, 5.7)
				var at := _point(face, x, off, -0.05)
				if _reserved_landmark(half, id, at, band):
					continue
				at = _ground_at(half, id, field, at)
				var variant := rng.randi_range(0, 2)
				var model := (distant if band > 1 else fine) + "_" + str(variant)
				var stature := [0.89, 1.03, 0.72][variant] as float
				var size := rng.randf_range(0.66, 1.26) * stature
				if band == 0 and i % 6 == 0:
					size *= 0.70
				if band == 0 and not frozen and i % 3 == 1:
					model = "umbrella_pine" if wet else ("cypress_b" if i % 2 == 0 else "cypress_a")
					size *= 0.79
				elif wet and band == 1 and i % 3 != 0:
					size *= 0.84
				var crown := size * rng.randf_range(0.78, 1.28)
				var angle := rng.randf_range(-PI, PI)
				places[model].append(Transform3D(Basis(Vector3.UP, angle).scaled_local(Vector3(crown, size, crown)), at))
				if frozen and band == 0 and i % 2 == 0:
					var bank := at + Vector3(sin(angle) * 0.82, 0.0, cos(angle) * 0.82)
					var mid := _terrain_cell(half, bank) + Vector2.ONE * GRID * 0.50
					var floor_ := _ground_at(half, id, field, Vector3(mid.x, 0.11, mid.y))
					for chip in 4:
						var p := floor_ + Vector3(rng.randf_range(-0.24, 0.24), 0.023, rng.randf_range(-0.24, 0.24))
						var size_ := rng.randf_range(0.13, 0.31)
						_block(snow_drifts, p, Vector3(size_, 0.049, size_ * 0.68), Color("#acbec7").lightened(rng.randf_range(0.0, 0.18)))
		for i in 15:
			if frozen:
				break
			var along_ := rng.randf_range(-run * 0.82, run * 0.82)
			var at := _point(face, along_, out + rng.randf_range(2.1, 5.6), 0.0)
			if _reserved_landmark(half, id, at, 0):
				continue
			var size := rng.randf_range(0.65, 1.55)
			var hedge := "Hedge_" + str(i % 2)
			places[hedge].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(size * 1.48, size, size)), _ground_at(half, id, field, at)))
		_grove_draw(holder, places)
		if not snow_drifts.is_empty():
			_batch(holder, snow_drifts, "SnowAtPineRoots")

static func _reserved_landmark(half: Vector2, id: String, at: Vector3, band: int) -> bool:
	if band > 1:
		return false
	if at.x > half.x and absf(at.z) < 2.5:
		return true
	match id:
		"marsh":
			return (at.x > half.x and at.z > 4.3 and at.z < 13.5) or (at.z < -half.y and at.z > -half.y - 7.0 and absf(at.x) < 9.0)
		"twilight_forest":
			return at.x > half.x and at.z > -13.0 and at.z < -4.0
		_:
			return at.x > half.x and at.z > 4.0 and at.z < 10.0

static func _grove_draw(holder: Node3D, places: Dictionary) -> void:
	for species in places:
		if places[species].is_empty():
			continue
		for source: Array in _meshes(species):
			var draw := MultiMesh.new()
			draw.transform_format = MultiMesh.TRANSFORM_3D
			draw.mesh = source[0]
			draw.instance_count = places[species].size()
			for i in draw.instance_count:
				var place: Transform3D = places[species][i]
				draw.set_instance_transform(i, place * (source[1] as Transform3D))
			var trees := MultiMeshInstance3D.new()
			trees.name = "Horizon_" + species
			trees.multimesh = draw
			trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(trees)

static func _meshes(id: String) -> Array:
	if _grove_meshes.has(id):
		return _grove_meshes[id]
	var out := []
	var profile := id.get_slice("_", 0)
	if profile in ["SnowPine", "DistantSnowPine", "DistantPine", "Alder", "Hedge"]:
		out.append([_foliage(profile, id.get_slice("_", 1).to_int()), Transform3D.IDENTITY])
		_grove_meshes[id] = out
		return out
	var art := VoxelArt.make(id)
	if art:
		_collect(art, Transform3D.IDENTITY, out)
		art.free()
	_grove_meshes[id] = out
	return out

static func _collect(node: Node3D, parent_pose: Transform3D, out: Array) -> void:
	var pose := parent_pose * node.transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var part := node as MeshInstance3D
		var mesh: Mesh = part.mesh.duplicate()
		for surface in mesh.get_surface_count():
			var material := part.get_surface_override_material(surface)
			if material != null:
				mesh.surface_set_material(surface, material)
		out.append([mesh, pose])
	for child in node.get_children():
		if child is Node3D:
			_collect(child, pose, out)

static func _foliage(id: String, variant: int) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "_branches_" + str(variant))
	if id in ["Alder", "Hedge"]:
		_broadleaf(mesh, id == "Hedge", variant, rng)
	else:
		_pine(mesh, id.ends_with("SnowPine"), id.begins_with("Distant"), variant, rng)
	mesh.set_material(_land_material())
	return mesh.commit()

static func _broadleaf(mesh: SurfaceTool, hedge: bool, variant: int, rng: RandomNumberGenerator) -> void:
	var bark := Color("#523d29")
	var h := 0.69 if hedge else (4.8 if variant == 0 else (3.85 if variant == 1 else 3.25))
	var spread := 1.31 if hedge else (1.91 if variant == 0 else (2.46 if variant == 1 else 2.06))
	var trunk := 0.19 if hedge else 0.30
	_tree_box(mesh, Vector3(0.0, h * 0.36, 0.0), Vector3(trunk, h * 0.90, trunk), bark)
	for limb in (8 if hedge else 11):
		var angle := limb * 2.40 + rng.randf_range(-0.47, 0.47)
		var whorl := rng.randf_range(0.0, 0.54)
		var distortion := Vector3(0.47, 0.0, -0.26) * sin(angle + variant * 1.3)
		var branch := (Vector3(cos(angle), 0.0, sin(angle)) + distortion) * spread * (1.0 - whorl)
		var crown := branch + Vector3.UP * (h * (0.76 + whorl * 0.63) + rng.randf_range(-0.16, 0.26))
		var fork := Vector3.UP * (h * 0.43)
		var elbow := fork.lerp(crown, 0.58) + Vector3.DOWN * h * 0.06
		_branch(mesh, fork, elbow, trunk, bark)
		_branch(mesh, elbow, crown, trunk * 0.63, bark.lightened(0.07))
		var leaf := HERBS[rng.randi_range(0, HERBS.size() - 1)] as Color
		var scale_ := 0.66 if hedge else 1.0
		var heart := Vector3(1.01, 0.57, 0.94) * scale_
		_tree_box(mesh, crown, heart, leaf.darkened(0.08))
		for chip in 15:
			var size := Vector3(1.48, 0.77, 1.40) * rng.randf_range(0.18, 0.66) * scale_
			var shift := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.92, 1.0), rng.randf_range(-1.0, 1.0))
			shift *= heart * 0.48 + size * 0.39
			var tint := leaf.lerp(HERBS[rng.randi_range(0, HERBS.size() - 1)], rng.randf_range(0.1, 0.65))
			_tree_box(mesh, crown + shift, size, tint)

static func _branch(mesh: SurfaceTool, from: Vector3, to: Vector3, width: float, bark: Color) -> void:
	var direction := (to - from).normalized()
	var right := direction.cross(Vector3.BACK).normalized()
	var axes := Basis(right, direction, right.cross(direction))
	_tree_box(mesh, from.lerp(to, 0.5), Vector3(width, from.distance_to(to) + width * 0.7, width), bark, axes)

static func _pine(mesh: SurfaceTool, snow: bool, distant: bool, variant: int, rng: RandomNumberGenerator) -> void:
	var green := Color("#33483b") if snow else Color("#38532b")
	var powder := Color("#bcc8c9")
	var bark := Color("#483c34")
	var tall := [5.7, 5.0, 4.45][variant] as float
	var wide := [1.16, 1.88, 1.43][variant] as float
	var lean := Vector3(rng.randf_range(-0.56, 0.56), 0.0, rng.randf_range(-0.46, 0.46))
	var fork := Vector3.UP * tall * 0.55 + lean * 0.34
	var leader := Vector3.UP * tall + lean
	var base := Vector3.DOWN * 0.13
	var top := leader - Vector3.UP * 0.20
	_branch(mesh, base, fork, 0.23, bark)
	_branch(mesh, fork, top, 0.12, bark.darkened(0.08))
	var tiers := (8 if distant else 12) + (1 if variant == 0 else 0)
	for i in tiers:
		var ratio := (float(i) + rng.randf_range(0.03, 0.82)) / float(tiers)
		var height := tall * lerpf(0.13, 0.94, ratio)
		var center := base.lerp(fork, (height - base.y) / (fork.y - base.y)) if height < fork.y else fork.lerp(top, (height - fork.y) / (top.y - fork.y))
		var width := wide * pow(1.0 - ratio, 0.79) + 0.12
		var dense := green.lightened(rng.randf_range(-0.14, 0.11))
		var core := Vector3(width * 0.62, 0.46, width * 0.60)
		_tree_box(mesh, center, core, dense.darkened(0.10))
		var count := 3 if distant or variant != 1 else 4
		for arm in count:
			var azimuth := float(arm) * TAU / float(count) + i * 2.4 + rng.randf_range(-0.52, 0.52)
			var local := Basis(Vector3.UP, azimuth)
			var length := width * rng.randf_range(0.64, 1.23)
			var tail := center + local.x * length + Vector3.UP * (rng.randf_range(-0.17, 0.02) * length)
			var tint := dense.lightened(rng.randf_range(-0.08, 0.17))
			if not distant and i < tiers - 2:
				_branch(mesh, center, tail, 0.056, bark.darkened(0.11))
			var segments := 2 if distant else 4
			for j in segments:
				var part := (float(j) + 0.45) / float(segments)
				var at := center.lerp(tail, part)
				var thick := lerpf(0.37, 0.17, part) * rng.randf_range(0.85, 1.13)
				var needles := Vector3(length / segments + 0.22, thick, lerpf(0.61, 0.22, part) * width + 0.12)
				_tree_box(mesh, at, needles, tint.darkened(part * 0.08), local)
				if snow and (arm + i * 2 + j) % 5 < (2 if distant else 3):
					var coating := powder.lerp(dense, rng.randf_range(0.01, 0.22))
					_tree_box(mesh, at + Vector3.UP * thick * 0.45, needles * Vector3(0.87, 0.32, 0.80), coating, local)
				if not distant and j % 2 == 0:
					var edge := at + local.z * needles.z * (0.44 if arm % 2 == 0 else -0.44)
					_tree_box(mesh, edge, needles * Vector3(0.48, 0.61, 0.45), tint, local)
	# The soft whorl closes over the leader, concealing the trunk end.
	for tip in 4:
		var h := float(tip) * 0.14
		var tint := powder.lerp(green, 0.54) if snow and tip == 1 else green.lightened(float(tip) * 0.035)
		_tree_box(mesh, leader + Vector3(0.025 * tip, h - 0.47, 0.0), Vector3(0.48 - h * 0.72, 0.23, 0.39 - h * 0.60), tint)

static func _tree_box(mesh: SurfaceTool, at: Vector3, extent: Vector3, tint: Color, axes := Basis.IDENTITY) -> void:
	var h := extent * 0.5
	var a := at + axes * Vector3(-h.x, h.y, -h.z)
	var b := at + axes * Vector3(h.x, h.y, -h.z)
	var c := at + axes * Vector3(h.x, h.y, h.z)
	var d := at + axes * Vector3(-h.x, h.y, h.z)
	var drop := axes.y * extent.y
	_quad(mesh, a, b, c, d, axes.y, tint.lightened(0.12))
	_quad(mesh, d - drop, c - drop, b - drop, a - drop, -axes.y, tint.darkened(0.23))
	_quad(mesh, a, a - drop, b - drop, b, -axes.z, tint.darkened(0.09))
	_quad(mesh, b, b - drop, c - drop, c, axes.x, tint)
	_quad(mesh, c, c - drop, d - drop, d, axes.z, tint)
	_quad(mesh, d, d - drop, a - drop, a, -axes.x, tint.darkened(0.14))

static func _landmarks(holder: Node3D, h: Vector2, id: String, field: FastNoiseLite, rng: RandomNumberGenerator) -> void:
	match id:
		"twilight_forest":
			var at := _ground_at(h, id, field, Vector3(h.x + 5.2, -0.3, -8.9))
			var ruin := Node3D.new()
			ruin.name = "OvergrownForestRuins"
			holder.add_child(ruin)
			ruin.position = at
			ruin.rotation.y = -PI * 0.5 + 0.08
			_prop(ruin, "tc_wall_breach", Vector3(-1.9, 0.0, 0.0), 0.0, Vector3(1.34, 1.0, 1.03))
			_prop(ruin, "tc_wall_window", Vector3(1.65, 0.0, 0.18), 0.0, Vector3(1.26, 1.0, 1.06))
			_prop(ruin, "tower", Vector3(3.2, -0.4, -2.1), 0.0, Vector3(0.37, 0.49, 0.42))
			_prop(ruin, "fallen_column", Vector3(-0.8, -0.15, 2.1), -0.44, Vector3.ONE * 0.78)
			var growth := []
			for anchor in [Vector3(-3.5, 3.15, 0.80), Vector3(0.2, 4.72, 0.78), Vector3(2.85, 3.9, 0.85), Vector3(3.4, 2.68, 0.99)]:
				_ivy(growth, anchor, 2.3, rng)
			_batch(ruin, growth, "LeavesOnRuins")
			_prop(holder, "fallen_column", _ground_at(h, id, field, Vector3(-h.x - 4.6, 0.0, 10.7)), -0.74, Vector3(1.2, 1.1, 1.0))
			_prop(holder, "rubble_b", _ground_at(h, id, field, Vector3(-6.2, 0.0, -h.y - 2.7)), PI / 4.0, Vector3.ONE)
		"marsh":
			_prop(holder, "aqueduct", Vector3(0.6, -0.8, -h.y - 7.4), 0.12, Vector3(1.32, 0.54, 0.8))
			_prop(holder, "fallen_column", _ground_at(h, id, field, Vector3(-h.x - 4.1, 0.0, -8.6)), PI * 0.35, Vector3.ONE * 0.77)
			_mill(holder, h, rng)
		"frozen_lake":
			_winter_masonry(holder, h, field, rng)
			_prop(holder, "column_broken", _ground_at(h, id, field, Vector3(-h.x - 3.7, 0.0, -8.2)), PI * 0.5, Vector3.ONE * 1.12)

static func _ivy(drawing: Array, origin: Vector3, length: float, rng: RandomNumberGenerator) -> void:
	for tendril in 4:
		var reach := length * rng.randf_range(0.55, 1.0)
		var bias := float(tendril - 2) * 0.21
		for j in 17:
			var u := float(j) / 16.0
			var at := origin + Vector3(bias + sin(u * 6.0 + tendril) * 0.33, -u * reach, 0.05 + rng.randf() * 0.18)
			var leaf := HERBS[rng.randi_range(0, HERBS.size() - 1)] as Color
			var span := rng.randf_range(0.08, 0.24)
			_block(drawing, at, Vector3(span * 1.5, span * 0.78, span * 0.74), leaf, rng.randf() * TAU)
			if j % 3 == 0:
				_block(drawing, at + Vector3(span, 0.07, 0.12), Vector3(span, span * 0.83, span * 0.78), leaf.lightened(0.12))

## A small Roman mill on the exterior millrace. The gate and every combat lane
## stay untouched; its wheel and landing are built from visual batches only.
static func _mill(holder: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	var mill := Node3D.new()
	mill.name = "OldWatermill"
	holder.add_child(mill)
	mill.position = Vector3(half.x + 6.8, 0.18, 8.55)
	mill.rotation.y = -PI * 0.5 + 0.06
	var timber := Color("#503321")
	var stone := Color("#736d55")
	var chalk := Color("#c3ae89")
	var tile := Color("#784631")
	var building := []
	for row in 5:
		var y := 0.13 + row * 0.27
		for i in 12:
			var x := (i - 5.5) * 0.44 + float(row % 2) * 0.12
			var tone := stone.lightened(rng.randf_range(-0.16, 0.14))
			_block(building, Vector3(x, y, 2.00), Vector3(0.43, 0.26, 0.36), tone)
			_block(building, Vector3(x, y, -1.98), Vector3(0.44, 0.26, 0.34), tone)
		for i in 9:
			var z := (i - 4.0) * 0.41 + float(row % 2) * 0.16
			for side in [-1.0, 1.0]:
				_block(building, Vector3(side * 2.61, y, z), Vector3(0.42, 0.26, 0.42), stone.lightened(rng.randf_range(-0.14, 0.12)))
	_block(building, Vector3(0.0, 2.72, 0.0), Vector3(4.95, 2.84, 3.92), chalk)
	for edge in [-1.0, 1.0]:
		var z: float = edge * 2.0
		for i in 5:
			var y := 1.45 + i * 0.65
			_block(building, Vector3(0.0, y, z), Vector3(5.15, 0.13, 0.21), timber.lightened(rng.randf_range(-0.08, 0.10)))
		for x in [-2.57, -1.24, 0.0, 1.22, 2.56]:
			_block(building, Vector3(x, 2.76, z), Vector3(0.19, 2.91, 0.29), timber)
		for x in [-1.3, 1.45]:
			var window := Vector3(x, 3.19, z + edge * 0.13)
			_block(building, window, Vector3(0.75, 0.81, 0.13), Color("#2c332b"))
			_block(building, window + Vector3(0.0, -0.44, edge * 0.10), Vector3(0.96, 0.13, 0.30), chalk.darkened(0.17))
			for pane in [-0.26, 0.0, 0.26]:
				_block(building, window + Vector3(pane, 0.0, edge * 0.09), Vector3(0.055, 0.81, 0.09), timber.lightened(0.18))
		for step in 8:
			var gable := 5.1 - float(step) * 0.62
			var y := 4.22 + float(step) * 0.30
			_block(building, Vector3(0.0, y, z), Vector3(gable, 0.30, 0.24), chalk.darkened(float(step % 3) * 0.09))
			_block(building, Vector3(0.0, y, z + edge * 0.14), Vector3(0.15, 0.30, 0.14), timber)
	for step in 9:
		var y := 4.16 + float(step) * 0.30
		for side in [-1.0, 1.0]:
			var x: float = side * (2.89 - float(step) * 0.35)
			for i in 16:
				var z := (float(i) - 7.5) * 0.31 + float(step % 2) * 0.06
				var tone := tile.lerp(stone, rng.randf_range(0.0, 0.38)).lightened(rng.randf_range(-0.14, 0.10))
				_block(building, Vector3(x, y, z), Vector3(0.41, 0.36 + rng.randf_range(-0.03, 0.04), 0.32), tone)
	for i in 13:
		_block(building, Vector3(0.0, 6.67, -2.36 + float(i) * 0.39), Vector3(0.38, 0.25, 0.42), tile)
	for i in 8:
		var x := (i - 3.5) * 0.17 - 0.28
		_block(building, Vector3(x, 1.42, 2.14), Vector3(0.16, 2.20, 0.18), timber.lightened(rng.randf_range(-0.07, 0.11)))
	_block(building, Vector3(-0.30, 1.85, 2.24), Vector3(1.63, 0.12, 0.13), timber.darkened(0.17))
	for row in 10:
		var at := Vector3(-0.31, 0.36, 2.54 + row * 0.27)
		_block(building, at, Vector3(2.8, 0.16, 0.263), timber.lightened(rng.randf_range(0.0, 0.26)))
		if row % 3 == 0:
			for side in [-1.0, 1.0]:
				_block(building, at + Vector3(side * 1.30, 0.44, 0.0), Vector3(0.19, 1.28, 0.19), timber)
	for anchor in [Vector3(-2.62, 2.52, 2.10), Vector3(2.40, 0.92, 2.22)]:
		_ivy(building, anchor, 1.25, rng)
	_batch(mill, building, "TimberStoneAndTiles")
	_waterwheel(mill, timber)
	for x in [-1.43, 1.34]:
		var at := Vector3(x, 0.55, 3.14)
		_prop(mill, "forge_barrel", at, 0.43, Vector3.ONE * 0.55)
	var race := PlaneMesh.new()
	race.size = Vector2(10.2, 4.8)
	var current := ShaderMaterial.new()
	current.shader = WATER
	current.set_shader_parameter("surface_id", 1)
	current.set_shader_parameter("base_color", Color("#465c53"))
	current.set_shader_parameter("metres", race.size)
	race.material = current
	var water := _set_mesh(holder, "ExteriorMillrace", race, Vector3(half.x + 7.2, 0.13, 10.4))
	water.rotation.y = PI * 0.12

static func _waterwheel(mill: Node3D, timber: Color) -> void:
	var wheel := Node3D.new()
	wheel.name = "MillWheel"
	mill.add_child(wheel)
	wheel.position = Vector3(3.78, 1.64, 2.62)
	var boards := []
	var radius := 1.60
	for i in 24:
		var a := i * TAU / 24.0
		var spoke := Vector3(cos(a), sin(a), 0.0)
		var rim := Basis(Vector3.BACK, a)
		var wet_wood := timber.lerp(Color("#4b4838"), i % 5 * 0.16)
		for side in [-1.0, 1.0]:
			var offset: Vector3 = Vector3.BACK * side * 0.36
			boards.append([Transform3D(rim.scaled_local(Vector3(0.19, 0.47, 0.14)), spoke * radius + offset), wet_wood.lightened(0.12)])
			if i % 3 == 0:
				boards.append([Transform3D(rim.scaled_local(Vector3(radius, 0.12, 0.15)), spoke * radius * 0.46 + offset), wet_wood])
		boards.append([Transform3D(rim.scaled_local(Vector3(0.29, 0.14, 0.95)), spoke * (radius + 0.02)), wet_wood.darkened(0.14)])
	_block(boards, Vector3.ZERO, Vector3(0.61, 0.60, 0.99), timber.darkened(0.13))
	_block(boards, Vector3(0.0, 0.0, 0.59), Vector3(0.37, 0.37, 0.25), Color("#685c4d"))
	_batch(wheel, boards, "OakStavesAndBuckets")
	var support := []
	for side in [-1.0, 1.0]:
		var z: float = 2.62 + side * 0.83
		_block(support, Vector3(3.78, 0.83, z), Vector3(0.29, 1.67, 0.26), timber)
		_block(support, Vector3(3.78, 0.28, z), Vector3(0.78, 0.64, 0.46), Color("#746f5e"))
	_block(support, Vector3(3.78, 1.64, 2.66), Vector3(0.25, 0.25, 1.98), timber)
	_batch(mill, support, "WheelSupports")
	var motion := wheel.create_tween().set_loops()
	motion.tween_property(wheel, "rotation:z", TAU, 35.0).from(0.0).set_trans(Tween.TRANS_LINEAR)

static func _winter_masonry(holder: Node3D, half: Vector2, field: FastNoiseLite, rng: RandomNumberGenerator) -> void:
	var base := _ground_at(half, "frozen_lake", field, Vector3(half.x + 5.1, 0.0, 6.5))
	var way := Node3D.new()
	way.name = "SnowboundRoadRemains"
	holder.add_child(way)
	way.position = base
	way.rotation.y = -PI * 0.5
	_prop(way, "tc_wall_breach", Vector3(-1.8, -0.65, 0.0), 0.0, Vector3(1.08, 0.66, 0.87))
	_prop(way, "tc_wall_window", Vector3(1.4, -0.62, -0.16), 0.0, Vector3(1.04, 0.69, 0.89))
	_prop(way, "fallen_column", Vector3(-2.6, -0.16, 1.25), 0.62, Vector3.ONE * 0.61)
	_prop(way, "column_broken", Vector3(3.04, -0.21, 0.9), -0.60, Vector3.ONE * 1.30)
	var caps := []
	for i in 31:
		var at := Vector3(-3.36 + i * 0.215, 3.10 + sin(i * 0.52) * 0.05, -0.16)
		var size := Vector3(rng.randf_range(0.19, 0.33), rng.randf_range(0.12, 0.32), rng.randf_range(0.89, 1.17))
		if i < 25 and (i >= 6 or i % 3 != 0):
			_block(caps, at, size, Color("#bacbd0").lightened(rng.randf_range(-0.06, 0.11)))
		if i % 4 == 0:
			_drift(caps, Vector3(at.x, -0.05, 1.78 + rng.randf_range(-0.2, 0.2)), rng)
	_batch(way, caps, "CorniceSnowAndDrifts")

static func _prop(holder: Node3D, name_: String, at: Vector3, angle: float, size: Vector3) -> void:
	var model := VoxelArt.place(holder, name_, at, angle)
	if model:
		model.scale = size
		ArenaMap._no_shadow(model)

## All wall-foot details are shallow enough to read as surface cover. Keep the
## approach to both gates and all three middle traversals clear.
static func _foot_of_wall(holder: Node3D, h: Vector2, id: String, rng: RandomNumberGenerator) -> void:
	var details := []
	for face: Vector2 in SIDES:
		var out := _outward(h, face)
		var along_ := _along(h, face)
		for i in 20:
			var lateral := rng.randf_range(-along_ + 0.55, along_ - 0.55)
			if face.x != 0.0 and absf(lateral) < 5.4:
				continue
			var bias := rng.randf_range(0.26, 1.10)
			var at := _point(face, lateral, out - bias, 0.0)
			match id:
				"frozen_lake": _drift(details, at, rng)
				"marsh": _rushes(details, at, rng)
				_: _underbrush(details, at, rng)
	_batch(holder, details)

static func _drift(boxes: Array, at: Vector3, rng: RandomNumberGenerator) -> void:
	var stone := Color("#728996")
	var snow := Color("#bfcfd9")
	for i in 6:
		var p := at + Vector3(rng.randf_range(-0.43, 0.43), 0, rng.randf_range(-0.43, 0.43))
		var wide := rng.randf_range(0.16, 0.52)
		var high := rng.randf_range(0.044, 0.15) * (1.05 if i % 2 == 0 else 0.8)
		_block(boxes, p + Vector3.UP * high * 0.5, Vector3(wide, high, wide * 0.8), stone.lightened(rng.randf_range(0.0, 0.2)))
		_block(boxes, p + Vector3.UP * high * 1.10, Vector3(wide * 0.87, high * 0.32, wide * 0.72), snow)

static func _rushes(boxes: Array, at: Vector3, rng: RandomNumberGenerator) -> void:
	var olive := Color("#667748")
	for i in 7:
		var p := at + Vector3(rng.randf_range(-0.32, 0.32), 0, rng.randf_range(-0.32, 0.32))
		var high := rng.randf_range(0.15, 0.52)
		var shade := olive.lightened(rng.randf_range(-0.12, 0.21))
		_block(boxes, p + Vector3.UP * high * 0.5, Vector3(0.035, high, 0.042), shade)
		if i % 3 == 0:
			_block(boxes, p + Vector3.UP * high, Vector3(0.054, 0.065, 0.051), Color("#66523d"))
		else:
			_block(boxes, p + Vector3(0.043, high * 0.63, 0.0), Vector3(0.14, 0.063, 0.04), shade)

static func _underbrush(boxes: Array, at: Vector3, rng: RandomNumberGenerator) -> void:
	var palette := [Color("#385847"), Color("#56694b"), Color("#767f4d"), Color("#80654c")]
	for i in 8:
		var angle := rng.randf() * TAU
		var p := at + Vector3(rng.randf_range(-0.30, 0.30), 0.08, rng.randf_range(-0.30, 0.30))
		var d := Vector3(cos(angle), 0, sin(angle))
		var tint: Color = palette[rng.randi_range(0, 3)]
		_block(boxes, p + d * 0.09, Vector3(0.24, 0.12, 0.064), tint, -angle)
		_block(boxes, p + d * 0.21 + Vector3.UP * 0.075, Vector3(0.13, 0.078, 0.042), tint.lightened(0.17), -angle)
	if rng.randf() < 0.38:
		var yaw := rng.randf() * TAU
		_block(boxes, at + Vector3.UP * 0.045, Vector3(0.54, 0.073, 0.10), Color("#615044"), yaw)
		_block(boxes, at + Vector3(0.14, 0.072, -0.05), Vector3(0.22, 0.046, 0.075), Color("#78644c"), yaw - 0.58)

static func _block(boxes: Array, at: Vector3, scale_: Vector3, c: Color, yaw := 0.0) -> void:
	boxes.append([Transform3D(Basis(Vector3.UP, yaw).scaled_local(scale_), at), c])

static func _batch(holder: Node3D, boxes: Array, label := "WallFootDetails") -> void:
	if _brush == null:
		_brush = BoxMesh.new()
		_brush.size = Vector3.ONE
		var material := ShaderMaterial.new()
		material.shader = STONE
		_brush.material = material
	var draw := MultiMesh.new()
	draw.transform_format = MultiMesh.TRANSFORM_3D
	draw.mesh = _brush
	draw.use_colors = true
	draw.instance_count = boxes.size()
	for i in boxes.size():
		draw.set_instance_transform(i, boxes[i][0])
		draw.set_instance_color(i, boxes[i][1])
	var detail := MultiMeshInstance3D.new()
	detail.name = label
	detail.multimesh = draw
	detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(detail)
