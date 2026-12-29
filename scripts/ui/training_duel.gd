extends Control
## The selected foe is shown on the click frame. Once browsing stops,
## the same rig takes over for the animated exchange behind the menu.
const Motion := preload("res://scripts/ui/training_motion.gd")
const Portrait := preload("res://scripts/ui/gate_portrait_stage.gd")
const POSE := [{"main": {"x": 0.26, "y": 0.48}, "off": {"x": -0.30, "y": 0.30}},
	{"main": {"x": 0.35, "y": 0.31}, "off": {"x": -0.24, "y": 0.12}}]
const PANEL := Vector2(600, 724)
const FLOOR_Y := 631.0
const CENTERS := [282.0, 797.0]
const SETTLE := 0.42
const BUILD_BUDGET_US := 4000
const HALF_WIDTH := 237.0

var actors: Array[Fighter] = [null, null]
var stamps := [null, null]
# Enabled only by the portrait baker and the rig tests, before _ready.
var render_opponents := false
var motion_enabled := DisplayServer.get_name() != "headless"
var motions: Array[Motion] = [null, null]
var _court := "colosseum"
var _wait := 0.0
var _clock := 0.0
var _exchange := 0.0
var _browsing := 0.0
var _tint := Color.WHITE
var covered := false
var _portraits := {}
var _portrait_path := ""
const CACHE_SIZE := 4
var panels: Array[TextureRect] = []
var shadows: Array[TextureRect] = []
var views: Array[SubViewport] = []
var cameras: Array[Camera3D] = []
var sky := Environment.new()
var view: SubViewport:
	get: return views[0]
var camera: Camera3D:
	get: return cameras[0]

func _ready() -> void:
	name = "TrainingDuel"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1080, 724)
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color.TRANSPARENT
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy = 0.37
	var falloff := GradientTexture2D.new()
	falloff.gradient = Gradient.new()
	falloff.gradient.offsets = PackedFloat32Array([0, 0.34, 0.74, 1])
	falloff.gradient.colors = PackedColorArray([Color("100902ec"), Color("100802bb"), Color("15090340"), Color("15090300")])
	falloff.width = 256
	falloff.height = 64
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5, 0.5)
	falloff.fill_to = Vector2(1.0, 0.5)
	for slot in 2:
		var shadow := _layer()
		shadow.texture = falloff
		shadows.append(shadow)
		_make_panel(slot)
	set_physics_process(false)
	set_process(motion_enabled and not render_opponents)

func _layer() -> TextureRect:
	var layer := TextureRect.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(layer)
	layer.hide()
	return layer

func _make_panel(slot: int) -> void:
	var panel := _layer()
	panels.append(panel)
	panel.size = PANEL
	panel.position.x = CENTERS[slot] - PANEL.x * 0.5
	if slot == 1 and not render_opponents:
		return
	_make_world(slot)
	panel.texture = views[slot].get_texture()

func _make_world(slot: int) -> void:
	var panel := panels[slot]
	var target := SubViewport.new()
	views.append(target)
	target.size = Vector2i(PANEL)
	target.own_world_3d = true
	target.transparent_bg = true
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	panel.add_child(target)
	var lens := Camera3D.new()
	cameras.append(lens)
	lens.environment = sky
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	target.add_child(lens)
	var sign_z := 1.0 if slot == 0 else -1.0
	var sun := DirectionalLight3D.new()
	sun.name = "Key"
	sun.rotation_degrees = Vector3(-42, -90 - sign_z * 19, 0)
	sun.light_energy = 0.67
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 24
	target.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.name = "Rim"
	rim.rotation_degrees = Vector3(-25, 90 - sign_z * 58, 0)
	rim.light_energy = 0.79
	target.add_child(rim)
	var ground := StaticBody3D.new()
	ground.collision_layer = VoxelPart.LAYER_WORLD
	ground.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = WorldBoundaryShape3D.new()
	ground.add_child(collider)
	target.add_child(ground)

func light(id: String) -> void:
	_court = id
	var look: Dictionary = ArenaMap.info(id).get("look", {})
	var key: Color = look.get("sun_color", Color("ffad6e"))
	sky.ambient_light_color = (look.get("ambient_color", Color("bcafac")) as Color).lightened(0.22)
	if not render_opponents:
		# Preserve the alpha of the cutout. Only the colour of the arena
		# lighting changes when browsing courts.
		var base := Color("ffad6e").lerp(Color("bcafac"), 0.5)
		var tint := key.lerp(look.get("ambient_color", Color("bcafac")), 0.5)
		_tint = Color.WHITE.lerp(tint / base, 0.32)
		if not motions[1]:
			panels[1].self_modulate = _tint
	for slot in views.size():
		var target := views[slot]
		target.get_node("Key").light_color = key.lightened(0.62)
		target.get_node("Rim").light_color = key
		if actors[slot] and actors[slot].is_visible_in_tree():
			target.render_target_update_mode = SubViewport.UPDATE_ONCE

func show_pair(menu) -> void:
	var gear: Dictionary = menu._training_loadout()
	var look: Dictionary = menu.look()
	gear.armor += menu.look_armor(look)
	var hero := {"name": Save.get_value("name", "Gladiator"), "loadout": gear,
		"skin": Fighter.SKINS[look.skin], "build": FineBody.BUILDS[look.build], "color": menu.CLOTH[look.cloth],
		"mods": Training.mods_for("training", Save.arena(), menu.training_stats())}
	_update(0, hero.hash(), hero)
	var who: String = menu.training.enemy
	if render_opponents:
		_update(1, who, {})
	else:
		_show_opponent(who)

static func portrait_path(who: String, style: String) -> String:
	return "res://art/training/foes/%s/%s.webp" % [style, who.replace(":", "_")]

func _show_opponent(who: String) -> void:
	var path := "" if who == "none" else portrait_path(who, Physique.current())
	if stamps[1] == who and path == _portrait_path:
		return
	var solo_changed: bool = (stamps[1] == "none") != (who == "none")
	stamps[1] = who
	_portrait_path = path
	_browsing = 0.0
	_wait = 0.12 if not path.is_empty() else 0.0
	_exchange = 0.0
	_retire(1)
	shadows[1].hide()
	panels[1].self_modulate = _tint
	var panel := panels[1]
	var portrait: Texture2D
	if not path.is_empty():
		# Bound the cache to a handful of recent selections, even when
		# holding the arrow through the entire roster.
		portrait = _portraits.get(path)
		if portrait:
			_portraits.erase(path)
		else:
			portrait = Arena.load_texture(path)
		if portrait:
			_portraits[path] = portrait
			if _portraits.size() > CACHE_SIZE:
				_portraits.erase(_portraits.keys()[0])
		else:
			push_error("Missing training portrait " + path)
	panel.texture = portrait
	panel.visible = portrait != null
	if solo_changed and actors[0] and actors[0].is_visible_in_tree():
		_frame(0)

func _retire(slot: int) -> void:
	motions[slot] = null
	if slot < views.size():
		views[slot].render_target_update_mode = SubViewport.UPDATE_DISABLED
	if actors[slot]:
		actors[slot].get_parent().hide()
		actors[slot].get_parent().queue_free()
		actors[slot] = null

func _process(delta: float) -> void:
	if covered or not is_visible_in_tree():
		return
	if _wait > 0.0:
		_wait = maxf(0, _wait - delta)
		if _wait == 0.0:
			if views.size() < 2:
				_make_world(1)
				light(_court)
			_build(1, _partner(stamps[1]))
	# Limit redraws to the menu. The match never runs in these worlds.
	_clock += delta
	if _clock < 1.0 / 30.0 - 0.00001:
		return
	var dt := minf(_clock, 0.08)
	_clock = 0.0
	var paired := motions[0] != null and motions[1] != null
	if paired:
		_exchange += dt
	elif stamps[1] != "none":
		_browsing += dt
	for slot in 2:
		if not motions[slot]:
			continue
		var cue := 0.0
		var guard := 0.0
		var gaze := 0.0
		if paired:
			var t := fposmod(_exchange + (2.7 if slot == 0 else 0.0), 5.4)
			cue = Motion.cue(t - 0.28)
			guard = Motion.cue(t - 3.16)
			gaze = clampf((_eye_line(slot) - _eye_line(1 - slot)) * 0.42, -0.16, 0.21)
		elif slot == 0 and stamps[1] != "none":
			# A new challenger is already on screen while the rig is built.
			guard = 0.72 * Motion.cue(_browsing)
		motions[slot].advance(dt, cue, guard, gaze)
		views[slot].render_target_update_mode = SubViewport.UPDATE_ONCE

func _eye_line(slot: int) -> float:
	var f := actors[slot]
	var head := f.head if f.head else f.torso
	return head.global_position.y / cameras[slot].size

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
	var solo_changed: bool = slot == 1 and (stamps[1] == "none") != (stamp == "none")
	stamps[slot] = stamp
	_retire(slot)
	if solo_changed and actors[0] and actors[0].is_visible_in_tree():
		_frame(0)
	if slot == 1 and stamp == "none":
		panels[slot].hide()
		shadows[slot].hide()
		return
	if slot == 1:
		spec = _partner(stamp)
	_build(slot, spec)

func _part_entered(child: Node) -> void:
	if child is VoxelPart:
		child.set_meta("portrait_budget_us", BUILD_BUDGET_US)

func _build(slot: int, spec: Dictionary) -> void:
	var f: Fighter = Beast.new() if spec.has("beast") else Fighter.new()
	actors[slot] = f
	# Head and armour builders yield on individual parts, not the fighter.
	# Share the same frame budget instead of waiting a frame per small step.
	f.set_meta("portrait_budget_us", BUILD_BUDGET_US)
	if motion_enabled and not render_opponents:
		f.child_entered_tree.connect(_part_entered)
	# A fighter owns his limbs but equips weapons as siblings. Keep the
	# whole assembly together through staging, holding the pose and removal.
	var assembly := Node3D.new()
	assembly.visible = false
	assembly.process_mode = Node.PROCESS_MODE_DISABLED
	views[slot].add_child(assembly)
	assembly.add_child(f)
	var spot := Vector3(0.20, 0.04, -1.04) if slot == 0 else Vector3(-0.14, 0.04, 1.04)
	if f is Beast:
		await f.build_beast(spec.beast, spot, PI, {"team": 1, "staged": true, "seed": 317})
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
	var pose: Dictionary = POSE[slot].duplicate(true)
	var angle := 0.69
	var anchor := f.torso.global_position
	if f is Beast:
		# Foreshorten the long backs and tails without cropping the muzzle.
		angle = 1.26
	else:
		# Pass staggered foot targets to the normal leg solver from its
		# first tick, including for giants and two-handed weapons.
		f.stance_level = 0
		f.stance.L = Vector2(0.21 if slot == 0 else -0.18, 0.035)
		f.stance.R = Vector2(-0.18 if slot == 0 else 0.21, 0.035)
		anchor += f.torso.global_basis.z * (0.09 * f.S)
		if f.weapons.L and f.weapons.L.is_shield:
			pose.off = {"x": -0.28, "y": -0.58}
			angle = 0.47
	var sign_z := 1.0 if slot == 0 else -1.0
	cameras[slot].basis = Basis.looking_at(Vector3(1.0, -0.105, -sign_z * angle))
	f.set_meta("pose", pose)
	f.set_meta("anchor", anchor)
	f.set_meta("elapsed", 0.0)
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
		if elapsed >= SETTLE:
			f.get_parent().process_mode = Node.PROCESS_MODE_DISABLED
			f.get_parent().visible = true
			_frame(slot)
			if motion_enabled and not render_opponents:
				motions[slot] = Motion.new(f, slot)
				panels[slot].texture = views[slot].get_texture()
				panels[slot].self_modulate = Color.WHITE
				_exchange = 0.0
			continue
		active = true
		f.control(dt, f.get_meta("pose"))
		var d: Vector3 = f.get_meta("anchor") - f.torso.global_position
		var v := f.torso.linear_velocity
		f.torso.apply_central_force(Vector3(d.x * 600 - v.x * 60, 0, d.z * 600 - v.z * 60) * f.torso.mass)
	set_physics_process(active)

## Measure the *settled* silhouette in camera space, including equipped
## weapons. The two safe areas leave a gap between even the longest blades.
func _frame(slot: int) -> void:
	var f := actors[slot]
	var lens := cameras[slot]
	var local := Transform3D(lens.basis.transposed(), Vector3.ZERO)
	var body := AABB(local * f.torso.global_position, Vector3.ZERO)
	for part: VoxelPart in f.parts:
		body = body.merge((local * part.global_transform) * AABB(-part.half_ext, part.half_ext * 2))
	var full := body
	for weapon: Weapon in f.weapons.values():
		if is_instance_valid(weapon):
			full = full.merge((local * weapon.global_transform) * weapon.local_box())
	var solo: bool = stamps[1] == "none"
	var panel := panels[slot]
	var middle := 540.0 if solo else float(CENTERS[slot])
	panel.position.x = middle - PANEL.x * 0.5
	var height := 544.0 if slot == 1 else 461.0
	var scale_px := minf(248.0, minf(height / full.size.y, 2.0 * HALF_WIDTH / full.size.x))
	var center := full.get_center()
	# Bring the torsos a little closer when the blades leave room.
	center.x = clampf(body.get_center().x, full.end.x - HALF_WIDTH / scale_px, full.position.x + HALF_WIDTH / scale_px)
	center.y = full.position.y + (FLOOR_Y - PANEL.y * 0.5) / scale_px
	center.z = full.end.z + 3.0
	lens.size = PANEL.y / scale_px
	lens.position = lens.basis * center
	_ground_shadow(slot, f, body, local, scale_px)
	panel.modulate = Color.WHITE
	panel.show()
	views[slot].render_target_update_mode = SubViewport.UPDATE_ONCE

# A single shadow between spread feet leaves both soles looking airborne.
# Project each foot onto the actual stage floor in the same camera.
func _ground_shadow(slot: int, f: Fighter, body: AABB, local: Transform3D, scale_px: float) -> void:
	var shadow := shadows[slot]
	var panel := panels[slot]
	var lens := cameras[slot]
	var contact := body
	if not f is Beast:
		var shin_l: VoxelPart = f.by_name.shinL
		var shin_r: VoxelPart = f.by_name.shinR
		contact = (local * shin_l.global_transform) * AABB(-shin_l.half_ext, shin_l.half_ext * 2)
		contact = contact.merge((local * shin_r.global_transform) * AABB(-shin_r.half_ext, shin_r.half_ext * 2))
	var width := contact.size.x * scale_px
	shadow.size = Vector2(clampf(width * 1.64, 128, 494), clampf(width * 0.32, 34, 58))
	var ground := lens.basis * contact.get_center()
	ground.y = 0.0
	shadow.position = panel.position + lens.unproject_position(ground) - shadow.size * 0.5
	shadow.self_modulate.a = 0.52
	for child in shadow.get_children():
		child.queue_free()
	for foot in f.soles():
		var at: Vector3 = foot[1]
		at.y = 0.0
		var spot := TextureRect.new()
		spot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spot.mouse_filter = MOUSE_FILTER_IGNORE
		spot.texture = shadow.texture
		var length := clampf((foot[0] as VoxelPart).half_ext.x * scale_px * 5.0, 25.0, 120.0)
		spot.size = Vector2(length, length * 0.24)
		shadow.add_child(spot)
		spot.position = panel.position + lens.unproject_position(at) - shadow.position - spot.size * 0.5
	shadow.modulate = Color.WHITE
	shadow.show()
