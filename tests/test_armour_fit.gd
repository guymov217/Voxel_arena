extends Node
## Check the actual fitted meshes. Touching another voxel at a corner alone
## leaves a visible gap when the smoothing shader shades the two surfaces.

# Individual plate removals that left unsupported trim in the Hero fitting.
const CHIPS := {"murmilloHelm": 14, "leatherJerkin": 211, "scaleMail": 241, "steelLorica": 271}
const FACES := [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.BACK, Vector3i.FORWARD]
var t

func _fighter(build: String) -> Fighter:
	var previous := Physique.forced
	Physique.forced = "human"
	var f := Fighter.new()
	add_child(f)
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.build(Vector3.ZERO, 0.0, {"main": "", "off": "", "armor": []}, {"name": "Fit", "build": build})
	Physique.forced = previous
	return f

func _cells(p: VoxelPart, id: String, ground: Dictionary) -> Dictionary:
	var cells := {}
	for ad in p.get_meta("armor", []):
		if ad.id != id or not ad.has("shell"):
			continue
		var shell: Dictionary = ad.shell
		for i in shell.rel.size():
			var xf: Transform3D = shell.now[shell.plate[i]] * shell.rel[i]
			cells[FineArmor._at(xf.origin, ground.o, ground.sp)] = shell.plate[i]
	return cells

func _disconnected(cells: Dictionary, steps: Array) -> int:
	var pending: Array[Vector3i] = [cells.keys()[0]]
	cells.erase(pending[0])
	while not pending.is_empty():
		var here: Vector3i = pending.pop_back()
		for step: Vector3i in steps:
			if cells.erase(here + step):
				pending.append(here + step)
	return cells.size()

func test_stock_armour_has_no_floating_voxels() -> void:
	var f := _fighter("hero")
	# A broken edge can be jagged. Even diagonal neighbours physically
	# overlap because a rendered cube is slightly wider than its pitch.
	var touching := []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				if x or y or z:
					touching.append(Vector3i(x, y, z))
	for row in Armory.SHOP:
		var id: String = row[0]
		f.set_armor_pieces([id])
		for part in Armory.parts_of(id):
			var p: VoxelPart = f.by_name[part]
			var label := "%s on %s" % [id, part]
			var ground: Dictionary = await FineArmor._ground(p, FineArmor.COARSE)
			var cells := _cells(p, id, ground)
			if not t.check(not cells.is_empty(), label + " has a mesh"):
				continue
			if id == "ironJaw":
				_check_chin(cells, p.fine.wc, ground)
			if CHIPS.has(id):
				var chipped := cells.duplicate()
				for cell in cells:
					if cells[cell] == CHIPS[id]:
						chipped.erase(cell)
				if t.check(not chipped.is_empty() and chipped.size() < cells.size(), label + " has the test plate"):
					t.eq(_disconnected(chipped, touching), 0, label + " leaves no loose trim after a chip")
			t.eq(_disconnected(cells, FACES), 0, label + " is joined face to face")
	f.free()

func test_brute_jaw_hinges_do_not_flicker_with_the_galea() -> void:
	var f := _fighter("brute")
	var ground: Dictionary = await FineArmor._ground(f.head, FineArmor.COARSE)
	f.set_armor_pieces(["ironJaw"])
	var solo := _cells(f.head, "ironJaw", ground)
	f.set_armor_pieces(["ironJaw", "helmet"])
	var jaw := _cells(f.head, "ironJaw", ground)
	var helmet := _cells(f.head, "helmet", ground)
	t.check(not jaw.is_empty() and not helmet.is_empty(), "both pieces are drawn")
	var overlap := 0
	for cell in jaw:
		if helmet.has(cell):
			overlap += 1
	t.eq(overlap, 0, "the hinge and helmet do not draw the same voxel")
	f.set_armor_pieces(["ironJaw"])
	t.eq(_cells(f.head, "ironJaw", ground), solo, "the full strap returns when the helmet comes off")
	f.set_armor_pieces(["helmet"])
	f.set_armor_pieces(["helmet", "ironJaw"])
	t.eq(_cells(f.head, "ironJaw", ground), jaw, "equipping in reverse order gives the same strap")
	f.free()

func _check_chin(cells: Dictionary, center: Vector3, ground: Dictionary) -> void:
	# Look straight at the front plate. A strap behind it should not hide a hole.
	var front := {}
	for cell: Vector3i in cells:
		var q := FineArmor._mid(cell, ground.o, ground.sp)
		if q.z - center.z > absf(q.x - center.x):
			front[Vector2i(cell.x, cell.y)] = true
	var holes := 0
	for xy: Vector2i in front:
		if front.has(xy + 2 * Vector2i.UP) and not front.has(xy + Vector2i.UP):
			holes += 1
	t.eq(holes, 0, "the chin has no stray pinholes")
