extends Node
## A heavy weapon costs breath to move about (the owner, on what a weapon's weight does: "the heavier it is the harder to lift and to swing", option B: the price of the swing in breath goes with
## the weapon's weight). Two men are given the very same strokes, the hand sent across the pane and back four times a second with the button down, one with a dagger and one with a war hammer:
## the hammer's man is winded in the time it takes the dagger's to hardly notice (Fighter.WEIGHT_BREATH_HAND and _TIP: the work of the hand and of the blade's turn, each by the kilograms in it).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## One man of `strength` times a man swings `design` for `secs` seconds (the same hand, the same pace for every weapon), and what it costs him: his breath at the end of it, of 100, and
## the weapon's mass.
func _work(design: String, secs: float, strength := 1.0, press := true) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "decrees": [], "hazards": [], "loadout": {"main": design, "off": ""}})
	var me: Fighter = m.me.f
	me.mods.strength = strength
	var n := [0]
	var inp := {"main": {"x": 0.0, "y": 0.3}, "power": false}
	m.me.drive = func(_e):
		n[0] += 1
		inp.main = {"x": 1.0 if (n[0] / 15) % 2 == 0 else -1.0, "y": 0.3}
		inp.power = press
		return inp
	await _steps(60)
	var w: Weapon = me.weapons.R
	var mass: float = w.mass
	var s0: float = me.stamina
	await _steps(int(secs * 120.0))
	var out := {"mass": mass, "used": s0 - me.stamina, "left": me.stamina}
	m.queue_free()
	await get_tree().process_frame
	return out

func test_the_same_strokes_wind_a_man_more_with_a_heavy_weapon_than_with_a_light_one() -> void:
	var light: Dictionary = await _work("dagger", 4.0)
	var mid: Dictionary = await _work("gladius", 4.0)
	var heavy: Dictionary = await _work("warhammer", 4.0)
	print("   dagger %.1f kg: breath down by %.1f; gladius %.1f kg: by %.1f; war hammer %.1f kg: by %.1f (of 100, in four seconds)" % [light.mass, light.used, mid.mass, mid.used, heavy.mass, heavy.used])
	t.check(light.mass < mid.mass and mid.mass < heavy.mass, "the three weigh %.1f, %.1f and %.1f kg" % [light.mass, mid.mass, heavy.mass])
	t.check(heavy.used > 1.5 * light.used + 3.0, "the war hammer's man loses %.1f of his breath and the dagger's %.1f" % [heavy.used, light.used])
	t.check(heavy.used > mid.used and mid.used >= light.used, "and the gladius's man between them (%.1f)" % mid.used)

func test_a_weapon_held_without_the_work_of_a_swing_costs_nothing_whatever_it_weighs() -> void:
	var light: Dictionary = await _work("dagger", 4.0, 1.0, false)
	var heavy: Dictionary = await _work("warhammer", 4.0, 1.0, false)
	t.check(light.used <= 0.5 and heavy.used <= 0.5, "the hand moved with the button up costs no breath, dagger %.1f and war hammer %.1f" % [light.used, heavy.used])
