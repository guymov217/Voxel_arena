extends RefCounted
## A honey pot can break on the actual surviving shield. Keep one hive:
## its normal sting timers, lifespan, voxel bees and guest snapshots are reused.
const HOLD := 3.0
const FLIGHT := 1.65
const CARGO := &"shield_hive"

# Called only on the honey projectile's existing substeps. The bounding box is
# a broad phase only. An opening punched through the board still lets a pot pass.
static func intercept(chars: Array, source, p: Vector3, radius: float):
	for c in chars:
		if not is_instance_valid(c) or c == source or not c.alive or c is Beast:
			continue
		for hand in ["L", "R"]:
			var w: Weapon = c.weapons.get(hand)
			if not is_instance_valid(w) or not w.is_shield or w.holder != c or w.has_meta(CARGO):
				continue
			var q := w.to_local(p)
			if not w.local_box().grow(radius + w.vs * 0.5).has_point(q):
				continue
			var r := radius / w.vs
			var cell := q / w.vs
			for i in w.vox.size():
				if not w.alive[i]:
					continue
				var v: Array = w.vox[i]
				var gap := ((Vector3(v[0], v[1], v[2]) - cell).abs() - Vector3.ONE * 0.5).max(Vector3.ZERO)
				if gap.length_squared() <= r * r:
					return {"char": c, "part": w}
	return null

static func catch_pot(hive: Dictionary, w: Weapon) -> void:
	hive.shield = w
	hive.flight = 0.0
	hive.last = w.global_transform * w.center_of_mass
	hive.striker = w.holder
	w.set_meta(CARGO, hive)

static func detach(hive: Dictionary) -> void:
	var w = hive.get("shield")
	if is_instance_valid(w) and w.has_meta(CARGO) and is_same(w.get_meta(CARGO), hive):
		w.remove_meta(CARGO)
	hive.erase("shield")
	hive.erase("striker")

# The actual moving weapon has to meet the flying shield. One bat per
# flight, redirect existing speed only; never enhance the shield's impact.
static func bat(w: Weapon, bat_: Weapon, at: Vector3) -> bool:
	if not w.has_meta(CARGO) or w.holder != null or w.thrown_t <= 0.0 or not is_instance_valid(bat_.holder):
		return false
	var hv: Dictionary = w.get_meta(CARGO)
	if hv.has("batted") or bat_.holder == w.thrower or not bat_.holder.alive:
		return false
	var v := bat_.velocity_at(at)
	var speed := w.linear_velocity.length()
	if v.length() < 2.0 or speed < 1.2:
		return false
	hv.batted = true
	hv.striker = bat_.holder
	w.linear_velocity = v.normalized() * minf(speed, 13.0)
	return true

# Resolve an actual body contact, never an auto-aim radius. A drop is
# not a throw. A ricochet cannot be used to put bees on a teammate.
static func land(w: Weapon, c) -> bool:
	if not w.has_meta(CARGO) or w.holder != null or w.thrown_t <= 0.0 or not is_instance_valid(c) or not c.alive:
		return false
	var hv: Dictionary = w.get_meta(CARGO)
	var striker = hv.striker
	if not is_instance_valid(striker) or striker == c or striker.team == c.team or c.get("untouchable"):
		return false
	hv.target = c
	hv.owner = striker
	detach(hv)
	return true

# Keep the cloud on the *moving* board even if it flies faster than bees
# normally travel. Holding too long risks the original sting; a missed
# throw or a dropped board takes the bees away with it, then they disperse.
static func ride(hv: Dictionary, dt: float) -> bool:
	var w = hv.shield
	if not is_instance_valid(w) or w.is_queued_for_deletion() or not w.visible or w.alive_count() == 0:
		detach(hv)
		return false
	if w.holder != hv.target:
		hv.flight += dt
	if hv.flight > FLIGHT or hv.t > HOLD + FLIGHT or (w.holder != null and hv.flight > 0.0):
		detach(hv)
		hv.target = null
		return false
	if w.holder != null and hv.t > HOLD:
		detach(hv)
		return false
	var at: Vector3 = w.global_transform * w.center_of_mass
	for bee in hv.bees:
		if not bee.on:
			continue
		bee.ph += 7.0 * dt
		var a: float = bee.ph
		var goal := at + Vector3(cos(a) * 0.28, sin(1.7 * a) * 0.23, sin(a) * 0.28)
		bee.p += at - hv.last
		bee.v = (goal - bee.p).limit_length(0.42) * 9.0
		bee.p += bee.v * dt
	hv.last = at
	return true
