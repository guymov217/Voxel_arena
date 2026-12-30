extends TextureRect
## A shared camera and floor for Training. The two isolated worlds are used
## only to settle new rigs. Finished rigs enter this world with physics off.
const Layout := preload("res://scripts/game/evolution_arenas.gd")
const CANVAS := Vector2(1600, 900)
const NEAR := 0.08
var world := SubViewport.new()
var lens := Camera3D.new()
var arena: Arena
var clock := 0.0
var home := Transform3D.IDENTITY
var span := 1.0
var offset := Vector2.ZERO
var stage_size := CANVAS
const LIGHT_BLEND := 0.22
var _blend: TextureRect
var _capture_frame := -1
var _elapsed := 0.0
var _focus := ShaderMaterial.new()
var _focus_end := 6.5
static var _floor_shader: Shader
# Limit very large previews by pixel count, preserving the aspect ratio.
const PIXEL_BUDGET := 2560.0 * 1440.0

func _ready() -> void:
	name = "TrainingCourt"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.own_world_3d = true
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(world)
	world.add_child(lens)
	if DisplayServer.get_name() != "headless":
		var veil := MeshInstance3D.new()
		veil.name = "FarFocus"
		veil.mesh = QuadMesh.new()
		veil.mesh.size = Vector2(2, 2)
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		veil.extra_cull_margin = 100.0
		_focus.shader = preload("res://shaders/training_focus.gdshader")
		_focus.render_priority = -120
		veil.material_override = _focus
		lens.add_child(veil)
		veil.position.z = -1.0
	texture = world.get_texture()
	arrange(stage_size)
	hide()

static func raster_size(canvas: Vector2, scale_factor: Vector2) -> Vector2i:
	# The logical 1600x900 canvas also serves larger screens. Allocate the
	# render target in physical pixels, including UI and window stretching.
	var target := canvas * scale_factor.abs()
	var density := minf(1.0, sqrt(PIXEL_BUDGET / maxf(1.0, target.x * target.y)))
	return Vector2i((target * density).round()).maxi(2)

func arrange(canvas: Vector2) -> void:
	var to_screen := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var pixels := raster_size(canvas, to_screen.get_scale())
	if stage_size != canvas or world.size != pixels:
		cancel_blend()
	stage_size = canvas
	size = canvas
	position = Vector2(-520.0 - (size.x - CANVAS.x) * 0.5, 0)
	world.size = pixels
	# SubViewports don't inherit the window's 3D antialiasing.
	world.msaa_3d = mini(get_viewport().msaa_3d, Viewport.MSAA_4X)
	if RenderingServer.get_current_rendering_method() in ["forward_plus", "mobile"]:
		world.screen_space_aa = get_viewport().screen_space_aa
	_projection()

func _projection() -> void:
	# Fit to the central UI layout even on ultrawide or 4:3 displays.
	var k := stage_size.y / CANVAS.y
	lens.set_frustum(span * k, span * (offset + Vector2.UP * (k - 1.0) * 0.5), NEAR, 92)
	world.render_target_update_mode = SubViewport.UPDATE_ONCE

func select(id: String) -> void:
	if arena and arena.theme == id:
		return
	cancel_blend()
	if arena:
		arena.free()
	arena = Arena.new()
	arena.theme = id
	arena.time_of_day = ArenaMap.sky_of(id)
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(arena)
	arena.build_lighting("low")
	ArenaMap.atmosphere(arena, id)
	arena.sun.directional_shadow_max_distance = 16.0
	if id in ["colosseum", "hippodrome"]:
		arena.sun.rotation.y = deg_to_rad(-135.0)
		arena.env.ambient_light_energy = 0.84
		arena.env.tonemap_exposure = 0.58 if id == "hippodrome" else 0.68
	match id:
		"colosseum":
			arena.build_sand()
			_preview_floor(arena.get_node("Sand"))
			var bowl := VoxelArt.make("arena")
			if bowl:
				arena.voxel = true
				arena.add_child(bowl)
				# No spectators behind the lens or in the covered stands.
				var seats := arena._bowl_seats().filter(func(seat):
					var p: Vector3 = seat[0].origin
					return p.x > -6.0 or p.z > 5.0)
				arena._seat_crowd(seats)
				arena._build_upper()
			else:
				arena._build_walls()
		"temple", "hippodrome":
			_architecture(id)
		_:
			_landscape(id)
	# These cameras face the setting sun. Bounce a little of it back
	# from the camera side without creating a second cast shadow.
	if id == "twilight_forest":
		# Keep the tree's shadow to the side of the duel.
		arena.sun.rotation.y = deg_to_rad(-116.0)
		arena.sun.rotation.x = deg_to_rad(-32.0)
		arena.sun.light_energy = 1.28
	var bounce := {"temple": 4.2, "twilight_forest": 0.9, "marsh": 2.3,
		"frozen_lake": 2.3, "dragon_lair": 2.1, "lava_cave": 2.6}
	if bounce.has(id):
		var fill := OmniLight3D.new()
		arena.add_child(fill)
		fill.global_position = Vector3(-2.35, 2.6, -1.25)
		fill.light_color = Color({"temple": "ffe1bd", "lava_cave": "ffbc86"}.get(id, "fff1dc"))
		fill.light_energy = bounce[id]
		fill.light_specular = 0.25
		fill.omni_attenuation = 0.8
		fill.omni_range = 8.0
	# The stands are dozens of metres away and only a few pixels per face.
	for mat in [arena.crowd_mat, arena.crowd_far_mat]:
		if mat:
			mat.set_shader_parameter("motion_rate", 0.10)
	show()
	world.render_target_update_mode = SubViewport.UPDATE_ONCE

# Reuse the arena's textures and map-specific uniforms. Override only the
# preview instance so leaving the menu never changes a match material.
func _preview_floor(floor_mesh: MeshInstance3D) -> void:
	var surface := floor_mesh.get_active_material(0) as ShaderMaterial
	if not surface or surface.shader != preload("res://shaders/sand.gdshader"):
		return
	if not _floor_shader:
		_floor_shader = Shader.new()
		_floor_shader.code = "#define TRAINING_GROUND\n" + surface.shader.code
	var preview := surface.duplicate() as ShaderMaterial
	preview.shader = _floor_shader
	floor_mesh.material_override = preview

func _architecture(id: String) -> void:
	var set_piece := Node3D.new()
	arena.add_child(set_piece)
	# The circus seats are attached to Arena, while the stands are children
	# of set_piece. Turn them together and keep the sunlight in world space.
	arena.rotation.y = PI * 0.25
	arena.sun.rotation.y -= arena.rotation.y
	var temple := id == "temple"
	var floor_mesh := VoxelArt.place(set_piece, "temple_floor" if temple else "circus_floor", Vector3.ZERO, 0.0)
	if floor_mesh:
		ArenaMap._no_shadow(floor_mesh)
	var half := ArenaMap.half_of(id)
	ArenaMap._outside(arena, ArenaMap.info(id).look.ground)
	if temple:
		ArenaMap._wall_run(set_piece, half)
		VoxelArt.place(set_piece, "temple_front2", Vector3(0, 0, half.y + 4.2), PI)
		for side in [-1, 1]:
			VoxelArt.place(set_piece, "colossus", Vector3(side * 12.2, 0, 8.3), PI)
			ArenaMap._brazier(arena, set_piece, Vector3(side * 5.6, 0, 9.7), 91 + side, "brazier_tall", 3.45)
		VoxelArt.place(set_piece, "altar", Vector3(0, 0, 6), 0)
		arena.env.tonemap_exposure = 0.78
	else:
		for side in [-1, 1]:
			VoxelArt.place(set_piece, "circus_east" if side == 1 else "circus_carceres", Vector3(side * (half.x + 0.5), 0, 0), -side * PI / 2)
		for bay in 6:
			var at := Vector3(-15 + 6 * bay, 0, half.y + 0.5)
			VoxelArt.place(set_piece, "circus_stand_" + ["blue", "green", "red", "white", "blue", "green"][bay], at, PI)
			if bay % 2 == 0:
				VoxelArt.place(set_piece, "circus_awning", at, PI)
		VoxelArt.place(set_piece, "spina2", Vector3(0, 0, 6.3), 0)
		ArenaMap._circus_crowd(arena, half)

func _landscape(id: String) -> void:
	var spec: Dictionary = Layout.MAPS[id]
	var land := Node3D.new()
	arena.add_child(land)
	Layout._ground(land, spec.half, id, spec.ground)
	_preview_floor(land.get_node("CourtFloor"))
	Layout._border(land, spec, id)
	match id:
		"twilight_forest":
			for i in Layout.FOREST_FIXED.size():
				var at: Vector3 = Layout.FOREST_FIXED[i]
				if at.x < 0 or at.z < 0:
					continue
				var tree := Node3D.new()
				land.add_child(tree)
				tree.position = at
				Layout._tree(tree, 6.1 + i % 3, spec, false, i)
		"marsh":
			var water := preload("res://scripts/game/marsh_fx.gd").new()
			land.add_child(water)
			water.build(Layout.water_zones(), Layout.MARSH_ROCKS, Layout.MARSH_ROCK_SIZE)
			land.rotation.y = PI / 2.0
			land.position.x = -Layout.DRY_Z
		"lava_cave":
			var lava := preload("res://scripts/game/lava_fx.gd").new()
			land.add_child(lava)
			lava.build(Layout.LAVA_VENTS, Layout.VENT_RADIUS)
		"frozen_lake":
			for strip: Rect2 in Layout.ICE_STRIPS:
				Layout._patch(land, "SmoothIce", strip.get_center(), strip.size, Color("#475f70"), 0.024)

static func challenger_z(spec: Dictionary) -> float:
	if not spec.has("beast"):
		return 2.08 if spec.get("boss", false) else 0.78
	# The nose, tusks and claws matter more than the body centre. Use
	# authored coordinates (before the spawn yaw), including mythic growth.
	var animal: Dictionary = Data.beasts[spec.beast]
	var reach := 0.0
	for part in animal.parts:
		var tip := float(part.pos[2]) + float(part.dims[2]) * Fighter.V * float(animal.scale) * 0.5
		reach = maxf(reach, tip)
	return maxf(0.54, reach * float(animal.get("grow", 1.0)) - 0.26)

# Compute the shot once per change, never from a breathing or swinging pose.
# Each corner uses its own depth. A giant's axe and a nearby shield can be
# much closer to the lens than either fighter's centre.
static func bounds(f: Fighter) -> PackedVector3Array:
	var points := PackedVector3Array()
	for p: VoxelPart in f.parts:
		for j in 8:
			points.append(p.global_transform * AABB(-p.half_ext, p.half_ext * 2).get_endpoint(j))
	for hand in f.weapons:
		var w: Weapon = f.weapons[hand]
		if is_instance_valid(w):
			var box := w.local_box()
			# Allow for the raised guard at the top of the exchange.
			var shoulder: Vector3 = f.torso.global_transform * f.arm[hand].upper.pa
			var hinge := f.torso.global_basis.x
			var raised := Basis(hinge, -0.49)
			for j in 8:
				var corner := w.global_transform * box.get_endpoint(j)
				points.append(corner)
				points.append(shoulder + raised * (corner - shoulder))
	return points

# The baker and the court share a perspective. Store the field occupied by
# the opponent on the projection plane at unit depth, independent of the
# player's equipment, screen resolution and the pixel size of the clip.
const HERO_Z := -2.08

static func shot_for(foe: Fighter) -> Dictionary:
	var points := bounds(foe)
	var size_factor := 0.0
	for p in points:
		size_factor = maxf(size_factor, p.y / 1.8)
	var target := Vector3(0, 1.0, (HERO_Z + foe.torso.global_position.z) * 0.5)
	var view := _view(target, size_factor, points)
	return {"view":view, "field":_field(view, points)}

static func _view(target: Vector3, size_factor: float, points: PackedVector3Array) -> Transform3D:
	var giant := smoothstep(1.12, 2.02, size_factor)
	var small := 1.0 - smoothstep(0.45, 0.97, size_factor)
	var eye := Vector3(-3.45 - giant * 0.68, 0.82 - giant * 0.44 - small * 0.29, target.z - 1.26 - giant * 2.32 + small * 0.66)
	target.y += 0.67 * giant
	# Move away along the viewing direction for near wings, tails and poles.
	var forward := (target - eye).normalized()
	var retreat := 0.0
	for p in points:
		retreat = maxf(retreat, 2.0 - forward.dot(p - eye))
	return Transform3D(Basis.looking_at(forward, Vector3.UP), eye - forward * retreat)

static func _field(view: Transform3D, points: PackedVector3Array) -> Rect2:
	var inverse := view.affine_inverse()
	var rect := Rect2()
	var first := true
	for p in points:
		var q := inverse * p
		var screen := Vector2(q.x, q.y) / -q.z
		rect = Rect2(screen, Vector2.ZERO) if first else rect.expand(screen)
		first = false
	return rect

static func portrait_height(field: Rect2, panel: Vector2) -> float:
	# Room for the opening lunge and the tips of wings and weapons.
	return maxf(field.size.y / 0.80, field.size.x / (0.83 * panel.aspect()))

func frame(hero: Fighter, foe: Fighter, solo: bool, shot: Dictionary = {}) -> void:
	var points := bounds(hero) if hero else PackedVector3Array([Vector3(0,0,HERO_Z), Vector3(0,2,HERO_Z)])
	if shot.is_empty() and foe:
		shot = shot_for(foe)
	if not shot.is_empty():
		home = shot.view
	else:
		home = _view(Vector3(0, 1.0, hero.torso.global_position.z if hero else HERO_Z), 1.0, points)
	lens.transform = home
	_focus_end = 6.5
	include_in_focus(points)
	if foe:
		include_in_focus(bounds(foe))
	var rect := _field(home, points)
	if not shot.is_empty():
		rect = rect.merge(shot.field)
	var centered := not shot.is_empty() or solo
	var height := maxf(rect.size.y / 0.62, rect.size.x / (CANVAS.aspect() * (0.58 if centered else 0.28)))
	span = height * NEAR
	var center_x := 0.66 if centered else 0.49
	offset.x = rect.get_center().x / height + (0.5 - center_x) * CANVAS.aspect()
	# Long tails widen the frame. Keep the floor near the bottom rail.
	offset.y = minf(rect.position.y / height + 0.20, rect.get_center().y / height - 0.012)
	_projection()

# A baked camera can arrive before its live rig. Extend the sharp range
# for a long tail or a giant weapon without recomputing the composition.
func include_in_focus(points: PackedVector3Array) -> void:
	var inverse := home.affine_inverse()
	for point in points:
		_focus_end = maxf(_focus_end, -(inverse * point).z + 1.25)
	if _focus.shader:
		_focus.set_shader_parameter("focus_end", _focus_end)

# Put the opening on the same rays as the live model. Only the screen
# crop changes when the player equips a longer weapon or resizes the UI.
func place_opening(panel: TextureRect, shot: Dictionary) -> void:
	var field: Rect2 = shot.field
	var height := span / NEAR
	var relative := (field.get_center() / height - offset) * Vector2(1, -1)
	panel.scale = Vector2.ONE * portrait_height(field, panel.size) / height * CANVAS.y / panel.size.y
	panel.position = CANVAS * 0.5 + relative * CANVAS.y - panel.size * panel.scale * 0.5 - Vector2(520, 0)

# Capture the last opening pose together with the floor it actually shaded.
# Fading the two transparent sprites separately would briefly double both
# shadows. This one 2D pass stays on the GPU and doesn't render another rig.
func capture_opening(shadow: TextureRect, fighter: TextureRect) -> void:
	cancel_blend()
	if not arena or not fighter.visible or not RenderingServer.render_loop_enabled:
		return
	_blend = TextureRect.new()
	_blend.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_blend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blend.size = size
	add_child(_blend)
	var plate := SubViewport.new()
	plate.disable_3d = true
	plate.size = world.size
	plate.size_2d_override = Vector2i(size.round())
	plate.size_2d_override_stretch = true
	plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	_blend.add_child(plate)
	for item: TextureRect in [self, shadow, fighter]:
		var copy := TextureRect.new()
		copy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		copy.texture = item.texture
		copy.material = item.material
		copy.position = item.position - position
		copy.size = item.size
		copy.scale = item.scale
		plate.add_child(copy)
	_blend.texture = plate.get_texture()
	_capture_frame = Engine.get_frames_drawn()
	_elapsed = 0.0
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED

func cancel_blend() -> void:
	if _blend:
		_blend.hide()
		_blend.queue_free()
		_blend = null
		world.render_target_update_mode = SubViewport.UPDATE_ONCE

func light_weight(dt: float) -> float:
	if not _blend:
		return 1.0
	if _capture_frame == Engine.get_frames_drawn():
		# Keep the arena without the new rig until its image has been copied.
		world.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return 0.0
	_elapsed += dt
	var weight := smoothstep(0.0, LIGHT_BLEND, _elapsed)
	_blend.self_modulate.a = 1.0 - weight
	if _elapsed >= LIGHT_BLEND:
		cancel_blend()
	return weight

func advance(dt: float) -> void:
	clock += dt
	# Keep the shot locked. Moving the camera by a fraction of a pixel
	# makes every railing and every edge of the floor crawl at idle.
	world.render_target_update_mode = SubViewport.UPDATE_ONCE
