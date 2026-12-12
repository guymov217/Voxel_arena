extends Node

const Wear := preload("res://scripts/fighter/campaign_wear.gd")

var t

func test_contact_raises_and_limits_wear_without_changing_the_body() -> void:
	var p := VoxelPart.new()
	add_child(p)
	p.position.y = 0.15
	p.half_ext = Vector3(0.12, 0.15, 0.11)
	var old := [p.position, p.rotation, p.hp, p.alive.duplicate(), p.colors.duplicate(), p.nominal_mass]
	Wear._sample(p, 0.0, 1.0, 0.1, true, false)
	t.eq(p.campaign_dust, Vector4.ZERO, "standing in place does not stir up dust")
	p.linear_velocity = Vector3(2.9, -1.0, 0.0)
	Wear._sample(p, -2.0, 1.0, 0.1, true, false)
	t.eq(p.campaign_dust, Vector4.ZERO, "airborne movement does not collect dust")
	for i in 60:
		Wear._sample(p, 0.0, 1.0, 0.1, true, false)
	t.check(is_equal_approx(p.campaign_dust.w, Wear.MAX_DUST), "sustained grounded movement reaches a bounded finish")
	t.check(is_equal_approx(p.campaign_dust.y, -0.15 * 0.86), "the anchor is on the contacting side of the limb")
	var after_contact := p.campaign_dust.w
	Wear._sample(p, 0.0, 1.0, 0.5, false, true)
	t.check(p.campaign_dust.w < after_contact, "marsh shallows wash the mark off")
	t.eq([p.position, p.rotation, p.hp, p.alive, p.colors, p.nominal_mass], old, "paint never writes physical or injured voxels")
	p.free()

func test_wear_clears_for_an_injury_or_coarse_drawing() -> void:
	var f := Fighter.new()
	add_child(f)
	var p := VoxelPart.new()
	f.add_child(p)
	f.parts.append(p)
	var coat := MultiMeshInstance3D.new()
	p.add_child(coat)
	p.fine.mi = coat
	p.campaign_dust = Vector4(0.0, -0.15, 0.0, 0.3)
	p.hp = 80.0
	Wear.update(f, 0.2, null)
	t.eq(p.campaign_dust, Vector4.ZERO, "an injured part immediately sheds the cosmetic layer")
	p.hp = 100.0
	p.campaign_dust = Vector4(0.0, -0.15, 0.0, 0.3)
	p.fine.erase("mi")
	Wear.update(f, 0.2, null)
	t.eq(p.campaign_dust, Vector4.ZERO, "the coarse drawing never acquires a dust layer")
	f.free()
