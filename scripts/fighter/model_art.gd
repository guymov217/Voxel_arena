extends RefCounted
## Campaign surface treatments. The detailed look uses the same packed cell, material and
## ownership format as the original sculpture. Classic paints existing, intact outside cells.

const CELL := 9
const OWN_COLOR := 1 << 30
const EvolutionDebug = preload("res://scripts/game/evolution_debug.gd")
const BRONZE := 4
const COAT := 8
const STONE := 6
const NO_PAINT := Color(0, 0, 0, 0)
const SKIN := [0, 2, 8, 10, 11]
const SIDES := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.DOWN, Vector3i.UP, Vector3i.BACK, Vector3i.FORWARD]
const BEASTS := ["nemean", "dragon", "hydra", "cerberus", "manticore", "elephant", "griffin", "phoenix", "basilisk"]
const GIANTS := ["talos", "titan", "minotaur", "polyphemus", "cyclops"]

static var _details := {}

static func enabled() -> bool:
	return OS.get_environment("VA_MODEL_ART") != "original" and bool(Save.get_value("settings", {}).get("campaignModelArt", true)) \
		and "models" not in EvolutionDebug.solo("local", Save.coop(), Net.transport != "")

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
				if part in ["spines", "hornL", "hornR"]:
					return "dragon_ridge"
				if head:
					return "dragon_jaw"
			"hydra":
				if head:
					return "hydra_jaw"
			"cerberus":
				if head:
					return "cerberus_" + part
			"manticore":
				if head or part == "beastBody" or part == "stinger":
					return "manticore_" + part
			"elephant":
				if head:
					return "elephant_ear"
				if part.begins_with("trunk") or part.begins_with("leg"):
					return "elephant_fold"
			"griffin", "phoenix":
				if wing:
					return species + ("_left" if part.ends_with("L") else "_right")
				if species == "phoenix" and part.begins_with("tail"):
					return "phoenix_tail"
			"basilisk":
				if part == "crest":
					return "basilisk_crest"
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
		"dragon_ridge":
			return Color("6d524a").lerp(Color("c2a58a"), clampf(y, 0.0, 1.0))
		"dragon_jaw", "hydra_jaw":
			if y < 0.35 and z > 0.44:
				return Color("70664f") if profile == "hydra_jaw" else Color("706360")
		"cerberus_beastHead":
			if y > 0.63 and z > 0.45 and side < 0.22:
				return Color("a37d68")
			if y > 0.66 and z > 0.52 and absf(x - 0.30 - (y - 0.7) * 0.32) < 0.045:
				return Color("d3a78c")
		"cerberus_headL":
			if y > 0.43 and z > 0.39 and absf(side - 0.27 - (y - 0.5) * 0.32) < 0.15:
				return Color("77695c")
		"cerberus_headR":
			if y < 0.48 and z > 0.56:
				return Color("b39a81")
			if y > 0.45 and z > 0.63 and absf(x - 0.73 - (y - 0.65) * 0.32) < 0.065:
				return Color("b48065")
		"manticore_beastHead":
			if y > 0.58 and z > 0.62 and side > 0.12:
				return Color("64423a")
		"manticore_beastBody":
			if z > 0.52 and y > 0.42:
				return Color("823f2c").lerp(Color("c57750"), 0.5 + 0.5 * cos(TAU * (z * 4.0 + y * 2.1)))
		"manticore_stinger":
			return Color("674238").lerp(Color("c59373"), clampf(z, 0.0, 1.0))
		"elephant_ear":
			if side > 0.32:
				var rim := clampf((side - 0.44) * 7.0, 0.0, 1.0)
				return Color("775a5c").lerp(Color("a89896"), rim)
		"elephant_fold":
			if y > 0.16 and y < 0.86 and fposmod(y * 4.7 + side * 0.55, 1.0) < 0.22:
				return Color("625958")
		"phoenix_tail":
			if z < 0.43:
				return Color("db7431").lerp(Color("f4bd66"), clampf(1.0 - z * 2.0, 0.0, 1.0))
		"basilisk_crest":
			if y > 0.46:
				return Color("a17237").lerp(Color("d5b567"), clampf((y - 0.46) * 1.65, 0.0, 1.0))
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
			if rib < 0.16:
				return Color("67524d")
			if rib > 0.78:
				return Color("b0836f")
		elif profile.begins_with("griffin"):
			if rib < 0.16:
				return Color("6b4d36")
			if rib > 0.74:
				return Color("c2a57b")
		elif rib < 0.17 or rib > 0.75:
			return Color("a94222") if rib < 0.17 else Color("f1ad52")
	return NO_PAINT

## Only the ninth value in a fine cell can change here. The same filtered palette goes through
## native and script rendering, including material, fine-cell removal and repaint after damage.
static func detail(d: Dictionary, species: String, part: String, grid: Vector3i, beast: bool, palette_id: String) -> Dictionary:
	var profile := _profile(species, part, beast, true)
	if profile == "" or d.is_empty():
		return d
	var key := palette_id + "|" + profile + "|" + part
	if _details.has(key):
		return _details[key]
	var cells: PackedInt32Array = (d.cells as PackedInt32Array).duplicate()
	var size := Vector3(grid) * 2.0
	var palette: Array = d.get("palette", [])
	for i in range(0, cells.size(), CELL):
		var old := cells[i + 8]
		var kind := (old >> 24) & 63
		if beast and kind not in [2, 8, 10, 11] and not (profile == "dragon_ridge" and kind == STONE):
			continue
		if not beast and old != 0 and (old > palette.size() or int(palette[old - 1][4]) != 1):
			continue
		var q := (Vector3(cells[i], cells[i + 1], cells[i + 2]) + Vector3.ONE * 0.5) / size
		var paint := _paint(profile, q)
		if paint.a == 0.0:
			continue
		if beast:
			var source := Color8((old >> 16) & 255, (old >> 8) & 255, old & 255)
			paint = source.lerp(paint, 0.55)
		else:
			kind = BRONZE if species == "talos" else (COAT if species == "minotaur" else 0)
		cells[i + 8] = OWN_COLOR | (kind << 24) | (paint.to_rgba32() >> 8)
	var out := d.duplicate()
	out.cells = cells
	_details[key] = out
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
		var coat: PackedColorArray = p.get_meta("nemean_coat", PackedColorArray())
		var grid: Vector3i = p.grid
		var painted := {}
		for i in p.fx.size():
			if p.alive[i] == 0 or p.scarred.has(i):
				continue
			# The old lion mesh includes plain flesh on the intact outer hull.
			# Only the original hull can take the coat. A fresh cut stays exposed.
			if p.kinds[i] not in SKIN and not (i < coat.size() and p.kinds[i] == 9 and p.organ[i] == 0 and p.bone[i] == 0):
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
