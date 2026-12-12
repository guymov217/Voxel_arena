extends Node
## Boss endurance without hiding the cut or changing human duels and ranged damage.
var t

func _arena() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3})
	return m

func _point(f: Fighter, thrown: bool) -> Dictionary:
	var p := f.torso
	var dir := (PD.quat_of(p) * Vector3.LEFT).normalized()
	var at := p.global_position - dir * p.half_ext.x * 0.95
	return f.apply_hit(p, {"type": "point", "impulse": 7.0, "weapon": true, "thrown": thrown, "hand": 4.0,
		"hardness": 0.9, "sharpness": 0.9, "point": at, "dir": dir, "axis": dir, "wsz": 1.0})

func test_a_giant_absorbs_a_held_point_but_the_wound_is_real() -> void:
	var m := _arena()
	var a: Fighter = m.spawn_fighter(m.enemy_spec({"e": "cyclops", "boss": true}, 0, 1)).f
	var b: Fighter = m.spawn_fighter(m.enemy_spec({"e": "cyclops", "boss": true}, 0, 1)).f
	var initial := a.torso.alive_count
	var thrust := _point(a, false)
	var thrown := _point(b, true)
	t.check(thrust.dmg > 0.0 and thrust.dmg < thrown.dmg / a.S, "a thrust loses the size advantage of ranged points on the boss's torso")
	t.check(a.torso.alive_count < initial, "the thrust still removes physical voxels")
	t.check(a.torso.bleed > 0.0 and a.torso.bleed < b.torso.bleed, "a small held weapon starts a smaller wound on a giant boss")
	var regular: Fighter = m.spawn_fighter(m.enemy_spec({"e": "recruit"}, 0, 1)).f
	var other: Fighter = m.spawn_fighter(m.enemy_spec({"e": "recruit"}, 0, 1)).f
	t.check(is_equal_approx(_point(regular, false).dmg, _point(other, true).dmg), "the same points keep their damage against a man")

func test_talos_plug_and_non_boss_flow_are_preserved() -> void:
	var f := Fighter.new()
	f.S = 3.0
	var usual := f.blood_lost(5.0, 1.0)
	f.boss = true
	var slower := f.blood_lost(5.0, 1.0)
	t.check(slower > 0.0 and slower < usual, "a giant boss bleeds more slowly but still bleeds")
	f.plug_out = true
	t.eq(f.blood_lost(5.0, 1.0), usual, "the open heel has the original drain")
	f.plug_out = false
	f.player = true
	t.eq(f.blood_lost(5.0, 1.0), usual, "a player with a larger body keeps the usual drain")
	f.free()
	var beast := Beast.new()
	beast.S = 3.0
	beast.boss = true
	t.eq(beast.blood_lost(5.0, 1.0), usual, "beast bosses retain their own blood balance")
	beast.free()

func test_the_troll_pulls_its_blow() -> void:
	var m := _arena()
	var troll: Dictionary = m.enemy_spec({"e": "troll"}, 0, 1)
	var cyclops: Dictionary = m.enemy_spec({"e": "cyclops"}, 0, 1)
	t.check(troll.mods.blow > 0.0 and troll.mods.blow < 1.0, "the troll still attacks with reduced impact")
	t.eq(cyclops.mods.get("blow", 1.0), 1.0, "the troll change does not affect the Cyclops")
