extends RefCounted
## Campaign surface treatments. The detailed look uses the same packed cell, material and
## ownership format as the original sculpture. Classic paints existing, intact outside cells.

const CELL := 9
const OWN_COLOR := 1 << 30
const EvolutionDebug = preload("res://scripts/game/evolution_debug.gd")
const Motion = preload("res://scripts/fighter/monster_art_motion.gd")
const BRONZE := 4
const COAT := 8
const STONE := 6
const NO_PAINT := Color(0, 0, 0, 0)
const HYDRA_COLORS := [Color("aec270"), Color("719bba"), Color("cfad65"), Color("b8755f"), Color("6cae9f")]
const SKIN := [0, 2, 8, 10, 11]
const SIDES := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.DOWN, Vector3i.UP, Vector3i.BACK, Vector3i.FORWARD]
const BEASTS := ["nemean", "dragon", "hydra", "cerberus", "manticore", "elephant", "griffin", "phoenix", "basilisk", "chimera", "mammoth"]
const GIANTS := ["talos", "titan", "minotaur", "polyphemus", "cyclops"]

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
		if species not in BEASTS:
			return ""
		var head := part.to_lower().contains("head")
		var wing := part.begins_with("wing")
		match species:
			"nemean":
				# Detailed Nemean has its own sculpt and palette.
				if not detail:
					if head:
						return "nemean_head"
					if part == "tuft":
						return "nemean_tuft"
					return "nemean_chest" if part == "beastBody" else "nemean_fur"
			"dragon":
				if wing:
					return "dragon_wing_left" if part.ends_with("L") else "dragon_wing_right"
				if part in ["hornL", "hornR"]:
					return "dragon_horn"
				if part == "spines":
					return "dragon_ridge"
				if head:
					return "dragon_jaw"
				if part in ["beastBody", "neck", "tail"]:
					return "dragon_" + part
				if part.begins_with("leg"):
					return "dragon_foot" if part.ends_with("Lo") else "dragon_leg"
				if part == "tailFin":
					return "dragon_tail"
			"hydra":
				if head:
					return "hydra_head_" + ("0" if part == "beastHead" else part.right(1))
				if part.begins_with("neck"):
					return "hydra_neck_" + part.right(1)
			"cerberus":
				if head:
					return "cerberus_" + part
				if part.begins_with("neck"):
					return "cerberus_ruff"
			"manticore":
				if head or part == "beastBody" or part == "stinger":
					return "manticore_" + part
				if wing:
					return "manticore_wing"
				if part.begins_with("tail"):
					return "manticore_tail"
			"elephant", "mammoth":
				if head:
					return "elephant_ear" if species == "elephant" else "mammoth_head"
				if part.begins_with("trunk"):
					return "elephant_trunk"
				if species == "elephant" and part.begins_with("leg"):
					return "elephant_fold"
			"griffin", "phoenix":
				if wing:
					return species + ("_left" if part.ends_with("L") else "_right")
				if species == "phoenix" and part.begins_with("tail"):
					return "phoenix_tail"
				if part in ["beastBody", "ruff", "tuft", "neck"]:
					return species + "_ruff"
			"basilisk":
				if part == "crest":
					return "basilisk_crest"
				if head or part == "neck":
					return "basilisk_scales"
			"chimera":
				if head:
					return "chimera_" + part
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
			"polyphemus", "cyclops":
				if part == "torso":
					return species + "_torso"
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
		"dragon_horn":
			return Color("633d2d").lerp(Color("d0a36e"), smoothstep(0.0, 1.0, y))
		"dragon_ridge":
			return Color("591924").lerp(Color("732225"), smoothstep(0.26, 1.0, y))
		"dragon_jaw":
			var crest := smoothstep(0.52, 0.75, y)
			var cheek := Color("882b25").lerp(Color("491924"), crest)
			var chin := smoothstep(0.48, 0.66, z) * (1.0 - smoothstep(0.015, 0.15, y))
			return cheek.lerp(Color("91422c"), chin)
		"dragon_leg", "dragon_foot":
			# Keep the same red at the knee, then darken towards the claws.
			var t := smoothstep(0.0, 0.96, y)
			return Color("4b1b20").lerp(Color("872821"), t) if profile == "dragon_foot" else Color("872821").lerp(Color("992d22"), t)
		"dragon_beastBody", "dragon_neck", "dragon_tail":
			# A single continuous bib. Part-local +Z points out of the throat
			# but along the belly, so the plates run on different axes.
			var neck := profile == "dragon_neck"
			var along := y if neck else z
			var back := 1.0 - z if neck else y
			var hide := Color("a23324").lerp(Color("581924"), smoothstep(0.33, 0.98, back))
			var plate := 0.5 + 0.5 * cos(TAU * along * (6.0 if neck else 8.0))
			var breast := Color("b97842").lerp(Color("cd9352"), plate)
			var depth := z if neck else 1.0 - y
			if profile == "dragon_beastBody":
				depth = maxf(depth, z - 0.20 * y)
			var width := 0.36 if neck else 0.24
			var bib := smoothstep(0.65, 0.80, depth) * (1.0 - smoothstep(width - 0.08, width + 0.05, side))
			return hide.lerp(breast, bib)
		"cerberus_beastHead":
			if y > 0.53 and z > 0.57 and absf(x - 0.28 - (y - 0.7) * 0.32) < 0.047:
				return Color("d3a78c")
			if y > 0.54 and z > 0.44 and side < 0.22:
				return Color("ae6b49")
		"cerberus_headL":
			if z > 0.37 and y > 0.44 and absf(side - 0.25 - (y - 0.5) * 0.31) < 0.17:
				return Color("b1ada5")
		"cerberus_headR":
			if y > 0.45 and z > 0.63 and absf(x - 0.73 - (y - 0.65) * 0.32) < 0.065:
				return Color("9a735c")
			if z > 0.54 and y < 0.51:
				return Color("bc9b70")
			if z > 0.51 and y > 0.54:
				return Color("302d30")
		"cerberus_ruff":
			if z > 0.62 or y > 0.58:
				return Color("332926").lerp(Color("74564b"), _scale_ridge(x * 6.0 + y, z * 7.0))
		"manticore_beastHead":
			if y > 0.58 and z > 0.62 and side > 0.12:
				return Color("64423a")
		"manticore_beastBody":
			if z > 0.52 and y > 0.42:
				return Color("823f2c").lerp(Color("c57750"), 0.5 + 0.5 * cos(TAU * (z * 4.0 + y * 2.1)))
		"manticore_stinger":
			return Color("56352e").lerp(Color("d6aa64"), smoothstep(0.30, 0.84, z))
		"manticore_wing":
			return Color("462932").lerp(Color("85585e"), _scale_ridge(x * 3.0, z * 6.0 + x))
		"manticore_tail":
			if y > 0.34:
				return Color("664337").lerp(Color("a07058"), _scale_ridge(y * 4.0 + x, z * 7.0))
		"elephant_ear":
			if side > 0.28:
				var rim := smoothstep(0.33, 0.47, side)
				var fold := _scale_ridge(y * 7.0 + side * 2.0, z * 4.0 + side)
				return Color("684c50").lerp(Color("a98580"), maxf(rim, fold * 0.64))
		"elephant_trunk":
			return Color("625758").lerp(Color("a89083"), _scale_ridge(side * 3.0, y * 11.0 + z * 2.6))
		"mammoth_head":
			if y > 0.54:
				return Color("503227").lerp(Color("896348"), _scale_ridge(x * 8.0, z * 6.0 + y))
		"elephant_fold":
			if y > 0.16 and y < 0.86 and fposmod(y * 4.7 + side * 0.55, 1.0) < 0.22:
				return Color("625958")
		"phoenix_tail":
			if z < 0.43:
				return Color("db7431").lerp(Color("f4bd66"), clampf(1.0 - z * 2.0, 0.0, 1.0))
		"griffin_ruff", "phoenix_ruff":
			if y > 0.42 or z > 0.58:
				var feather := _scale_ridge(x * 9.0 + z, y * 7.0 + z * 4.0)
				return Color("8a4029").lerp(Color("efad5d"), feather) if profile == "phoenix_ruff" else Color("6c4f36").lerp(Color("e3d0a3"), feather)
		"basilisk_crest":
			if y > 0.46:
				return Color("a17237").lerp(Color("d5b567"), clampf((y - 0.46) * 1.65, 0.0, 1.0))
		"basilisk_scales":
			if y > 0.54 or (z > 0.45 and side < 0.27):
				return Color("45553b").lerp(Color("9b9955"), _scale_ridge(x * 7.0, z * 8.0 + y * 3.0))
		"chimera_beastHead", "chimera_goatHead", "chimera_snakeHead":
			if z > 0.52 and (y > 0.55 or y < 0.33):
				return Color("ad6d45") if profile == "chimera_beastHead" else (Color("b3a79b") if profile == "chimera_goatHead" else Color("7b8c4f"))
		"titan_torso":
			# A diagonal royal sash and a seal high on the rear. It reads on the unarmored
			# body as cloth and paint; it has no armor entry.
			if z < 0.22 and absf(x - 0.59) + absf(y - 0.71) * 0.8 < 0.16:
				return Color("d7a451")
			if absf(y - (0.31 + x * 0.53)) < 0.12:
				return Color("642c3b") if absf(y - (0.31 + x * 0.53)) < 0.08 else Color("c18e49")
		"titan_upperArmL", "titan_upperArmR":
			if profile.ends_with("L") and y > 0.57:
				return Color("8b4e47").lerp(Color("d7a451"), clampf((y - 0.68) * 4.0, 0.0, 1.0))
		"minotaur_hoof":
			if y < (0.7 if z > 0.47 else 0.47):
				return Color("402d2a") if absf(x - 0.5) > 0.08 else Color("261d1d")
		"minotaur_nape":
			if y > 0.68 and z < 0.61:
				return Color("59372c").lerp(Color("80513a"), 0.5 + 0.5 * cos(TAU * (side * 6.8 + y * 1.6)))
		"polyphemus_torso":
			if z > 0.55 and absf(y - (0.29 + 0.34 * x)) < 0.034:
				return Color("9a6752")
		"cyclops_torso":
			if z > 0.58 and y > 0.69 and absf(side - 0.25) < 0.14:
				return Color("c49375")
	if profile.begins_with("hydra_head_"):
		var index := clampi(profile.right(1).to_int(), 0, 4)
		var brow: Color = HYDRA_COLORS[index]
		if z > 0.34 and y > 0.46 and (side > 0.12 or y > 0.68):
			return brow.darkened(0.37 - smoothstep(0.46, 0.76, y) * 0.29)
		if y < 0.42 and z > 0.41:
			return brow.darkened(0.46)
	if profile.begins_with("hydra_neck_"):
		var tint: Color = HYDRA_COLORS[clampi(profile.right(1).to_int(), 0, 4)]
		if z > 0.55 and side < 0.28:
			return tint.darkened(0.48 - _scale_ridge(z * 3.0, y * 7.0) * 0.22)
		if z < 0.36:
			return Color("334943").lerp(tint.darkened(0.55), _scale_ridge(x * 7.0, y * 10.0))
	if profile.begins_with("talos_"):
		if profile == "talos_head" and z > 0.64 and y > 0.39 and y < 0.79:
			return NO_PAINT  # eyes and mouth
		if profile == "talos_shinR" and z < 0.23 and x > 0.34 and x < 0.64 and y < 0.43:
			return Color("554035").lerp(Color("89623b"), clampf(y * 2.3, 0.0, 1.0))
		var seam := 0.019 if profile == "talos_torso" else 0.031
		var edge := y + (z - 0.5) * (0.038 if profile == "talos_torso" else 0.095)
		if absf(edge - 0.24) < seam or absf(edge - 0.73) < seam:
			return Color("865835")
		if absf(edge - 0.267) < seam * 0.65 or absf(edge - 0.757) < seam * 0.65:
			return Color("bb8754")
		if profile in ["talos_torso", "talos_head"] and absf(x - 0.50) < 0.045 and z > 0.72:
			return Color("db9e5d")
		return Color("8f593a").lerp(Color("b97e4a"), clampf(y, 0.0, 1.0))
	if profile.ends_with("_left") or profile.ends_with("_right"):
		var reach := x if profile.ends_with("right") else 1.0 - x
		var rib := fposmod(z * 3.1 + 0.66 * reach + 0.8 * reach * reach, 1.0)
		if profile.begins_with("dragon"):
			var membrane := Color("6f2528").lerp(Color("913429"), sin(PI * rib))
			return Color("432029").lerp(membrane, smoothstep(0.01, 0.24, minf(rib, 1.0 - rib)))
		elif profile.begins_with("griffin"):
			if rib < 0.16:
				return Color("6b4d36")
			if rib > 0.74:
				return Color("c2a57b")
		elif rib < 0.17 or rib > 0.75:
			return Color("a94222") if rib < 0.17 else Color("f1ad52")
	return NO_PAINT

static func _scale_ridge(row: float, column: float) -> float:
	var scale := fposmod(row + float(floori(column) % 2) * 0.5, 1.0)
	return smoothstep(0.22, 0.71, scale) * (1.0 - smoothstep(0.79, 1.0, scale))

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
	var size := Vector3(grid) * 2.0
	var palette: Array = d.get("palette", [])
	var tint_stone := profile in ["dragon_ridge", "dragon_horn", "dragon_beastBody"] or profile.begins_with("dragon_wing_")
	for i in range(0, cells.size(), CELL):
		var old := cells[i + 8]
		var kind := (old >> 24) & 63
		if beast and kind not in [2, 8, 10, 11] and not (kind == STONE and tint_stone):
			continue
		if not beast and old != 0 and (old > palette.size() or int(palette[old - 1][4]) != 1):
			continue
		var q := (Vector3(cells[i], cells[i + 1], cells[i + 2]) + Vector3.ONE * 0.5) / size
		var paint := _paint(profile, q)
		if paint.a == 0.0:
			continue
		if beast:
			var source := Color8((old >> 16) & 255, (old >> 8) & 255, old & 255)
			var coverage := 0.76 if profile.begins_with("hydra_head_") else 0.55
			if species == "dragon":
				# Retain just the sculpt's low-contrast variation. Do not
				# layer a second high-frequency pattern over the scale relief.
				if kind == 2 and profile == "dragon_jaw":
					continue
				coverage = 0.94
			paint = source.lerp(paint, coverage)
		else:
			kind = BRONZE if species == "talos" else (COAT if species == "minotaur" else 0)
		cells[i + 8] = OWN_COLOR | (kind << 24) | (paint.to_rgba32() >> 8)
	var out := d.duplicate()
	out.cells = cells
	if species == "dragon":
		out.matte_scales = true
	if has_relief(profile):
		out.relief = profile
	cache[key] = out
	return out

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
		var coat: PackedColorArray = p.get_meta("dragon_coat" if species == "dragon" else "nemean_coat", PackedColorArray())
		var grid: Vector3i = p.grid
		var painted := {}
		for i in p.fx.size():
			if p.alive[i] == 0 or p.scarred.has(i):
				continue
			# The old lion mesh includes plain flesh on the intact outer hull.
			# Only the original hull can take the coat. A fresh cut stays exposed.
			if p.kinds[i] not in SKIN and not (species == "nemean" and i < coat.size() and p.kinds[i] == 9 and p.organ[i] == 0 and p.bone[i] == 0):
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
			var color := _paint(profile, (Vector3(cell) + Vector3.ONE * 0.5) / Vector3(grid))
			if color.a == 0.0 or not _outside(cell, grid, original):
				continue
			var before: Color = p.colors[i]
			var after := before.lerp(color, 0.65) if beast and species != "nemean" else color
			if species == "dragon":
				after = before.lerp(color, 0.94)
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
