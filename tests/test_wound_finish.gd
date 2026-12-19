extends Node
## Drying belongs to the drawing. A limb's blood flow and the fighter's health
## still advance on the combat clock, even if many frames are drawn in between.

var t

func _part() -> VoxelPart:
	var p := VoxelPart.new()
	add_child(p)
	p.setup(null, {"name": "skin", "grid": [1, 1, 1]}, [[0, 0, 0, Color.WHITE, false, 0]], 1.0, 1.0)
	return p

func test_only_fresh_blood_renews_the_finish() -> void:
	var p := _part()
	var at: Vector3 = p.local_positions()[0]
	t.eq(p.blood_dry, 1.0, "intact skin starts dry")
	t.eq(p.wound(at, p.vf), 1, "blood lands on the skin")
	t.eq(p.blood_dry, 0.0, "the smear starts wet")
	p._process(VoxelPart.BLOOD_DRY_TIME * 0.5)
	var halfway := p.blood_dry
	t.check(halfway > 0.0 and halfway < 1.0, "the smear dries gradually as frames pass")
	t.eq(p.wound(at + Vector3.UP, p.vf), 0, "the spray misses")
	t.eq(p.wound(at, p.vf, "dust"), 1, "dust lands")
	t.eq(p.wound(at, p.vf, "bruise"), 1, "a blow bruises the skin")
	t.eq(p.blood_dry, halfway, "none of these refresh the blood")
	p.dry_blood(VoxelPart.BLOOD_DRY_TIME)
	t.eq(p.blood_dry, 1.0, "dryness stops at one")
	p.open_wound(at, Vector3.UP, false)
	t.eq(p.blood_dry, 0.0, "a new cut wets the surface even without an arterial hit")

func test_blood_flow_keeps_an_attached_wound_fresh() -> void:
	var p := _part()
	p.open_wound(p.local_positions()[0], Vector3.UP, true, 0.025)
	p.bleed = 0.025
	p.dry_blood(VoxelPart.BLOOD_DRY_TIME)
	t.eq(p.blood_dry, 0.0, "both sources count at the flow threshold")
	p.bleed = 0.024
	p.dry_blood(VoxelPart.BLOOD_DRY_TIME)
	t.eq(p.blood_dry, 1.0, "a trace below the threshold can dry")
	p.bleed = 0.025
	p.open_wound(p.local_positions()[0], Vector3.UP, false)
	t.eq(p.blood_dry, 0.0, "reopening the same wound makes it wet again")
	p.severed = true
	p.dry_blood(VoxelPart.BLOOD_DRY_TIME)
	t.eq(p.blood_dry, 1.0, "a severed part dries even with residual flow")
	t.eq([p.bleed, p.artery], [0.025, 0.025], "drawing did not clot the wound")

func test_a_dead_fighters_wound_dries_without_changing_damage() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var f := w.fighter(Vector3.UP, 0.0, {})
	var p := f.torso
	p.open_wound(p.local_positions()[0], Vector3.UP, true)
	var before := [f.blood, p.hp, p.bleed, p.artery, p.alive_count, p.colors.duplicate()]
	p.dry_blood(VoxelPart.BLOOD_DRY_TIME)
	t.eq(p.blood_dry, 0.0, "an artery alone keeps the wound wet while alive")
	f.state = "dead"
	p.dry_blood(VoxelPart.BLOOD_DRY_TIME)
	t.eq(p.blood_dry, 1.0, "the wound dries after death")
	t.eq([f.blood, p.hp, p.bleed, p.artery, p.alive_count, p.colors], before, "only the surface finish changed")

func test_drying_preserves_the_light_on_each_drawing() -> void:
	var p := _part()
	# The headless renderer skips fine meshes. Supply the two drawing nodes to
	# exercise the actual instance parameters written for hide and exposed tissue.
	var cut := MultiMeshInstance3D.new()
	p.add_child(cut)
	p.fine = {"beast": true, "mi": p.mmi, "wmi": cut, "wound": {0: 0}}
	var fill := FineBody.wound_light(true, 1)
	p.open_wound(p.local_positions()[0], Vector3.UP, false)
	for age in [0.0, 0.5, 1.0]:
		if age > 0.0:
			p.dry_blood(VoxelPart.BLOOD_DRY_TIME * 0.5)
		t.eq(cut.get_instance_shader_parameter("wound_surface"), Vector2(fill, age), "the cut keeps its fill light as it dries")
		t.eq(p.mmi.get_instance_shader_parameter("wound_surface"), Vector2(0.0, age), "the hide dries at the same rate without the fill light")

func test_light_changes_gradually_as_a_wound_deepens() -> void:
	for beast in [false, true]:
		var limit := FineBody.CRATER_VOXELS_BEAST if beast else FineBody.CRATER_VOXELS
		var base := FineBody.BARE_GLOW if beast else FineBody.MAN_BARE_GLOW
		var deep := FineBody.CRATER_GLOW_BEAST if beast else FineBody.CRATER_GLOW
		var prev := FineBody.wound_light(beast, 0)
		t.check(is_equal_approx(prev, base), "a small cut starts at its ordinary light level")
		var smooth := true
		for count in range(1, limit + 1):
			var level := FineBody.wound_light(beast, count)
			var step := level - prev
			if step * (deep - base) < 0.0 or absf(step) > absf(deep - base) * 0.1:
				smooth = false
			prev = level
		t.check(smooth, "one voxel never reverses or abruptly switches the light")
		t.check(is_equal_approx(prev, deep) and is_equal_approx(FineBody.wound_light(beast, limit * 2), deep), "deep wounds reach and hold the target")
	t.check(FineBody.CRATER_GLOW_BEAST > FineBody.BARE_GLOW, "deeper beast wounds receive more fill light")

func test_a_face_smear_and_a_bruise_have_different_finishes() -> void:
	var base := Color(0.76, 0.57, 0.38)
	var smear := base.lerp(VoxelPart.SMEAR, 0.75)
	t.check(is_equal_approx(FineBody.smear_wetness(base, smear), FineBody.WET_SMEAR * 0.75), "the blood mask follows coverage")
	t.eq(FineBody.smear_wetness(base, base), 0.0, "unmarked skin stays dry")
	t.eq(FineBody.smear_wetness(base, base.lerp(VoxelPart.BRUISE, 0.8)), 0.0, "bruising has no wet coat")

func test_blood_particles_leave_other_ramps_alone() -> void:
	for kind in ["blood", "drip", "spurt", "stream", "sparks", "ichorspurt", "acid"]:
		var mesh := Fx._draw_mesh(kind) as BoxMesh
		var material := mesh.material as ShaderMaterial
		var is_blood: bool = kind in ["blood", "drip", "spurt", "stream"]
		t.eq(material.get_shader_parameter("blood_ramp") == true, is_blood, "%s uses the right colour space" % kind)
