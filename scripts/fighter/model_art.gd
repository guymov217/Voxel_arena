extends RefCounted
## Campaign surface treatments. The detailed look uses the same packed cell, material and
## ownership format as the original sculpture. Classic paints existing, intact outside cells.

const CELL := 9
const OWN_COLOR := 1 << 30
const EvolutionDebug = preload("res://scripts/game/evolution_debug.gd")
const Motion = preload("res://scripts/fighter/monster_art_motion.gd")
const BRONZE := 4
const COAT := 8
const NO_PAINT := Color(0, 0, 0, 0)
const SKIN := [0, 2, 8, 10, 11]
const SIDES := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.DOWN, Vector3i.UP, Vector3i.BACK, Vector3i.FORWARD]
static var _details := {}

static func enabled() -> bool:
	return OS.get_environment("VA_MODEL_ART") != "original" and bool(Save.get_value("settings", {}).get("campaignModelArt", true)) \
		and "models" not in EvolutionDebug.solo("local", Save.coop(), Net.transport != "")

static func sync_motion(actor: Node3D, species: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var current := actor.get_node_or_null("MonsterArtMotion")
	var active := species in Motion.TYPES and enabled()
	if current != null:
		current.set_process(active)
	elif active:
		var motion := Motion.new()
		motion.name = "MonsterArtMotion"
		motion.actor = actor
		motion.species = species
		motion.process_priority = 45
		actor.add_child(motion)

static func _profile(species: String, part: String, beast: bool, detail: bool) -> String:
	if beast:
		if species.is_empty():
			return ""
		# All authored beasts have rest-pose colours. The following parts
		# also have local relief or a custom low-resolution silhouette.
		if species == "nemean" and not detail:
			if part == "beastHead":
				return "nemean_head"
			if part == "tuft":
				return "nemean_tuft"
			return "nemean_chest" if part == "beastBody" else "nemean_fur"
		if species == "dragon" and part.begins_with("wing"):
			return "dragon_wing_left" if part.ends_with("L") else "dragon_wing_right"
		if species == "hydra" and part.to_lower().contains("head"):
			return "hydra_head_" + ("0" if part == "beastHead" else part.right(1))
		if species == "elephant" and part == "beastHead":
			return "elephant_ear"
		return species + "_" + part
	else:
		match species:
			"talos":
				return "talos_" + part
			"titan":
				if part in ["torso", "upperArmL", "upperArmR"]:
					return "titan_" + part
			"minotaur":
				if part.begins_with("shin") or part.begins_with("foot"):
					return "minotaur_hoof"
				if part == "torso":
					return "minotaur_nape"
				if part.begins_with("upperArm"):
					return "minotaur_shoulder"
			"medusa":
				if detail and part.begins_with("upperArm"):
					return "medusa_shoulder"
			"polyphemus", "cyclops", "troll":
				if detail and species == "polyphemus" and part.begins_with("thigh"):
					return "polyphemus_fleece"
				if part == "torso" or part.begins_with("upperArm"):
					return species + "_" + part
	return ""

static func _paint(profile: String, q: Vector3) -> Color:
	var x := q.x
	var y := q.y
	var z := q.z
	var side := absf(x - 0.5)
	match profile:
		"nemean_head":
			# Dark lids frame a single amber cell on each side of the muzzle.
			if z > 0.75 and side > 0.11 and side < 0.22 and y > 0.54 and y < 0.64:
				if y > 0.57 and y < 0.61 and side > 0.15 and side < 0.19:
					return Color("e6af4f")
				if y < 0.61 or side < 0.19:
					return Color("291b14")
			var mane := Color("3f2a1d").lerp(Color("785131"), y)
			var face := smoothstep(0.51, 0.76, z) * (1.0 - smoothstep(0.22, 0.38, side))
			var muzzle := 1.0 - smoothstep(0.42, 0.53, y)
			return mane.lerp(Color("cd9c5b").lerp(Color("e8d2a5"), muzzle), face)
		"nemean_chest":
			var coat := Color("d9b678").lerp(Color("b58346"), smoothstep(0.0, 0.93, y))
			var ruff := smoothstep(0.65, 0.83, z) * smoothstep(0.17, 0.32, y)
			return coat.lerp(Color("402719").lerp(Color("745031"), y), ruff)
		"nemean_fur":
			return Color("c5995d")
		"nemean_tuft":
			return Color("452c1e")
		"titan_torso":
			# A diagonal royal sash and a seal high on the rear. It reads on the unarmored
			# body as cloth and paint; it has no armor entry.
			if z < 0.22 and absf(x - 0.59) + absf(y - 0.71) * 0.8 < 0.16:
				return Color("d7a451")
			var hem := absf(y - (0.31 + x * 0.53))
			if hem < 0.12:
				if hem > 0.078:
					return Color("c18e49") if hem < 0.105 else Color("603a23")
				var fold := 0.5 + 0.5 * cos(hem * 82.0 + 1.3 * sin(x * 17.0))
				return Color("522332").lerp(Color("913d3a"), fold)
		"titan_upperArmL", "titan_upperArmR":
			if profile.ends_with("L") and y > 0.57:
				return Color("8b4e47").lerp(Color("d7a451"), clampf((y - 0.68) * 4.0, 0.0, 1.0))
		"minotaur_hoof":
			if y < (0.7 if z > 0.47 else 0.47):
				return Color("402d2a") if absf(x - 0.5) > 0.08 else Color("261d1d")
		"minotaur_nape":
			# A dark mantle with tapered locks on the chest and shoulders.
			var fall := side * (32.0 + 9.0 * y) + 3.3 * sin(5.0 * z + 4.4 * y)
			var lock := 0.46 + 0.26 * cos(fall) + 0.23 * sin(1.6 * fall - 8.0 * y)
			var root := y - 0.43 - side * 0.46 + 0.081 * lock
			if root > 0.0:
				var tip := smoothstep(0.15, 0.98, lock) * (1.0 - smoothstep(0.04, 0.42, root))
				var mane := Color("34201b").lerp(Color("814935"), tip * 0.73 + 0.09 * cos(2.0 * fall))
				return Color("66402e").lerp(mane, smoothstep(0.0, 0.095, root))
		"minotaur_shoulder":
			var strand := 0.48 + 0.26 * cos(18.0 * x + 11.0 * z + 6.0 * y) + 0.22 * cos(24.0 * z + 5.3 * y)
			var ruff := smoothstep(0.48, 0.90, y + 0.07 * strand)
			if ruff > 0.0:
				return Color("64402e").lerp(Color("311e18").lerp(Color("744129"), strand * 0.64), ruff)
		"medusa_shoulder":
			# Three staggered rows of scales fade into the bare arm.
			var height := y + 0.08 * cos(5.0 * x) - 0.09 * z
			if height > 0.57:
				var row := floorf(height * 9.0)
				var u := fposmod(atan2(x - 0.5, z - 0.5) * 1.9 + 0.5 * row, 1.0)
				var rim := smoothstep(0.5, 0.95, fposmod(height * 9.0, 1.0) + 0.8 * absf(u - 0.5))
				var jade := Color("65785d").lerp(Color("a2aa87"), rim)
				return Color("8ba380").lerp(jade, smoothstep(0.57, 0.87, height))
		"polyphemus_torso":
			if z > 0.55 and x > 0.14 and x < 0.9:
				var scar := y - (0.29 + 0.34 * x) + 0.012 * sin(x * 21.0)
				if absf(scar) < 0.033:
					return Color("955c45") if scar < 0.0 else Color("d5a984")
		"cyclops_torso":
			if z > 0.58 and y > 0.69 and absf(side - 0.25) < 0.14:
				return Color("c49375").lerp(Color("aa7357"), smoothstep(0.72, 0.94, y))
		"cyclops_upperArmR", "polyphemus_upperArmL":
			# Umber pigment on the dominant shoulder, with a thin ochre edge.
			var stripe := absf(y - 0.56 + 0.15 * (z - 0.5))
			if stripe < 0.1:
				return Color("633c30") if stripe < 0.067 else Color("c89961")
		"troll_torso", "troll_upperArmL", "troll_upperArmR":
			var ridge := y + 0.055 * sin(x * 25.0 + z * 9.0) - z * 0.10
			if ridge > 0.53:
				var grain := 0.5 + 0.5 * cos(y * 17.0 + 3.0 * sin(side * 12.0 + z * 7.0))
				var moss := Color("454d36").lerp(Color("78784c"), grain)
				return Color("76825c").lerp(moss, smoothstep(0.53, 0.85, ridge))
	if profile.begins_with("talos_"):
		if profile == "talos_head" and z > 0.64 and y > 0.39 and y < 0.79:
			return NO_PAINT  # eyes and mouth
		if profile == "talos_shinR" and z < 0.23 and x > 0.34 and x < 0.64 and y < 0.43:
			return Color("554035").lerp(Color("89623b"), clampf(y * 2.3, 0.0, 1.0))
		var seam := 0.019 if profile == "talos_torso" else 0.031
		var edge := y + (z - 0.5) * (0.038 if profile == "talos_torso" else 0.095)
		if absf(edge - 0.24) < seam or absf(edge - 0.73) < seam:
			return Color("544331").lerp(Color("496055"), smoothstep(0.21, 0.35, side))
		if absf(edge - 0.267) < seam * 0.65 or absf(edge - 0.757) < seam * 0.65:
			return Color("bb8754")
		if profile in ["talos_torso", "talos_head"] and absf(x - 0.50) < 0.045 and z > 0.72:
			return Color("db9e5d")
		return Color("8f593a").lerp(Color("b97e4a"), clampf(y, 0.0, 1.0))
	return NO_PAINT

## Shape the rendered relief of the membrane, brow and ear without assigning new
## voxels to a part. FineBody clamps this inset to each cell's existing owner.
static func has_relief(profile: String) -> bool:
	return profile.begins_with("dragon_wing_") or profile.begins_with("hydra_head_") or profile == "elephant_ear"

static func relief(profile: String, q: Vector3) -> Vector3:
	if profile.begins_with("dragon_wing_"):
		var tip := q.x if profile.ends_with("right") else 1.0 - q.x
		var rib := 0.5 + 0.5 * cos(TAU * (q.z * 3.1 + 0.66 * tip + 0.8 * tip * tip))
		# Adjacent boxes overlap by 4%. Deeper per-cell displacement
		# tears bright lines through the thin membrane under backlighting.
		return Vector3.DOWN * (0.032 * rib * smoothstep(0.06, 0.28, tip))
	if profile.begins_with("hydra_head_"):
		var brow := smoothstep(0.58, 0.83, q.y) * smoothstep(0.40, 0.85, q.z)
		return Vector3.DOWN * (0.16 * brow * (0.6 + 0.2 * float(profile.right(1).to_int())))
	var outer := smoothstep(0.30, 0.48, absf(q.x - 0.5))
	return Vector3.BACK * (0.25 * outer * sin(PI * q.y))

## Only the ninth value in a fine cell can change here. The same filtered palette goes through
## native and script rendering, including material, fine-cell removal and repaint after damage.
static func detail(d: Dictionary, species: String, part: String, grid: Vector3i, beast: bool, palette_id: String) -> Dictionary:
	return paint_detail(d, species, part, grid, beast, palette_id, _details)

## A staged build supplies its own private palette cache and publishes it on the
## main thread after the job completes. Both paths use exactly the same paint.
static func paint_detail(d: Dictionary, species: String, part: String, grid: Vector3i, beast: bool, palette_id: String, cache: Dictionary) -> Dictionary:
	var profile := _profile(species, part, beast, true)
	if profile == "" or d.is_empty():
		return d
	var key := palette_id + "|" + profile + "|" + part
	if cache.has(key):
		return cache[key]
	var cells: PackedInt32Array = (d.cells as PackedInt32Array).duplicate()
	if beast:
		# Each rest-pose swatch follows its own cell, even in the moving jaw.
		# Keep the material and ownership bits of the original sculpture.
		var scales: PackedInt32Array = d.get("scales", PackedInt32Array())
		if scales.size() * CELL != cells.size():
			return d
		for index in scales.size():
			var slot := index * CELL + 8
			cells[slot] = (cells[slot] & ~0xffffff) | (scales[index] & 0xffffff)
	else:
		_paint_cells(cells, profile, grid, species, d.get("palette", []))
	var out := d.duplicate()
	out.cells = cells
	if species == "polyphemus":
		out.cloth = [0.60, 0.50, 0.37, COAT]
	if species in ["dragon", "basilisk", "hydra", "python", "scorpion"]:
		out.matte_scales = true
	if has_relief(profile):
		out.relief = profile
	cache[key] = out
	return out

static func _paint_cells(cells: PackedInt32Array, profile: String, grid: Vector3i, species: String, palette: Array) -> void:
	var size := Vector3(grid) * 2.0
	for i in range(0, cells.size(), CELL):
		var old := cells[i + 8]
		var q := (Vector3(cells[i], cells[i + 1], cells[i + 2]) + Vector3.ONE * 0.5) / size
		if old != 0 and (old > palette.size() or int(palette[old - 1][4]) != 1):
			# The shepherd's fleece and the troll's moss are already coat cells.
			if old <= palette.size() and int(palette[old - 1][3]) == COAT and species in ["polyphemus", "troll"]:
				var scallop := cos(q.x * 32.0 + sin(20.0 * q.z)) * sin(27.0 * q.z + 17.0 * q.y)
				var tip := 0.43 + 0.24 * scallop + 0.17 * cos(q.x * 23.0 - q.z * 14.0 + q.y * 22.0)
				var col := Color("947958").lerp(Color("d7c7a7"), tip) if species == "polyphemus" else Color("485035").lerp(Color("77784b"), tip)
				cells[i + 8] = OWN_COLOR | (COAT << 24) | (col.to_rgba32() >> 8)
			elif old == 1 and species in ["polyphemus", "cyclops"]:
				# Kept on their original dark chest-hair cells.
				var root := Color("796a59") if species == "polyphemus" else Color("553628")
				cells[i + 8] = OWN_COLOR | (2 << 24) | (root.to_rgba32() >> 8)
			continue
		var paint := _paint(profile, q)
		if paint.a == 0.0:
			continue
		var kind := BRONZE if species == "talos" else (COAT if species == "minotaur" else 0)
		cells[i + 8] = OWN_COLOR | (kind << 24) | (paint.to_rgba32() >> 8)

## A restyle must preserve wounds and scars. Only restore paint which is still present and only
## paint cells on the original surface (including when the switch first runs after a fight).
static func classic(p, species: String, on: bool, beast: bool) -> void:
	var saved: Dictionary = p.get_meta("campaign_art", {})
	var changed := []
	for i in saved:
		if p.colors[i] == saved[i][1]:
			p.colors[i] = saved[i][0]
			changed.append(i)
	if p.has_meta("campaign_art"):
		p.remove_meta("campaign_art")
	var profile := _profile(species, String(p.part_name), beast, false) if on else ""
	if profile != "" and not p.missing and p.prosthetic == "":
		var original: PackedInt32Array = p.cell_map()
		var coat: PackedColorArray = p.get_meta("spawn_coat", PackedColorArray())
		var grid: Vector3i = p.grid
		var scales := PackedInt32Array()
		if beast and species != "nemean":
			scales = FineBody.beast_data(species, String(p.part_name)).get("classic_scales", scales)
		var baked := scales.size() == grid.x * grid.y * grid.z
		# Only the dedicated horn and tusk parts may tint the bone material.
		# Exposed bone in a cut on any other part keeps its natural colour.
		var horn := baked and (String(p.part_name).begins_with("horn") or String(p.part_name).begins_with("tusk"))
		var painted := {}
		for i in p.fx.size():
			if p.alive[i] == 0 or p.scarred.has(i):
				continue
			# The old lion mesh includes plain flesh on the intact outer hull.
			# Only the original hull can take the coat. A fresh cut stays exposed.
			if p.kinds[i] not in SKIN and not (horn and p.kinds[i] == 6) and not (species == "nemean" and i < coat.size() and p.kinds[i] == 9 and p.organ[i] == 0 and p.bone[i] == 0):
				continue
			if saved.has(i) and p.colors[i] != saved[i][0]:
				continue
			if i < coat.size():
				# Preserve any marks applied since spawn, even after several detail switches.
				if p.colors[i] != coat[i]:
					continue
			elif p.colors[i].r > p.colors[i].g * 2.2 and p.colors[i].r > p.colors[i].b * 2.2 and p.colors[i].g < 0.18:
				continue  # blood
			var cell := Vector3i(p.fx[i], p.fy[i], p.fz[i])
			var color: Color
			if baked:
				var rgb := scales[(cell.x * grid.y + cell.y) * grid.z + cell.z]
				color = Color.hex((rgb << 8) | 255)
			elif beast and species != "nemean":
				continue
			else:
				color = _paint(profile, (Vector3(cell) + Vector3.ONE * 0.5) / Vector3(grid))
			if color.a == 0.0 or not _outside(cell, grid, original):
				continue
			var before: Color = p.colors[i]
			var after := color
			if baked:
				after = before.lerp(color, 0.94 if species == "dragon" else 0.84)
			if species == "nemean":
				var grain: float = p.grain(i)
				after = Color(color.r * grain, color.g * grain, color.b * grain)
			painted[i] = [before, after]
			p.colors[i] = after
			changed.append(i)
		if not painted.is_empty():
			p.set_meta("campaign_art", painted)
	if not changed.is_empty():
		p.refresh_colors(changed)

static func _outside(cell: Vector3i, grid: Vector3i, original: PackedInt32Array) -> bool:
	for dir: Vector3i in SIDES:
		var c := cell + dir
		if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= grid.x or c.y >= grid.y or c.z >= grid.z:
			return true
		if original[(c.x * grid.y + c.y) * grid.z + c.z] == 0:
			return true
	return false

## Fine heads are laid out in third-voxel units by gen_fine_giant_heads.
## Work in the same centred coordinates. Bright eyes and the underlying
## material slots are always those of the original face.
static func monster_face(species: String, c: Array, base: Color) -> Color:
	var kind := int(c[11])
	if kind == 12:
		return base
	var side := absf(float(c[0]) - 14.5)
	var y := float(c[1]) - 17.5
	var z := float(c[2]) - 14.5
	var strand := 0.5 + 0.5 * cos(1.27 * side + 0.36 * z + sin(y * 0.52))
	match species:
		"minotaur":
			if kind == 6:
				# Growth rings follow the horn's bend, tapering into a dark tip.
				var arc := side - 10.0 + 0.73 * (y - 9.0) + 0.26 * z
				var ivory := Color("79503a").lerp(Color("e1c895"), smoothstep(1.0, 16.0, arc))
				ivory = ivory.lerp(Color("3c312c"), smoothstep(20.5, 29.0, arc))
				var ring := smoothstep(0.32, 0.96, cos(2.0 * arc))
				return ivory.darkened(0.25 * ring * (1.0 - smoothstep(12.0, 23.0, arc)))
			if kind == 8:
				var blaze := (1.0 - smoothstep(0.2, 2.9 + 0.18 * y, side)) * smoothstep(3.0, 9.0, z)
				var jaw := smoothstep(-12.5, -4.0, y) * smoothstep(5.0, 14.0, z)
				var coat := Color("301d18").lerp(Color("764229"), 0.33 + strand * 0.36 + 0.22 * jaw)
				var socket := Vector2((side - 8.7) / 3.5, (y - 2.6) / 3.1).length()
				coat = coat.darkened(0.42 * (1.0 - smoothstep(0.5, 1.6, socket)) * smoothstep(4.0, 9.0, z))
				return coat.lerp(Color("bb8150"), blaze * 0.76)
			if kind == 2:
				return Color("352019").lerp(Color("603b28"), strand * 0.65)
			if kind == 0 and base.r > 0.15:
				return Color("352322").lerp(Color("936450"), smoothstep(-10.5, -1.0, y) * 0.76)
			if kind == 4:
				return Color("885428").lerp(Color("dbab52"), smoothstep(-12.5, -7.5, y))
		"troll":
			if kind == 6:
				return Color("826443").lerp(Color("ddc39a"), smoothstep(-13.0, -6.0, y))
			if kind == 8:
				return Color("3a452f").lerp(Color("6c7447"), strand * 0.69)
			if kind == 0 and base.g > base.r:
				var temple := smoothstep(6.0, 13.0, side) * smoothstep(-3.0, 6.0, y)
				var hide := base.lerp(Color(base.g, base.g * 0.95, base.g * 0.67), 0.34)
				var socket := Vector2((side - 4.6) / 2.8, (y - 1.9) / 2.6).length()
				hide = hide.darkened(0.40 * (1.0 - smoothstep(0.76, 1.39, socket)) * smoothstep(7.0, 10.0, z))
				return hide.lerp(Color("414733"), temple * (0.34 + 0.29 * strand))
		"medusa":
			if kind == 0 and base.g > base.r and base.g > 0.12:
				# Muted jade shadows retain the individual markings on each coil.
				if y > 11.0 or side > 13.5 or z < 0.0:
					var value := base.get_luminance()
					return (base * Color(0.80, 0.84, 0.84)).lerp(Color(value, value * 0.96, value * 0.78), 0.38)
				if z > 8.0:
					var lid := absf(y + 0.8 - 0.31 * (side - 5.5))
					var liner := smoothstep(3.0, 6.0, side) * (1.0 - smoothstep(0.3, 2.2, lid))
					return base.lerp(Color("254338"), liner * 0.83)
		"talos", "titan":
			if kind == 4:
				var socket := Vector2((side - 5.2) / 4.7, (y - 2.2) / 3.4).length()
				var recess := smoothstep(7.5, 11.5, z) * (1.0 - smoothstep(0.75, 1.45, socket))
				if y > 7.0:
					var ring := absf(y - 10.0 + 0.09 * z)
					if ring < 1.45:
						return Color("663e29") if ring < 0.72 else Color("dfad57")
				return base.lerp(Color("40271f"), recess * 0.81)
			if kind == 2:
				return base.lerp(Color("835438") if species == "titan" else Color("a7351f"), strand * 0.27)
		"cyclops", "polyphemus":
			var elder := species == "polyphemus"
			# Blend sparse hair cells into a single receding hairline on the scalp.
			var scalp := z < 4.0 and y > -6.0 and not (side < 9.0 and y > 8.0 and z > -6.0)
			if kind == 2 or scalp:
				if elder:
					var wave := 0.5 + 0.5 * cos(side * 1.52 + 0.18 * z + 1.26 * sin(y * 0.38))
					var silver := smoothstep(5.0, 13.0, side) * 0.35 + 0.24 * smoothstep(12.0, 27.0, -y)
					return Color("3e352d").lerp(Color("baafa1"), 0.41 * wave + 0.14 * strand + silver)
				if scalp:
					var fade := smoothstep(0.8, 4.0, z) + 0.4 * smoothstep(10.0, 16.0, y)
					return Color("34261e").lerp(Color("8b6449"), 0.23 * strand + 0.34 * fade)
				return Color("291b16").lerp(Color("5d3927"), strand * 0.56)
			if kind == 0 and z > 4.0:
				var face := smoothstep(4.0, 9.0, z)
				var r := Vector2(side / 4.8, (y - 2.5) / 3.9).length()
				if r < 1.025 and z > 12.0:
					# Shadow from the upper lid and a warm, rounded lower lid.
					# Keep the original iris and pupil, including the elder's clouded eye.
					var upper := 4.7 + 0.11 * side
					var lower := -0.3 + 0.058 * side * side
					var distance := minf(upper - y, y - lower)
					var lid := Color("643a2a") if y < 1.8 else Color("41241d")
					return lid.lerp(base, smoothstep(-0.4, 1.23, distance))
				var hood := 1.0 - smoothstep(1.11, 1.91, r)
				var skin := base.lerp(Color("452920"), face * hood * 0.88)
				# Sweep the crease up toward the temples, then undercut the cheekbone.
				var crease := absf(y - 9.7 - 0.22 * side - 0.5 * sin(0.62 * side))
				var cheek := smoothstep(4.5, 9.0, side) * (1.0 - smoothstep(1.0, 4.0, absf(y + 5.6 - 0.14 * side)))
				skin = skin.darkened(face * (0.23 * cheek + 0.24 * (1.0 - smoothstep(0.2, 1.5, crease))))
				if elder:
					var fold := absf(y - 0.66 * side + 4.7)
					return skin.darkened(face * smoothstep(5.5, 9.0, side) * 0.29 * (1.0 - smoothstep(0.0, 1.2, fold)))
				var stubble := smoothstep(5.9, 10.0, -y) * smoothstep(4.5, 8.0, side + maxf(0, -y - 10.0))
				return skin.lerp(Color("452d24"), stubble * (0.28 + 0.19 * strand))
	return base


## The two one-eyed giants have a shared lattice. Work at the corners of the
## smooth skin, where every cell touching a point receives exactly the same
## depth change. Its parent, transform and cut surface stay where they were.
static func cyclops_relief(at: PackedInt32Array, corners: PackedFloat32Array) -> void:
	for i in range(0, at.size(), 3):
		if at[i + 2] < 21:
			continue
		for k in 8:
			var x := absf(at[i] + (k & 1) - 15.0)
			var y := at[i + 1] + ((k >> 1) & 1) - 18.0
			var z := at[i + 2] + (k >> 2) - 15.0
			var orbit := Vector2(x / 5.8, (y - 2.5) / 4.5).length()
			var eye := 1.0 - smoothstep(0.52, 1.42, orbit)
			var brow := (1.0 - smoothstep(0.6, 3.7, absf(y - 6.7 - 0.14 * x))) * (1.0 - smoothstep(6.1, 10.5, x))
			var jaw := 1.0 - smoothstep(1.0, 5.0, absf(y + 13.0 + 0.24 * x))
			var cheek := smoothstep(4.0, 8.0, x) * (1.0 - smoothstep(1.0, 5.0, absf(y + 2.2)))
			var depth := 0.57 * brow - 0.50 * eye + 0.37 * jaw + 0.26 * cheek
			corners[32 * (i / 3) + 4 * k + 2] += depth * smoothstep(6.0, 11.0, z)
