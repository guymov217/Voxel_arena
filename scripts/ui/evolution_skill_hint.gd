extends Control
## A short, world-occluded cue for the Monster hunter's Read the signs skill.

const Skills = preload("res://scripts/game/evolution_skills.gd")

var match_: Node
var marker := Vector2.ZERO
var marker_visible := false

func _init(m: Node) -> void:
	match_ = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_dt: float) -> void:
	var old := marker_visible
	marker_visible = false
	if is_instance_valid(match_) and not match_.over and not match_.hold and match_.cam != null and match_.me != null and match_.me.f.alive and not get_tree().paused:
		_find_marker()
	if marker_visible or old:
		queue_redraw()

func _find_marker() -> void:
	var local: Dictionary = match_.evo_skill_loadouts.get(1, {})
	var duration := Skills.value("read_signs", int(local.get("read_signs", 0)))
	var camera: Camera3D = match_.cam
	var from := camera.global_position
	var nearest := INF
	for e in match_.enemies():
		var boss = e.f
		if not is_instance_valid(boss) or not boss.alive or boss.boss_phase <= 0 or boss.boss_warn_t <= 0.0 or boss.boss_warn_len - boss.boss_warn_t >= duration:
			continue
		var point := _weak_point(boss)
		if point.is_empty():
			continue
		var part: VoxelPart = point.part
		var at: Vector3 = part.global_transform * point.offset
		var normal: Vector3 = part.global_basis * point.facing
		var dist := at.distance_squared_to(from)
		if dist >= nearest or normal.dot(from - at) <= 0.0 or not camera.is_position_in_frustum(at):
			continue
		var ray := PhysicsRayQueryParameters3D.create(from, at, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY)
		var hit: Dictionary = match_.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider != part:
			continue
		nearest = dist
		marker = camera.unproject_position(at)
		marker_visible = true

static func _weak_point(boss) -> Dictionary:
	var part: VoxelPart
	var cells: Array
	var facing := Vector3(0.0, 0.0, 1.0)
	if boss is Beast and boss.species == "nemean":
		part = boss.head
		if is_instance_valid(part) and not part.severed and not part.hanging:
			return {"part": part, "offset": Vector3(0.0, -part.half_ext.y * 0.42, part.half_ext.z * 0.95), "facing": facing}
	elif boss.mods.get("plug") != null and not boss.plug_out:
		part = boss.by_name.get(String(boss.mods.plug))
		if is_instance_valid(part) and not part.severed and not part.hanging:
			cells = MonsterLook.plug_cells(part)
			facing = Vector3(0.0, 0.0, -1.0)
	elif boss.mods.get("cyclops", false):
		part = boss.head
		if is_instance_valid(part) and not part.severed and not part.hanging:
			cells = boss._eye_cells().filter(func(i): return part.alive[i] != 0)
	if cells.is_empty():
		return {}
	var center := Vector3.ZERO
	for i in cells:
		center += part.local_of(i)
	return {"part": part, "offset": center / float(cells.size()), "facing": facing}

func _draw() -> void:
	if not marker_visible:
		return
	var r := clampf(get_viewport_rect().size.y * 0.017, 9.0, 23.0)
	for i in 4:
		var angle := PI * 0.5 * i + 0.10
		draw_arc(marker, r, angle, angle + 0.65, 12, Color(0.12, 0.08, 0.04, 0.90), 4.5, true)
		draw_arc(marker, r, angle, angle + 0.65, 12, UIStyle.GOLD_LIGHT, 2.0, true)
