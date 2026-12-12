extends Node
## A pending contact records the bodies, but a fighter can leave the arena
## before Combat consumes it. The remaining contacts must still run.

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _item(w: TestWorld) -> Weapon:
	var item := Weapon.new()
	w.add_child(item)
	item.setup(Data.preset("mace").duplicate(true))
	w.combat.vel[item.get_instance_id()] = [Vector3.RIGHT * 9.0, Vector3.ZERO]
	return item

func _target(w: TestWorld) -> VoxelPart:
	return w.fighter(Vector3.UP, 0.0, {"main": "", "off": "", "armor": []}).torso

func test_a_queued_contact_loses_its_holder_before_the_physics_step() -> void:
	var w := _world()
	var target := _target(w)
	var former := Fighter.new()
	var item := _item(w)
	item.set_held_by(former)
	w.combat.pending.append([item, target, 0, 0, target.global_position, 12.0])
	var hits := []
	w.combat.hit.connect(func(hit): hits.append(hit))
	former.free()
	w.combat._physics_process(1.0 / 120.0)
	t.check(hits.is_empty() and w.combat.cool.is_empty(), "an orphaned item cannot swing or spend a cooldown")
	t.check(is_same(item.holder, null), "a vanished holder is exposed as an empty hand")

func test_a_throw_outlives_its_thrower_in_the_same_batch() -> void:
	var w := _world()
	var target := _target(w)
	var former := Fighter.new()
	var loose := _item(w)
	var thrown := _item(w)
	loose.set_held_by(former)
	thrown.thrower = former
	thrown.thrown_t = 0.8
	for item in [loose, thrown]:
		w.combat.pending.append([item, target, 0, 0, target.global_position, 12.0])
	former.free()
	var hits := w.combat.process_contacts(0.0)
	if t.eq(hits.size(), 1, "only the item already in flight still lands"):
		t.check(hits[0].thrown and hits[0].weapon == thrown, "the airborne item is still a throw")
		t.check(is_same(hits[0].attacker, null), "a removed fighter receives no hit credit")

func test_a_clash_survives_the_other_holders_removal() -> void:
	var w := _world()
	var a := _item(w)
	var b := _item(w)
	var boss := Fighter.new()
	add_child(boss)
	boss.boss_phase = 1
	boss.team = 1
	a.set_held_by(boss)
	var former := Fighter.new()
	former.team = 2
	b.set_held_by(former)
	var clashes := []
	w.combat.clang.connect(func(info): clashes.append(info))
	w.combat.pending.append([a, b, 0, 0, Vector3.ZERO, 5.0])
	former.free()
	w.combat.process_contacts(0.0)
	t.eq(clashes.size(), 1, "the objects still make a sound")
	t.eq(boss.boss_contact, 0, "the departed fighter cannot count as a parry")
	var other := Fighter.new()
	add_child(other)
	other.team = 2
	b.set_held_by(other)
	w.combat.pending.append([a, b, 0, 0, Vector3.ZERO, 5.0])
	w.combat.process_contacts(0.0)
	t.eq(boss.boss_contact, 1, "a new holder can parry normally")

func _arena() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 13, "decrees": [], "hazards": []})
	return m

func test_cancelled_staging_removes_the_loadout_along_with_the_fighter() -> void:
	var m := _arena()
	var existing := m.get_children().filter(func(obj): return obj is Weapon)
	m.over = true
	var spec := m.enemy_spec({"e": "recruit"}, 0, 1)
	spec.loadout = {"main": "gladius", "off": "", "armor": []}
	var e = await m.spawn_fighter_staged(spec)
	t.check(e == null, "the staged fighter was cancelled")
	await get_tree().process_frame
	var remaining := m.get_children().filter(func(obj): return obj is Weapon)
	t.eq(remaining, existing, "a cancelled build leaves no detached equipment in the arena")

func test_despawn_removes_stowed_gear_but_keeps_dropped_gear() -> void:
	var m := _arena()
	var spec := m.enemy_spec({"e": "recruit"}, 0, 1)
	spec.loadout = {"main": "gladius", "off": "dagger", "armor": []}
	var e = m.spawn_fighter(spec)
	var stowed: Weapon = e.f.weapons.R
	t.check(e.f.stow("R"), "one hand is stowed")
	var dropped: Weapon = e.f.release("L")
	t.check(is_instance_valid(dropped), "the other item has already dropped")
	m._remove_entity(e)
	await get_tree().process_frame
	t.check(not is_instance_valid(stowed), "stowed equipment is gone")
	t.check(is_instance_valid(dropped) and dropped.holder == null, "loose items remain available")

func test_contact_with_a_shape_already_broken_in_this_step() -> void:
	var w := _world()
	var item := _item(w)
	var last := PhysicsServer3D.body_get_shape_count(item.get_rid()) - 1
	var piece := item.box_for_shape(last)
	if not t.check(not piece.is_empty(), "the last shape initially has a contact box"):
		return
	item._drop_box(piece)
	t.eq(item.box_for_shape(last), {}, "a queued contact no longer has a box after its shape is gone")
	t.eq(item.box_for_shape(-1), {}, "a missing shape never reaches shape_find_owner")

func test_a_giant_hammer_keeps_body_contact_and_cannot_score_the_rebound_twice() -> void:
	var w := _world()
	var giant := w.fighter(Vector3(0, 0, 4), PI, {"main": Data.preset("warhammer").duplicate(true), "off": {}, "armor": []}, {"mods": {"bodyScale": 2.6}})
	var hammer: Weapon = giant.weapons.R
	var target := _target(w)
	var entry := [hammer, target, 0, 0, target.global_position, 60.0]
	w.combat.vel[hammer.get_instance_id()] = [Vector3.RIGHT * 14.0, Vector3.ZERO]
	w.combat.pending.append(entry)
	var hits := w.combat.process_contacts(0.0)
	if not t.eq(hits.size(), 1, "the first blow lands"):
		return
	t.check(hits[0].J > 10.0, "the contact is strong enough to trigger giant follow-through")
	t.check(not hammer.get_collision_exceptions().has(target), "the hammer remains solid against the body")
	t.check(hammer.impact_release_until > giant.time, "the grip yields briefly on impact")
	# A stronger contact on the same swing would normally reset the cooldown.
	w.combat.time += 0.05
	w.combat.vel[hammer.get_instance_id()] = [Vector3.RIGHT * 30.0, Vector3.ZERO]
	w.combat.pending.append([hammer, target, 0, 0, target.global_position, 160.0])
	t.eq(w.combat.process_contacts(0.0).size(), 0, "contact stays solid without counting a second strike")
	giant.release("R")
	t.check(hammer.impact_release_until <= giant.time, "a dropped hammer carries no grip timer")
