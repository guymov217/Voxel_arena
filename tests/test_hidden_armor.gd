extends Node
## A fine shell replaces the original plate drawing in the frame loop.
## Switching looks can happen between frames, even during a bend or a fade.

var t

func _fighter() -> Fighter:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var saved := Physique.forced
	Physique.forced = "human"
	var f := w.fighter(Vector3.UP, 0.0, {"armor": ["greaves", "helmet"]})
	Physique.forced = saved
	return f

func _piece(p: VoxelPart, id: String) -> Dictionary:
	for ad in p.get_meta("armor", []):
		if ad.id == id:
			return ad
	return {}

func test_only_the_visible_drawing_follows_the_limb() -> void:
	var f := _fighter()
	var p: VoxelPart = f.by_name.shinL
	var ad := _piece(p, "greaves")
	if not t.check(ad.has("shell"), "greave has a fine shell"):
		return
	var plates: MultiMeshInstance3D = ad.node
	var shell: MultiMeshInstance3D = ad.shell.mi
	var parked := plates.global_transform
	var at := Vector4(3, 2, 1, 0.085)
	var turn := Vector4(1, 0, 0, 0.33)
	p.draw_shift = Vector3(0.5, 0.2, 0.1)
	p.draw_scale = Vector3(1.01, 1.03, 1.02)
	p._draw_at(Transform3D(Basis(Vector3.UP, 0.2), Vector3(1, 2, 3)))
	p.set_see_through(0.625)
	f._bend_set(p, at, turn)
	f._bend_set(p, -at, -turn, &"foot_at", &"foot_turn", f._footed)
	t.check(not plates.visible and not p.draw_with.has(plates), "hidden plates are out of the frame loop")
	t.eq(plates.global_transform, parked, "the hidden drawing does not follow the part")
	t.check(not f._bent[p].has(plates) and not f._footed[p].has(plates), "no joint writes for hidden plates")
	t.check(shell.visible and shell.global_transform != parked, "the shell moved")
	t.eq(shell.transparency, 0.625, "the visible shell faded")
	var pose := shell.global_transform
	FineArmor.clear(ad)
	t.check(plates.visible and not shell.visible, "only the plates show after clear")
	t.eq(plates.global_transform, pose, "the drawing is seated and scaled immediately")
	t.eq(plates.transparency, 0.625, "the fade survives the switch")
	for pair in [[&"bend_at", at], [&"bend_turn", turn], [&"foot_at", -at], [&"foot_turn", -turn]]:
		t.eq(plates.get_instance_shader_parameter(pair[0]), pair[1], "joint pose restored before the next frame")
	FineArmor.build(f, p, ad)
	shell = ad.shell.mi
	t.eq(shell.global_transform, pose, "rebuilding uses the same interpolated pose")
	t.eq(shell.get_instance_shader_parameter(&"bend_at"), at, "a new shell inherits the bend")
	f._bend_set(p, Vector4.ZERO, Vector4.ZERO)
	f._bend_set(p, Vector4.ZERO, Vector4.ZERO, &"foot_at", &"foot_turn", f._footed)
	t.eq(shell.get_instance_shader_parameter(&"bend_at"), Vector4.ZERO, "ending the bend clears the replacement")
	t.eq(shell.get_instance_shader_parameter(&"foot_at"), Vector4.ZERO, "ending the ankle pose clears it too")
	t.eq(p.draw_with.count(shell), 1, "exactly one shell follows the limb")

func test_knocked_plates_stay_missing_when_the_look_changes() -> void:
	var f := _fighter()
	var p := f.head
	var ad := _piece(p, "helmet")
	if not t.check(ad.has("shell"), "helmet has a fine shell"):
		return
	var ci := int(ad.shell.of.keys()[0])
	var before := [p.mass, p.hp, p.alive.duplicate(), p.colors.duplicate(), p.bleed]
	f._knock_plate(p, ad, ci, Vector3.DOWN, 30.0, false)
	t.check(FineArmor.taken(ad, ci).is_empty(), "the shell lost the plate")
	var wear := f.armor_cells(["head"])
	Physique.dress(f, "strong")
	t.check(ad.node.visible and not ad.has("shell"), "the old drawing is visible")
	t.eq(p.draw_with.count(ad.node), 1, "one active drawing after a look change")
	t.eq(int(ad.on[ci]), 0, "the missing plate stays missing")
	# The dummy renderer always reads back identity for MultiMesh transforms.
	if DisplayServer.get_name() != "headless":
		t.eq(ad.node.multimesh.get_instance_transform(ci).basis, Basis().scaled(Vector3.ZERO), "the old drawing hides the missing plate")
	Physique.dress(f, "human")
	t.check(ad.has("shell") and not ad.node.visible and not p.draw_with.has(ad.node), "fine look parks the plates again")
	t.check(FineArmor.taken(ad, ci).is_empty(), "the rebuilt shell has the same damage")
	t.eq(f.armor_cells(["head"]), wear, "armor coverage is unchanged")
	t.eq([p.mass, p.hp, p.alive, p.colors, p.bleed], before, "the drawing leaves the physical part and wounds alone")
