class_name VoxelArt
extends RefCounted
## The arena's voxel art: models made by tools/gen_voxel_art.py (art/voxel/*.glb). Each surface
## of a model is named after its material and voxel size ("stone@10"); here every surface gets
## the voxel shader with that material's settings. Models are loaded once and copied after
## (the copies share their meshes).

const DIR := "res://art/voxel/"

## Shading per material: grain (per-voxel colour noise), roughness, metallic, specular,
## emission, flicker.
const KINDS := {
	"stone": [0.07, 0.92, 0.0, 0.35, 0.0, 0.0],
	"marble": [0.04, 0.5, 0.0, 0.55, 0.0, 0.0],
	"plaster": [0.05, 0.88, 0.0, 0.3, 0.0, 0.0],
	"wood": [0.072, 0.89, 0.0, 0.225, 0.0, 0.0],
	"iron": [0.06, 0.48, 0.75, 0.5, 0.0, 0.0],
	"bronze": [0.055, 0.42, 0.76, 0.46, 0.0, 0.0],
	"gold": [0.05, 0.26, 1.0, 0.5, 0.0, 0.0],
	"cloth": [0.06, 1.0, 0.0, 0.2, 0.0, 0.0],
	"terracotta": [0.08, 0.78, 0.0, 0.35, 0.0, 0.0],
	"straw": [0.16, 1.0, 0.0, 0.2, 0.0, 0.0],
	"ember": [0.25, 0.9, 0.0, 0.2, 4.0, 1.0],
	"glow": [0.02, 0.08, 0.0, 0.8, 0.0, 0.0],
	"rust": [0.14, 0.96, 0.1, 0.22, 0.0, 0.0],   # iron gone to rust, bronze gone green: dull, rough
}

static var _templates := {}
static var _materials := {}
static var _stand_materials := {}

## Retain imported resources for the selected court only. Godot shares them with
## the usual load() calls. Only the loader touches a worker, all scene creation
## stays in make(). Each request must be collected even if the player moves on.
static var _preview := {}
static var _loading := ""

static func _cleanup_on_exit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.root.tree_exiting.is_connected(_clear):
		tree.root.tree_exiting.connect(_clear, CONNECT_ONE_SHOT)

static func _clear() -> void:
	# Template roots intentionally never enter the tree. They are Nodes,
	# so the resource cache will not dispose of them at shutdown.
	if _loading != "":
		ResourceLoader.load_threaded_get(_loading)
		_loading = ""
	_preview.clear()
	for template in _templates.values():
		template.free()
	_templates.clear()
	_stand_materials.clear()

static func prefetch(models: Array, textures: Array) -> void:
	_cleanup_on_exit()
	var paths := textures.duplicate()
	for model in models:
		if not _templates.has(model):
			paths.append(DIR + model + ".glb")
	var next := {}
	for path in paths:
		if Arena.imported(path):
			next[path] = _preview.get(path)
	_preview = next
	if _loading == "":
		_advance_preview()

static func _advance_preview() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	if _loading != "":
		if ResourceLoader.load_threaded_get_status(_loading) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			tree.process_frame.connect(_advance_preview, CONNECT_ONE_SHOT)
			return
		var result := ResourceLoader.load_threaded_get(_loading)
		if _preview.has(_loading) and result != null:
			_preview[_loading] = result
		else:
			_preview.erase(_loading)
		_loading = ""
	for path in _preview:
		if _preview[path] == null and ResourceLoader.load_threaded_request(path) == OK:
			_loading = path
			tree.process_frame.connect(_advance_preview, CONNECT_ONE_SHOT)
			return

## A material by its surface name ("stone@10": stone, 10 cm voxels).
static func material(tag: String) -> ShaderMaterial:
	if _materials.has(tag):
		return _materials[tag]
	var kind := tag.get_slice("@", 0)
	var cm := float(tag.get_slice("@", 1)) if tag.contains("@") else 10.0
	var k: Array = KINDS.get(kind, KINDS.stone)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/voxel.gdshader")
	m.set_shader_parameter("voxel_size", cm / 100.0)
	m.set_shader_parameter("grain", k[0])
	m.set_shader_parameter("roughness", k[1])
	m.set_shader_parameter("metallic", k[2])
	m.set_shader_parameter("specular", k[3])
	m.set_shader_parameter("emission", k[4])
	m.set_shader_parameter("flicker", k[5])
	_materials[tag] = m
	return m

## A fresh copy of a model, or null when its file is missing.
static func make(name_: String) -> Node3D:
	var t: Node3D = _templates.get(name_)
	if t == null:
		t = _load(name_)
		if t == null:
			return null
		_cleanup_on_exit()
		_templates[name_] = t
		_preview.erase(DIR + name_ + ".glb")
	return t.duplicate()

## A model's meshes, by node name (for the bowl, cut into sectors).
static func meshes(name_: String) -> Array:
	var out := []
	var n := make(name_)
	if n == null:
		return out
	for mi in _mesh_instances(n):
		out.append(mi.mesh)
	n.free()
	return out

static func _load(name_: String) -> Node3D:
	var path := DIR + name_ + ".glb"
	var root: Node3D = null
	if ResourceLoader.exists(path):
		var ps: PackedScene = load(path)
		if ps:
			root = ps.instantiate() as Node3D
	if root == null:
		# A checkout never opened in the editor: read the file itself.
		var abs_path := ProjectSettings.globalize_path(path)
		if not FileAccess.file_exists(abs_path):
			push_warning("voxel art missing: " + path)
			return null
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(abs_path, st) != OK:
			return null
		root = doc.generate_scene(st) as Node3D
	for mi in _mesh_instances(root):
		var mesh: Mesh = mi.mesh
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i)
			var surface := material(sm.resource_name if sm else "stone@10")
			# The upper arcade recedes. Keep the shared stone and door
			# materials intact for every other model in the world.
			if name_ == "arena":
				if not _stand_materials.has(surface):
					var stand := surface.duplicate() as ShaderMaterial
					stand.set_shader_parameter("terraces", true)
					_stand_materials[surface] = stand
				surface = _stand_materials[surface]
			mi.set_surface_override_material(i, surface)
		# Voxel silhouettes do not survive mesh simplification; keep the full model.
		mi.lod_bias = 128.0
	return root

static func _mesh_instances(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_instances(c))
	return out

## Puts a copy of a model under `parent` at `pos`, turned `yaw` about the vertical. Its front
## (+z in the model) faces the way yaw points it. Returns the copy (or null).
static func place(parent: Node, name_: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n := make(name_)
	if n == null:
		return null
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n

## Makes a placed model solid: a static box the size of its meshes, on the world layer, so a
## man walks into the smithy and the market stall instead of through them. `shrink` trims the
## box all round (a hearth's overhanging roof should not stop him a yard out).
static func solid(n: Node3D, shrink := 0.1) -> StaticBody3D:
	if n == null:
		return null
	var box := AABB()
	var first := true
	for mi in _mesh_instances(n):
		if mi.mesh == null:
			continue
		var local: Transform3D = n.global_transform.affine_inverse() * mi.global_transform if n.is_inside_tree() else mi.transform
		var ab: AABB = local * mi.mesh.get_aabb()
		box = ab if first else box.merge(ab)
		first = false
	if first:
		return null
	box = box.grow(-shrink)
	if box.size.x <= 0.05 or box.size.z <= 0.05 or box.size.y <= 0.05:
		return null
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box.size
	cs.shape = bs
	cs.position = box.get_center()
	body.add_child(cs)
	n.add_child(body)
	return body

## The yaw that turns a model's front (+z) toward the arena's middle from `pos`.
static func facing_centre(pos: Vector3) -> float:
	return atan2(-pos.x, -pos.z)
