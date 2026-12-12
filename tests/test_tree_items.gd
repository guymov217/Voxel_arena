extends Node
## Inventory objects run outside the rigid-body solver. Exercise Items.update
## against the live forest rather than calling Breakable.struck by hand.
const Geometry := preload("res://scripts/game/evolution_arenas.gd")
var t

func _grove(role := "local") -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "arena":"twilight_forest", "role":role, "seed":11, "headless":true,
		"decrees":[], "hazards":[], "training":{"enemy":"none", "respawn":false}})
	m.time = 6.0
	return m

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func test_real_flight_chips_the_near_face_and_keeps_the_pot_effect() -> void:
	var m := _grove()
	var tree := ArenaMap.breakable(m.arena, 0)
	var at := tree.global_position + Vector3.UP * 1.2
	var hits := []
	tree.hit.connect(func(_prop, point, _strength, _dir): hits.append(point))
	m.me.f.teleport(tree.global_position - Vector3.RIGHT * 3.0)
	await _steps(24)
	m.throwables.throw_type(m.me.f, "pot_smoke", at, null, true, 1.0)
	await _steps(42)
	t.eq(hits.size(), 1, "one clay pot chips once")
	t.check(tree.timber.mask != 0 and tree.hp > 0 and tree.hp < tree.hp_max, "the clay chips but cannot fell the tree")
	t.check(m.throwables.has_smoke(), "the smoke pot still releases its contents")
	if not hits.is_empty():
		t.check(hits[0].x < at.x - 0.4, "the smoke starts on the near face")
	t.eq(ArenaMap.breakable(m.arena, 1).timber.mask, 0, "the far tree is intact")

func test_anvil_boulder_and_discus_transfer_different_impacts() -> void:
	var m := _grove()
	var first := ArenaMap.breakable(m.arena, 0)
	var other := ArenaMap.breakable(m.arena, 1)
	var a := first.global_position + Vector3.UP * 1.45
	var b := other.global_position + Vector3.UP * 1.45
	var hits := []
	first.hit.connect(func(_prop, _point, strength, _dir): hits.append(strength))
	await _steps(2)
	var anvil := m.items.spawn("pot_anvil", a - Vector3.RIGHT * 1.3, Vector3.RIGHT * 7.0)
	var disc := m.items.spawn("pot_discus", b - Vector3.RIGHT * 1.3, Vector3.RIGHT * 18.0)
	await _steps(19)
	t.check(disc.bounced and disc.vel.x < 0.0, "the discus rebounds from the face")
	t.check(first.hp > 0 and first.hp < other.hp and other.hp < other.hp_max, "more wood comes off under the anvil")
	await _steps(75)
	t.eq(hits.size(), 1, "the anvil sliding down cannot repeatedly carve the same trunk")
	t.check(anvil.grounded and anvil.p.x < a.x, "the anvil stays on this side")
	m.items.spawn("boulder", a - Vector3.RIGHT * 1.3, Vector3.RIGHT * 15.0)
	await _steps(18)
	t.eq(hits.size(), 2, "a giant's stone also hits the exposed face")
	t.eq(first.hp, 0.0, "separate heavy hits sever the weakened section")

func test_explosions_strike_wood_once_with_falloff() -> void:
	var m := _grove()
	var first := ArenaMap.breakable(m.arena, 0)
	var other := ArenaMap.breakable(m.arena, 1)
	var hits := []
	first.hit.connect(func(_prop, _point, strength, _dir): hits.append(strength))
	other.hit.connect(func(_prop, _point, strength, _dir): hits.append(strength))
	await _steps(2)
	var a := first.global_position + Vector3.UP * 1.2
	var b := other.global_position + Vector3.UP * 1.2
	m.items.spawn("pot_thunder", a - Vector3.RIGHT * 2.0, Vector3.RIGHT * 14.0)
	await _steps(24)
	t.eq(hits.size(), 1, "the direct impact and the blast count once")
	m.throwables.explode("pot_thunder", b - Vector3.RIGHT * 1.7)
	t.eq(hits.size(), 2, "a nearby blast reaches the second trunk")
	if hits.size() == 2:
		t.check(hits[0] > hits[1] and hits[1] >= Breakable.J_MIN, "falloff changes the impulse")
	m.throwables.explode("pot_thunder", b - Vector3.RIGHT * 4.5)
	t.eq(hits.size(), 2, "out of range leaves the tree alone")
	Geometry._solid(m.items.forest_cover, b + Vector3.RIGHT, Vector3(0.3, 1.5, 1.0))
	await _steps(2)
	m.throwables.explode("pot_thunder", b + Vector3.RIGHT * 1.7)
	t.eq(hits.size(), 2, "nearby solid cover intercepts the blast before it reaches the wood")

func test_a_miss_soft_food_and_fixed_cover() -> void:
	var m := _grove()
	var tree := ArenaMap.breakable(m.arena, 0)
	var at := tree.global_position + Vector3.UP * 1.2
	var fixed: Vector3 = Geometry.FOREST_FIXED[0] + Vector3.UP * 1.2
	await _steps(2)
	var miss := m.items.spawn("rock", at + Vector3(-1.7, 0, 1.2), Vector3.RIGHT * 14.0)
	var tomato := m.items.spawn("tomato", at - Vector3.RIGHT * 1.5, Vector3.RIGHT * 14.0)
	var blocked := m.items.spawn("boulder", fixed - Vector3.RIGHT * 1.5, Vector3.RIGHT * 14.0)
	await _steps(24)
	t.check(m.items.list.has(miss) and miss.p.x > at.x, "a miss flies on")
	t.check(not m.items.list.has(tomato) and not m.items.list.has(blocked), "both soft food and stone meet solid cover")
	t.eq(tree.timber.mask, 0, "soft food cannot cut the trunk")
	m.items.spawn("rock", at - Vector3.RIGHT * 1.5, Vector3.RIGHT * 14.0)
	await _steps(16)
	t.check(tree.hp < tree.hp_max, "a fast rock does knock off wood")

func test_first_contact_wins_and_the_guest_never_carves() -> void:
	var m := _grove()
	var tree := ArenaMap.breakable(m.arena, 0)
	var at := tree.global_position
	var me: Fighter = m.me.f
	me.teleport(at - Vector3.RIGHT * 1.6)
	await _steps(20)
	var hp := me.total_hp()
	m.items.spawn("rock", me.torso.global_position - Vector3.RIGHT * 1.0, Vector3.RIGHT * 15.0)
	await _steps(24)
	t.check(me.total_hp() < hp and tree.timber.mask == 0, "a fighter encountered first takes the hit")
	me.teleport(at + Vector3.RIGHT * 0.74)
	await _steps(20)
	hp = me.total_hp()
	m.items.spawn("pot_arrow", Vector3(at.x - 1.0, me.torso.global_position.y, at.z), Vector3.RIGHT * 36.0)
	await _steps(16)
	t.eq(me.total_hp(), hp, "a stopped projectile cannot retarget someone behind cover")
	m.queue_free()
	await _steps(2)
	var guest := _grove("guest")
	var copy := ArenaMap.breakable(guest.arena, 0)
	t.check(guest.items.forest_cover == null, "guests replay the host's map state")
	guest.throwables.explode("pot_thunder", copy.global_position + Vector3(0.7, 1.2, 0))
	t.eq(copy.timber.mask, 0, "guest-side effects cannot carve wood")

func test_even_after_the_fall_both_stump_and_log_stop_items() -> void:
	var m := _grove()
	var tree := ArenaMap.breakable(m.arena, 0)
	var timber = tree.timber
	var base := tree.global_position
	m.me.f.teleport(base - Vector3.RIGHT * 3.0)
	await _steps(3)
	for i in 2:
		m.items.spawn("pot_anvil", base + Vector3(-1.3, 1.15, 0.0), Vector3.RIGHT * 8.0)
		await _steps(30)
	await _steps(630)
	if not t.check(is_instance_valid(timber.log) and timber.log.freeze, "two heavy hits leave a settled trunk"):
		return
	var old_mask: int = timber.mask
	var axis: Vector3 = timber.log.global_basis.y
	var across := axis.cross(Vector3.UP).normalized()
	var log_hit := m.items.spawn("rock", timber.log.global_position - across * 1.4, across * 15.0)
	var stump_hit := m.items.spawn("rock", base + Vector3(0, 0.48, 1.4), Vector3.FORWARD * 15.0)
	var food := m.items.spawn("bread", base + Vector3(0, 0.55, -1.4), Vector3.BACK * 15.0)
	await _steps(24)
	t.check(not m.items.list.has(log_hit) and not m.items.list.has(stump_hit), "the fallen log and stump still stop flying stones")
	t.check(m.items.list.has(food) and food.p.z < base.z, "bread stops on this side and can still be eaten")
	t.eq(timber.mask, old_mask, "neither starts another fall")
