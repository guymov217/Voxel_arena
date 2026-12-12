extends Node
## Exercise the real solver. Animation time and standing inside the warning
## are deliberately insufficient to score a hit.
const Wood := preload("res://scripts/game/forest_wood.gd")
const Terrain := preload("res://scripts/game/evolution_terrain.gd")
var t

func _grove(draw := false) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "arena":"twilight_forest", "seed":11, "headless":not draw,
		"decrees":[], "hazards":[], "training":{"enemy":"none", "respawn":false, "immortal":false}})
	m.time = 6.0
	return m

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ray(m: Match, from: Vector3, to: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD)
	return m.arena.get_world_3d().direct_space_state.intersect_ray(ray)

func test_each_blow_removes_wood_and_collision_only_where_struck() -> void:
	var m := _grove(true)
	var b := ArenaMap.breakable(m.arena, 0)
	var other := ArenaMap.breakable(m.arena, 1)
	var tree = b.timber
	var at := b.global_position + Wood.center(21)
	var v := Vector3.RIGHT
	await _frames(3)
	var before := _ray(m, at - v, at + v)
	t.check(not b.struck(at, 6.0, v) and tree.mask == 0, "a brush leaves the intact model")
	b.struck(at, 14.0, v)
	await _frames(2)
	var after := _ray(m, at - v, at + v)
	t.eq(tree.mask, 1 << 21, "the struck section came loose")
	t.check(not b.visual.has_node("Cell_21") and b.visual.has_node("Cell_22"), "the opening exposes the core")
	t.check(before.get("collider") == b and after.get("collider") == b and after.position.x > before.position.x + 0.2, "ray reaches the exposed solid wood behind the missing cell")
	t.check(other.visual.has_node("TrunkAndCanopy") and other.timber.mask == 0, "the second tree keeps its original drawing")
	var hp := b.hp
	b.struck(at, 14.0, v)
	await _frames(2)
	t.check(tree.mask != 1 << 21 and b.hp < hp and not b.broken, "the next hit takes another piece")
	t.eq(tree.find_children("*", "RigidBody3D", false, false).size(), 2, "two detached physical pieces")
	m.queue_free()
	await _frames(2)

func test_staggered_chips_can_sever_the_joint_between_rings() -> void:
	var m := _grove()
	var b := ArenaMap.breakable(m.arena, 0)
	var base := b.global_position
	for id in [18, 21, 24, 29, 32, 35]:
		b.struck(base + Wood.center(id), 9.0, Vector3.RIGHT)
	t.check(b.hp > 0.0 and b.timber.log == null, "three shared faces still support the next ring")
	b.struck(base + Wood.center(19), 9.0, Vector3.RIGHT)
	t.check(b.hp == 0.0 and b.timber.band == 2, "two shared faces leave a hinge at the weakened joint")
	t.eq(m._evolution_terrain.event.get("phase"), "warn", "the staggered fracture warns before release")
	m.queue_free()
	await _frames(2)

func test_early_hit_releases_a_real_log_without_arming_a_hazard() -> void:
	var m := _grove()
	m.time = 1.0
	var prop := ArenaMap.breakable(m.arena, 0)
	var tree = prop.timber
	var at := prop.global_position
	var dir := Vector3(0.8, 0, 0.6)
	m.me.f.teleport(at - dir * 2)
	prop.struck(at + Vector3.UP * 0.6, 140.0, dir)
	var area = m._evolution_terrain
	t.check(area.event.is_empty() and area._falling.is_empty(), "opening grace")
	await _frames(45)
	var spin: float = tree.log.angular_velocity.length()
	t.check(tree.log.global_basis.y.dot(dir) > 0.15 and not tree.log.freeze, "the trunk tips along a diagonal blow")
	await _frames(55)
	t.check(tree.log.angular_velocity.length() > spin * 1.4, "gravity accelerates the trunk about its heel")
	await _frames(450)
	t.check(tree.log.freeze and tree.log.global_position.y < 0.65, "the shaft stays on the ground")
	t.check(tree.log.global_basis.y.dot(dir) > 0.95, "the tree falls along the diagonal")
	t.check(m._map_obs.size() > 8, "bots route around the settled shaft")
	t.check(_ray(m, tree.log.global_position + Vector3.UP * 5.0, tree.log.global_position - Vector3.UP).get("collider") == tree.log, "settled wood has solid cover")
	m.queue_free()
	await _frames(2)

func test_actual_contact_after_the_warning_hurts_once_and_a_dodge_is_safe() -> void:
	var masses := []
	for h in [0.52, 1.82, 1.0]:
		var m := _grove()
		var prop := ArenaMap.breakable(m.arena, 0)
		var tree = prop.timber
		var base := prop.global_position
		var f: Fighter = m.me.f
		f.teleport(base + Vector3.RIGHT * 3.25)
		await _frames(40)
		var point := base + Vector3(-0.27, h, 0.23)
		for strength in [16, 28, 27, 31]:
			prop.struck(point, strength, Vector3.RIGHT)
			await _frames(9)
		var area = m._evolution_terrain
		t.check(area.event.get("phase") == "warn" and tree.log == null, "the tree creaks before it detaches")
		await _frames(190)
		t.check(is_instance_valid(tree.log) and f.blood == 100.0 and f.vitality() == 1.0, "standing in the lane while the crown is overhead does not hurt")
		if h == 1.0:
			f.teleport(base + Vector3(3.25, 0, 2.3))
		var down := false
		for i in 145:
			await get_tree().physics_frame
			down = down or f.state == "down"
		var loss := (100.0 - f.blood) / 100.0
		t.check(is_equal_approx(1.0 - f.vitality(), loss) and f.court_vitality_loss == 0.0, "health bar and blood agree without a second debit")
		t.eq(down, h != 1.0, "a solid impact knocks the fighter down, a dodge does not")
		if h == 1.0:
			t.eq(loss, 0.0, "dodging the actual trunk avoids all damage")
		else:
			t.check(loss > 0.30 and loss <= Terrain.TIMBER_MAX, "the heavy shaft causes one bounded hit after the old timer expired")
			masses.append(tree.log.mass)
		await _frames(245)
		t.eq((100.0 - f.blood) / 100.0, loss, "additional contacts and settled wood cannot score another hit")
		t.check(f.state != "down", "no repeated knockdown")
		print("FOREST cut=%.2f mass=%.1f loss=%.4f" % [h, tree.log.mass, loss])
		m.queue_free()
		await _frames(2)
	t.check(masses[0] >= 380.0 and masses[1] >= 229.0 and masses[0] > masses[1], "a lower cut releases more mass")
	t.check(Terrain.timber_loss(masses[0], 4.0) > Terrain.timber_loss(masses[1], 4.0), "at equal speed heavier wood hits harder")
	t.check(Terrain.timber_loss(masses[1], 6.0) > Terrain.timber_loss(masses[1], 4.0), "speed matters independently of mass")

func test_a_falling_tree_can_hit_a_beast_and_a_guest_receives_the_same_loss() -> void:
	var m := _grove()
	var b := ArenaMap.breakable(m.arena, 0)
	var base := b.global_position
	m.me.f.teleport(base + Vector3(0, 0, -3.0))
	var victim = m.spawn_beast({"beast":"bull", "team":1, "pos":base + Vector3(3.1, 0.1, 0), "yaw":PI})
	victim.training = "still"
	await _frames(120)
	b.struck(base + Vector3(-0.26, 0.7, 0), 140, Vector3.RIGHT)
	await _frames(395)
	var loss: float = (100.0 - victim.f.blood) / 100.0
	t.check(loss > 0.0 and loss <= Terrain.TIMBER_MAX, "falling wood made actual contact with a grounded beast")
	t.eq(m.me.f.blood, 100.0, "a nearby fighter out of the path is safe")
	var packet: Dictionary = bytes_to_var(var_to_bytes(m._evolution_terrain.packet()))
	var guest := Match.new()
	add_child(guest)
	guest.setup({"mode":"training", "arena":"twilight_forest", "role":"guest", "seed":11, "headless":true,
		"decrees":[], "hazards":[], "training":{"enemy":"none"}})
	guest.set_physics_process(false)
	var remote = guest.spawn_beast({"id":victim.id, "beast":"bull", "team":1, "pos":Vector3(4, 0.1, 0), "yaw":PI})
	guest.guest_message("mapb", packet)
	guest.guest_message("mapb", packet)
	t.eq(remote.f.blood, 100.0, "a terrain message never simulates a second impact")
	var snapshot: Array = bytes_to_var(var_to_bytes(m.snapshot()))
	guest.apply_snapshot(snapshot)
	guest.apply_snapshot(snapshot)
	t.check(absf(remote.f.blood - victim.f.blood) <= 0.051, "the regular absolute health snapshot includes the hit exactly once")
	t.check(absf(remote.f.vitality() - victim.f.vitality()) < 0.001, "host and guest share the same remaining life")
	guest.queue_free()
	m.queue_free()
	await _frames(2)
