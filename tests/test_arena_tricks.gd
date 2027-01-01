extends Node
## Stage the contact manifold explicitly so the result is independent of
## the order Jolt solves a whole pack, but use the real characters, held
## boards, throwing, projectile substeps, active hives and Forge voxel data.
var t

func _match(main = "gladius") -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none"}, "headless":true, "seed":7, "loadout":{"main":main, "off":"roundShield"}})
	return m

func _bot(m: Match, team: int) -> Fighter:
	return m.spawn_fighter({"kind":"bot", "team":team, "pos":Vector3(5,0.1,2), "yaw":PI, "name":"Friend", "loadout":{"main":"gladius"}}).f

func test_honey_hits_the_board_and_can_be_thrown_and_batted() -> void:
	var m := _match()
	var c: Fighter = m.me.f
	var w: Weapon = c.weapons.L
	var friend := _bot(m, c.team)
	var enemy := _bot(m, 1)
	w.global_transform = Transform3D(Basis(), Vector3(0, 1.0, 1.0))
	var at := w.to_global(w.local_box().get_center())
	var health := c.blood
	m.items.spawn("pot_honey", at + Vector3.BACK * 0.5, Vector3.FORWARD * 25.0, enemy)
	m.items.update(0.025, [c])
	if not t.eq(m.throwables.hives.size(), 1, "the intercepted pot made one hive"):
		return
	var hive: Dictionary = m.throwables.hives[0]
	t.check(hive.get("shield") == w and w.has_meta(Combat.Swarm.CARGO), "the physical shield intercepted the pot")
	var n: int = hive.bees.size()
	for i in 60:
		m.throwables._bees_update(1.0 / 60.0)
	t.eq(c.blood, health, "no sting on the carrier")
	t.check(hive.bees[0].p.distance_to(at) < 0.55, "the swarm stays at the board")
	t.check(c.throw_weapon("L", at + Vector3.FORWARD * 8.0) == w, "ordinary shield throw")
	w.global_position.x += 3.0
	m.throwables._bees_update(0.1)
	t.check(hive.bees[0].p.distance_to(w.to_global(w.center_of_mass)) < 0.55, "swarm follows shield in flight")
	t.check(not Combat.Swarm.land(w, friend), "no bees on an ally")
	var bat: Weapon = friend.weapons.R
	bat.linear_velocity = Vector3.LEFT * 6.0
	bat.angular_velocity = Vector3.ZERO
	w.linear_velocity = Vector3.BACK * 9.0
	m.combat.pending = [[w, bat, -1, -1, w.global_position, 2.5]]
	m.combat.process_contacts(1.0/120.0)
	t.check(w.linear_velocity.x < -8.0 and hive.get("batted", false), "a teammate bats the shield back")
	t.check(not Combat.Swarm.bat(w, bat, at), "one redirect per throw")
	m.combat.pending = [[w, enemy.torso, -1, -1, enemy.torso.global_position, 0.1]]
	m.combat.process_contacts(1.0/120.0)
	t.check(hive.target == enemy and hive.owner == friend and not w.has_meta(Combat.Swarm.CARGO), "the shield delivered this hive to an opponent")
	t.eq(hive.bees.size(), n, "no new bees")
	t.eq(m.throwables.hives.size(), 1, "no duplicated hive")
	m.queue_free()

func test_honey_timeout_and_broken_board() -> void:
	var m := _match()
	var c: Fighter = m.me.f
	var w: Weapon = c.weapons.L
	m.throwables.explode("pot_honey", w.global_position, null, Vector3.DOWN, c, w)
	var hive: Dictionary = m.throwables.hives[0]
	hive.t = Combat.Swarm.HOLD
	m.throwables._bees_update(0.03)
	t.check(hive.target == c and not hive.has("shield"), "holding it too long returns the bees to the defender")
	var right: Vector3 = w.to_global(w.local_box().get_center())
	var gone := []
	for i in w.vox.size():
		var cell := w.voxel_places()[i] * w.vs
		if cell.distance_to(w.local_box().get_center()) < 0.21:
			gone.append(i)
	w.remove_voxels(gone)
	t.check(Combat.Swarm.intercept([c], null, right, 0.13) == null, "an actual hole admits the pot")
	m.queue_free()

func test_cerberus_accepts_a_shield_only_on_request() -> void:
	var m := _match()
	var c: Fighter = m.me.f
	var dog: Beast = m.spawn_beast({"beast":"cerberus", "pos":Vector3(0,0.1,3), "yaw":PI, "team":1}).f
	var h: VoxelPart = dog.heads[0]
	var w: Weapon = c.weapons.L
	var at := Combat.Mouth.mouth(h)
	w.global_position = at
	Combat.Mouth.block(w, h, at, m.combat.time)
	t.check(not w.has_meta(Combat.Mouth.OFFER), "an idle head cannot snatch a shield")
	dog.strikes[h] = 0.3
	m.combat.pending = [[w, h, -1, -1, at, 0.25]]
	m.combat.process_contacts(1.0/120.0)
	t.check(c.weapons.L == w and w.has_meta(Combat.Mouth.OFFER), "a blocked bite still leaves the shield equipped")
	m.combat.time += Combat.Mouth.WINDOW + 0.05
	t.check(not Combat.Mouth.give(m.combat, c, "L") and w.holder == c, "expired offer, no release")
	Combat.Mouth.block(w, h, at, m.combat.time)
	m.social.before(m.me, {"grab":true,"grabHands":"L"}, 1.0/120.0)
	if not t.check(w.holder == null and m.combat.mouthfuls.size() == 1 and m.combat.loose_weapons.has(w), "G + the shield hand voluntarily lets the board go"):
		return
	var second: VoxelPart = dog.heads[1]
	second.global_transform = h.global_transform
	Combat.Mouth.update(m.combat.mouthfuls, 0.35)
	t.check(not dog.strikes_with(h) and second.has_meta(Combat.Mouth.CHEW), "busy head and adjacent second head")
	var bat: Weapon = _bot(m, c.team).weapons.R
	m.combat.pending = [[bat, w, -1, -1, at, 3.0]]
	m.combat.process_contacts(1.0/120.0)
	t.check(m.combat.mouthfuls.is_empty() and not h.has_meta(Combat.Mouth.CHEW) and not second.has_meta(Combat.Mouth.CHEW), "a teammate frees it with one strike")
	m.queue_free()

func test_shield_pin_seats_a_live_voxel_on_the_fang_until_it_breaks() -> void:
	var m := _match()
	var c: Fighter = m.me.f
	var dog: Beast = m.spawn_beast({"beast":"cerberus", "pos":Vector3(0,0.1,3), "yaw":PI, "team":1}).f
	var h: VoxelPart = dog.heads[0]
	var w: Weapon = c.weapons.L
	var fang := Combat.Mouth.FANG * h.half_ext
	var at := h.to_global(fang)
	w.global_transform = Transform3D(h.global_basis, at - h.global_basis * w.local_box().get_center())
	dog.strikes[h] = 0.3
	Combat.Mouth.block(w, h, at, m.combat.time)
	if not t.check(Combat.Mouth.give(m.combat, c, "L"), "a blocked bite can take the board"):
		m.queue_free()
		return
	var state: Dictionary = w.bite_hold
	var pin: PinJoint3D = state.pin
	Combat.Mouth.update(m.combat.mouthfuls, 0.1)
	var a := PhysicsServer3D.pin_joint_get_local_a(pin.get_rid())
	var b := PhysicsServer3D.pin_joint_get_local_b(pin.get_rid())
	t.check(a.is_equal_approx(fang) and b.is_equal_approx(state.lp), "physical pin joins the upper fang to the wood")
	t.check(not w.freeze and w.holder == null, "shield stays dynamic")
	t.check(w.alive[state.cell] and (w.voxel_places()[state.cell] * w.vs).is_equal_approx(state.lp), "bite anchor is a surviving voxel")
	var body := w.global_transform
	h.draw_shift = Vector3(0.01, 0.02, 0.03)
	h.global_basis = Basis(Vector3.UP, 0.4) * h.global_basis
	h.snap_drawing()
	w._process(0.01)
	var tip := h.to_global(fang) + h.draw_shift
	t.check((w.vis.global_transform * b).distance_to(tip) < 0.001, "rotated drawing seats the same voxel on the tooth")
	t.eq(w.global_transform, body, "aligning the drawing does not teleport the shield")
	w.remove_voxels([state.cell])
	Combat.Mouth.update(m.combat.mouthfuls, 1.0 / 120.0)
	t.check(w.alive_count() > 0 and w.bite_hold.is_empty() and m.combat.mouthfuls.is_empty(), "loss of that voxel alone releases the rest")
	t.check(pin.is_queued_for_deletion() and not h.has_meta(Combat.Mouth.CHEW), "pin and jaw state both go away")
	m.queue_free()

func test_release_on_head_loss_and_timeout() -> void:
	for lost in [true, false]:
		var m := _match()
		var c: Fighter = m.me.f
		var dog: Beast = m.spawn_beast({"beast":"cerberus", "pos":Vector3(0,0.1,3), "yaw":PI, "team":1}).f
		var h: VoxelPart = dog.heads[0]
		var w: Weapon = c.weapons.L
		var at := Combat.Mouth.mouth(h)
		w.global_position = at
		dog.strikes[h] = 0.25
		Combat.Mouth.block(w, h, at, m.combat.time)
		m.social._throw(m.me, {}, "L")
		t.eq(m.combat.mouthfuls.size(), 1, "using throw on the blocked shield offers it too")
		h.severed = lost
		Combat.Mouth.update(m.combat.mouthfuls, 0.1 if lost else 1.6)
		t.check(m.combat.mouthfuls.is_empty() and not h.has_meta(Combat.Mouth.CHEW) and w.holder == null, "releases after timeout or loss of the head")
		m.queue_free()

static func design(kind: String) -> Dictionary:
	var d := ForgeLib.empty_design()
	ForgeLib.box(d, 0, 0, 0, 4, 0, 0, "wood", "grip")
	ForgeLib.box(d, 0, 0, 5, 10, 0, 0, "wood", "blunt")
	if kind == "hammer":
		ForgeLib.box(d, -4, 4, 11, 13, -1, 1, "iron", "blunt")
	else:
		ForgeLib.box(d, -2, -2, 11, 15, 0, 0, "iron", "blunt")
		ForgeLib.box(d, 2, 2, 11, 15, 0, 0, "iron", "blunt")
		if kind != "hook":
			ForgeLib.box(d, -2, 2, 11, 11, 0, 0, "iron", "blunt")
		else:
			ForgeLib.box(d, -2, 0, 10, 10, 0, 0, "iron", "blunt")
			ForgeLib.box(d, -2, -2, 9, 9, 0, 0, "iron", "blunt")
		if kind != "fork":
			ForgeLib.box(d, -2, 2, 15, 15, 0, 0, "iron", "blunt")
	return d

func _shape(w: Weapon, q: Vector3i) -> int:
	for s in PhysicsServer3D.body_get_shape_count(w.get_rid()):
		var b := w.box_for_shape(s)
		if not b.is_empty() and q.clamp(b.min, b.max) == q:
			return s
	return -1

func test_real_training_manifolds_preserve_gear() -> void:
	for k in ["hook","fork","eye"]:
		var d := design(k)
		var m := _match(d)
		var tool: Weapon = m.me.f.weapons.R
		var handle := ForgeLib.empty_design()
		ForgeLib.box(handle, 0,0,0,5,0,0,"wood","grip")
		if k == "eye":
			handle.prop = "plank"
		var grip := m.spawn_loose_weapon(handle, Vector3.ZERO)
		var tilt := Basis(Vector3.FORWARD, 0.4)
		tool.global_transform = Transform3D(tilt, Vector3(0,1.3,0))
		grip.global_transform = Transform3D(tilt * Basis(Vector3.RIGHT, PI/2), tool.to_global(Vector3(1,13,-2) * tool.vs))
		var p := tool.to_global(Vector3(1.5,13,0) * tool.vs)
		var mass := tool.mass
		var old_vox := tool.alive.duplicate()
		var si := _shape(tool, Vector3i(2,13,0))
		var sj := _shape(grip, Vector3i(0,2,0))
		m.combat.pending = [[tool,grip,si,sj,p,0.2]]
		m.combat.process_contacts(0.01)
		var actions := m.combat.forge_contacts
		if not t.check(actions != null and actions.held.has(grip), k + " retained a real loose handle"):
			m.queue_free()
			continue
		t.eq(actions.held[grip].kind, k, k + " classified from geometry")
		# Isolate only the new impulse. Godot publishes velocities on
		# the next physics frame. No floor, gravity or other collisions.
		m.combat.set_physics_process(false)
		grip.collision_layer = 0
		grip.collision_mask = 0
		grip.gravity_scale = 0.0
		tool.linear_velocity = Vector3.RIGHT * 1.0
		actions.update(1.0/120.0)
		for frame in 2:
			await get_tree().physics_frame
		t.check(grip.linear_velocity.x > 0.01, k + " moved the actual loose object")
		t.check(tool.mass == mass and tool.alive == old_vox and tool.vox == d.voxels, k + " no design, mass, or damage change")
		tool.remove_voxels([0])
		actions.update(0.01)
		t.check(actions.held.is_empty(), "a chip releases the grip")
		m.queue_free()

func test_wide_face_strikes_two_different_objects_once_per_swing() -> void:
	var m := _match(design("hammer"))
	var tool: Weapon = m.me.f.weapons.R
	var objects := []
	var mass := tool.mass
	tool.linear_velocity = Vector3.BACK * 4.0
	for x in [-3,3]:
		var p := tool.to_global(Vector3(x,12,1.5)*tool.vs)
		var item := m.spawn_loose_weapon(MapProps.design("plank"), p)
		item.collision_layer = 0
		item.collision_mask = 0
		item.gravity_scale = 0.0
		objects.append(item)
		var si := _shape(tool, Vector3i(x,12,1))
		m.combat.pending.append([tool,item,si,0,p,0.35])
		m.combat.pending.append([tool,item,si,0,p,0.35])
	m.combat.process_contacts(0.01)
	for frame in 2:
		await get_tree().physics_frame
	t.check(objects.all(func(w):return w.has_meta(Combat.ForgeContacts.SWEEP) and w.linear_velocity.z > 0.0), "sweep moved both targets")
	t.eq(tool.mass, mass, "hammer retained mass")
	m.queue_free()

func test_shape_experiment_excludes_nontraining() -> void:
	var m := Match.new()
	add_child(m)
	m.mode = "duel"
	var combat := Combat.new()
	m.add_child(combat)
	t.check(combat.forge_contacts == null, "ordinary bouts have no trial state")
	m.queue_free()

# Let the real physics solver, rather than an injected contact manifold,
# report a narrow shaft crossing the gap and tapping the right tine.
func test_solver_contact_in_fork() -> void:
	var m := _match()
	var a := m.spawn_loose_weapon(design("fork"), Vector3(5.0,1.5,1))
	a.holder = m.me.f
	a.gravity_scale = 0.0
	var handle := ForgeLib.empty_design()
	ForgeLib.box(handle, 0,0,0,8,0,0,"wood","grip")
	var b := m.spawn_loose_weapon(handle, Vector3.ZERO)
	b.global_transform = Transform3D(Basis(Vector3.RIGHT, PI/2), a.to_global(Vector3(0,13,-4)*a.vs))
	b.gravity_scale = 0.0
	b.linear_velocity = Vector3.RIGHT * 0.75
	var seen := false
	for frame in 18:
		await get_tree().physics_frame
		if m.combat.forge_contacts.held.has(b):
			seen = true
			break
	t.check(seen, "Jolt registered the grip and tine without synthetic contacts")
	m.queue_free()

func test_no_guest_bees_or_dropped_handoff() -> void:
	var m := _match()
	var c: Fighter = m.me.f
	var w: Weapon = c.weapons.L
	var at := w.to_global(w.center_of_mass)
	var enemy := _bot(m, 1)
	m.role = "guest"
	m.throwables.bees_on(c,enemy,at,14,w)
	t.check(m.throwables.hives.is_empty() and not w.has_meta(Combat.Swarm.CARGO), "no guest-side hive")
	m.role = "local"
	m.throwables.bees_on(c,enemy,at,14,w)
	var hv: Dictionary = m.throwables.hives[0]
	c.release("L")
	t.check(not Combat.Swarm.land(w, enemy), "dropping the shield is not a return throw")
	m.throwables._bees_update(Combat.Swarm.FLIGHT + 0.10)
	t.check(hv.target == null and not w.has_meta(Combat.Swarm.CARGO), "a missed board disperses its hive")
	m.queue_free()
