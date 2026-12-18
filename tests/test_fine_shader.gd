extends Node

const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
var t

func test_only_fine_meshes_omit_weapon_edges() -> void:
	var base := VoxelPart.body_material()
	var head := FineHead.material()
	var cd := PackedFloat32Array()
	cd.resize(32)
	var skin := FineSmooth.skin(cd, head)
	var shell := FineArmor.material()
	var lit := FineArmor.lit_material()
	for mat: ShaderMaterial in [head, FineBody._box(0.01375).material, skin, shell, lit]:
		t.check(mat.shader.code.contains("#define FINE_CELLS"), "fine cells use the untapered shader")
		t.check(mat.shader.code.contains("#define ARMOUR_LIGHT") == (mat == lit), "only lit shells use armour lighting")
	for mat: ShaderMaterial in [base, VoxelPart.body_material(3), VoxelPart.look_material(true)]:
		t.check(not mat.shader.code.contains("#define FINE_CELLS"), "coarse bevels and weapon tapers remain available")
	t.check(FineSmooth.is_skin(skin) and not FineSmooth.is_skin(head), "only the smooth material reads the cell corners")
	t.check(is_equal_approx(float(head.get_shader_parameter("rim_amount")), 0.03), "fine rim strength survives specialization")
	t.check(is_equal_approx(float(lit.get_shader_parameter("iron_metal")), 0.5), "lit armour retains its finish")
