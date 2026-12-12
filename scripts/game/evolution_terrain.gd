extends RefCounted
## Terrain events are decided by the host. Guests keep the same cover and draw the host's warnings.

signal forest_growl(at: Vector3)

const Geometry := preload("res://scripts/game/evolution_arenas.gd")
const LavaImpact := preload("res://scripts/game/lava_impact.gd")
const FALL_TIME := 0.48
const ICE_RADIUS := 1.32
const VENT_RADIUS := Geometry.VENT_RADIUS
const LAVA_SECONDS := LavaImpact.LavaFX.PHASE_SECONDS
const LAVA_SLIDE := 0.15
const LAVA_START := 12.0
const LAVA_PERIOD := 16.0
const SAFE_RADIUS := 4.0
const COURT_HIT := 0.06
# Keep the physical impact and stagger independent of the blood cost.
const LAVA_BLOOD_SHARE := 1.0 / 3.0
const LAVA_CENTER := 0.36
const LAVA_RIM := 0.12
const LAVA_HEAT := 0.06
const TIMBER_MAX := 0.45
const COURT_FLOOR := 0.01
const COURT_ACTOR_LIMIT := 32

var map_id: String
var holder: Node3D
var visuals: bool
var serial := 0
var event := {}
var left := 0.0
var rough := {}
var _next_lava := LAVA_START
var _vent := 0
var _marker: Node3D
var _motion: Node3D
var _timer_warn: Node3D
var _motion_origin := Vector3.ZERO
var _fall_prop: Breakable
var _water := Geometry.water_zones()
var _surface_fx: Node
var _falling := []
var _forest_crouches := {}
var _court_losses := {}
var _court_revision := 0
var _court_resolved := {}
var _lava_sliding := {}

func _init(id: String, parent: Node3D, draw: bool) -> void:
	map_id = id
	holder = parent
	visuals = draw
	if draw and is_instance_valid(holder):
		if id == "lava_cave":
			_surface_fx = holder.get_node_or_null("LavaFX")
		elif id == "marsh":
			_surface_fx = holder.get_node_or_null("MarshFX")

# World-space coordinates can round to either side of the same rim.
static func _in_vent(dist_sq: float) -> bool:
	return dist_sq <= VENT_RADIUS * VENT_RADIUS or is_equal_approx(dist_sq, VENT_RADIUS * VENT_RADIUS)

func surface(p: Vector2) -> Vector2:
	if map_id == "marsh":
		for zone in _water:
			if zone.has_point(p):
				return Vector2(Geometry.MARSH_SLOW, 1.0)
	elif map_id == "frozen_lake":
		for i in Geometry.ICE_STRIPS.size():
			if Geometry.ICE_STRIPS[i].has_point(p):
				if rough.has(i) and p.distance_squared_to(rough[i]) <= ICE_RADIUS * ICE_RADIUS:
					return Vector2.ONE
				return Vector2(1.0, Geometry.ICE_BRAKE)
	elif map_id == "lava_cave" and event.get("kind") == "lava" and event.get("phase") == "active" and left > 0.0:
		if _in_vent(p.distance_squared_to(event.at)):
			return Vector2(Geometry.MARSH_SLOW, 1.0)
	return Vector2.ONE

func update_actor(f) -> void:
	if map_id not in ["marsh", "frozen_lake", "lava_cave"]:
		return
	var p: Vector3 = f.torso.global_position
	var factors := surface(Vector2(p.x, p.z))
	f.map_ground_speed = factors.x
	f.map_ground_brake = factors.y
	# Keep the standing controller from cancelling the shock in a single
	# stride. Steering is unaffected and cooling ground alone never slides.
	if left > LAVA_SECONDS - LAVA_SLIDE and _lava_sliding.has(f.get_instance_id()):
		f.map_ground_brake = 0.1

func advance(m, dt: float) -> void:
	left = maxf(0.0, left - dt)
	_sync_court_losses(m)
	if visuals:
		_draw_step()
		if map_id == "marsh" and m.tick % 5 == 0 and is_instance_valid(_surface_fx):
			_surface_fx.sample(m, _grounded)
	if m.role == "guest":
		return
	if map_id == "twilight_forest":
		if not _falling.is_empty():
			_timber_contacts(m)
		if m.tick % 4 == 0:
			_forest_warnings(m)
	var landing := false
	if not event.is_empty() and left <= 0.0:
		landing = event.kind == "lava" and event.phase == "warn"
		_resolve(m)
	if not event.is_empty():
		_apply_court_hazard(m, landing)
	if m.over or not event.is_empty() or map_id not in ["frozen_lake", "lava_cave"]:
		return
	if map_id == "lava_cave" and m.time >= _next_lava:
		_next_lava += LAVA_PERIOD
		var p: Vector2 = Geometry.LAVA_VENTS[_vent % Geometry.LAVA_VENTS.size()]
		_vent += 1
		if _may_warn(m) and _safe_point(m, p):
			_set_event(m, {"kind": "lava", "phase": "warn", "at": p}, LAVA_SECONDS)
	elif map_id == "frozen_lake" and rough.size() < Geometry.ICE_STRIPS.size() and m.tick % 4 == 0 and _may_warn(m):
		for e in m.entities:
			var f = e.f
			if not _grounded(f):
				continue
			var p := _xz(f.torso.global_position)
			for i in Geometry.ICE_STRIPS.size():
				var strip: Rect2 = Geometry.ICE_STRIPS[i]
				if rough.has(i) or not strip.has_point(p):
					continue
				var inset := strip.grow(-ICE_RADIUS)
				p = p.clamp(inset.position, inset.end)
				if _safe_point(m, p):
					_set_event(m, {"kind": "ice", "phase": "warn", "at": p, "strip": i}, 1.5)
					return

func request_fall(m, prop: Breakable, hit_dir: Vector3) -> bool:
	if m.role == "guest" or not event.is_empty() or not _may_warn(m) or not prop.has_meta("map_fall"):
		return false
	var data: Dictionary = prop.get_meta("map_fall")
	var p := _xz(prop.global_position)
	var hit := _xz(hit_dir).normalized()
	var chosen := Vector2.ZERO
	var best := -2.0
	var directions: Array = data.directions
	if is_instance_valid(prop.timber):
		# Preserve the actual blow direction. Never flip the trunk backwards
		# simply because a nearby actor prevents a warning.
		directions = [hit]
	for dir: Vector2 in directions:
		var score := dir.dot(hit)
		if score > best and _safe_fall(m, prop, p, dir, float(data.length), float(data.radius)):
			chosen = dir
			best = score
	if chosen == Vector2.ZERO:
		return false
	_fall_prop = prop
	_set_event(m, {"kind": "fall", "phase": "warn", "at": p, "to": p + chosen * float(data.length), "width": float(data.radius), "pid": prop.pid}, float(data.warning))
	return true

func packet() -> Dictionary:
	var message := {"k": "terrain", "map": map_id, "seq": serial, "e": event, "left": left, "rough": rough}
	if _court_revision > 0:
		message["court_revision"] = _court_revision
		message["court_losses"] = _court_losses.duplicate()
	return message

func apply_packet(m, raw: Dictionary, cue := true) -> void:
	if raw.get("map") != map_id or not raw.get("rough") is Dictionary or not raw.get("e") is Dictionary:
		return
	if m.role == "guest" and (map_id == "twilight_forest" or (m.evolution and m.mode == "campaign")):
		_apply_court_packet(m, raw)
	var seq = raw.get("seq")
	var timer = raw.get("left")
	if not seq is int or seq <= serial or not _finite(timer):
		return
	var incoming: Dictionary = raw.e
	if not incoming.is_empty():
		var k = incoming.get("kind")
		var phases := ["warn", "active"] if k in ["lava", "fall"] else ["warn"]
		if k not in ["fall", "lava", "ice"] or incoming.get("phase") not in phases or not _valid_point(incoming.get("at")):
			return
		if k == "ice" and (not incoming.get("strip") is int or int(incoming.strip) not in range(Geometry.ICE_STRIPS.size())):
			return
		if k == "fall" and (not incoming.get("pid") is int or not _valid_point(incoming.get("to")) or not _finite(incoming.get("width"))):
			return
	serial = seq
	rough.clear()
	for i in Geometry.ICE_STRIPS.size():
		if _valid_point(raw.rough.get(i)):
			rough[i] = raw.rough[i]
	event = incoming
	left = clampf(float(timer), 0.0, 2.0)
	_rebuild(m, cue)

func forest_cue(m, p) -> void:
	if map_id == "twilight_forest" and _valid_point(p):
		var at := Vector3(p.x, 0.65, p.y)
		m.sfx("hazard_growl", at, 0.8)
		forest_growl.emit(at)

func _forest_warnings(m) -> void:
	if m.over or m.time < 5.0:
		return
	var crouching := {}
	for e in m.entities:
		var f = e.f
		if not is_instance_valid(f) or not f is Beast or not f.alive or f.ai.get("mode") != "crouch":
			continue
		crouching[e.id] = true
		if _forest_crouches.has(e.id):
			continue
		for human in m.humans():
			if not is_instance_valid(human.f) or not human.f.alive or f.torso.global_position.distance_squared_to(human.f.torso.global_position) > 144.0:
				continue
			if ArenaMap.line_clear(ArenaMap.obstacles_of(m.arena), f.torso.global_position, human.f.torso.global_position):
				continue
			var p := _xz(f.torso.global_position)
			forest_cue(m, p)
			m.evolution_map_publish({"k": "forest_cue", "map": map_id, "p": p})
			break
	_forest_crouches = crouching

func _set_event(m, next: Dictionary, duration: float) -> void:
	if event.get("phase") != "warn" or next.get("phase") != "active":
		_court_resolved.clear()
		_lava_sliding.clear()
	event = next
	left = duration
	serial += 1
	_rebuild(m, true)
	m.evolution_map_publish(packet())

# Protect the opening lineup. Later reinforcements and training respawns
# must not make everyone already on the court immune to a falling object.
func _can_impact(m) -> bool:
	return not m.hold and m.start_coming == 0 and m.opening_foes.is_empty() and _may_warn(m)

func _apply_court_hazard(m, landing: bool) -> void:
	if m.role == "guest" or not _can_impact(m):
		return
	var lava: bool = map_id == "lava_cave" and event.kind == "lava"
	if lava:
		if event.phase != "active":
			return
	elif event.kind != "fall" or map_id != "ruined_temple" or m.mode != "campaign" or not m.evolution or m.coming > 0:
		return
	var changed := false
	for e in m.entities:
		var f = e.f
		if _court_resolved.has(e.id) or not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		var p := _xz(f.torso.global_position)
		var graze := LavaImpact.NO_GRAZE
		if lava and not _in_vent(p.distance_squared_to(event.at)):
			if not landing:
				continue
			graze = LavaImpact.graze(f, event.at, VENT_RADIUS)
			if graze.is_empty():
				continue
		if _court_protected(f):
			_court_resolved[e.id] = true
			continue
		if event.phase != "active" or _near_entry(p):
			continue
		if lava:
			# One rock per warning. A fighter who arrives later touches just
			# the cooling ground and cannot trigger another landing.
			var weight := maxf(0.0, 1.0 - p.distance_to(event.at) / VENT_RADIUS)
			var amount := lerpf(LAVA_RIM, LAVA_CENTER, weight) if landing else LAVA_HEAT
			amount *= float(graze.get("coverage", 1.0))
			_court_resolved[e.id] = true
			_body_impact(f, amount, 0.85 if landing and weight >= 0.5 else 0.0, LAVA_BLOOD_SHARE)
			if landing:
				LavaImpact.land(f, event.at, weight, visuals, graze)
				if f.state == "stand" and not f is Beast and f.S < 1.5:
					_lava_sliding[f.get_instance_id()] = true
		elif p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, event.at, event.to)) <= event.width * event.width:
			_court_resolved[e.id] = true
			changed = _debit(e, COURT_HIT) or changed
	if changed:
		_publish_losses(m)

# The HUD, physical condition, training recovery and multiplayer snapshots
# all use blood. Never subtract this hit again through the column ledger.
static func _body_impact(f: Fighter, amount: float, down: float, blood_share := 1.0) -> void:
	# Avoid permanent collapse from a single environmental hit. Do not heal
	# anyone already below the standing threshold or start a bleeding wound.
	var reserve := 22.0 if f is Beast else (Fighter.GIANT_STAND_BLOOD + 1.0 if f.giant_foe() else 15.0)
	f.blood -= minf(amount * blood_share * 100.0, maxf(0.0, f.blood - reserve))
	f.stagger = maxf(f.stagger, minf(0.75, amount * 2.0))
	if down > 0.0 and not f is Beast and f.S < 1.5 and f.state == "stand":
		f.knock_down(down)

func _debit(e, amount: float) -> bool:
	if not _court_losses.has(e.id) and _court_losses.size() >= COURT_ACTOR_LIMIT:
		return false
	var loss := minf(amount, maxf(0.0, e.f.vitality() - COURT_FLOOR))
	if loss <= 0.0:
		return false
	e.f.court_vitality_loss += loss
	_court_losses[e.id] = e.f.court_vitality_loss
	return true

func _publish_losses(m) -> void:
	_court_revision += 1
	m.evolution_map_publish(packet())

static func timber_loss(mass: float, speed: float) -> float:
	return clampf(mass * speed * speed / 34000.0, 0.0, TIMBER_MAX)

# A contact can knock someone off their feet during the physics step. Use
# the state immediately before that step for the normal safety exclusions.
func _snapshot_standing(m, tree) -> void:
	tree.eligible.clear()
	if not _can_impact(m):
		return
	for e in m.entities:
		var f = e.f
		if is_instance_valid(f) and is_instance_valid(f.torso) and not _court_protected(f) and not _near_entry(_xz(f.torso.global_position)):
			tree.eligible[f.get_instance_id()] = true

func _timber_contacts(m) -> void:
	for i in range(_falling.size() - 1, -1, -1):
		var tree = _falling[i]
		if not is_instance_valid(tree) or not is_instance_valid(tree.log):
			_falling.remove_at(i)
			continue
		var body = tree.log
		if not body.impacts.is_empty() and _can_impact(m):
			for e in m.entities:
				if not is_instance_valid(e.f) or not e.f.alive:
					continue
				var id: int = e.f.get_instance_id()
				if not body.impacts.has(id) or tree.struck.has(id):
					continue
				tree.struck[id] = true
				if tree.eligible.has(id):
					var amount := timber_loss(body.mass, body.impacts[id])
					_body_impact(e.f, amount, 0.95 if amount >= 0.12 else 0.0)
		body.impacts.clear()
		if visuals and body.landed and not tree.sounded:
			tree.sounded = true
			m.sfx("thud", body.global_position, 0.9)
		if not tree.impact_window_open():
			_falling.remove_at(i)
		else:
			_snapshot_standing(m, tree)

static func _court_protected(f) -> bool:
	if f.state != "stand" or not _grounded(f) or f.petrified or f.limp or not f.can_stand() or f.dying > 0.0 or f.kneeling:
		return true
	if is_instance_valid(f.grabbed_by) or f.thrown_t > 0.0:
		return true
	return (f.has_meta("beast_hold") and is_instance_valid(f.get_meta("beast_hold"))) or (f.has_meta("rolled_by") and is_instance_valid(f.get_meta("rolled_by")))

func _apply_court_packet(m, raw: Dictionary) -> void:
	var revision = raw.get("court_revision")
	var losses = raw.get("court_losses")
	if not revision is int or revision <= _court_revision or not losses is Dictionary or losses.size() > COURT_ACTOR_LIMIT:
		return
	for id in losses:
		var value = losses[id]
		if not id is int or id <= 0 or not _finite(value) or float(value) < float(_court_losses.get(id, 0.0)) or float(value) > 1.0 - COURT_FLOOR + 0.000001:
			return
	for id in _court_losses:
		if not losses.has(id):
			return
	_court_losses = losses.duplicate()
	_court_revision = revision
	_sync_court_losses(m)

func _sync_court_losses(m) -> void:
	if _court_losses.is_empty():
		return
	for e in m.entities:
		if _court_losses.has(e.id) and is_instance_valid(e.f):
			e.f.court_vitality_loss = _court_losses[e.id]

func _resolve(m) -> void:
	var previous := event
	if previous.phase == "warn":
		match previous.kind:
			"fall":
				var prop := _fall_prop
				_fall_prop = null
				# Clear the collision only after the warning. Guests receive the fall before the prop's removal.
				# Trees protect each fighter individually at actual contact.
				var safe := _may_warn(m) and (map_id == "twilight_forest" or _safe_segment(m, previous.at, previous.to))
				_set_event(m, _active(previous) if safe else {}, FALL_TIME)
				if is_instance_valid(prop):
					if safe and is_instance_valid(prop.timber):
						_falling.append(prop.timber)
						_snapshot_standing(m, prop.timber)
					prop.finish_map_fall()
				return
			"lava":
				# Once warned, a nearby fallen actor cannot cancel the rock
				# over everyone else. Protection is checked per target.
				if _may_warn(m) and not _near_entry(previous.at):
					_set_event(m, _active(previous), LAVA_SECONDS)
					return
			"ice":
				if _may_warn(m) and _safe_point(m, previous.at):
					rough[previous.strip] = previous.at
	_set_event(m, {}, 0.0)

static func _active(previous: Dictionary) -> Dictionary:
	var next := previous.duplicate()
	next.phase = "active"
	return next

func _safe_fall(m, prop: Breakable, p: Vector2, dir: Vector2, length: float, width: float) -> bool:
	var to := p + dir * length
	if not is_instance_valid(prop.timber) and not _safe_segment(m, p, to):
		return false
	var h := ArenaMap.half_of(map_id) - Vector2.ONE * (width + 2.1)
	if absf(to.x) > h.x or absf(to.y) > h.y:
		return false
	# Nearby cover can catch a real trunk. A rectangular projection of a
	# diagonal would incorrectly cancel both its warning and its damage.
	if is_instance_valid(prop.timber):
		return true
	var side := Vector2(absf(dir.y), absf(dir.x)) * width
	var path := Rect2(p.min(to) - side, (to - p).abs() + side * 2.0)
	for bound in ArenaMap.obstacles_of(m.arena):
		if not is_same(bound, prop.foot) and path.intersects(Rect2(bound.min, bound.max - bound.min)):
			return false
	return true

func _safe_segment(m, p: Vector2, to: Vector2) -> bool:
	for i in range(5):
		if not _safe_point(m, p.lerp(to, float(i) * 0.25)):
			return false
	return true

func _safe_point(m, p: Vector2) -> bool:
	if _near_entry(p):
		return false
	for e in m.entities:
		var f = e.f
		if not is_instance_valid(f) or not f.alive:
			continue
		if _xz(f.torso.global_position).distance_squared_to(p) >= SAFE_RADIUS * SAFE_RADIUS:
			continue
		if f.state != "stand" or (f is Beast and f.down_t > 0.0) or not f.can_stand():
			return false
	return true

func _near_entry(p: Vector2) -> bool:
	var gate_x := ArenaMap.half_of(map_id).x - 0.8
	return Vector2(absf(p.x) - gate_x, p.y).length_squared() < SAFE_RADIUS * SAFE_RADIUS

func _may_warn(m) -> bool:
	if m.time < 5.0 or m.over or (m.modes and m.modes.frozen()):
		return false
	for e in m.entities:
		if is_instance_valid(e.f) and e.f.alive and e.f.boss_warn_t > 0.0:
			return false
	return true

static func _grounded(f) -> bool:
	if not is_instance_valid(f) or not f.alive:
		return false
	if f is Beast:
		return not f.flying and f.down_t <= 0.0 and f.torso.global_position.y < f.height * 1.22 and absf(f.torso.linear_velocity.y) < 1.5
	return f.state == "stand" and f.on_ground

func _rebuild(m, cue: bool) -> void:
	if not visuals or not is_instance_valid(holder):
		return
	if map_id == "lava_cave" and is_instance_valid(_surface_fx):
		_surface_fx.show_event(event, left)
	elif map_id == "frozen_lake" and is_instance_valid(_surface_fx):
		_surface_fx.show_ice(event, left, rough, ICE_RADIUS, cue)
	if is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	if is_instance_valid(_motion) and (_motion is MeshInstance3D or not _motion.has_meta("fallen")):
		_motion.queue_free()
	_motion = null
	if is_instance_valid(_timer_warn):
		_timer_warn.rotation = Vector3.ZERO
	_timer_warn = null
	if event.is_empty():
		return
	var p: Vector2 = event.at
	var at := Vector3(p.x, 0.1, p.y)
	match event.kind:
		"fall":
			var prop := ArenaMap.breakable(m.arena, int(event.pid))
			if event.phase == "warn":
				_marker = _fall_strip(p, event.to, clampf(float(event.width), 0.4, 1.3))
				if prop != null and not is_instance_valid(prop.timber):
					_timer_warn = prop.visual
				if cue:
					m.sfx("hazard_scrape" if map_id == "twilight_forest" else "hazard_crack", at, 0.76)
			elif map_id == "twilight_forest":
				if cue:
					m.sfx("crack", at, 0.85)
			elif prop != null and is_instance_valid(prop.visual):
				var air := holder.get_parent().get_node_or_null("TempleAir")
				if air != null:
					air.impact(p, event.to, FALL_TIME - left)
				_motion = Breakable.Collapse.release(prop, left)
				_motion_origin = _motion.position
				if cue:
					m.sfx("thud", at, 0.85)
		"lava":
			if cue:
				m.sfx("hazard_hiss" if event.phase == "warn" else "thud", at, 0.78)
		"ice":
			if cue:
				m.sfx("crack", at, 0.63)

func _draw_step() -> void:
	if event.is_empty():
		return
	if is_instance_valid(_marker):
		_marker.visible = left > 0.0
	if event.kind == "fall":
		var direction: Vector2 = (event.to - event.at).normalized()
		if is_instance_valid(_timer_warn):
			_timer_warn.rotation = Vector3(direction.y, 0.0, -direction.x) * (0.1 * (1.0 - clampf(left / 1.5, 0.0, 1.0)))
		if is_instance_valid(_motion):
			var t := 1.0 - clampf(left / FALL_TIME, 0.0, 1.0)
			_motion.rotation = Vector3(direction.y, 0, -direction.x) * lerpf(0.1, PI * 0.5, ease(t, 1.9))
			_motion.position = _motion_origin + Vector3.UP * (0.28 * t)
	elif event.kind in ["ice", "lava"] and is_instance_valid(_surface_fx):
		_surface_fx.seek(left)

func _fall_strip(p: Vector2, to: Vector2, width: float) -> Node3D:
	var root := Node3D.new()
	holder.add_child(root)
	var mid := (p + to) * 0.5
	root.position = Vector3(mid.x, 0.083, mid.y)
	var delta := to - p
	root.rotation.y = atan2(delta.x, delta.y)
	var blocks := []
	for side in [-1.0, 1.0]:
		Geometry.stone(blocks, Vector3(side * width, 0, 0), Vector3(0.12, 0.025, delta.length()), Color("#ffbf67"))
	for i in 5:
		Geometry.stone(blocks, Vector3(0, 0, delta.length() * (float(i) / 5.0 - 0.4)), Vector3(width * 1.65, 0.02, 0.12), Color("#e98b4a"), -0.48)
	Geometry.batch(root, "FallPath", blocks, false)
	return root

func _valid_point(p) -> bool:
	var h := ArenaMap.half_of(map_id)
	return p is Vector2 and p.is_finite() and absf(p.x) <= h.x and absf(p.y) <= h.y

static func _finite(v) -> bool:
	return (v is float or v is int) and is_finite(float(v))

static func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
