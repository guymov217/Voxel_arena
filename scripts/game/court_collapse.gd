extends RefCounted
## Visual aftermath of sectional cover. The host still decides when the
## collision and pathfinding footprint go away. All debris stays below a step.
const Art := preload("res://scripts/game/evolution_arenas.gd")

static func _chips(parent: Node3D, kind: String, size: Vector3, seed_: int) -> void:
	var stone := Color("#a3947c") if kind == "marble" else Color("#625259")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pieces := []
	for i in 42:
		var angle := i * 2.4
		var r := sqrt(rng.randf()) * 0.8
		var at := Vector3(cos(angle) * size.x, 0.0, sin(angle) * size.z) * r
		var tint := stone
		var width := rng.randf_range(0.105, 0.37)
		var h := width * 0.51
		var length := width * 1.14
		Art.stone(pieces, at + Vector3.UP * (h * 0.5 + 0.016), Vector3(length, h, width), tint.lightened(rng.randf_range(-0.18, 0.18)), angle)
	Art.batch(parent, "Rubble", pieces)

## The timed version is turned by the replicated terrain clock. When no
## hazardous lane can be reserved the hit still has a harmless local collapse.
static func release(prop, remaining := -1.0, animate := true) -> Node3D:
	var body: Node3D = prop.visual
	if not is_instance_valid(body):
		return null
	var holder := prop.get_parent() as Node3D
	var remains := Node3D.new()
	remains.name = "FallRemains_%d" % prop.pid
	holder.add_child(remains)
	remains.position = prop.position
	_chips(remains, prop.kind, prop.get_meta("map_size"), 3107 + prop.pid)
	if not animate:
		return null
	body.reparent(holder, true)
	prop.visual = null
	body.set_meta("fallen", true)
	var motion := body.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if remaining >= 0.0:
		motion.tween_interval(remaining + 0.48)
	var depth := 1.4 if remaining >= 0.0 else float(prop.get_meta("map_size").y) + 0.2
	motion.tween_property(body, "position:y", -depth, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_callback(body.queue_free)
	return body

static func shed(prop, old: int, animate: bool) -> void:
	var body: Node3D = prop.visual
	var count: int = prop.map_state()[4]
	var size: Vector3 = prop.get_meta("map_size")
	for i in range(old, count):
		var layer := body.get_node_or_null(["RockCap", "RockMiddle"][i]) as Node3D
		if layer == null:
			continue
		if not animate:
			layer.hide()
			continue
		# The loose upper band drops into the lower one as gravel scatters.
		var motion := layer.create_tween()
		motion.tween_property(layer, "position:y", layer.position.y - size.y * 0.37, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		motion.tween_callback(layer.hide)
	if old == 0 and count > 0:
		var pile := Node3D.new()
		pile.name = "RockChips"
		body.add_child(pile)
		_chips(pile, prop.kind, size, 1029 + prop.pid)
