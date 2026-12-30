extends RefCounted
## Extra fine cells between a sculpt and its damage voxels. These form part
## of their owner's tissue, never independent colliders or extra hit points.
## tools/beast_tissue.py bakes the faces between owners in both directions.
## Each part shares a read-only offset table. An intact actor has no mesh.
const HUMAN_FILE := "res://data/gladiator_tissue.json"
static var _human := {}
const FILE := "res://data/beast_tissue.json"
static var _library := {}
static var _parsed := {}

static func bind_part(p: VoxelPart, model: String) -> void:
	if model.is_empty():
		return
	var key := model + "/" + String(p.part_name)
	var human := model.begins_with("body_") or model.begins_with("head_")
	if not _parsed.has(key):
		if human and _human.is_empty():
			_human = JSON.parse_string(FileAccess.get_file_as_string(HUMAN_FILE))
		elif not human and _library.is_empty():
			_library = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		var library := _human if human else _library
		var row: Array = library.get(model, {}).get(String(p.part_name), [])
		var records := PackedInt32Array()
		if not row.is_empty():
			var bytes := Marshalls.base64_to_raw(row[2])
			records = bytes.decompress(int(row[1]), FileAccess.COMPRESSION_DEFLATE).to_int32_array()
			if records.is_empty() or records[0] != int(row[0]) + 1 or records[int(row[0])] != records.size():
				push_error("Invalid tissue data " + key)
				return
		_parsed[key] = records
	var data: PackedInt32Array = _parsed[key]
	if data.is_empty() or data[0] != p.alive.size() + 1:
		return
	p.fine.tissue = data
	p.fine.human_tissue = human
	# The human skin already lies on the sculpt. Projecting these cells
	# through the radial profile again would push them past the skin.
	if model.begins_with("body_"):
		p.fine.sculpt_tissue = true
	if p.alive_count != p.alive.size():
		var missing := []
		for i in p.alive.size():
			if not p.alive[i]:
				missing.append(i)
		changed(p, missing)

## Keyed by the packed position so two cut faces never draw a cell twice.
## A zero layer bridges to original anatomy when its regular wound mesh
## has no corresponding cut. Its original material always takes precedence.
static func exposed(p: VoxelPart, removed: Dictionary, piece := false) -> Dictionary:
	var data: PackedInt32Array = p.fine.tissue
	var seen := {}
	var wounds: Dictionary = p.fine.get("wound", {})
	for i: int in removed:
		for j in range(data[i], data[i + 1], 2):
			var k := data[j + 1]
			if (k < 0) != piece:
				continue
			var other := data[j]
			if piece:
				if not removed.has(other):
					seen[~k] = i
			elif p.alive[other] and (k >> 24 != 0 or (p.fine.has("body") and not wounds.has(other))):
				seen[k] = other
	return seen

static func changed(p: VoxelPart, indices: Array) -> void:
	var fine := p.fine
	if not fine.has("tissue"):
		return
	var data: PackedInt32Array = fine.tissue
	var removed: Dictionary = fine.get("tissue_cuts", {})
	var dirty := false
	for i: int in indices:
		if i < 0 or i >= p.alive.size() or data[i] == data[i + 1]:
			continue
		if p.alive[i]:
			dirty = removed.erase(i) or dirty
		else:
			removed[i] = true
			dirty = true
	if not dirty and removed.is_empty():
		return
	fine.tissue_cuts = removed
	var cells := exposed(p, removed)
	fine.tissue_open = cells
	if not FineBody._drawing():
		return
	var mi: MultiMeshInstance3D = fine.get("tissue_mi")
	if cells.is_empty():
		if mi != null:
			mi.visible = false
		return
	if mi == null:
		mi = MultiMeshInstance3D.new()
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.use_custom_data = true
		mesh.mesh = fine.mm.mesh
		mi.multimesh = mesh
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.top_level = true
		mi.custom_aabb = fine.mi.custom_aabb
		p.add_child(mi)
		p.draw_with.append(mi)
		mi.global_transform = p.global_transform
		mi.transparency = p.see_through
		fine.tissue_mi = mi
	var buf := PackedFloat32Array()
	_write(p, cells, buf, false)
	var mm := mi.multimesh
	if mm.instance_count < cells.size():
		mm.instance_count = nearest_po2(cells.size())
	buf.resize(mm.instance_count * 20)
	mm.buffer = buf
	mm.visible_instance_count = cells.size()
	mi.visible = true
	finish(p)

static func finish(p: VoxelPart) -> void:
	var mi: MultiMeshInstance3D = p.fine.get("tissue_mi")
	if mi != null:
		var weight := FineBody.wound_light(p.fine.get("beast", false), p.fine.get("wound", {}).size())
		mi.set_instance_shader_parameter("wound_surface", Vector2(weight, p.blood_dry))

static func _transform(p: VoxelPart, k: int) -> Transform3D:
	var f := p.fine
	var at := Vector3(k & 255, (k >> 8) & 255, (k >> 16) & 255) - Vector3.ONE * 63.5
	if f.has("body"):
		var local := (at - Vector3(p.grid)) * float(f.fsz)
		if f.has("sculpt_tissue"):
			return Transform3D(Basis.IDENTITY, local)
		return FineBody.mapped(p, f.d, local)
	var sc := Vector3(1.06, 1.04, 1.04)
	var pivot: Vector3 = f.pivot
	var center := (at / 3.0 - Vector3(p.grid) * .5) * p.vf * p.part_scale
	return Transform3D(Basis.from_scale(sc * float(f.hs)), pivot + (center * sc - pivot) * float(f.hs))

static func _write(p: VoxelPart, cells: Dictionary, buf: PackedFloat32Array, piece: bool) -> void:
	var human: bool = p.fine.human_tissue
	for k: int in cells:
		var i: int = cells[k]
		var xf := _transform(p, k)
		if not piece and p.dangle_mm != null:
			xf = FineBody._bent_of(p, i) * xf
		var depth := k >> 24
		var kind := 9
		var col: Color
		# Both faces of the cut use their owner's material, including
		# the skull and brain under the separate head sculpt.
		if depth == 0 or (human and (p.bone[i] or p.organ[i] != Anatomy.NONE)):
			var sub := (k & 1) | ((k >> 7) & 2) | ((k >> 14) & 4)
			depth = 3 if human else (int(p.fine.code[i]) >> (sub * 2)) & 3
			col = FineBody.wound_color(p, i, sub, depth)
			if depth == 3 and p.kinds[i] == 6:
				kind = 6
		else:
			col = FineBody.FAT if depth == 2 else FineBody.MUSCLE
			col = col.darkened(float((k * 17 + i * 31) % 13) * .009)
		var cu := VoxelPart.kind_data(kind, 0, 0)
		cu.g = -FineBody.WET_BONE if kind == 6 else -float(FineBody.WET[depth])
		FineBody.put_cell(buf, xf, col, cu)

static func bend(p: VoxelPart) -> void:
	var mi: MultiMeshInstance3D = p.fine.get("tissue_mi")
	if mi == null or not mi.visible:
		return
	var cells: Dictionary = p.fine.tissue_open
	var slot := 0
	for k: int in cells:
		mi.multimesh.set_instance_transform(slot, FineBody._bent_of(p, cells[k]) * _transform(p, k))
		slot += 1

static func piece_cells(p: VoxelPart, ids: PackedInt32Array, piece: Dictionary) -> Dictionary:
	if not p.fine.has("tissue"):
		return piece
	var mine := {}
	for i in ids:
		if i >= 0 and i < p.alive.size():
			mine[i] = true
	var cells := exposed(p, mine, true)
	if cells.is_empty():
		return piece
	var buf: PackedFloat32Array = piece.get("buf", PackedFloat32Array())
	_write(p, cells, buf, true)
	var mesh: Mesh = piece.get("mesh")
	if mesh == null:
		mesh = FineBody._box(p.fine.fsz) if p.fine.has("body") else p.fine.mm.mesh
	return {"buf":buf, "mesh":mesh}
