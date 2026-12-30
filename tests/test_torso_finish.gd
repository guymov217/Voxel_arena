extends Node
## The organ palette has more detail than the body's damage grid. The
## same wound must remove the same voxels in both gore settings.
var t
const Finish := preload("res://scripts/fighter/torso_finish.gd")

func test_full_and_reduced_share_the_same_damage_owners() -> void:
	var settings: Dictionary = Save.get_value("settings", {}).duplicate()
	var old := Physique.forced
	Physique.forced = "human"
	var versions := []
	for gore in ["full", "reduced"]:
		var st := settings.duplicate()
		st.gore = gore
		Save.set_value("settings", st)
		var f := Fighter.new()
		add_child(f)
		f.build(Vector3(3 * versions.size(), 1, 0), 0.0, {}, {"build":"hero"})
		versions.append(f)
	Physique.forced = old
	Save.set_value("settings", settings)
	var full: Fighter = versions[0]
	var reduced: Fighter = versions[1]
	var body := full.torso
	var plain := reduced.torso
	t.check(body.fine.has("torso_finish") and not plain.fine.has("torso_finish"), "only full gore uses painted fine samples")
	t.check(body.organ == plain.organ and body.kinds == plain.kinds and body.bone == plain.bone, "same injury and material IDs")
	t.check(body.fine.code == plain.fine.code and body.fine.hid == plain.fine.hid and body.mass == plain.mass, "same geometry and mass")
	t.check(full.organ_total == reduced.organ_total, "identical physiological response")
	t.eq(body.organ.count(Anatomy.GUTS), 420, "intestinal damage cells")
	t.eq(body.organ.count(Anatomy.LIVER), 90, "liver damage cells")
	t.eq(body.organ.count(Anatomy.STOMACH), 48, "stomach damage cells")
	var cuts := []
	var skin_ok := true
	for i in body.alive.size():
		if body.kinds[i] < 3:
			skin_ok = skin_ok and body.colors[i] == plain.colors[i]
		if body.fz[i] >= 5 and body.fy[i] > 2 and body.fy[i] < 19:
			cuts.append(i)
	t.check(skin_ok, "intact skin, leather and cloth stay the same")
	body.remove_voxels(cuts, false, false)
	plain.remove_voxels(cuts, false, false)
	t.check(body.alive == plain.alive and body.fine.tissue_open == plain.fine.tissue_open, "matching cut depth and support")
	body.restore_voxels(cuts)
	plain.restore_voxels(cuts)
	t.check(body.fine.tissue_open.is_empty() and plain.fine.tissue_open.is_empty(), "repaired cleanly")

func test_section_materials_vary_with_depth() -> void:
	t.check(Finish.cells.size() == 3520 * 8 and Finish.base.size() == 3520, "one palette shared by the three builds")
	var right := Finish._pigment(4.25, 9.25, 3.75, false)
	var left := Finish._pigment(11.75, 9.75, 3.75, false)
	t.check(right.r > right.b and left.r > left.b and left != Finish._pigment(11.75, 9.75, 6.75, false), "both kidneys are posterior")
	t.check(Finish._pigment(8.25, 9.75, 4.75, false).g > 0.40, "pancreas behind the stomach")
	t.check(Finish._pigment(12.75, 10.25, 4.75, false).b > 0.17, "spleen at the left flank")
	t.check(Finish._pigment(8.25, 3.25, 6.75, false).g > .48, "central bladder at the pelvis")
	t.check(Finish._pigment(3.25, 5.25, 6.75, false) != Finish._pigment(7.75, 5.25, 6.75, false), "colon and small loops")
	t.check(Finish._bone(3.25, 15.25, 8.25) != Finish._bone(6.25, 15.25, 8.25), "ribs taper from the sternum")
	t.check(Finish._bone(7.75, 10.75, 2.25) != Finish._bone(7.75, 11.25, 2.25), "spinal discs")
