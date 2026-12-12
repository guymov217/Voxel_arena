extends RefCounted
## Visual aftermath of sectional cover. The host still decides when the
## collision and pathfinding footprint go away. All debris stays below a step.
const Art := preload("res://scripts/game/evolution_arenas.gd")

static func _chips(parent: Node3D, kind: String, size: Vector3, seed_: int) -> void:
	var wood := kind == "wood"
	var bark := Color("#604633")
	var heart := Color("#bd9058")
	var stone := Color("#a3947c") if kind == "marble" else Color("#625259")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pieces := []
	if wood:
		# A low, rough cut with a lighter core and torn fibres at the rim.
		for i in 8:
			var angle := i * TAU / 8.0
			var pos := Vector3(cos(angle), 0.0, sin(angle)) * 0.33
			var h := rng.randf_range(0.14, 0.24)
			Art.stone(pieces, pos + Vector3.UP * h * 0.5, Vector3(0.17, h, 0.28), bark.lightened(rng.randf() * 0.14), -angle)
			Art.stone(pieces, pos * 0.8 + Vector3.UP * (h - 0.015), Vector3(0.11, 0.05, 0.16), heart, -angle)
		Art.stone(pieces, Vector3.UP * 0.076, Vector3(0.54, 0.15, 0.54), heart)
		Art.stone(pieces, Vector3.UP * 0.154, Vector3(0.35, 0.024, 0.35), heart.darkened(0.19), 0.18)
	for i in (24 if wood else 42):
		var angle := i * 2.4
		var r := sqrt(rng.randf()) * 0.8 + (0.35 if wood else 0.0)
		var at := Vector3(cos(angle) * size.x, 0.0, sin(angle) * size.z) * r
		var tint := (bark if i % 3 == 0 else heart) if wood else stone
		var width := rng.randf_range(0.055, 0.15) if wood else rng.randf_range(0.105, 0.37)
		var h := width * (0.38 if wood else 0.51)
		var length := width * (2.0 if wood else 1.14)
		Art.stone(pieces, at + Vector3.UP * (h * 0.5 + 0.016), Vector3(length, h, width), tint.lightened(rng.randf_range(-0.18, 0.18)), angle)
	Art.batch(parent, "Splinters" if wood else "Rubble", pieces)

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
	var tree: bool = prop.kind == "wood"
	if remaining >= 0.0:
		motion.tween_interval(remaining)
	elif tree:
		# The marked trunks have clear ground towards their nearest end of the grove.
		var tilt := PI * 0.5 * signf(prop.position.z)
		motion.tween_property(body, "rotation", Vector3(tilt, 0, 0), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		motion.parallel().tween_property(body, "position:y", 0.28, 0.72)
	if tree or remaining >= 0.0:
		motion.tween_interval(0.48)
	# Let the fallen crown settle through the brush, leaving the broken base
	# visible. Avoid a permanent person-height model with no matching collision.
	var depth := 3.7 if tree else (1.4 if remaining >= 0.0 else float(prop.get_meta("map_size").y) + 0.2)
	motion.tween_property(body, "position:y", -depth, 1.1 if tree else 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
