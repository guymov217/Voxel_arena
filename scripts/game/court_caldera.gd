extends RefCounted
## Scenic relief only. Local Z on each wall points out of the arena, keeping the fighting and flight lanes clear.

const BASALT := Color("#393d45")
const ASH := Color("#6d6b66")
const OXIDE := Color("#755849")
const COAL := Color("#26252a")
const MAGMA := Color("#f54313")
const CORE := Color("#ffb34b")
const MORTAR := Color("#3e3c3d")
const GRANITE := Color("#656d69")
const LIMESTONE := Color("#ae9e80")
const BRASS := Color("#bc904b")
const BURGUNDY := Color("#811f37")
const IVORY := Color("#ad9b78")
const TIMBER := Color("#664934")
const CHARRED := Color("#342c29")
const IRON := Color("#535756")
const GATE_WIDTH := 5.8

static var _art: Script
static var _lava_mesh: BoxMesh
static var _haze_material: ShaderMaterial
static var _smoke_mesh: QuadMesh
static var _ridge_mesh: ArrayMesh
static var _ridge_shading: ShaderMaterial

static func build(holder: Node3D, spec: Dictionary, id: String) -> void:
	if id not in ["lava_cave", "dragon_lair"]:
		return
	# This script is loaded by the layouts. Resolve their batching methods after both scripts have loaded.
	if _art == null:
		_art = load("res://scripts/game/evolution_arenas.gd") as Script
	var h: Vector2 = spec.half
	var rng := RandomNumberGenerator.new()
	rng.seed = 83207 if id == "lava_cave" else 71531
	var stone := []
	var distant := []
	var details := []
	var luminous := []
	# The dragon court's distant mountains are fixed, including their normals.
	var skyline: SurfaceTool
	if id == "dragon_lair" and _ridge_mesh == null:
		skyline = SurfaceTool.new()
		skyline.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 4:
		var gate := side % 2 == 1
		var span: float = h.y if gate else h.x
		var yaw := side * PI * 0.5
		var basis := Basis(Vector3.UP, yaw)
		var wall := Transform3D(basis, basis.z * (h.x if gate else h.y))
		if id == "lava_cave":
			_caldera_face(holder, stone, distant, details, luminous, wall, span, gate, side, rng)
		else:
			_keep_face(stone, details, luminous, wall, span, gate, side, rng)
			if skyline != null:
				_rocky_ridges(skyline, wall, span, side)
	_art.batch(holder, "CalderaRelief" if id == "lava_cave" else "CitadelMasonry", stone, false)
	if id == "lava_cave":
		_art.batch(holder, "BrokenCavernVault", distant, false)
	else:
		var ridge := MeshInstance3D.new()
		ridge.name = "WeatheredRidgelines"
		if skyline != null:
			skyline.index()
			skyline.generate_normals()
			_ridge_mesh = skyline.commit()
			_ridge_shading = _ridge_material()
		ridge.mesh = _ridge_mesh
		ridge.material_override = _ridge_shading
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ridge)
	_art.batch(holder, "SmelterRelics" if id == "lava_cave" else "CitadelStandardsAndHoard", details, false)
	if not luminous.is_empty():
		_glow_batch(holder, luminous)

static func _block(boxes: Array, wall: Transform3D, center: Vector3, size: Vector3, color: Color, yaw := 0.0) -> void:
	_art.stone(boxes, wall * center, size, color, wall.basis.get_euler().y + yaw)

static func _tilt(boxes: Array, wall: Transform3D, center: Vector3, size: Vector3, color: Color, roll: float) -> void:
	var basis := (wall.basis * Basis(Vector3.BACK, roll)).scaled_local(size)
	boxes.append([Transform3D(basis, wall * center), color])

static func _caldera_face(holder: Node3D, stone: Array, roof: Array, details: Array, luminous: Array,
		wall: Transform3D, span: float, gate: bool, side: int, rng: RandomNumberGenerator) -> void:
	var gallery := span * (-0.48 if side in [0, 3] else 0.50)
	var field := FastNoiseLite.new()
	field.seed = 83207 + side * 391
	field.frequency = 0.34
	if gate:
		_strata(stone, wall, -span - 1.4, -GATE_WIDTH * 0.5, gallery, field)
		_strata(stone, wall, GATE_WIDTH * 0.5, span + 1.4, gallery, field)
		_mine_portal(stone, details, wall, rng)
	else:
		_strata(stone, wall, -span - 1.4, span + 1.4, gallery, field)
	_vault(holder, roof, wall, span, side, field, rng)
	_mine_gallery(holder, details, luminous, wall, gallery, side, rng)
	var fissure := -gallery * 1.22
	if side in [0, 3]:
		var lip := 10.3 if side == 0 else 7.2
		_molten_fall(details, luminous, wall, fissure, lip, rng)
		_fixture_light(holder, wall * Vector3(fissure + 0.9, 1.0, -0.64), Color("#ff7943"), 1.28, 7.1)
		_fixture_light(holder, wall * Vector3(fissure + 0.3, lip * 0.53, -0.44), Color("#ff9161"), 0.65, 5.3)
	else:
		_molten_vein(luminous, wall, fissure, 4.4 + side * 0.72, 0.14, signf(fissure), rng)
	for i in 42:
		var x := rng.randf_range(-span, span)
		if gate and absf(x) < GATE_WIDTH * 0.54:
			continue
		var y := rng.randf_range(0.10, 0.56)
		var color := BASALT.lerp(ASH, rng.randf_range(0.0, 0.43)).darkened(rng.randf_range(0.02, 0.24))
		_block(details, wall, Vector3(x, y * 0.43, 0.42), Vector3(rng.randf_range(0.16, 0.58), y * 0.85, 0.41), color)
	if side == 0:
		_steam(holder, wall * Vector3(fissure, 0.45, 0.25), Color("#b3a39b"))
	if not gate:
		_vein_ledges(stone, wall, span, gallery, field)

static func _strata(boxes: Array, wall: Transform3D, first: float, last: float, gallery: float, field: FastNoiseLite) -> void:
	const COURSE := 0.46
	var count := maxi(1, ceili((last - first) / 0.58))
	var step := (last - first) / float(count)
	for i in count:
		var x := first + (i + 0.5) * step
		var crest := 12.2 + field.get_noise_1d(x) * 3.9 + cos(x * 0.26) * 1.2
		var rows := roundi(crest / COURSE)
		var bay := 1.0 - smoothstep(2.25, 4.35, absf(x - gallery))
		var footing := 1.16 + field.get_noise_1d(x + 128.0) * 0.72
		var base_z := 2.05 + footing + bay * 2.1
		_block(boxes, wall, Vector3(x, rows * COURSE * 0.49, base_z), Vector3(step + 0.04, rows * COURSE, 3.22), COAL)
		for row in rows:
			var y := (row + 0.5) * COURSE
			var layer := sin(y * 1.83 + x * 0.25 + field.get_noise_1d(x * 1.5) * 2.4)
			var fault := field.get_noise_2d(x * 0.52, y * 1.32)
			var face := maxf(0.25, footing + fault * 0.79 + layer * 0.15 + bay * 2.1)
			var stripe := smoothstep(0.17, 0.83, layer * 0.63 + fault * 0.74 + 0.10)
			var iron := smoothstep(0.14, 0.52, field.get_noise_2d(x + 60.0, y))
			var rock := BASALT.lerp(ASH, stripe * 0.61).lerp(OXIDE, iron * 0.36)
			var chip := field.get_noise_2d(x * 4.5, y * 4.5)
			rock = rock.lerp(COAL, 0.15 + chip * 0.14)
			var depth := base_z - face + 0.17
			_block(boxes, wall, Vector3(x, y, face + depth * 0.5),
				Vector3(step + 0.021, COURSE + 0.021, depth), rock)
			if chip > 0.42:
				_block(boxes, wall, Vector3(x + chip * 0.21, y + 0.08, face - 0.06),
					Vector3(step * 0.66, 0.09 + chip * 0.19, 0.22), rock.lightened(0.14))

static func _vein_ledges(boxes: Array, wall: Transform3D, span: float, gallery: float, field: FastNoiseLite) -> void:
	for run in 4:
		var x := (run - 1.5) * span * 0.51
		if absf(x - gallery) < 4.1:
			continue
		var rise := 0.65 + run * 0.43
		for i in 27:
			var u := (i - 13.0) * 0.24
			var grain := field.get_noise_2d(x * 3.1 + u * 5.4, run * 10.2)
			var taper := 1.0 - absf(u) * 0.27
			var y := rise + u * 0.17
			var rock := BASALT.lerp(ASH, taper * 0.20 + grain * 0.22)
			_block(boxes, wall, Vector3(x + u, y, 0.85), Vector3(0.27, 0.13 + taper * 0.31, 1.06), rock)
			_block(boxes, wall, Vector3(x + u, y + 0.07, 0.38), Vector3(0.26, 0.052 + taper * 0.056, 0.12), rock.lerp(OXIDE, 0.25))

static func _vault(holder: Node3D, boxes: Array, wall: Transform3D, span: float, side: int,
		field: FastNoiseLite, rng: RandomNumberGenerator) -> void:
	# A stepped collar leaves a skylight through the middle and high clearances across the court.
	var count := ceili((span * 2.0 + 3.6) / 0.97)
	var width := (span * 2.0 + 3.6) / float(count)
	var slot := span * (0.14 if side == 0 else -0.20)
	for i in count:
		var x := (float(i) + 0.5) * width - span - 1.8
		var shelf := 6.0 + field.get_noise_1d(x * 0.73 + 50.0) * 3.6 + sin(x * 0.33 + side) * 1.1
		var layers := roundi(shelf / 0.96) + 3
		for layer in layers:
			var z := 1.78 - layer * 0.96
			if side in [0, 3] and layer in [3, 4, 5] and absf(x - slot) < 1.02 + layer * 0.045:
				continue
			var fracture := field.get_noise_2d(x * 1.2, layer * 1.42)
			var bottom := 11.65 + layer * 0.72 + snappedf(fracture * 2.85, 0.30)
			var thickness := 2.2 + rng.randf_range(0.25, 0.72)
			var color := BASALT.lerp(ASH, 0.16 + fracture * 0.30).lerp(COAL, 0.22 if layer < 4 else 0.10)
			_block(boxes, wall, Vector3(x, bottom + thickness * 0.5, z), Vector3(width + 0.03, thickness, 1.04), color)
			if layer in [0, 1, 2] and fracture < -0.20:
				_block(boxes, wall, Vector3(x + 0.14, bottom - 0.38, z + 0.08),
					Vector3(0.51, 0.79, 0.49), color.darkened(0.10))
				_block(boxes, wall, Vector3(x + 0.19, bottom - 0.89, z + 0.08),
					Vector3(0.27, 0.34, 0.28), color.darkened(0.17))
	if side in [0, 3]:
		_light_shaft(holder, wall, Vector3(slot, 12.15, -2.05))

static func _mine_portal(boxes: Array, details: Array, wall: Transform3D, rng: RandomNumberGenerator) -> void:
	for step in 5:
		var y := 3.28 + 0.57 * step
		var span := 7.94 - step * 0.69
		_block(boxes, wall, Vector3(0.0, y + 0.20, 1.73 + step * 0.16), Vector3(span, 0.79, 2.24), BASALT.lerp(ASH, 0.16 + step * 0.08))
		for block in 5:
			var x := (float(block) - 2.0) * span * 0.17
			_block(details, wall, Vector3(x, y + 0.25, 0.67 + step * 0.11), Vector3(span * 0.15, 0.22, 0.33), ASH.lerp(OXIDE, rng.randf_range(0.1, 0.38)))
	for s in [-1.0, 1.0]:
		for i in 5:
			var x: float = s * (3.65 - 0.075 * i)
			_block(boxes, wall, Vector3(x, 0.43 + i * 0.72, 0.85), Vector3(0.9, 0.63, 1.22), ASH.darkened(rng.randf_range(0.02, 0.23)))
		for i in 9:
			var x: float = s * (3.28 + float(i % 2) * 0.12)
			var y := 0.5 + i * 0.27
			_block(details, wall, Vector3(x, y, 0.42), Vector3(0.22, 0.14, 0.38), COAL, s * 0.28)

static func _mine_gallery(holder: Node3D, details: Array, luminous: Array, wall: Transform3D,
		x: float, side: int, rng: RandomNumberGenerator) -> void:
	var length := 5.4 if side in [0, 2] else 4.0
	var levels := 2 if side in [0, 2] else 1
	var end := length * 0.5
	var direction := -1.0 if side in [0, 3] else 1.0
	for level in levels:
		var y := 1.35 + level * 2.11
		for i in range(ceili(length / 0.25)):
			var px := x - end + 0.125 + i * 0.25
			var shade := TIMBER.lerp(CHARRED, rng.randf_range(0.04, 0.48))
			_block(details, wall, Vector3(px, y, 1.16), Vector3(0.236, 0.103, rng.randf_range(1.52, 1.64)), shade)
			if i % 3 == 1:
				_block(details, wall, Vector3(px, y + 0.066, 0.58), Vector3(0.045, 0.034, 0.055), IRON)
		for z in [0.51, 1.68]:
			_block(details, wall, Vector3(x, y - 0.16, z), Vector3(length + 0.27, 0.17, 0.18), CHARRED.lerp(TIMBER, 0.38))
		for i in [0, 1, 2, 3]:
			var px := x + length * (float(i) / 3.0 - 0.5)
			var base := 0.06 if level == 0 else y - 2.10
			var top := y + 0.80
			for z in [0.57, 1.71]:
				_block(details, wall, Vector3(px, (base + top) * 0.5, z),
					Vector3(0.137, top - base, 0.155), TIMBER.darkened(0.09 + i * 0.089))
				_block(details, wall, Vector3(px, y + 0.27, z), Vector3(0.169, 0.042, 0.179), BRASS.darkened(0.29))
			if i > 0:
				var brace_w := length / 3.0
				var brace_h := y - base - 0.20
				var tilt := atan2(brace_h, brace_w) - PI * 0.5
				var brace := Vector3(px - brace_w * 0.5, (y + base) * 0.5, 0.62)
				_tilt(details, wall, brace, Vector3(0.092, Vector2(brace_w, brace_h).length(), 0.103), TIMBER.darkened(0.11), tilt)
				if i == 2 or level == 1:
					_tilt(details, wall, brace + Vector3(0.0, 0.0, 0.085), Vector3(0.088, Vector2(brace_w, brace_h).length(), 0.092), CHARRED.lerp(TIMBER, 0.48), -tilt)
		for sh in [0.47, 0.80]:
			_block(details, wall, Vector3(x + direction * 0.31, y + sh, 0.55),
				Vector3(length - 0.59, 0.082, 0.082), TIMBER.lerp(ASH, 0.17))
		_ladder(details, wall, x - direction * (end - 0.29), y, 0.30, 0.10 if level == 0 else y - 2.11)
		var lamp := Vector3(x + direction * (end - 0.07), y + 0.54, 0.44)
		_lantern(holder, details, luminous, wall, lamp, side % 2 == 0 and level == 0)
		_crate(details, wall, Vector3(x + direction * (end - 0.85), y + 0.07, 1.17), 0.62)
	if side in [0, 2]:
		_furnace(holder, details, luminous, wall, x + direction * (end + 0.86), side == 0, rng)
	else:
		_ore_sled(details, wall, x - direction * (end + 0.65), rng)
		_brazier(details, luminous, wall, Vector3(x + direction * (end + 0.33), 0.06, 0.43))
	_crate(details, wall, Vector3(x - direction * 0.86, 0.04, 1.32), 0.70)
	_crate(details, wall, Vector3(x - direction * 1.62, 0.04, 1.42), 0.48)
	for i in 18:
		var px := x + rng.randf_range(-end - 0.52, end + 0.54)
		var size := rng.randf_range(0.09, 0.19)
		_block(details, wall, Vector3(px, size * 0.29, rng.randf_range(0.28, 1.24)),
			Vector3(size, size * 0.64, size), BASALT.lerp(ASH, rng.randf_range(0.12, 0.47)))

static func _ladder(boxes: Array, wall: Transform3D, x: float, y: float, z: float, base: float) -> void:
	var rise := y - base
	for rail in [-0.21, 0.21]:
		_block(boxes, wall, Vector3(x + rail, base + rise * 0.52, z), Vector3(0.075, rise + 0.17, 0.091), TIMBER)
	for i in floori(rise / 0.21):
		_block(boxes, wall, Vector3(x, base + (i + 0.5) * 0.21, z - 0.05), Vector3(0.43, 0.062, 0.096), TIMBER.lightened(0.13))

static func _crate(boxes: Array, wall: Transform3D, at: Vector3, size: float) -> void:
	_block(boxes, wall, at + Vector3.UP * (0.50 * size), Vector3(size, size, size), CHARRED)
	for i in 5:
		var y := (0.1 + i * 0.196) * size
		var shade := TIMBER.lerp(ASH, 0.06 + (i % 3) * 0.11)
		_block(boxes, wall, at + Vector3(0, y, -size * 0.514), Vector3(size * 0.98, size * 0.176, size * 0.052), shade)
		_block(boxes, wall, at + Vector3((i - 2.0) * size * 0.197, size * 0.526, 0), Vector3(size * 0.181, size * 0.075, size * 0.98), shade)
	for sign_ in [-1.0, 1.0]:
		_block(boxes, wall, at + Vector3(sign_ * size * 0.405, size * 0.50, -size * 0.55),
			Vector3(size * 0.091, size * 1.04, size * 0.075), TIMBER.lightened(0.10))

static func _ore_sled(boxes: Array, wall: Transform3D, x: float, rng: RandomNumberGenerator) -> void:
	var at := Vector3(x, 0.36, 1.24)
	for offset in [-0.43, 0.43]:
		_block(boxes, wall, at + Vector3(offset, -0.27, 0), Vector3(0.12, 0.12, 1.52), CHARRED)
		_block(boxes, wall, at + Vector3(offset, 0.16, 0), Vector3(0.13, 0.37, 0.88), TIMBER)
		_block(boxes, wall, at + Vector3(offset, 0.36, 0), Vector3(0.14, 0.064, 0.93), IRON)
	_block(boxes, wall, at, Vector3(0.91, 0.13, 0.88), TIMBER)
	_block(boxes, wall, at + Vector3(0.0, 0.10, -0.405), Vector3(0.93, 0.22, 0.075), TIMBER.lightened(0.10))
	for i in 24:
		var ore := OXIDE.lerp(IRON, rng.randf_range(0.04, 0.84))
		if i % 4 == 1:
			ore = ore.lerp(BRASS, 0.54)
		var size := rng.randf_range(0.09, 0.23)
		var stone := Vector3(rng.randf_range(-0.31, 0.31), rng.randf_range(0.09, 0.27), rng.randf_range(-0.32, 0.32))
		_block(boxes, wall, at + stone, Vector3(size, size * 0.77, size * 0.85), ore)

static func _furnace(holder: Node3D, boxes: Array, glow: Array, wall: Transform3D, x: float, smoke: bool,
		rng: RandomNumberGenerator) -> void:
	for row in 11:
		var y := (row + 0.48) * 0.225
		var columns := 8 if row < 7 else 4
		var width := (columns + 0.3) * 0.235
		_block(boxes, wall, Vector3(x, y, 1.66), Vector3(width, 0.228, 0.75), COAL)
		for col in columns:
			var px := (col - (columns - 1) * 0.5) * 0.241
			if row in [1, 2, 3] and absf(px) < 0.44 - row * 0.053:
				continue
			var tone := BASALT.lerp(ASH, rng.randf_range(0.13, 0.43)).lerp(OXIDE, 0.21)
			_block(boxes, wall, Vector3(x + px, y, 1.14 + row * 0.012), Vector3(0.226, 0.207, 0.59), tone)
	for i in 11:
		var px := rng.randf_range(-0.26, 0.26)
		var y := rng.randf_range(0.26, 0.59)
		_block(glow, wall, Vector3(x + px, y, 1.005), Vector3(0.088, rng.randf_range(0.042, 0.113), 0.068), MAGMA.lerp(CORE, 0.43))
	_fixture_light(holder, wall * Vector3(x, 0.50, 0.83), Color("#ff9f4f"), 0.62, 2.15)
	if smoke:
		_steam(holder, wall * Vector3(x, 2.44, 1.22), Color("#a0948e"))

static func _lantern(holder: Node3D, boxes: Array, glow: Array, wall: Transform3D, at: Vector3, light_room: bool) -> void:
	for y in [-0.14, 0.14]:
		_block(boxes, wall, at + Vector3.UP * y, Vector3(0.19, 0.05, 0.19), IRON.lightened(0.10))
	for x in [-0.077, 0.077]:
		for z in [-0.083, 0.083]:
			_block(boxes, wall, at + Vector3(x, 0.0, z), Vector3(0.028, 0.28, 0.028), IRON)
	_block(glow, wall, at, Vector3(0.11, 0.195, 0.12), Color("#e7b16a"))
	if light_room:
		_fixture_light(holder, wall * (at - Vector3(0, 0, 0.19)), Color("#ffbd78"), 0.49, 2.55)

static func _fixture_light(holder: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.2
	lamp.position = at
	holder.add_child(lamp)

static func _light_shaft(holder: Node3D, wall: Transform3D, at: Vector3) -> void:
	if _haze_material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	float brightness = max(0.0, dot(normalize(NORMAL), normalize(VIEW)));
	float shape = smoothstep(0.07, 0.32, UV.y) * (1.0 - smoothstep(0.72, 0.99, UV.y));
	ALBEDO = vec3(0.72, 0.78, 0.82);
	ALPHA = shape * brightness * 0.083;
}
"""
		_haze_material = ShaderMaterial.new()
		_haze_material.shader = shader
	var cone := CylinderMesh.new()
	cone.top_radius = 0.62
	cone.bottom_radius = 1.28
	cone.height = 7.6
	cone.radial_segments = 12
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var shaft := MeshInstance3D.new()
	shaft.name = "SkylightDust"
	shaft.mesh = cone
	shaft.material_override = _haze_material
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.transform = Transform3D(wall.basis * Basis(Vector3.RIGHT, 0.23), wall * at)
	holder.add_child(shaft)

static func _steam(holder: Node3D, at: Vector3, color: Color) -> void:
	if _smoke_mesh == null:
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.60), Color(1, 1, 1, 0)])
		var soft := GradientTexture2D.new()
		soft.gradient = fade
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1, 0.5)
		soft.width = 32
		soft.height = 32
		var blend := StandardMaterial3D.new()
		blend.albedo_texture = soft
		blend.vertex_color_use_as_albedo = true
		blend.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		blend.billboard_keep_scale = true
		blend.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		blend.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_mesh = QuadMesh.new()
		_smoke_mesh.size = Vector2(0.70, 0.84)
		_smoke_mesh.material = blend
	var steam := CPUParticles3D.new()
	steam.name = "MineralSteam"
	steam.mesh = _smoke_mesh
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.amount = 12
	steam.lifetime = 3.1
	steam.preprocess = 1.8
	steam.direction = Vector3.UP
	steam.spread = 15.0
	steam.gravity = Vector3(0.13, 0.03, -0.06)
	steam.initial_velocity_min = 0.32
	steam.initial_velocity_max = 0.60
	steam.scale_amount_min = 0.66
	steam.scale_amount_max = 1.62
	var drift := Gradient.new()
	drift.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	drift.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.21), Color(color, 0.0)])
	steam.color_ramp = drift
	steam.position = at
	holder.add_child(steam)

static func _molten_fall(details: Array, glow: Array, wall: Transform3D, x: float, lip: float, rng: RandomNumberGenerator) -> void:
	var tiers := ceili(lip / 0.25)
	var rise := lip / float(tiers)
	var bend := rng.randf_range(0.87, 1.26)
	var sway := rng.randf_range(0.51, 0.76)
	for i in tiers:
		var y := (i + 0.5) * rise
		var t := y / lip
		var u := x + sway * sin(t * TAU * 1.37) + bend * (1.0 - t)
		var broad := (0.34 + (1.0 - t) * 0.49 + 0.19 * sin(t * 23.3)) * rng.randf_range(0.89, 1.22)
		var crust := COAL.lerp(OXIDE, rng.randf_range(0.26, 0.64))
		_block(details, wall, Vector3(u, y, 0.80), Vector3(broad + 1.02, rise * 1.12, 1.43), crust)
		_block(glow, wall, Vector3(u, y, 0.068), Vector3(broad, rise * 1.18, 0.065), MAGMA.lerp(CORE, rng.randf_range(0.09, 0.38)))
		if i % 5 not in [1, 2]:
			_block(glow, wall, Vector3(u + broad * 0.16, y, 0.029), Vector3(broad * 0.33, rise * 1.12, 0.035), MAGMA.lerp(CORE, 0.61))
		if i % 11 == 3:
			_molten_vein(glow, wall, u, y, 0.11, -1.0 if i % 2 == 0 else 1.0, rng)
	for i in 16:
		var sx := x + bend + (float(i) - 7.5) * 0.21
		var length := 0.33 + 0.51 * sin((i + 0.5) * PI / 16.0)
		_block(details, wall, Vector3(sx, 0.102, 0.50), Vector3(0.226, 0.19, length + 0.17), COAL)
		_block(glow, wall, Vector3(sx, 0.215, 0.47), Vector3(0.219, 0.039, length), MAGMA.lerp(CORE, rng.randf_range(0.16, 0.49)))
	for i in 20:
		var sx := x + rng.randf_range(-1.7, 2.4)
		var sy := rng.randf_range(0.42, 5.3)
		var size := rng.randf_range(0.024, 0.10)
		_block(glow, wall, Vector3(sx, sy, rng.randf_range(0.14, 0.55)), Vector3(size, size * 1.4, size), CORE.lerp(MAGMA, rng.randf_range(0.08, 0.62)))

static func _molten_vein(glow: Array, wall: Transform3D, x: float, y: float, width: float, side: float, rng: RandomNumberGenerator) -> void:
	var steps := rng.randi_range(3, 6)
	for i in steps:
		var dx := side * (i + 0.5) * (0.33 + width * 0.6)
		var sy := y - i * width * 0.62 + rng.randf_range(-0.12, 0.09)
		_block(glow, wall, Vector3(x + dx, sy, 0.071), Vector3(0.42 + width * 0.6, width * (1.0 - float(i) / steps * 0.65), 0.11), MAGMA.lerp(CORE, float(i) * 0.08))

static func _keep_face(stone: Array, details: Array, glow: Array, wall: Transform3D, span: float,
		gate: bool, side: int, rng: RandomNumberGenerator) -> void:
	if gate:
		_masonry(stone, wall, -span - 1.0, -GATE_WIDTH * 0.5, 6.2, side, rng)
		_masonry(stone, wall, GATE_WIDTH * 0.5, span + 1.0, 6.2, side, rng)
		_keep_gate(stone, details, wall, rng)
		_hoard(details, wall, 8.7 if side == 1 else -8.9, rng)
		var stall := -9.2 if side == 1 else 9.8
		_watch_station(stone, details, glow, wall, stall, rng)
	else:
		_masonry(stone, wall, -span - 1.0, span + 1.0, 5.0, side, rng)
		if side == 0:
			_throne(stone, details, wall, -2.5, side)
			_hoard(details, wall, 2.5, rng)
			_watch_station(stone, details, glow, wall, -10.1, rng)
		else:
			_drake_relic(details, wall, -3.1, rng)
			_hoard(details, wall, 6.7, rng)
	for sign_ in [-1.0, 1.0]:
		var tower: float = sign_ * (span * 0.72 + (0.8 if side == 3 else 0.0))
		var tower_height: float = 8.9 + (2.1 if sign_ > 0.0 else 0.0) + float(side % 2) * 1.0
		_bastion(stone, details, wall, tower, tower_height, rng)
		var panel: float = sign_ * (6.25 if gate else 9.85)
		_arch_panel(stone, wall, panel, 1.1, 1.28, 2.53, LIMESTONE.darkened(0.21))
		if not (side == 2 and sign_ > 0.0):
			_banner(details, wall, sign_ * (4.6 if gate else span * 0.58), 7.8 if gate else 5.7, 1.10, sign_)
		if sign_ < 0.0 and side != 2:
			_relics(details, wall, sign_ * (span * 0.44 - 0.4), rng)

static func _rocky_ridges(mesh: SurfaceTool, wall: Transform3D, span: float, side: int) -> void:
	var field := FastNoiseLite.new()
	field.seed = 40771 + side * 137
	field.frequency = 0.082
	for layer in 2:
		var step := 0.92 if layer == 0 else 1.44
		var width := span + 13.4 + layer * 15.5
		var cols := ceili(width * 2.0 / step)
		var rows := 19
		var depth := 5.5 + layer * 16.0
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		for i in cols + 1:
			var x := i * step - width
			var phase := x * (0.19 - layer * 0.035) + side * 0.73
			var crags := (sin(phase) + sin(phase * 0.56 + 1.4) * 0.60) / 1.60
			var summit := 13.2 + layer * 8.0 + crags * (5.1 + layer * 1.0)
			for j in rows + 1:
				var z := depth + j * step
				var t := float(j) / rows
				var noise := field.get_noise_2d(x + layer * 39.7, z)
				var shelf := field.get_noise_2d(x * 3.2 - noise * 2.7, z * 3.6)
				var arch := sin(PI * pow(t, 0.78))
				var gully := 2.35 * smoothstep(0.62, 0.98, sin(x * 0.51 + z * 0.15 + noise * 2.52))
				var y := (summit + noise * 5.3 - gully + shelf * 0.92) * pow(maxf(arch, 0.0), 1.24)
				var band := 0.50 + 0.50 * sin(y * 1.41 + noise * 3.10 + x * 0.12)
				var rock := GRANITE.lerp(LIMESTONE, band * 0.37 + layer * 0.11)
				rock = rock.lerp(OXIDE, smoothstep(0.06, 0.46, noise) * 0.29).darkened(0.09 + shelf * 0.10)
				points.append(wall * Vector3(x, y, z))
				colors.append(rock)
		for i in cols:
			for j in rows:
				var a := i * (rows + 1) + j
				var b := a + rows + 1
				for index in [a, b, b + 1, a, b + 1, a + 1]:
					mesh.set_color(colors[index])
					mesh.add_vertex(points[index])

static func _ridge_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 rock_position;
float grain(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
void vertex() {
	rock_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float broad = grain(floor(rock_position * 2.8));
	float grit = grain(floor(rock_position * 10.9));
	float phase = rock_position.y * 9.9 + rock_position.x * 1.85 + rock_position.z * 1.40
		+ sin(rock_position.x * 0.72 + rock_position.z * 0.64) * 2.3 + broad * 1.28;
	float strata = smoothstep(0.63, 0.88, sin(phase));
	float fade = 1.0 - smoothstep(30.0, 82.0, length(VERTEX));
	ALBEDO = COLOR.rgb * (0.94 + (grit * 0.25 + broad * 0.19 - strata * 0.22 - 0.13) * fade);
	ROUGHNESS = 0.93;
	SPECULAR = 0.17;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

static func _watch_station(stone: Array, details: Array, glow: Array, wall: Transform3D, x: float,
		rng: RandomNumberGenerator) -> void:
	# A burnt armory beneath the curtain wall. Remains of racks and a watch fire still read at court scale.
	for course in 10:
		var y := (course + 0.5) * 0.27
		for cell in 13:
			var px := (cell - 6.0) * 0.31 + (course % 2) * 0.13
			if (course < 8 and absf(px) < 0.93 - course * 0.052) or rng.randf() < 0.14:
				continue
			var c := LIMESTONE.lerp(GRANITE, rng.randf_range(0.28, 0.80)).lerp(CHARRED, rng.randf_range(0.06, 0.30))
			_block(stone, wall, Vector3(x + px, y, 0.34), Vector3(0.291, 0.253, 0.55 + rng.randf_range(0.0, 0.19)), c)
	_block(stone, wall, Vector3(x, 1.48, 0.22), Vector3(1.75, 2.18, 0.19), COAL)
	_block(details, wall, Vector3(x + 0.67, 0.82, 0.10), Vector3(0.91, 0.16, 0.22), CHARRED)
	for i in 4:
		var px := x + 0.22 + i * 0.29
		var height := rng.randf_range(0.93, 1.67)
		var angle := rng.randf_range(-0.30, 0.24)
		_tilt(details, wall, Vector3(px, height * 0.54, 0.089),
			Vector3(0.048, height, 0.067), TIMBER.darkened(0.14), angle)
		_block(details, wall, Vector3(px - sin(angle) * height * 0.48, height * 0.99, 0.087),
			Vector3(0.092, 0.17, 0.072), IRON.lightened(0.17))
	_crate(details, wall, Vector3(x - 1.89, 0.03, 0.63), 0.49)
	_brazier(details, glow, wall, Vector3(x - 1.03, 0.08, 0.43))
	for i in 20:
		var dx := rng.randf_range(-2.4, 2.0)
		var size := rng.randf_range(0.056, 0.22)
		_block(details, wall, Vector3(x + dx, size * 0.36, rng.randf_range(0.17, 0.67)),
			Vector3(size, size * 0.64, size), CHARRED.lerp(ASH, rng.randf_range(0.0, 0.39)))

static func _brazier(boxes: Array, glow: Array, wall: Transform3D, base: Vector3) -> void:
	_block(boxes, wall, base + Vector3.UP * 0.21, Vector3(0.13, 0.44, 0.14), IRON)
	_block(boxes, wall, base + Vector3.UP * 0.057, Vector3(0.35, 0.12, 0.32), IRON.darkened(0.23))
	_block(boxes, wall, base + Vector3.UP * 0.46, Vector3(0.38, 0.11, 0.37), IRON)
	_block(boxes, wall, base + Vector3.UP * 0.54, Vector3(0.48, 0.09, 0.45), IRON.darkened(0.18))
	for offset in [-0.10, 0.0, 0.10]:
		var y: float = 0.618 + (0.10 - absf(offset))
		_block(glow, wall, base + Vector3(offset, y, 0.0), Vector3(0.081, 0.166 + 0.82 * (0.10 - absf(offset)), 0.10),
			OXIDE.lerp(CORE, 0.66 - absf(offset) * 1.6))

static func _drake_relic(boxes: Array, wall: Transform3D, x: float, rng: RandomNumberGenerator) -> void:
	# An eroded drake skull and ribs repurposed as trophies along the wall.
	var bone := IVORY.lerp(ASH, 0.21)
	for row in 9:
		var y := row * 0.13 + 0.21
		var width := 2.6 - absf(row - 4.0) * 0.23
		var cells := roundi(width / 0.17)
		for i in cells:
			var u := (i - (cells - 1.0) * 0.5) * 0.17
			var socket := row in [3, 4, 5] and absf(u) > 0.39 and absf(u) < 0.81
			var nose := row in [0, 1, 2] and absf(u) < 0.18
			var shade := COAL if socket or nose else bone.darkened(rng.randf_range(0.0, 0.23))
			var z := 0.48 + absf(u) * 0.16 + absf(row - 4.0) * 0.046
			_block(boxes, wall, Vector3(x + u, y, z), Vector3(0.171, 0.136, 0.16 if socket or nose else 0.44), shade)
	for sign_ in [-1.0, 1.0]:
		for j in 7:
			var u: float = sign_ * (0.69 + j * 0.105)
			_block(boxes, wall, Vector3(x + u, 1.18 + j * 0.123, 0.56 + j * 0.071),
				Vector3(0.26 - j * 0.023, 0.175, 0.27 - j * 0.02), bone.lightened(0.04 * (j % 3)))
		for j in 5:
			var u: float = sign_ * (0.23 + j * 0.13)
			_block(boxes, wall, Vector3(x + u, 0.12 + (j % 2) * 0.048, 0.22 + j * 0.055), Vector3(0.082, 0.18, 0.10), bone)
	for rib in 9:
		var px := x + 1.49 + rib * 0.34
		var height := 0.98 - rib * 0.054
		for j in 6:
			var angle := (j + 0.25) * 0.24
			_block(boxes, wall, Vector3(px + cos(angle) * 0.16, sin(angle) * height + 0.02, 0.72 - cos(angle) * 0.49),
				Vector3(0.115, 0.17, 0.151), bone.darkened(rng.randf_range(0.02, 0.20)))

static func _masonry(boxes: Array, wall: Transform3D, first: float, last: float, height: float, side: int, rng: RandomNumberGenerator) -> void:
	const COURSE := 0.34
	var courses := floori(height / COURSE)
	var length := last - first
	var lower := height - 1.60
	_block(boxes, wall, Vector3((first + last) * 0.5, lower * 0.5, 1.55), Vector3(length, lower, 2.22), MORTAR.darkened(0.12))
	for row in courses:
		var x := first
		var y := (row + 0.5) * COURSE
		while x < last - 0.11:
			var wide := minf(last - x, rng.randf_range(0.46, 0.96) + (0.16 if row % 3 == 0 else 0.0))
			if last - x - wide <= 0.17:
				wide = last - x
			var pos := x + wide * 0.5
			var breach := absf(pos - (7.5 if side == 0 else -6.9))
			var broken := row >= courses - 4 and (breach < (row - courses + 5) * 0.46 or
				(sin(pos * 0.76 + side) * 0.5 + rng.randf_range(-0.42, 0.48)) < -0.48)
			if not broken:
				var depth := 0.82 + rng.randf_range(0.0, 0.28)
				var weather := sin(pos * 0.62 + side + y * 0.73) * 0.34 + sin(pos * 1.42 - y * 0.96) * 0.19
				var support := 0.10 if row in [0, 1, 2] else 0.27
				var surface := maxf(0.09, support + rng.randf_range(-0.08, 0.08) + weather * 0.15)
				var c := GRANITE.lerp(LIMESTONE, rng.randf_range(0.21, 0.52) + weather * 0.29)
				c = c.lerp(OXIDE, maxf(0.0, -weather * 0.48 + 0.02)).darkened(rng.randf_range(0.04, 0.16))
				var soot := smoothstep(1.8, 0.0, breach) * smoothstep(0.2, 2.7, y)
				c = c.lerp(CHARRED, soot * 0.47)
				_block(boxes, wall, Vector3(pos, y, surface + depth * 0.5), Vector3(wide - 0.034, COURSE - 0.028, depth), c)
				if rng.randf() < 0.19:
					_block(boxes, wall, Vector3(pos + wide * 0.18, y - 0.09, surface - 0.021),
						Vector3(wide * 0.27, 0.074, 0.077), c.lerp(LIMESTONE, 0.44))
			x += wide
	for i in roundi(length / 0.74):
		if i % 8 in [5, 6] and side % 2 == 0:
			continue
		var x := first + (float(i) + 0.45) * 0.74
		if x >= last:
			break
		_block(boxes, wall, Vector3(x, height - 1.64, 0.35), Vector3(0.51, 0.13, 0.61), LIMESTONE.darkened(0.22 + 0.07 * float(i % 3)))
		if i % 3 != 0:
			_block(boxes, wall, Vector3(x - 0.10, 0.105, 0.25), Vector3(0.17, 0.20, 0.32), GRANITE.lerp(MORTAR, 0.35))

static func _bastion(boxes: Array, details: Array, wall: Transform3D, x: float, height: float, rng: RandomNumberGenerator) -> void:
	var body := 3.9
	_block(boxes, wall, Vector3(x, height * 0.48, 2.55), Vector3(body, height * 0.96, 4.20), MORTAR.lerp(GRANITE, 0.44))
	for row in floori(height / 0.36):
		var y := 0.18 + row * 0.36
		for tile in 7:
			var ox := (tile - 3.0) * 0.55
			var face := 0.29 + rng.randf_range(0.0, 0.08)
			var shade := GRANITE.lerp(LIMESTONE, rng.randf_range(0.10, 0.50))
			if tile in [0, 6]:
				shade = shade.lerp(LIMESTONE, 0.28)
			if y < height - 1.8 or (row + tile) % 5 != 0:
				_block(boxes, wall, Vector3(x + ox, y, face + 0.33), Vector3(0.526, 0.338, 0.71), shade)
	for y in [0.26, 0.91, height - 1.78, height - 1.45, height - 0.89]:
		var size := Vector3(body + 0.39, 0.24, 1.10)
		_block(boxes, wall, Vector3(x, y, 0.68), size, LIMESTONE.darkened(0.18))
	for i in range(-2, 3):
		if (i + roundi(x)) % 4 == 1:
			continue
		var top := rng.randf_range(0.60, 1.03)
		_block(boxes, wall, Vector3(x + i * 0.86, height - 0.67 + top * 0.5, 0.91), Vector3(0.57, top, 1.19), GRANITE.lightened(0.08))
		_block(details, wall, Vector3(x + i * 0.86, height - 0.57 + top, 0.91), Vector3(0.66, 0.16, 1.31), LIMESTONE.darkened(0.08))
	_arch_panel(details, wall, x, 0.34 * height, 0.62, 1.75, LIMESTONE.darkened(0.08))

static func _arch_panel(boxes: Array, wall: Transform3D, x: float, base: float, radius: float, pier: float, color: Color) -> void:
	# A black recess gives the ring and pilasters depth. The stepped crown leaves a true arch silhouette.
	_block(boxes, wall, Vector3(x, base + pier * 0.52, 0.28), Vector3(radius * 1.75, pier + 0.18, 0.22), MORTAR.darkened(0.45))
	for row in 3:
		var rise := (row + 0.55) * radius / 3.0
		var width := 1.78 * sqrt(maxf(0.05, radius * radius - rise * rise))
		_block(boxes, wall, Vector3(x, base + pier + rise, 0.26), Vector3(width, radius * 0.36, 0.21), MORTAR.darkened(0.45))
	for s in [-1.0, 1.0]:
		for row in maxi(2, roundi(pier / 0.45)):
			var courses := maxi(2, roundi(pier / 0.45))
			var y := base + (row + 0.5) * pier / float(courses)
			_block(boxes, wall, Vector3(x + s * radius, y, 0.28), Vector3(0.36, pier / float(courses) - 0.05, 0.39), color.lerp(GRANITE, float(row % 3) * 0.16))
	for wedge in 9:
		var angle := float(wedge) * PI / 8.0
		var c := color.lightened(0.14) if wedge == 4 else color
		_tilt(boxes, wall, Vector3(x + cos(angle) * radius, base + pier + sin(angle) * radius, 0.32),
			Vector3(0.31 + radius * 0.075, 0.34 + radius * 0.16, 0.44), c, angle - PI * 0.5)

static func _keep_gate(boxes: Array, details: Array, wall: Transform3D, rng: RandomNumberGenerator) -> void:
	for row in 6:
		var y := 3.6 + float(row) * 0.51
		for i in 9:
			var x := (i - 4.0) * 0.91 + (0.17 if row % 2 == 1 else 0.0)
			if row >= 4 and absf(x) > 2.9:
				continue
			_block(boxes, wall, Vector3(x, y, 1.04), Vector3(0.86, 0.48, 1.69), GRANITE.lerp(LIMESTONE, rng.randf_range(0.12, 0.49)))
	for y in [3.38, 5.28, 6.52, 6.81]:
		_block(boxes, wall, Vector3(0, y, 0.63), Vector3(8.75 if y < 6.0 else 7.3, 0.23, 1.16), LIMESTONE.darkened(0.16))
	for i in range(-5, 6):
		if i in [-3, 2]:
			continue
		_block(boxes, wall, Vector3(i * 0.64, 7.08, 0.88), Vector3(0.44, 0.55, 0.95), GRANITE.lightened(0.12))
	for s in [-1.0, 1.0]:
		for j in 7:
			var y := 0.27 + j * 0.57
			_block(boxes, wall, Vector3(s * (3.35 + 0.05 * (j % 2)), y, 0.58), Vector3(0.81, 0.50, 0.99), LIMESTONE.lerp(GRANITE, float(j % 3) * 0.12))
		_block(details, wall, Vector3(s * 3.35, 0.2, 0.49), Vector3(1.03, 0.40, 0.96), GRANITE.lightened(0.11))
	_crest(details, wall, 0.0, 5.79, 0.24)

static func _throne(boxes: Array, details: Array, wall: Transform3D, x: float, side: int) -> void:
	for step in 5:
		var width := 7.3 - step * 0.83
		_block(boxes, wall, Vector3(x, 0.25 + step * 0.46, 1.13 + step * 0.035), Vector3(width, 0.45, 2.18), LIMESTONE.darkened(0.12 + step * 0.05))
	for s in [-1.0, 1.0]:
		for step in 6:
			var y := 2.25 + step * 0.58
			var u: float = x + s * (2.33 - step * 0.08)
			if step <= 3 or not (s < 0.0 and side == 2):
				_block(boxes, wall, Vector3(u, y, 0.62 + step * 0.012), Vector3(1.02 - step * 0.10, 0.55, 1.1), LIMESTONE.lerp(GRANITE, 0.28 + step * 0.04))
		_block(details, wall, Vector3(x + s * 1.78, 3.06, 0.5), Vector3(0.67, 0.55, 0.81), GRANITE.lightened(0.09))
	for row in 5:
		var y := 2.74 + row * 0.58
		_block(boxes, wall, Vector3(x, y, 0.69), Vector3(3.2 - row * 0.27, 0.56, 1.22), MORTAR.lerp(GRANITE, 0.56 + row * 0.06))
	_block(details, wall, Vector3(x, 2.42, 0.58), Vector3(2.35, 0.22, 1.02), LIMESTONE)
	_crest(details, wall, x, 4.34, 0.29)

static func _crest(boxes: Array, wall: Transform3D, x: float, y: float, size: float) -> void:
	const RUNE := ["..XX.....XX..", ".XXXX...XXXX.", "XXXXXX.XXXXXX", "..XXXXXXXXX..", "....XXXXX....", ".....XOX.....", ".....XXX....."]
	_block(boxes, wall, Vector3(x, y, 0.16), Vector3(size * 14.6, size * 8.5, 0.27), MORTAR)
	for row in RUNE.size():
		for col in RUNE[row].length():
			if RUNE[row][col] == ".":
				continue
			var px := x + (float(col) - 6.0) * size
			var py := y + (3.0 - row) * size
			var c := BRASS if RUNE[row][col] == "O" else LIMESTONE
			_block(boxes, wall, Vector3(px, py, 0.047), Vector3(size * 0.97, size * 0.97, 0.064), c.darkened(float((row + int(col)) % 3) * 0.06))

static func _banner(boxes: Array, wall: Transform3D, x: float, top: float, width: float, lean: float) -> void:
	_block(boxes, wall, Vector3(x, top + 0.10, 0.32), Vector3(width + 0.49, 0.13, 0.46), BRASS.darkened(0.20))
	for col in 9:
		var u := float(col) / 8.0
		var tail := 9 + (col + 1) % 3 - (1 if col in [0, 8] else 0)
		for row in tail:
			var px := x + (u - 0.5) * width + row * lean * 0.013
			var py := top - row * 0.255
			var depth := 0.16 + 0.031 * (cos(u * TAU * 1.5) + sin(row * 0.56))
			var trim: bool = col in [0, 8] or row == 0
			var mark: bool = row in [3, 6] and col in [3, 4, 5] or row in [4, 5] and col in [2, 4, 6]
			var c := BRASS.lerp(IVORY, 0.24) if trim or mark else BURGUNDY.lightened(0.03 * float(col % 4))
			_block(boxes, wall, Vector3(px, py, depth), Vector3(width / 8.7, 0.252, 0.10), c)

static func _hoard(boxes: Array, wall: Transform3D, x: float, rng: RandomNumberGenerator) -> void:
	_block(boxes, wall, Vector3(x, 0.18, 0.66), Vector3(2.83, 0.35, 1.27), MORTAR)
	for i in 34:
		var sx := rng.randf_range(-1.31, 1.31)
		var y := rng.randf_range(0.33, 0.55) + 0.39 * maxf(0.0, 1.0 - absf(sx) * 0.7)
		var z := rng.randf_range(0.12, 0.27)
		var width := rng.randf_range(0.12, 0.26)
		_block(boxes, wall, Vector3(x + sx, y, z), Vector3(width, 0.095, 0.22), BRASS.lerp(IVORY, rng.randf_range(0.0, 0.42)), rng.randf_range(-0.38, 0.38))
	_block(boxes, wall, Vector3(x + 0.77, 0.46, 0.23), Vector3(0.53, 0.31, 0.34), BURGUNDY.darkened(0.36), -0.16)
	_block(boxes, wall, Vector3(x + 0.77, 0.63, 0.23), Vector3(0.58, 0.09, 0.35), BRASS.darkened(0.18), -0.16)

static func _relics(boxes: Array, wall: Transform3D, x: float, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var cx := x - 1.01 + float(i) * 0.23
		var base := 0.16 + i * 0.023
		for s in [-1.0, 1.0]:
			_tilt(boxes, wall, Vector3(cx + s * 0.10, base + 0.15, 0.13), Vector3(0.09, 0.34, 0.15), IVORY.darkened(float(i % 3) * 0.09), s * 0.68)
		_block(boxes, wall, Vector3(cx, base + 0.26, 0.15), Vector3(0.14, 0.16, 0.16), IVORY)
	_block(boxes, wall, Vector3(x + 1.29, 0.49, 0.24), Vector3(0.59, 0.43, 0.33), IVORY, -0.12)
	_block(boxes, wall, Vector3(x + 1.37, 0.32, 0.17), Vector3(0.45, 0.14, 0.24), IVORY.darkened(0.17), -0.12)
	for s in [-1.0, 1.0]:
		_block(boxes, wall, Vector3(x + 1.29 + s * 0.14, 0.49, 0.058), Vector3(0.12, 0.15, 0.052), COAL)
	for i in 9:
		var dx := rng.randf_range(-1.5, 1.9)
		_block(boxes, wall, Vector3(x + dx, 0.077, 0.18), Vector3(0.21 + rng.randf_range(0.0, 0.33), 0.10, 0.12), IVORY.darkened(0.15), rng.randf_range(-0.34, 0.34))

static func _glow_batch(holder: Node3D, boxes: Array) -> void:
	if _lava_mesh == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded;
varying vec3 flow_world;
void vertex() {
	flow_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float flow = sin(flow_world.y * 5.8 + flow_world.x * 0.95 - TIME * 1.9) * 0.09;
	float crust = sin(floor(flow_world.y * 8.0) + floor((flow_world.x + flow_world.z) * 9.0) * 0.44) * 0.07;
	ALBEDO = COLOR.rgb * (1.37 + flow + crust);
	EMISSION = COLOR.rgb * (0.37 + flow);
}
"""
		var material := ShaderMaterial.new()
		material.shader = shader
		_lava_mesh = BoxMesh.new()
		_lava_mesh.size = Vector3.ONE
		_lava_mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _lava_mesh
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
	var glow := MultiMeshInstance3D.new()
	glow.name = "CalderaFissuresAndEmbers"
	glow.multimesh = mm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(glow)
