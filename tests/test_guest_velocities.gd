extends Node
## Combat needs velocities from the step before an impact, even if no contact
## was reported then. A guest plays back the host's impacts instead.

var t

const DT := 1.0 / 120.0

func test_guest_skips_sampling_but_drops_obsolete_entries() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "yard", "role": "guest", "headless": true, "seed": 1, "decrees": [], "hazards": []})
	m.guest_spawn({"id": 21, "kind": "remote", "peer": 1, "name": "Player", "loadout": {"main": "gladius"}, "team": 1, "pos": [0.0, 0.0, 4.0], "yaw": 0.0})
	var c := m.combat
	t.check(not c.enabled and not c.fighters.is_empty(), "a guest has a fighter without local impact resolution")
	var removed := Weapon.new()
	c.loose_weapons.append(removed)
	removed.free()
	c.vel[99] = [Vector3.RIGHT, Vector3.ZERO]
	c._physics_process(DT)
	t.check(c.vel.is_empty(), "no stale samples or new guest samples")
	t.check(c.loose_weapons.is_empty(), "guest loose list pruned even without samples")

func test_host_keeps_previous_step_velocity_and_handles_world_only_hits() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var f := w.fighter(Vector3.UP, 0.0, {"main": "gladius", "off": "", "armor": []})
	var weapon: Weapon = f.weapons.R
	var c := w.combat
	weapon.linear_velocity = Vector3.RIGHT * 5.0
	weapon.angular_velocity = Vector3.UP * 3.0
	c._physics_process(DT)
	var at := weapon.global_transform * weapon.center_of_mass + Vector3.RIGHT
	weapon.linear_velocity = Vector3.ZERO
	weapon.angular_velocity = Vector3.ZERO
	t.check(c.vel.has(f.torso.get_instance_id()), "idle tick still captures body velocity")
	t.check(c._vel_at(weapon, at).is_equal_approx(Vector3(5, 0, -3)), "swing uses saved linear and angular velocities")
	c.world_hits.append([weapon, 0, at, 1.0])
	c._physics_process(DT)
	t.check(c.world_hits.is_empty() and c.cool.has("shatter:%d" % weapon.get_instance_id()), "world-only contacts are processed")
	t.eq(c._vel_at(weapon, at), Vector3.ZERO, "the next sample replaces the previous swing")
	c.prop_hits.append([weapon, 0, at, 1.0, "wood"])
	c._physics_process(DT)
	t.check(c.prop_hits.is_empty() and c.cool.has("prop:%d" % weapon.get_instance_id()), "prop-only contacts are processed")
