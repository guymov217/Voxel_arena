extends Node3D
## One controller per marked tree. The intact tree costs one collision shape.
## Only a damaged ring needs separate shapes. The detached shaft lives on
## after Breakable retires, including in a match with no drawing.
const Wood := preload("res://scripts/game/forest_wood.gd")
const RINGS := 6
const CELLS := 9
const FAILURE := 7
const HEIGHT := 5.6
# The fork and crown are always attached. Only wood above the fracture
# contributes to the mass carried by the solver.
const CROWN_MASS := 192.0
const CELL_MASS := 4.2

class Trunk extends RigidBody3D:
	var impacts := {}
	var previous_linear := Vector3.ZERO
	var previous_spin := Vector3.ZERO
	var landed := false
	var resting_on_actor := false

	# The solver may already have stopped us by the time it reports a contact.
	# Measure the speed of this point on the trunk just before the contact.
	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		resting_on_actor = false
		for i in state.get_contact_count():
			var other := state.get_contact_collider_object(i)
			if not is_instance_valid(other):
				continue
			if other is VoxelPart and not other.severed:
				resting_on_actor = true
			var point := state.get_contact_local_position(i)
			var v := previous_linear + previous_spin.cross(point - state.transform.origin)
			if v.y >= -0.75:
				continue
			if other is StaticBody3D:
				landed = true
				continue
			if not other is VoxelPart or other.severed or not is_instance_valid(other.fighter):
				continue
			var speed := -v.dot(state.get_contact_local_normal(i))
			if speed > 1.0:
				var id: int = other.fighter.get_instance_id()
				impacts[id] = maxf(impacts.get(id, 0.0), speed)
		previous_linear = state.linear_velocity
		previous_spin = state.angular_velocity

var mask := 0
var band := 0
var direction := Vector3.FORWARD
var log: Trunk
var eligible := {}
var struck := {}
var _push := Vector3.ZERO
var _variant: int
var _obs: Array
var _stump: StaticBody3D
var _leaves: MultiMeshInstance3D
var _pin: PinJoint3D
var _length := 0.0
var _age := 0.0
var sounded := false
var _still := 0.0
var _remote := false
var _target := Transform3D.IDENTITY
var _blend := 0.0

func setup(prop, variant: int) -> void:
	_variant = variant
	_obs = prop.obs
	prop.timber = self
	prop.get_parent().add_child(self)
	position = prop.position
	set_physics_process(false)

func chip(prop, at: Vector3, strength: float, impulse: Vector3) -> void:
	var local := to_local(at)
	band = clampi(floori(local.y / Wood.STEP) - 1, 0, RINGS - 1)
	var push := Vector3(impulse.x, 0, impulse.z).normalized()
	var side := Vector3(local.x, 0, local.z)
	if side.length_squared() < 0.01:
		side = -push * 0.45 if push != Vector3.ZERO else Vector3.BACK * 0.45
	if push == Vector3.ZERO:
		push = -side.normalized()
	_push += push * minf(strength, 70.0)
	var next := mask
	var count := mini(FAILURE - _lost(mask, band), 1 + int(minf(strength, 140.0) / 22.0))
	for n in count:
		var nearest := -1
		var best := INF
		for k in CELLS:
			var id := band * CELLS + k
			if next & (1 << id):
				continue
			var offset := Wood.center(id) - side
			var score := offset.x * offset.x + offset.z * offset.z
			if score < best:
				best = score
				nearest = id
		next |= 1 << nearest
	# A series of blows builds a push. An off-centre notch biases the hinge,
	# and decides the direction when opposing hits cancel each other out.
	var notch := Vector3.ZERO
	for k in CELLS:
		var id := band * CELLS + k
		if next & (1 << id):
			notch += Wood.center(id)
	notch.y = 0.0
	var bias := _push + notch * 15.0
	direction = bias.normalized() if bias.length_squared() > 0.01 else push
	_carve(prop, next, true)
	var cut := _fracture(mask)
	if cut >= 0:
		band = cut
		prop.hp = 0.0
	else:
		var weakest := 0
		for ring in RINGS:
			weakest = maxi(weakest, _lost(mask, ring))
		prop.hp = prop.hp_max * (1.0 - float(weakest) / FAILURE)

# A staggered cut from opposite sides of neighbouring rings can also
# sever the load path. Count the remaining shared faces at each joint.
static func _fracture(bits: int) -> int:
	for ring in RINGS:
		if _lost(bits, ring) >= FAILURE:
			return ring
	for ring in RINGS - 1:
		if _lost(bits | (bits >> CELLS), ring) >= FAILURE:
			return ring
	return -1

static func _lost(bits: int, ring: int) -> int:
	var n := 0
	for k in CELLS:
		n += (bits >> (ring * CELLS + k)) & 1
	return n

func restore(prop, row: Array, animate: bool) -> bool:
	if not row[5] is int or row[5] <= 0 or row[5] >= (1 << Wood.CROWN) or (row[5] & mask) != mask:
		return false
	if not row[6] is int or row[6] < 0 or row[6] >= RINGS or not row[7] is Vector3:
		return false
	var dir: Vector3 = row[7]
	if not dir.is_finite() or absf(dir.y) > 0.001 or not dir.is_normalized():
		return false
	var cut := _fracture(row[5])
	if cut != (-1 if row[3] == 0 else row[6]):
		return false
	for ring in RINGS:
		if _lost(row[5], ring) > FAILURE:
			return false
	band = row[6]
	direction = dir
	_remote = true
	_carve(prop, row[5], animate)
	return true

func _carve(prop, next: int, animate: bool) -> void:
	if mask == next:
		return
	if mask == 0 and is_instance_valid(prop.visual):
		Wood.split(prop.visual, _variant)
	var changed := next ^ mask
	mask = next
	for child in prop.get_children():
		if child is CollisionShape3D:
			child.disabled = true
			child.queue_free()
	_shapes(prop, RINGS)
	_box(prop, Wood.center(Wood.CROWN), Wood.size(Wood.CROWN))
	if not is_instance_valid(prop.visual):
		return
	for id in Wood.CROWN:
		if changed & (1 << id):
			var cell: Node3D = prop.visual.get_node("Cell_%d" % id)
			if animate:
				_shed(cell, id)
			else:
				cell.queue_free()

func _shapes(parent: StaticBody3D, count: int) -> void:
	_box(parent, Wood.center(Wood.STUMP), Wood.size(Wood.STUMP))
	for ring in count:
		if _lost(mask, ring) == 0:
			var size := Wood.size(ring * CELLS)
			_box(parent, Wood.center(ring * CELLS + 4), size * Vector3(3, 1, 3))
		else:
			for k in CELLS:
				var id := ring * CELLS + k
				if not mask & (1 << id):
					_box(parent, Wood.center(id), Wood.size(id))

static func _box(parent: CollisionObject3D, at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = at
	parent.add_child(c)

func _shed(cell: Node3D, id: int) -> void:
	var piece := Breakable.Piece.new()
	piece.mass = CELL_MASS
	piece.collision_layer = Breakable.LAYER_RUBBLE
	piece.collision_mask = VoxelPart.LAYER_WORLD
	var at := Wood.center(id)
	var out := Vector3(at.x, 0, at.z).normalized()
	if out == Vector3.ZERO:
		out = -direction
	piece.position = at + out * 0.17
	_box(piece, Vector3.ZERO, Wood.size(id) * 0.78)
	add_child(piece)
	cell.reparent(piece, false)
	cell.position = Vector3.ZERO
	piece.reset_physics_interpolation()
	piece.linear_velocity = out * (1.2 + (id % 3) * 0.32) + Vector3.UP * 0.85
	piece.angular_velocity = Vector3.UP.cross(out) * 6.0 + Vector3.UP * 2.0
	# Debris is cosmetic. Retire it outside the fall simulation.
	var tween := piece.create_tween()
	tween.tween_interval(6.0)
	tween.tween_property(cell, "scale", Vector3.ONE * 0.01, 0.5)
	tween.tween_callback(piece.queue_free)

func release(prop) -> void:
	var cut := (band + 2) * Wood.STEP
	_length = HEIGHT - cut
	name = "FallRemains_%d" % prop.pid
	_stump = StaticBody3D.new()
	_stump.name = "Root"
	_stump.collision_layer = VoxelPart.LAYER_WORLD
	_stump.collision_mask = 0
	_shapes(_stump, band + 1)
	add_child(_stump)
	var cells := 0
	for ring in range(band + 1, RINGS):
		cells += CELLS - _lost(mask, ring)
	log = Trunk.new()
	log.name = "FallenTrunk"
	log.mass = CROWN_MASS + cells * CELL_MASS
	log.collision_layer = 0 if _remote else Breakable.LAYER_RUBBLE
	log.collision_mask = 0 if _remote else VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | VoxelPart.LAYER_WEAPON
	log.position.y = cut + _length * 0.5
	log.freeze = _remote
	log.continuous_cd = true
	log.max_contacts_reported = 16 if not _remote else 0
	log.angular_damp = 0.28
	log.physics_material_override = PhysicsMaterial.new()
	log.physics_material_override.friction = 0.94
	# Symmetric inertia around the centre of the shaft. A slightly broader
	# solid fork cushions the crown without turning the foliage into a wall.
	log.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	log.center_of_mass = Vector3.ZERO
	_box(log, Vector3.ZERO, Vector3(0.61, _length, 0.61))
	_box(log, Vector3.UP * (_length * 0.5 - 1.0), Vector3(0.96, 0.76, 0.96))
	add_child(log)
	if is_instance_valid(prop.visual):
		for part in prop.visual.get_children():
			if part.is_queued_for_deletion():
				continue
			var upper: bool = part.name == &"Crown"
			if part.name.begins_with("Cell_"):
				upper = int(part.name.trim_prefix("Cell_")) >= (band + 1) * CELLS
			part.reparent(log if upper else _stump, true)
			part.reset_physics_interpolation()
		_leaves = log.get_node_or_null("Crown/Leaves")
	_footprint(global_position, 0.40)
	if _remote:
		return
	# Let the remaining fibres hold the heel while gravity accelerates the
	# shaft. The joint tears away as the tree leans over.
	log.add_collision_exception_with(_stump)
	_pin = PinJoint3D.new()
	_pin.position.y = cut
	add_child(_pin)
	_pin.node_a = _pin.get_path_to(_stump)
	_pin.node_b = _pin.get_path_to(log)
	log.angular_velocity = Vector3.UP.cross(direction) * 0.66
	log.linear_velocity = direction * (_length * 0.33)
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	if _remote:
		var step := minf(dt, _blend)
		if _blend > 0.0:
			log.global_transform = log.global_transform.interpolate_with(_target, step / _blend)
			_blend -= step
			_settle_foliage()
		if _blend <= 0.0:
			set_physics_process(false)
		return
	_settle_foliage()
	_age += dt
	if is_instance_valid(_pin) and (log.global_basis.y.y < 0.52 or _age > 1.8):
		_pin.queue_free()
		_pin = null
	if log.sleeping or (log.linear_velocity.length_squared() < 0.004 and log.angular_velocity.length_squared() < 0.01):
		_still += dt
	else:
		_still = 0.0
	# A log propped up on someone must wake and finish falling when they move.
	if not log.resting_on_actor and (_still > 0.5 or (_age > 7.0 and log.landed and absf(log.global_basis.y.y) < 0.15)):
		log.freeze = true
		log.max_contacts_reported = 0
		log.collision_layer = VoxelPart.LAYER_WORLD
		log.collision_mask = 0
		_block_log()
		set_physics_process(false)

func _block_log() -> void:
	# Several small bounds fit a diagonally fallen tree.
	var n := ceili(_length / 0.72)
	for i in n:
		var p := log.to_global(Vector3.UP * _length * ((i + 0.5) / n - 0.5))
		if p.y < 2.2:
			_footprint(p, 0.4)

# Leaves flatten against the ground as the fork comes down. Only the soft
# canopy yields. The wooden shaft and branches always follow the solver.
func _settle_foliage() -> void:
	if not is_instance_valid(_leaves):
		return
	var crown := (_leaves.get_parent() as Node3D).global_transform
	var compression := smoothstep(1.65, 0.4, crown.origin.y)
	var scale_y := lerpf(1.0, 0.23, compression)
	crown.origin.y *= scale_y
	crown.basis = crown.basis.scaled(Vector3(1.0, scale_y, 1.0))
	_leaves.global_transform = crown

func impact_window_open() -> bool:
	return _age < 3.0 and not log.freeze and _still < 0.25

func _footprint(p: Vector3, radius: float) -> void:
	var center := Vector2(p.x, p.z)
	_obs.append({"min": center - Vector2.ONE * radius, "max": center + Vector2.ONE * radius})
	ArenaMap.invalidate_paths("twilight_forest")

func receive_pose(pose: Transform3D, snap: bool, settled: bool) -> void:
	if not _remote or not is_instance_valid(log):
		return
	_target = pose
	_blend = 0.0 if snap else 1.0 / 15.0
	if snap:
		log.global_transform = pose
		_settle_foliage()
		log.reset_physics_interpolation()
		if settled:
			_block_log()
	set_physics_process(not snap)
