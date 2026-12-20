extends RefCounted
## Live, lit fighters against photographs taken in the actual courts. Only the
## floor needs physics here. The arena, its hazards and its audio stay in Match.

static var _shadow_material: StandardMaterial3D

static func for_offer(offer: Dictionary, stage := 0) -> String:
	var map_id := String(offer.get("arena", ""))
	if not offer.has("arena") and stage > 0:
		map_id = Match.campaign_arena(stage, int(offer.get("bout", stage)))
	# A standard campaign can draw the Temple Court or Hippodrome too.
	# The Colosseum alone uses the shared live stands.
	return map_id if ArenaMap.has(map_id) else ""

static func build(view: SubViewport, map_id: String, spot: Vector3, direction: Vector3) -> Node3D:
	view.own_world_3d = true
	var look: Dictionary = ArenaMap.info(map_id).look
	var stage := Node3D.new()
	stage.name = "PortraitStage"
	view.add_child(stage)
	stage.transform = Transform3D(Basis(Vector3(direction.z, 0, -direction.x), Vector3.UP, direction), spot)
	stage.set_meta("arena", map_id)
	var landscape := CanvasLayer.new()
	landscape.name = "Landscape"
	landscape.layer = -8
	landscape.custom_viewport = view
	stage.add_child(landscape)
	var picture := TextureRect.new()
	picture.name = "CourtView"
	var path := "res://art/training/hippodrome.jpg" if map_id == "hippodrome" else "res://art/courts/%s.jpg" % map_id
	picture.texture = Arena.load_texture(path)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape.add_child(picture)
	arrange(picture, Vector2(view.size), 0.0, 0.0, 0.0)
	var env := WorldEnvironment.new()
	env.name = "PortraitEnvironment"
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CANVAS
	env.environment.background_canvas_max_layer = landscape.layer
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = (look.ambient_color as Color).lightened(0.27)
	env.environment.ambient_light_energy = 0.85
	stage.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = (look.sun_color as Color).lightened(0.34)
	key.light_energy = 1.15
	key.rotation_degrees = Vector3(-38, -145, 0)
	stage.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-22, 32, 0)
	rim.light_color = (look.sun_color as Color).lightened(0.18)
	rim.light_energy = 0.52
	stage.add_child(rim)
	var floor_body := StaticBody3D.new()
	floor_body.name = "PortraitFloor"
	floor_body.collision_layer = VoxelPart.LAYER_WORLD
	floor_body.collision_mask = 0
	floor_body.position.y = -0.5
	var floor_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(72.0, 1.0, 72.0)
	floor_shape.shape = shape
	floor_body.add_child(floor_shape)
	stage.add_child(floor_body)
	return stage

## Cover both the regular and the wider boss frame without stretching the image.
## Let the background move a little more slowly than the foreground on a drag.
static func arrange(picture: TextureRect, size: Vector2, orbit: float, near: float, pitch: float) -> void:
	if picture.texture == null:
		return
	var source := picture.texture.get_size()
	var zoom := maxf(size.x / source.x, size.y / source.y) * (1.08 + near * 0.045)
	picture.size = source * zoom
	var margin := (picture.size - size) * 0.5
	picture.position = -margin + Vector2(margin.x * 0.85 * sin(orbit), margin.y * 0.6 * clampf(pitch, -1.0, 1.0))

## Stay under the actor's mark as the camera orbits. Unlike a painted shadow
## in the photograph this also works for pairs, packs and giant-sized foes.
static func shadow(actor: Fighter, side: Vector3, bounds: AABB) -> void:
	if _shadow_material == null:
		var falloff := Gradient.new()
		falloff.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
		falloff.colors = PackedColorArray([Color(0.055, 0.03, 0.02, 0.76), Color(0.06, 0.035, 0.02, 0.46), Color(0.06, 0.035, 0.02, 0.0)])
		var texture := GradientTexture2D.new()
		texture.gradient = falloff
		texture.width = 128
		texture.height = 128
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_shadow_material = StandardMaterial3D.new()
		_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_material.albedo_texture = texture
	var ground := PlaneMesh.new()
	ground.size = Vector2(bounds.size.x, bounds.size.z) if actor is Beast else Vector2(1.48, 1.12) * actor.S
	var shade := MeshInstance3D.new()
	shade.name = "ContactShadow"
	shade.mesh = ground
	shade.material_override = _shadow_material
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(shade)
	var mark: Vector3 = actor.get_meta("anchor")
	mark.y = 0.01
	shade.global_transform = Transform3D(Basis(side, Vector3.UP, Vector3(-side.z, 0, side.x)), mark)

## A preview never takes damage or changes its skin. Godot's Compatibility
## renderer reserves per-instance shader slots even for hidden geometry.
## Retire only the superseded coarse drawing, keeping its voxel data and
## every visible mesh, including the remnants of coarse heads and jaws.
static func release_hidden_shells(actor: Fighter) -> void:
	for part: VoxelPart in actor.parts:
		if not is_instance_valid(part) or not is_instance_valid(part.mmi) or part.mmi.visible:
			continue
		var fine := part.fine.get("mi") as MultiMeshInstance3D
		if is_instance_valid(fine) and fine.visible and fine in part.draw_with:
			part.mmi.queue_free()
			part.mmi = null
