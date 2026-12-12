extends RefCounted
## Menus use the same rules as a fighter. Protection is for one intact plate at
## the spot struck. There is no blanket damage reduction over uncovered skin.
const Art = preload("res://scripts/ui/armour_art.gd")

## Use the same lighting and the real remaining plates for each fitting.
static func fitting(wear: Dictionary = {}) -> ArmourStage:
	var stage := ArmourStage.make("")
	for source in stage.stage.vp.get_children():
		if source is DirectionalLight3D:
			source.light_energy *= 0.55
		elif source is WorldEnvironment:
			source.environment.ambient_light_energy = 0.48
	if not wear.is_empty():
		stage.built.connect(func(): stage.man.apply_armor_wear(wear))
	return stage

static func icon(id: String, px := 52) -> TextureRect:
	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(px, px)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.texture = Art.texture(id)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

## The chips in campaign gear and the massScale on a design count in
## Weapon.setup/reweigh. A preset and a design have the same weight.
static func hand_kg(loadout: Dictionary) -> float:
	var kg := 0.0
	for side in ["R", "L"]:
		var held = loadout.get("main" if side == "R" else "off")
		if held is String and Data.presets.has(held):
			held = Data.preset(held)
		if not (held is Dictionary) or held.get("voxels", []).is_empty():
			continue
		var lost := {}
		for chip in loadout.get("worn", {}).get(side, []):
			lost[int(chip)] = true
		var mass := 0.0
		var cells: Array = held.voxels
		for i in cells.size():
			if not lost.has(i):
				mass += float(Data.material(cells[i][3]).get("mass", 0.02))
		kg += maxf(0.05, mass * float(held.get("massScale", 1.0)))
	return kg

static func armour_kg(ids: Array, wear: Dictionary = {}) -> float:
	var kg := 0.0
	for id in ids:
		kg += Armory.kg(id) * Armory.condition(id, wear)
	return kg

static func protection(id: String) -> String:
	var blocked := 1.0 - Fighter.armour_pass("blunt", Armory.protection(id), 0.0)
	return Loc.t("One plate · −%.1f%% blunt impact") % (100.0 * blocked)

static func details(id: String, wear: Dictionary = {}) -> String:
	var material := String(Data.armor.get(id, {}).get("mat", "iron")).capitalize()
	var n := Armory.plates_lost(id, wear)
	return Loc.t(material) + " · " + (Loc.t("%.2f kg") % armour_kg([id], wear)) + " · " + (Loc.t("%d/%d plates") % [n[1] - n[0], n[1]])

static func replacement(worn: Array, id: String, wear: Dictionary = {}) -> String:
	var swapped := PackedStringArray()
	for old in worn:
		if old != id and Armory.clashes(old, id):
			swapped.append(Loc.t("%s · %.1f kg") % [Loc.t(Data.armor[old].name), armour_kg([old], wear)])
	return "" if swapped.is_empty() else Loc.t("Replaces your %s") % ", ".join(swapped)

static func summary(ids: Array, strength := 1.0, wear: Dictionary = {}, hands := 0.0) -> String:
	var kg := armour_kg(ids, wear) + hands
	var cost := Armory.burden(kg, strength)
	return Loc.t("Total load %.1f kg · pace %.1f%% · stamina cost ×%.2f") % [kg, cost.pace * 100.0, cost.breath]

static func compare(before: Array, after: Array, strength := 1.0, wear: Dictionary = {}, hands := 0.0, mended := "") -> String:
	var then := armour_kg(before, wear) + hands
	var now := armour_kg(after, Armory.mend(wear, mended).wear if mended != "" else wear) + hands
	var a := Armory.burden(then, strength)
	var b := Armory.burden(now, strength)
	return Loc.t("Total load %.1f → %.1f kg · pace %.1f → %.1f%% · stamina cost ×%.2f → ×%.2f") % [then, now, a.pace * 100.0, b.pace * 100.0, a.breath, b.breath]
