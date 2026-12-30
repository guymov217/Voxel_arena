extends RefCounted
## Pigment inside the standard 16 x 22 x 10 human trunk. All coordinates
## belong to the existing damage lattice. Finer features share their host
## cell's injury response, exactly like fibres under the skin. No simulation
## or secondary geometry. All builds share one immutable colour table.
const MUSCLE := Color("86202a")
const LINING := Color("c68664")
const RIB := Color("e7d7b7")
const TENDON := Color("b88670")
const DEEP := Color("551520")
const LUNG := Color("b96164")
const HEART := Color("8d1823")
const INTESTINE := Color("cd8070")
const COLON := Color("b86355")
const KIDNEY := Color("873037")
const LIVER := Color("6f211e")
const STOMACH := Color("ce8469")
const SPLEEN := Color("702738")
const PANCREAS := Color("d59a68")
const BLADDER := Color("ce9673")

static var base := PackedColorArray()
static var cells := PackedColorArray()

# Coordinates are in voxels from the low corner, x=8 is the centreline.
static func _bone(x: float, y: float, z: float) -> Color:
	var side := absf(x - 8.0)
	if z < 3.0 and side < 1.0:
		# Smooth compact bone, darker disks, a raised spinous process.
		var disk := fposmod(y - 0.1, 1.5)
		if disk < 0.5:
			return TENDON.darkened(0.07)
		return RIB.darkened(0.17 if side > 0.5 else 0.02)
	if y < 6.0:
		return RIB.darkened(0.07 + 0.09 * sin(x * 1.6 + y))
	if y >= 20.0:
		return RIB.darkened(0.14 if y < 20.5 and side > 3.0 else 0.02)
	if side <= 1.0 and z > 8.0:
		return RIB.darkened(0.11 if side > 0.5 else 0.015)
	# Use both half rows of the actual rib. Taper down away from
	# the sternum and retain a strip of intercostal tissue along it.
	var arch := 0.92 - smoothstep(1.0, 6.8, side) * 0.83
	var edge := absf(fposmod(y, 1.0) - arch)
	if edge > 0.53:
		return MUSCLE.lerp(TENDON, 0.26)
	return RIB.darkened(0.28 * edge + (0.08 if side < 2.0 else 0.0))

static func _chest(x: float, y: float, z: float) -> Color:
	var side := absf(x - 8.0)
	var dy := y - 15.8
	var lung_x := side - 3.72 + dy * 0.16
	var d := lung_x * lung_x * 0.135 + dy * dy * 0.052 + (z - 5.5) * (z - 5.5) * 0.049
	if z >= 5.0 and x > 7.0 and x < 11.5:
		var hx := x - 9.2 + (y - 15.6) * 0.36
		var hy := y - 15.6
		var hd := hx * hx * 0.31 + hy * hy * 0.22 + (z - 6.5) * (z - 6.5) * 0.085
		if hd <= 1.0:
			return HEART.darkened(0.21 * hd + (0.22 if absf(hx + hy * 0.67) < 0.17 else 0.0))
		if y >= 16.0 and y < 18.5 and x < 9.5 and z > 5.5:
			return Color("a73134")
	if side < 0.53:
		return Color("b5826f") if y > 17.5 else DEEP
	if d > 1.07:
		return MUSCLE.darkened(0.19)
	var fissure := absf(y - (14.0 + side * 0.48))
	var crease := 0.24 if fissure < 0.25 or (x < 8.0 and absf(y - 17.5) < 0.26) else 0.0
	return LUNG.darkened(0.17 * d + crease)

# Section through the ascending, transverse and descending colon with
# offset folds of small bowel. Shade across each fold, along its curve.
static func _bowel(x: float, y: float, z: float) -> Color:
	var side := absf(x - 8.0)
	var outer := maxf(side - 4.85, y - 7.9)
	if outer > -0.82 and y > 3.8:
		if outer > 0.85:
			return LINING.darkened(0.33)
		var band := absf(sin((x + y * 1.02) * 2.4))
		return COLON.darkened(absf(outer) * 0.37 + 0.18 * band)
	# The loops descend along the flanks, turning back in towards the
	# pelvis. Phase follows depth so a deeper section reveals new folds.
	var offset := 0.115 * (z - 5.0)
	var u := x - 8.0 + sin(y * 1.8 + offset) * 0.36
	var v := y - 4.9 + sin(x * 1.1 + offset) * 0.40
	var fold := absf(fposmod(v + 0.17 * maxf(0.0, u * u - 6.0) + offset, 1.82) - 0.91)
	var rim := maxf(side - 4.3, 3.0 - y)
	var shade := 0.46 * smoothstep(0.25, 0.94, fold) + 0.21 * smoothstep(0.0, 1.5, rim)
	return INTESTINE.darkened(shade)

static func _abdomen(x: float, y: float, z: float) -> Color:
	# The posterior details occupy existing tissue; in a frontal cut
	# they are behind the bowel, not printed onto the front of it.
	if z < 4.7:
		var dx := absf(x - 8.0) - 3.8
		var dy := y - 9.45 + (0.34 if x < 8.0 else -0.28)
		var d := dx * dx * 0.52 + dy * dy * 0.27
		if d < 1.0 and (dx > -0.42 or absf(dy) > 0.54):
			return KIDNEY.darkened(0.24 * d)
	if z < 5.3 and x > 11.9 and y > 9.1 and y < 11.9:
		return SPLEEN.darkened(absf(y - 10.5) * 0.14)
	if z < 5.3 and x >= 5.5 and x < 11.7 and absf(y - 9.8 - 0.17 * (x - 8.0)) < 0.68:
		return PANCREAS.darkened(0.14 * fposmod(x + y, 1.6))
	if z >= 5.5 and z < 7.7:
		var d := (x - 8.0) * (x - 8.0) * 0.41 + (y - 3.1) * (y - 3.1) * 0.60
		if d < 1.0:
			return BLADDER.darkened(0.22 * d)
	if y < 8.75:
		return _bowel(x, y, z)
	# Sloping underside of the liver, under the right dome of the chest.
	var rim := 9.05 + absf(x - 4.6) * 0.34 + (z - 5.5) * (z - 5.5) * 0.048
	if x < 8.7 and y > rim and y < 12.45:
		return LIVER.darkened(0.23 * absf(x - 5.0) * 0.23 + (0.18 if y - rim < 0.51 else 0.0))
	var a := x - 10.75 - (y - 10.6) * 0.52
	var b := y - 10.63
	var d := a * a * 0.225 + b * b * 0.295
	if d < 1.0 and z > 4.0:
		return STOMACH.darkened(0.29 * d)
	return DEEP.lerp(LINING, 0.28 if y > 9.3 else 0.67)

static func _pigment(x: float, y: float, z: float, bone: bool) -> Color:
	if bone:
		return _bone(x, y, z)
	if z > 3.0 and z < 8.0 and x > 2.0 and x < 14.0:
		if y > 12.0 and y < 20.0:
			return _chest(x, y, z)
		if y > 2.0 and y <= 12.0:
			return _abdomen(x, y, z)
	var side := absf(x - 8.0)
	var line := sin(y * 3.7 + (side + z) * 1.4)
	if y < 11.0 and z > 8.0:
		return LINING.darkened(0.22 + line * 0.06)
	return MUSCLE.darkened(0.11 + line * 0.10)

## Match array indices to the ordered voxels of the shared template, not
## the x-major cell map. No per-fighter copy or per-frame calculation.
static func prepare(voxels: Array) -> void:
	if base.size() == voxels.size():
		return
	base.resize(voxels.size())
	cells.resize(voxels.size() * 8)
	for i in voxels.size():
		var v: Array = voxels[i]
		var x := float(v[0])
		var y := float(v[1])
		var z := float(v[2])
		if x < 1 or x >= 15 or y < 1 or y >= 21 or z < 1 or z >= 9:
			continue
		var bone := bool(v[5])
		base[i] = _pigment(x + .5, y + .5, z + .5, bone)
		for k in 8:
			var c := _pigment(x + 0.25 + 0.5 * (k & 1), y + 0.25 + 0.5 * ((k >> 1) & 1), z + 0.25 + 0.5 * ((k >> 2) & 1), bone)
			cells[i * 8 + k] = c.darkened(float((i * 31 + k * 17) % 11) * 0.004)

## Overlay the eight sample colours on the existing cut only. Blood follows
## the current voxel, including the smear left by the weapon. Keep all
## material data (bone, soft tissue, wetness, burns, poison) untouched.
static func finish(p: VoxelPart, mm: MultiMesh, slot: int, i: int) -> void:
	if p.scarred.has(i) or (p.kinds[i] != 9 and not p.bone[i]):
		return
	var code: int = p.fine.code[i]
	var stain := (p.colors[i] - base[i])
	var amount := clampf((absf(stain.r) + absf(stain.g) + absf(stain.b) - 0.04) * 1.35, 0.0, 1.0)
	if p.bone[i]:
		amount *= 0.28
	var color := p.colors[i]
	for k in 8:
		var layer := (code >> (2 * k)) & 3
		if layer == 3:
			mm.set_instance_color(slot * 8 + k, cells[i * 8 + k].lerp(color, amount))
		elif layer == 2:
			mm.set_instance_color(slot * 8 + k, LINING.lightened(0.13 + 0.15 * float((i + k) % 3) * 0.5))
