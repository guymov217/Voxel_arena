extends Node
## What a man throws, and how fast it leaves his hand (the owner: "make sure the player's strength counts in his throw, and that it is harder for him to throw a very heavy weapon than a light spear"). The
## speed of a throw was the arm's drive less what the weapon's mass takes of it, the same for a weak arm and a strong one; a war hammer (9 kg) left an untrained man's hand at 11 m/s and landed with the most
## a throw can (90), where a spear landed with 35. The weapon's weight against the arm's strength (Fighter.carry_share, the share of it the arm bears) takes its part of the speed now, as it does of a swing.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## The speed a weapon leaves a man of `strength` at full power, m/s, and the mass of it: [v, mass].
func _throw(weapon: String, strength: float) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": weapon, "off": ""}, "mods": {"strength": strength}})
	await _steps(20)
	var f: Fighter = m.me.f
	f.stamina = 100.0
	var w: Weapon = f.throw_weapon("R", null, 1.0, Vector3(0, 0, 1))
	var out := [w.linear_velocity.length(), w.mass] if w != null else [-1.0, 0.0]
	m.queue_free()
	await _steps(2)
	return out

func test_a_heavy_weapon_leaves_the_hand_much_slower_than_a_light_spear() -> void:
	var sp: Array = await _throw("spear", 1.0)
	var wh: Array = await _throw("warhammer", 1.0)
	t.check(float(sp[0]) > 20.0 and float(wh[0]) > 0.0 and float(wh[0]) < 0.4 * float(sp[0]), "an untrained man: a spear at %.1f m/s, a war hammer (%.1f kg) at %.1f" % [sp[0], wh[1], wh[0]])

func test_the_strength_of_the_arm_counts_in_the_throw_of_a_heavy_weapon() -> void:
	var weak: Array = await _throw("warhammer", 1.0)
	var strong: Array = await _throw("warhammer", 1.87)
	t.check(float(strong[0]) > 1.8 * float(weak[0]), "the war hammer from a man at the trainer's most (%.1f m/s) against an untrained one (%.1f)" % [strong[0], weak[0]])

func test_the_weight_against_the_arm_takes_a_share_of_the_speed_and_a_light_weapon_none() -> void:
	var on_h: Array = await _throw("warhammer", 1.0)
	var on_s: Array = await _throw("spear", 1.0)
	Fighter.throw_burden_on = false
	var off_h: Array = await _throw("warhammer", 1.0)
	var off_s: Array = await _throw("spear", 1.0)
	Fighter.throw_burden_on = true
	t.check(float(on_h[0]) < 0.85 * float(off_h[0]), "the war hammer's throw is slower for what the arm cannot bear of it (%.1f against %.1f m/s)" % [on_h[0], off_h[0]])
	t.check(absf(float(on_s[0]) - float(off_s[0])) < 0.02 * float(off_s[0]), "a spear's is as it was (%.1f against %.1f)" % [on_s[0], off_s[0]])

func test_a_throw_of_a_very_heavy_weapon_by_an_untrained_man_does_not_land_with_the_most_there_is() -> void:
	var wh: Array = await _throw("warhammer", 1.0)
	var J: float = Combat.throw_impact(wh[1], wh[0])
	t.check(J < 85.0, "it lands with %.0f (the most a throw has is 90)" % J)

func test_launch_cap_preserves_charge_and_aim() -> void:
	var f := Fighter.new()
	f.mods = {"strength": 3.0}
	f.stamina = 100.0
	var at := Vector3(0, 0, 10)
	var full := f.launch_velocity(Vector3.ZERO, at, 1.0, 1.0)
	var half := f.launch_velocity(Vector3.ZERO, at, 1.0, 0.5)
	t.check(is_equal_approx(full.length(), 38.0), "a fully charged throw respects the speed cap")
	t.check(half.is_equal_approx(full * 0.65), "half charge scales speed without changing aim at the cap")
	f.free()
