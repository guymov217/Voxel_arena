extends RefCounted
## A real shield block during a snap primes a brief opportunity. A shield
## never changes hands here unless its owner explicitly lets go.
const OFFER := &"cerberus_block"
const CHEW := &"cerberus_chew"
const WINDOW := 0.46
const DURATION := 1.55

static func mouth(h: VoxelPart) -> Vector3:
	return h.global_transform * Vector3(0.0, -0.23 * h.half_ext.y, h.half_ext.z)

static func _usable(h: VoxelPart) -> bool:
	if not is_instance_valid(h) or h.severed or h.hanging or not h.can_bite():
		return false
	var dog = h.fighter
	return is_instance_valid(dog) and dog is Beast and dog.species == "cerberus" and dog.alive and dog.down_t <= 0.0 and dog.heads.has(h) and dog.part_ok(h, 0.15)

static func block(w: Weapon, h: VoxelPart, pos: Vector3, clock: float) -> void:
	if w.holder == null or not _usable(h) or h.has_meta(CHEW):
		return
	var dog: Beast = h.fighter
	if not dog.strikes_with(h) or dog.wind.get(h, 0.0) > 0.0 or dog.team == w.holder.team:
		return
	# A shield grazing the back of the neck is not a bite.
	if h.to_local(pos).z < -0.08 * h.half_ext.z:
		return
	w.set_meta(OFFER, {"head":h, "by":w.holder, "until":clock + WINDOW, "lp":w.to_local(pos)})

static func give(combat, actor: Fighter, hand: String) -> bool:
	var w: Weapon = actor.weapons.get(hand)
	if not is_instance_valid(w) or not w.is_shield or not w.has_meta(OFFER) or not actor.alive or not combat.enabled:
		return false
	var offer: Dictionary = w.get_meta(OFFER)
	w.remove_meta(OFFER)
	if w.holder != actor or not is_instance_valid(offer.by) or offer.by != actor or offer.until < combat.time or not is_instance_valid(offer.head) or not _usable(offer.head):
		return false
	var h: VoxelPart = offer.head
	var dog: Beast = h.fighter
	if h.has_meta(CHEW) or w.to_global(offer.lp).distance_to(mouth(h)) > maxf(0.55, h.half_ext.length() * 1.35):
		return false
	if actor.release(hand) != w:
		return false
	# Use the ordinary release path so the existing loose-weapon snapshots
	# carry this exact board to guests. No joint to the player's hand.
	w.thrower = null
	w.thrown_t = 0.0
	w.direct_flight = 0.0
	dog._cancel_wind(h)
	h.set_meta(CHEW, 0.0)
	combat.mouthfuls.append({"shield":w, "head":h, "second":null, "t":0.0, "lp":offer.lp})
	return true

static func _forget(state: Dictionary) -> void:
	for h in [state.head, state.second]:
		if is_instance_valid(h):
			h.remove_meta(CHEW)

# A friend may knock it free, and a strong hit on the busy head works too.
# The physics solver has already supplied the bat's impulse.
static func struck(active: Array, target, bat: Weapon, impulse: float) -> void:
	if impulse < 2.0 or bat.holder == null:
		return
	for state in active:
		if target == state.shield or target == state.head or target == state.second:
			_forget(state)
			active.erase(state)
			return

static func update(active: Array, dt: float) -> void:
	for state in active.duplicate():
		var w = state.shield
		var h = state.head
		state.t += dt
		if not is_instance_valid(w) or w.is_queued_for_deletion() or w.holder != null or w.freeze or w.stuck != null or w.alive_count() == 0 or not is_instance_valid(h) or not _usable(h) or state.t >= DURATION:
			_forget(state)
			active.erase(state)
			continue
		var dog: Beast = h.fighter
		var aim := mouth(h)
		var anchor: Vector3 = w.to_global(state.lp)
		if aim.distance_to(anchor) > maxf(0.8, h.half_ext.length() * 1.65):
			_forget(state)
			active.erase(state)
			continue
		# The adjacent head may take the opposite rim once, only if within
		# reach. Never pull in a head already committed to another attack.
		if state.t >= 0.34 and state.t - dt < 0.34:
			var box: AABB = w.local_box().grow(0.24 * dog.S)
			for other in dog.heads:
				if other != h and _usable(other) and not other.has_meta(CHEW) and not dog.strikes.has(other) and box.has_point(w.to_local(mouth(other))):
					state.second = other
					break
		var phase := float(state.t) * 15.0
		h.set_meta(CHEW, phase)
		dog.strike_cool[h] = maxf(dog.strike_cool.get(h, 0.0), 0.12)
		var second = state.second
		if is_instance_valid(second):
			if _usable(second) and w.local_box().grow(0.43 * dog.S).has_point(w.to_local(mouth(second))):
				second.set_meta(CHEW, phase + PI)
				dog.strike_cool[second] = maxf(dog.strike_cool.get(second, 0.0), 0.12)
				aim += (mouth(second) - aim).limit_length(0.15)
			else:
				second.remove_meta(CHEW)
				state.second = null
		# Bounded spring on the loose board. Keep collision, gravity and
		# voxel damage live. Moving out of reach breaks the hold immediately.
		aim += h.global_basis.x * sin(phase) * 0.14 + h.global_basis.z * 0.04
		var v: Vector3 = h.linear_velocity + (aim - anchor).limit_length(0.4) * 18.0
		var dv: Vector3 = (v - w.linear_velocity).limit_length(5.0)
		w.apply_central_impulse(dv * w.mass * minf(1.0, dt * 24.0))
