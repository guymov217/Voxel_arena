extends TextureRect
## A posed pair in an isolated world over the selected court. Sparring partners
## roll their kit on entry. Show a representative partner, even for groups.
## No combat manager, level, hazards or second music track is started here.

const Portrait := preload("res://scripts/ui/gate_portrait_stage.gd")
const POSE := [{"main": {"x": 0.15, "y": 0.12}, "off": {"x": -0.22, "y": 0.04}},
	{"main": {"x": 0.33, "y": 0.21}, "off": {"x": -0.26, "y": -0.2}}]

var view := SubViewport.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var sky := Environment.new()
var actors: Array[Fighter] = [null, null]
var stamps := [null, null]
var revision := 0

func _ready() -> void:
	name = "TrainingDuel"
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.size = Vector2i(1080, 724)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(view)
	texture = view.get_texture()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color.TRANSPARENT
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy = 0.44
	camera.environment = sky
	view.add_child(camera)
	sun.rotation_degrees = Vector3(-32, -132, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 18.0
	view.add_child(sun)
	rim.rotation_degrees = Vector3(-24, 52, 0)
	rim.light_energy = 1.55
	view.add_child(rim)
	var ground := StaticBody3D.new()
	ground.collision_layer = VoxelPart.LAYER_WORLD
	ground.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = WorldBoundaryShape3D.new()
	ground.add_child(collider)
	view.add_child(ground)
	set_physics_process(false)

func light(id: String) -> void:
	var look: Dictionary = ArenaMap.info(id).get("look", {})
	var key: Color = look.get("sun_color", Color("ffad6e"))
	sky.ambient_light_color = look.get("ambient_color", Color("bcafac"))
	sun.light_color = key.lightened(0.35)
	rim.light_color = key
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func show_pair(menu) -> void:
	var gear: Dictionary = menu._training_loadout()
	var look: Dictionary = menu.look()
	gear.armor += menu.look_armor(look)
	var hero := {"name": Save.get_value("name", "Gladiator"), "loadout": gear,
		"skin": Fighter.SKINS[look.skin], "build": FineBody.BUILDS[look.build], "color": menu.CLOTH[look.cloth],
		"mods": Training.mods_for("training", Save.arena(), menu.training_stats())}
	_update(0, hero.hash(), hero)
	var who: String = menu.training.enemy
	_update(1, who, {})

static func _partner(who: String) -> Dictionary:
	if Data.beasts.has(who):
		return {"beast": who}
	if who.begins_with("foe:"):
		# Use the campaign generator with a private fixed seed. Never roll
		# weapons on the actual match's RNG as a side effect of browsing.
		var arena := Match.new()
		arena.mode = "training"
		arena.rng.seed = 317
		var key := who.trim_prefix("foe:")
		var spec := arena.enemy_spec({"e": key, "boss": Match.TRAINING_BOSSES.has(key)}, 0, 1)
		arena.free()
		return spec
	return {"name": "Sparring partner", "loadout": {"main": "axe", "off": ""}}

func _update(slot: int, stamp, spec: Dictionary) -> void:
	if stamps[slot] == stamp:
		return
	stamps[slot] = stamp
	if actors[slot]:
		actors[slot].get_parent().queue_free()
		actors[slot] = null
	_frame()
	if slot == 1 and stamp == "none":
		return
	# Staged builds stop if their owner leaves the tree. Skip intermediate
	# list entries when the player holds an arrow or scrolls through the list.
	if slot == 1:
		revision += 1
		var request := revision
		await get_tree().create_timer(0.12).timeout
		if not is_inside_tree() or revision != request or stamps[slot] != stamp:
			return
		spec = _partner(stamp)
	var f: Fighter = Beast.new() if spec.has("beast") else Fighter.new()
	actors[slot] = f
	# A fighter owns his limbs but equips weapons as siblings. Keep the
	# whole assembly together through staging, holding the pose and removal.
	var assembly := Node3D.new()
	assembly.visible = false
	assembly.process_mode = Node.PROCESS_MODE_DISABLED
	view.add_child(assembly)
	assembly.add_child(f)
	var spot := Vector3(0.20, 0.04, -1.04) if slot == 0 else Vector3(-0.14, 0.04, 1.04)
	if f is Beast:
		await f.build_beast(spec.beast, spot, PI + 0.32, {"team": 1, "staged": true, "seed": 317})
	else:
		var opts := {"name": spec.name, "team": slot, "slot": slot, "bot": slot == 1, "staged": true,
			"mods": spec.get("mods", {}), "boss": spec.get("boss", false)}
		if spec.get("color") != null:
			opts.team_color = Color.hex(int(spec.color) << 8 | 0xff)
		else:
			opts.team_color = Color(0.19, 0.19, 0.19)
		for key in ["skin", "build"]:
			if spec.get(key) != null:
				opts[key] = spec[key]
		await f.build(spot, 0.0 if slot == 0 else PI, Match._resolve_loadout(spec.loadout), opts)
	if not is_instance_valid(f) or not is_inside_tree() or f != actors[slot] or not f.torso:
		return
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		Portrait.release_hidden_shells(f)
	# Only the floor should touch a posing fighter. No weapon can shove
	# the other model while the pair settle into their fighting stances.
	var bounds := AABB(f.torso.global_position, Vector3.ZERO)
	for p: VoxelPart in f.parts:
		p.collision_mask = VoxelPart.LAYER_WORLD
		bounds = bounds.merge(p.global_transform * AABB(-p.half_ext, p.half_ext * 2.0))
	for w in f.weapons.values():
		if is_instance_valid(w):
			w.collision_mask = VoxelPart.LAYER_WORLD
	if slot == 1:
		# A beast leans forward once its legs settle. Leave room for
		# the player's blade beyond the initial muzzle position.
		var distance := maxf(1.04, (2.10 if f is Beast else 0.93) - bounds.position.z)
		if distance > 1.04:
			f.teleport(Vector3(spot.x, spot.y, distance))
	f.set_meta("bounds", bounds)
	f.set_meta("anchor", f.torso.global_position)
	f.set_meta("elapsed", 0.0)
	Portrait.shadow(f, Vector3.BACK, bounds)
	assembly.process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	var active := false
	for slot in actors.size():
		var f := actors[slot]
		if not f or f.get_parent().process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var elapsed := float(f.get_meta("elapsed")) + dt
		f.set_meta("elapsed", elapsed)
		if elapsed >= 0.8:
			f.get_parent().process_mode = Node.PROCESS_MODE_DISABLED
			f.get_parent().visible = true
			_frame()
			continue
		active = true
		f.control(dt, POSE[slot])
		var d: Vector3 = f.get_meta("anchor") - f.torso.global_position
		var v := f.torso.linear_velocity
		f.torso.apply_central_force(Vector3(d.x * 600 - v.x * 60, 0, d.z * 600 - v.z * 60) * f.torso.mass)
	set_physics_process(active)

func _frame() -> void:
	var aim := Vector3(0, 1.04, 0)
	var distance := 4.05
	var foe := actors[1]
	if foe and foe.is_visible_in_tree():
		var bounds: AABB = foe.get_meta("bounds")
		var anchor: Vector3 = foe.get_meta("anchor")
		var height := maxf(1.92, bounds.end.y)
		var right := maxf(1.48, bounds.end.z + anchor.z - 1.04)
		aim.z = (right - 1.48) * 0.5
		distance *= maxf(height / 1.92, (right + 1.65) / 3.32)
		aim.y = distance * 0.257
	elif stamps[1] == "none":
		# A two-handed sword or a spear can project well beyond the hero.
		# Centre the complete silhouette, including hand-forged weapons.
		aim.z = -0.9
		var hero := actors[0]
		if hero and hero.is_visible_in_tree():
			var extent: AABB = hero.get_meta("bounds")
			for weapon: Weapon in hero.weapons.values():
				if is_instance_valid(weapon):
					extent = extent.merge(weapon.global_transform * weapon.local_box())
			aim.z = extent.get_center().z
			distance = maxf(distance, extent.size.z * 1.37)
			aim.y = maxf(extent.end.y * 0.5, distance * 0.257)
	camera.fov = 35
	camera.position = aim + Vector3(-1.0, 0.10, 0.17) * distance
	camera.look_at(aim)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
