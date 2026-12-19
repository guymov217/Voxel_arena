extends Node
## A giant is not bowled over by blows to his legs (user: giants fell to every warhammer blow to the leg, to any hard blow there):
## a blow to a giant's thigh or shin rocks him a quarter as much as it would anywhere else (Fighter.GIANT_LEG_STAGGER), so hard
## blows there one after another hurt the leg and leave him on his feet, where the same blows to his trunk still put him down.

var t

func _giant(kind: String) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.state = "dead"
	var spec: Dictionary = m.enemy_spec({"e": kind, "boss": true}, 0, 1)
	spec.pos = Vector3(0, 0.1, 3)
	var e = m.spawn_fighter(spec)
	e.erase("bot")
	e.drive = func(_e): return {}
	for i in 60:
		await get_tree().physics_frame
	return [m, e.f]

## Hard warhammer blows, `n` of them, 1.5 s apart, on the parts named in turn: how many times he went down.
func _hammer(g: Fighter, names: Array, n: int, J: float) -> int:
	var downs := 0
	var was: String = g.state
	for h in n:
		var part: VoxelPart = g.by_name[names[h % names.size()]]
		g.apply_hit(part, {"impulse": J, "hardness": 0.85, "point": part.global_position + Vector3(0, 0, -part.half_ext.z), "dir": Vector3(0, 0, 1), "type": "blunt", "weapon": true, "hand": 7.0})
		for i in 180:
			await get_tree().physics_frame
			if g.state == "down" and was != "down":
				downs += 1
			was = g.state
	return downs

func test_hard_blows_to_a_giants_legs_leave_him_standing() -> void:
	for kind in ["giant", "talos"]:
		var mg: Array = await _giant(kind)
		var g: Fighter = mg[1]
		var downs := await _hammer(g, ["thighL", "shinR"], 6, 230.0)
		t.eq(downs, 0, "%s: six warhammer blows of J 230 to his legs, and he never goes down" % kind)
		t.check(g.state == "stand" and g.by_name.thighL.function() < 0.8, "%s: on his feet, the leg hurt (%.2f of it works)" % [kind, g.by_name.thighL.function()])
		mg[0].queue_free()
		await get_tree().physics_frame

func test_the_same_blows_to_his_trunk_still_fell_him() -> void:
	var mg: Array = await _giant("giant")
	var downs := await _hammer(mg[1], ["torso"], 6, 230.0)
	t.check(downs >= 1, "the same blows to the giant's trunk put him down (%d times)" % downs)
	mg[0].queue_free()
	await get_tree().physics_frame
