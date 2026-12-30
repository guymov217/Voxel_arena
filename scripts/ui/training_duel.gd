extends Control
## The selected foe is shown on the click frame. Once browsing stops,
## the same rig takes over for the animated exchange behind the menu.
const Stage := preload("res://scripts/ui/training_stage.gd")
const Air := preload("res://scripts/ui/training_air.gd")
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
var stage: Stage
var _court_wait := 0.0
var _since_pose := 0.0
var _exchange := 0.0
var _browsing := 0.0
var _shot := {}
var _opening: Array = []
var _step := 0
var _elapsed := 0.0
var _decoded := {}
var _cast: Array[TextureRect] = []
var _surface := ShaderMaterial.new()
var _ground := ShaderMaterial.new()
var _air: Array[Air] = []
var covered := false
# One LRU, keyed by portrait path (including the chosen physique). Keep
# compressed clips and just their first moving texture between selections.
var _portraits := {}
var _clips := {}
var _first_steps := {}
var _decoding := false
var _portrait_path := ""
# One direction of travel, one spare pair of CPU images. Never enqueue
# the whole roster when a key is held or the selected physique changes.
var roster: Array = []
var _direction := 1
var _prefetching := false
var _ahead := {}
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
	if stage:
		add_child(stage)
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1080, 724)
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color.TRANSPARENT
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy = 0.50
	var falloff := GradientTexture2D.new()
	falloff.gradient = Gradient.new()
	falloff.gradient.offsets = PackedFloat32Array([0, 0.34, 0.74, 1])
	falloff.gradient.colors = PackedColorArray([Color("100902ec"), Color("100802bb"), Color("15090340"), Color("15090300")])
	falloff.width = 256
	falloff.height = 64
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5, 0.5)
	falloff.fill_to = Vector2(1.0, 0.5)
	if motion_enabled and not render_opponents:
		_air = [Air.new(), Air.new()]
		_air[1].near = true
		add_child(_air[0])
	if not render_opponents:
		_surface.shader = preload("res://shaders/training_fighter.gdshader")
		_ground.shader = preload("res://shaders/training_ground.gdshader")
		_ground.set_shader_parameter("ground", FLOOR_Y - 17.0)
		for slot in 2:
			var projection := _layer()
			projection.size = PANEL
			projection.material = _ground
			_cast.append(projection)
	for slot in 2:
		var shadow := _layer()
		shadow.texture = falloff
		shadows.append(shadow)
		_make_panel(slot)
	if not _air.is_empty():
		add_child(_air[1])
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
	if not render_opponents:
		panel.material = _surface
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
	var sun := DirectionalLight3D.new()
	sun.name = "Key"
	sun.light_energy = 0.83
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 24
	target.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.name = "Rim"
	rim.light_energy = 0.42
	target.add_child(rim)
	var ground := StaticBody3D.new()
	ground.collision_layer = VoxelPart.LAYER_WORLD
	ground.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = WorldBoundaryShape3D.new()
	ground.add_child(collider)
	target.add_child(ground)

# Opening grades for the shared court. Ice and marsh have a low backlight,
# so the visible flank is in shade and the shadow falls to camera right.
# Sunlight, skylight, reflected ground light, cast direction, opacity, haze.
const COURTS := {
	"colosseum": [Vector3(1.02,0.96,0.89), Vector3(0.83,0.81,0.85), Vector3(0.13,0.062,0.015), Vector2(-0.46,0.17), 0.63, 0.025],
	"temple": [Vector3(1.09,0.78,0.60), Vector3(0.72,0.54,0.80), Vector3(0.46,0.125,0.01), Vector2(-0.36,0.13), 0.55, 0.03],
	"hippodrome": [Vector3(1.01,0.96,0.85), Vector3(0.65,0.73,0.84), Vector3(0.17,0.14,0.10), Vector2(-0.39,0.21), 0.73, 0.02],
	"twilight_forest": [Vector3(0.91,0.93,0.78), Vector3(0.63,0.74,0.71), Vector3(0.08,0.095,0.03), Vector2(-0.50,0.14), 0.57, 0.06],
	"marsh": [Vector3(0.56,0.56,0.5), Vector3(0.45,0.44,0.48), Vector3(0.008,0.02,0.015), Vector2(0.60,0.106), 0.81, 0.036],
	"lava_cave": [Vector3(0.95,0.77,0.67), Vector3(0.59,0.64,0.79), Vector3(0.59,0.16,0.023), Vector2(-0.27,0.14), 0.56, 0.035],
	"frozen_lake": [Vector3(0.36,0.47,0.57), Vector3(0.34,0.42,0.56), Vector3(0.01,0.035,0.058), Vector2(1.04,0.054), 0.71, 0.04],
	"dragon_lair": [Vector3(1.0,0.95,0.81), Vector3(0.74,0.77,0.85), Vector3(0.135,0.104,0.059), Vector2(-0.42,0.15), 0.62, 0.05],
}

func light(id: String) -> void:
	_court = id
	if stage and (not stage.arena or stage.arena.theme != id):
		_court_wait = 0.16
	for layer in _air:
		layer.advance(id, 0.0)
	# One neutral sun for the stage and the baker. Grade the resulting
	# image once so changing arenas also works mid-animation.
	var key := Color("ffad6e")
	sky.ambient_light_color = Color("bcafac").lightened(0.22)
	if not render_opponents:
		var lighting: Array = COURTS.get(id, COURTS.colosseum)
		_surface.set_shader_parameter("sunlight", lighting[0])
		_surface.set_shader_parameter("sky", lighting[1])
		_surface.set_shader_parameter("bounce", lighting[2])
		_ground.set_shader_parameter("cast", lighting[3])
		_ground.set_shader_parameter("opacity", lighting[4])
		_surface.set_shader_parameter("haze", lighting[5])
	for target in views:
		target.get_node("Key").light_color = key.lightened(0.62)
		target.get_node("Rim").light_color = key

func backdrop(texture: Texture2D, rect: Rect2, crop: Vector4, fire: float) -> void:
	_surface.set_shader_parameter("court", texture)
	_surface.set_shader_parameter("court_crop", crop)
	_surface.set_shader_parameter("fire", fire)
	_surface.set_shader_parameter("stage_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))

func _project(slot: int) -> void:
	if render_opponents:
		return
	var panel := panels[slot]
	_cast[slot].position = panel.position
	_cast[slot].scale = panel.scale
	_cast[slot].texture = panel.texture
	_cast[slot].visible = panel.visible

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

static func clip_path(path: String) -> String:
	return path.get_basename() + ".res"

static func portrait_path(who: String, style: String) -> String:
	return "res://art/training/foes/%s/%s.webp" % [style, who.replace(":", "_")]

func _prepare_neighbor() -> void:
	if _prefetching or roster.size() < 2 or not is_inside_tree():
		return
	var current: String = stamps[1]
	var path := _portrait_path
	var at := roster.find(current)
	if at < 0:
		return
	var next: String = roster[posmod(at + _direction, roster.size())]
	if next == "none":
		return
	var target := portrait_path(next, Physique.current())
	if _portraits.has(target) or _ahead.get("path") == target:
		return
	# Resolve resources on the main thread. Only isolated image decoders
	# run on workers, with no references to the scene or another selection.
	var clip := load(clip_path(target)) as Resource
	if not clip:
		return
	var frames: Array = clip.get_meta("frames", [])
	if frames.is_empty():
		return
	_prefetching = true
	var first := Image.new()
	await FineBody.run_cpu(get_tree(), first.load_webp_from_buffer.bind(frames[0]))
	var data := {"path": target, "clip": clip, "first": first}
	if path == _portrait_path and is_inside_tree() and not Arena.imported(target) and FileAccess.file_exists(target):
		var still := Image.new()
		await FineBody.run_cpu(get_tree(), still.load_webp_from_buffer.bind(FileAccess.get_file_as_bytes(target)))
		if not still.is_empty():
			data.still = still
	_prefetching = false
	if path == _portrait_path and is_inside_tree() and not first.is_empty():
		_ahead = data

func _show_opponent(who: String) -> void:
	var path := "" if who == "none" else portrait_path(who, Physique.current())
	if stamps[1] == who and path == _portrait_path:
		return
	var solo_changed: bool = (stamps[1] == "none") != (who == "none")
	if not roster.is_empty() and stamps[1] != null:
		var step := posmod(roster.find(who) - roster.find(stamps[1]), roster.size())
		_direction = -1 if step == roster.size() - 1 else 1
	stamps[1] = who
	_portrait_path = path
	_browsing = 0.0
	_wait = 0.12 if not path.is_empty() else 0.0
	_exchange = 0.0
	_retire(1)
	shadows[1].hide()
	_elapsed = 0
	_step = 0
	_shot = {}
	_opening = []
	_decoded.clear()
	var panel := panels[1]
	var portrait: Texture2D
	var ready := _ahead if _ahead.get("path") == path else {}
	_ahead = {}
	if not path.is_empty():
		# Bound the cache to a handful of recent selections, even when
		# holding the arrow through the entire roster.
		portrait = _portraits.get(path)
		if portrait:
			_portraits.erase(path)
		elif ready.has("still"):
			portrait = ImageTexture.create_from_image(ready.still)
		elif Arena.imported(path):
			portrait = load(path) as Texture2D
		elif FileAccess.file_exists(path):
			# The raw cutout uses the same canvas sampler as the opening.
			# Building a full mip chain on the click frame only delays it.
			var img := Image.new()
			if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
				portrait = ImageTexture.create_from_image(img)
		if portrait:
			_portraits[path] = portrait
			if _portraits.size() > CACHE_SIZE:
				var oldest: String = _portraits.keys()[0]
				_portraits.erase(oldest)
				_clips.erase(oldest)
				_first_steps.erase(oldest)
		else:
			push_error("Missing training portrait " + path)
	panel.scale = Vector2.ONE
	panel.position = Vector2(CENTERS[1] - PANEL.x * 0.5, 0)
	panel.texture = portrait
	panel.visible = portrait != null
	_project(1)
	if motion_enabled and portrait:
		var clip: Resource = _clips.get(path, ready.get("clip"))
		if ready.has("first"):
			_first_steps[path] = ImageTexture.create_from_image(ready.first)
		if not clip:
			clip = load(clip_path(path)) as Resource
		if clip:
			_clips[path] = clip
			_opening = clip.get_meta("frames", [])
			if stage:
				_shot = clip.get_meta("shot", {})
	if stage:
		stage.clock = 0.0
		_compose()
	elif solo_changed and actors[0] and actors[0].is_visible_in_tree():
		_frame(0)

func _compose() -> void:
	stage.world.render_target_update_mode = SubViewport.UPDATE_ONCE
	if motions[0] or not _shot.is_empty():
		stage.frame(actors[0] if motions[0] else null, actors[1] if motions[1] else null, stamps[1] == "none", _shot)
		if not _shot.is_empty() and not motions[1]:
			stage.place_opening(panels[1], _shot)
			_ground.set_shader_parameter("ground", _shot.ground)
			_project(1)

func _retire(slot: int) -> void:
	if stage:
		stage.cancel_blend()
	motions[slot] = null
	if slot < views.size():
		views[slot].render_target_update_mode = SubViewport.UPDATE_DISABLED
	if actors[slot]:
		actors[slot].get_parent().hide()
		actors[slot].get_parent().queue_free()
		actors[slot] = null

# Decode one pose ahead in a private image. FineBody joins the worker
# even if the menu closes. Only publish textures on the main thread, and
# discard a late result on a switch, on live handoff or after a cache miss.
func _prepare_step(step: int) -> void:
	if _decoding or step > Motion.STEPS or _decoded.has(step) or not is_inside_tree():
		return
	_decoding = true
	var frames := _opening
	var img := Image.new()
	await FineBody.run_cpu(get_tree(), img.load_webp_from_buffer.bind(frames[step - 1]))
	_decoding = false
	if is_same(_opening, frames) and not _decoded.has(step) and not img.is_empty() and is_inside_tree():
		_decoded[step] = ImageTexture.create_from_image(img)

# The first tick must move, even before the debounce for building a body.
# A fast switch or a skipped tick may need a sample we haven't prepared.
func _advance_opening(delta: float) -> void:
	_elapsed += delta
	var next := roundi(pingpong(_elapsed * 24.0, float(Motion.STEPS)))
	if _elapsed < 1.0 / 24.0:
		next = 1
	if _step == next:
		return
	_step = next
	if next == 0:
		panels[1].texture = _portraits[_portrait_path]
	else:
		if next == 1 and _first_steps.has(_portrait_path):
			_decoded[1] = _first_steps[_portrait_path]
		if not _decoded.has(next):
			var img := Image.new()
			if img.load_webp_from_buffer(_opening[next - 1]) != OK:
				_opening = []
				return
			_decoded[next] = ImageTexture.create_from_image(img)
			if next == 1:
				_first_steps[_portrait_path] = _decoded[next]
		panels[1].texture = _decoded[next]
		_prepare_step(next + 1)
		if next == 1:
			_prepare_neighbor()
	_project(1)

func _process(delta: float) -> void:
	if covered or not is_visible_in_tree():
		return
	if stage and _court_wait > 0:
		_court_wait = maxf(0, _court_wait - delta)
		if _court_wait == 0 and (not stage.arena or stage.arena.theme != _court):
			stage.select(_court)
			_compose()
	if _opening.size() == Motion.STEPS:
		_advance_opening(delta)
	if _wait > 0.0:
		_wait = maxf(0, _wait - delta)
		if _wait == 0.0:
			if views.size() < 2:
				_make_world(1)
				light(_court)
			_build(1, _partner(stamps[1]))
	# Pick the nearest whole number of display frames to a 60 Hz tick.
	# 60/75 Hz screens get every frame even with a little clock jitter,
	# 120/144 Hz screens draw every second frame. Keep the elapsed time.
	_since_pose += delta
	if _since_pose + 0.5 * delta + 0.00001 < 1.0 / 60.0:
		return
	var dt := minf(_since_pose, 0.08)
	_since_pose = 0.0
	if stage and stage.arena:
		# Ease out of the exact opening sample without moving a second
		# silhouette across the live fighter during the light change.
		var weight := stage.light_weight(dt)
		if weight <= 0.0:
			return
		dt *= weight
		stage.advance(dt)
	for layer in _air:
		layer.advance(_court, dt)
	var paired := motions[0] != null and motions[1] != null
	if paired:
		_exchange += dt * lerpf(1.0, motions[1].tempo, 0.62)
	elif stamps[1] != "none":
		_browsing += dt
	for slot in 2:
		if not motions[slot]:
			continue
		var cue := 0.0
		var guard := 0.0
		var gaze := 0.0
		if paired:
			# A probe, a reply, then a shorter feint before a firm counter.
			var t := fposmod(_exchange, 9.8)
			cue = _signal(slot, t)
			guard = _signal(1 - slot, t - (0.18 if slot == 0 else 0.23))
			gaze = clampf((_eye_line(slot) - _eye_line(1 - slot)) * 0.42, -0.16, 0.21)
		elif slot == 0 and stamps[1] != "none":
			# A new challenger is already on screen while the rig is built.
			guard = 0.72 * Motion.cue(_browsing)
		motions[slot].advance(dt, cue, guard, gaze)
		if not stage:
			views[slot].render_target_update_mode = SubViewport.UPDATE_ONCE

static func _signal(slot: int, t: float) -> float:
	if slot == 1:
		return Motion.cue(t - 0.48) + 0.61 * Motion.cue((t - 5.40) * 1.28)
	return 0.74 * Motion.cue((t - 2.69) * 1.13) + Motion.cue(t - 6.94)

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
	if stage or render_opponents:
		spot.z = Stage.HERO_Z if slot == 0 else Stage.challenger_z(spec)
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
		# The low arena camera sees the Titan's entire tower shield and
		# the giants' near forearm across their eyes. Settle the actual
		# off arm into a low guard for both the baked and the live pose.
		if slot == 1:
			match Physique.giant_of(f):
				"titan":
					pose.off = {"x": 0.40, "y": -0.85}
				"troll", "polyphemus":
					pose.off = {"x": -0.28, "y": -0.90}
	var sign_z := 1.0 if slot == 0 else -1.0
	cameras[slot].basis = Basis.looking_at(Vector3(1.0, -0.105, -sign_z * angle))
	# Both cameras see the same sun over the right-hand stands.
	var basis := cameras[slot].basis
	views[slot].get_node("Key").basis = basis * Basis.looking_at(Vector3(-0.84, -1.18, -0.38))
	views[slot].get_node("Rim").basis = basis * Basis.looking_at(Vector3(-0.45, -0.57, 1.0))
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
			if stage and slot == 1 and motions[0] and not _shot.is_empty() and not covered:
				stage.capture_opening(_cast[1], panels[1])
			_frame(slot)
			if motion_enabled and not render_opponents:
				motions[slot] = Motion.new(f, slot)
				panels[slot].texture = views[slot].get_texture()
				if slot == 1:
					motions[1].opening(_step)
					_opening = []
					_decoded.clear()
				if stage:
					views[slot].render_target_update_mode = SubViewport.UPDATE_DISABLED
					panels[slot].hide()
					shadows[slot].hide()
					f.get_parent().reparent(stage.world)
					if slot == 0 or _shot.is_empty():
						stage.cancel_blend()
						_compose()
					else:
						stage.include_in_focus(Stage.bounds(f))
						if not stage._blend:
							stage.world.render_target_update_mode = SubViewport.UPDATE_ONCE
				_project(slot)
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
	# Leave room behind the phoenix for its longest moving tail feather.
	if f is Beast and f.species == "phoenix":
		center.x += 32.0 / scale_px
	center.y = full.position.y + (FLOOR_Y - PANEL.y * 0.5) / scale_px
	center.z = full.end.z + 3.0
	lens.size = PANEL.y / scale_px
	lens.position = lens.basis * center
	_ground_shadow(slot, f, body, local, scale_px)
	panel.modulate = Color.WHITE
	panel.show()
	_project(slot)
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
