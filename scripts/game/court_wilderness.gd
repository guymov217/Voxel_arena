extends RefCounted
## Landscape visible from the wilderness courts. Only the authored arenas supply movement,
## line-of-sight and spawn geometry. These meshes dress the horizon and the wall-foot margins.

const SIDES := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]
const STONE := preload("res://shaders/court_stone.gdshader")

static var _brush: BoxMesh
static var _grove_meshes := {}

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
	if id == "frozen_lake":
		_mountains(landscape, half, rng)
	else:
		_wooded_banks(landscape, half, id == "marsh", rng)
	_groves(landscape, half, id, rng)
	_landmarks(landscape, half, id)
	_foot_of_wall(landscape, half, id, rng)

static func _land_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.roughness = 0.98
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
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

## Two irregular foothill silhouettes face each side. The outer one rises into a
## sharp ridgeline, and its exposed rock runs through the snow at steep breaks.
static func _mountains(holder: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Vector2 in SIDES:
		var width := _along(half, face) + 28.0
		var out := _outward(half, face)
		_ridge(mesh, face, out + 15.0, width, 12, 2.15, 15.0, rng.randi(), "snow_front")
		_ridge(mesh, face, out + 30.0, width + 15.0, 12, 3.0, 26.0, rng.randi(), "snow_back")
	mesh.set_material(_land_material())
	_set_mesh(holder, "MountainRidgelines", mesh.commit())

static func _wooded_banks(holder: Node3D, half: Vector2, wet: bool, rng: RandomNumberGenerator) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Vector2 in SIDES:
		var width := _along(half, face) + 22.0
		var out := _outward(half, face)
		_ridge(mesh, face, out + 13.0, width, 7, 2.1, 3.0 if wet else 7.2, rng.randi(), "marsh_bank" if wet else "forest_bank")
	mesh.set_material(_land_material())
	_set_mesh(holder, "WoodedBanks", mesh.commit())

static func _ridge(mesh: SurfaceTool, face: Vector2, start: float, wide: float, z_count: int, step: float,
		height: float, seed_: int, finish: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var field := FastNoiseLite.new()
	field.seed = int(seed_ & 0x7fffffff)
	field.frequency = 0.12
	field.fractal_octaves = 3
	var x_count := ceili(wide * 2.0 / step)
	var peaks: Array[Vector3] = []
	for i in 5:
		peaks.append(Vector3((float(i) - 2.0) * wide / 2.25 + rng.randf_range(-wide * 0.15, wide * 0.15),
			rng.randf_range(0.50, 1.0), rng.randf_range(wide * 0.18, wide * 0.36)))
	var ridge := PackedFloat32Array()
	ridge.resize(x_count * z_count)
	for ix in x_count:
		var x := ix * step - wide
		var peak := 0.0
		for mark: Vector3 in peaks:
			peak = maxf(peak, mark.y * maxf(0.0, 1.0 - absf(x - mark.x) / mark.z))
		for iz in z_count:
			var variation := field.get_noise_2d(x, iz * step)
			var row := float(iz) / float(z_count - 1)
			var slope := pow(maxf(0.0, sin(row * PI)), 1.2)
			var h := height * slope * clampf(0.18 + peak * 0.82 + variation * 0.38, 0.09, 1.1)
			var levels := 0.41 if finish.ends_with("bank") else 0.72
			ridge[ix * z_count + iz] = maxf(0.0, snappedf(h, levels))
	var rock: Color
	var cover: Color
	match finish:
		"snow_front":
			rock = Color("#4e6574")
			cover = Color("#c7d6df")
		"snow_back":
			rock = Color("#677e94")
			cover = Color("#d7e0e8")
		"marsh_bank":
			rock = Color("#424f3b")
			cover = Color("#61794b")
		_:
			rock = Color("#2b3c35")
			cover = Color("#486048")
	for ix in x_count:
		for iz in z_count:
			var y := ridge[ix * z_count + iz]
			if y < 0.05:
				continue
			var a := float(ix) * step - wide
			var b := start + float(iz) * step
			var p := _point(face, a, b, y)
			var q := _point(face, a + step, b, y)
			var r := _point(face, a + step, b + step, y)
			var s := _point(face, a, b + step, y)
			var fine := field.get_noise_2d(ix * 5.81, iz * 5.81)
			var ground := rock.lerp(cover, clampf(0.79 + fine * 0.32, 0.0, 1.0))
			_quad(mesh, p, q, r, s, Vector3.UP, ground)
			for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				var nx := ix + d.x
				var nz := iz + d.y
				var lower := ridge[nx * z_count + nz] if nx >= 0 and nz >= 0 and nx < x_count and nz < z_count else 0.0
				if lower >= y - 0.01:
					continue
				var from := p if d.y < 0 else (q if d.x > 0 else (r if d.y > 0 else s))
				var to := q if d.y < 0 else (r if d.x > 0 else (s if d.y > 0 else p))
				var outward := _point(face, d.x, d.y, 0.0)
				var patina := rock.lerp(cover, clampf(0.33 + fine * 0.28 - (y - lower) * 0.095, 0.0, 1.0))
				_quad(mesh, from, to, Vector3(to.x, lower, to.z), Vector3(from.x, lower, from.z), outward, patina)

static func _quad(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		mesh.set_normal(n)
		mesh.set_color(color)
		mesh.add_vertex(v)

## Each imported foliage model is batched by its mesh, sharing its authored voxel
## materials. No distant conifer needs a physics body or shadow draw.
static func _groves(holder: Node3D, half: Vector2, id: String, rng: RandomNumberGenerator) -> void:
	var frozen := id == "frozen_lake"
	var wet := id == "marsh"
	var models := ["cypress_a", "cypress_b", "umbrella_pine"]
	for face: Vector2 in SIDES:
		var places := {"cypress_a": [], "cypress_b": [], "umbrella_pine": []}
		var out := _outward(half, face)
		var run := _along(half, face) + 10.0
		for band in (1 if frozen else (3 if wet else 2)):
			var count := 5 if frozen else (13 if wet else (12 if band == 0 else 10))
			for i in count:
				var x := -run + (float(i) + rng.randf_range(0.10, 0.85)) * run * 2.0 / float(count)
				var off := out + rng.randf_range(3.15, 7.85) + float(band) * rng.randf_range(4.5, 7.0)
				if absf(x) < 3.6:
					x += 3.6 if i < count / 2 else -3.6
				var model: String = models[rng.randi_range(0, 1 if frozen else 2)]
				var size := rng.randf_range(0.37, 0.61) if frozen else (rng.randf_range(0.42, 0.72) if wet else rng.randf_range(0.71, 1.23))
				var crown := size * rng.randf_range(0.78, 1.17)
				if wet and band == 2:
					# Broad dark crowns bind the distant silhouettes behind the aqueduct.
					model = "umbrella_pine" if i % 3 != 0 else model
					size *= 1.4
					crown *= 1.8
				var at := _point(face, x, off, 0.0)
				var angle := rng.randf_range(-PI, PI)
				places[model].append(Transform3D(Basis(Vector3.UP, angle).scaled_local(Vector3(crown, size, crown)), at))
		_grove_draw(holder, places)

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

static func _landmarks(holder: Node3D, h: Vector2, id: String) -> void:
	match id:
		"twilight_forest":
			_prop(holder, "fallen_column", Vector3(-h.x - 4.6, 0, 10.7), -0.74, Vector3(1.2, 1.1, 1.0))
			_prop(holder, "tower", Vector3(h.x + 8.3, -4.7, -9.5), PI * 0.5, Vector3.ONE * 0.63)
			_prop(holder, "rubble_b", Vector3(-6.2, 0, -h.y - 2.7), PI / 4.0, Vector3.ONE)
		"marsh":
			_prop(holder, "aqueduct", Vector3(0.6, -1.9, -h.y - 7.2), 0.12, Vector3(1.32, 0.58, 0.8))
			_prop(holder, "fallen_column", Vector3(-h.x - 4.1, 0, -8.6), PI * 0.35, Vector3.ONE * 0.77)
			_prop(holder, "rubble_a", Vector3(h.x + 3.4, 0, 8.5), -0.37, Vector3.ONE * 1.18)
		"frozen_lake":
			_prop(holder, "obelisk", Vector3(h.x + 5.0, -0.6, 7.1), -PI * 0.5, Vector3.ONE * 0.73)
			_prop(holder, "column_broken", Vector3(-h.x - 3.7, 0, -8.2), PI * 0.5, Vector3.ONE * 1.12)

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

static func _batch(holder: Node3D, boxes: Array) -> void:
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
	detail.name = "WallFootDetails"
	detail.multimesh = draw
	detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(detail)
