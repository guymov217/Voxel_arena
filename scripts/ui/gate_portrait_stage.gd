extends RefCounted
## Small, display-only sets for the gate's live foe portraits.

const Layout := preload("res://scripts/game/evolution_arenas.gd")
const SETS := {
	"twilight_forest": [
		["cypress_a", -3.1, 4.1, 1.15], ["cypress_b", 3.0, 4.7, 1.03],
		["umbrella_pine", -5.9, 7.6, 1.0], ["umbrella_pine", 5.1, 8.1, 1.15],
		["cypress_a", -0.8, 11.7, 1.35], ["cypress_b", 8.0, 9.4, 1.12],
	],
	"marsh": [
		["rubble_a", -3.8, 3.6, 1.35], ["rubble_b", 4.6, 5.1, 1.25],
		["cypress_b", -6.7, 9.2, 0.84], ["cypress_b", 5.2, 11.6, 0.85],
		["aqueduct", 0.6, 14.5, 0.56],
	],
	"ruined_temple": [
		["column", -3.7, 3.7, 0.89], ["column_broken", 3.8, 5.3, 0.94],
		["fallen_column", 5.2, 4.6, 0.85], ["rubble_b", -4.6, 7.4, 1.25],
		["aqueduct", 0.5, 14.6, 0.72],
	],
	"temple": [
		["colossus", -4.4, 8.0, 0.42], ["altar", 0.7, 7.2, 0.92],
		["brazier_tall", 3.8, 4.8, 0.90], ["brazier_tall", -4.7, 5.2, 0.81],
		["fire_pit", 3.0, 8.0, 1.0],
	],
	"lava_cave": [
		["rubble_a", -4.4, 4.6, 1.95], ["rubble_b", 4.7, 5.8, 2.1],
		["rubble_b", -5.7, 8.2, 3.0], ["rubble_a", 6.4, 11.3, 2.8],
	],
	"frozen_lake": [
		["rubble_a", -4.5, 5.2, 1.2], ["rubble_b", 4.6, 7.1, 0.92],
		["rubble_b", -7.8, 10.6, 1.8],
	],
	"dragon_lair": [
		["rubble_a", -7.0, 6.8, 4.5], ["rubble_b", 8.2, 7.1, 4.8],
		["column_broken", -9.8, 12.5, 2.7], ["fallen_column", 10.0, 7.8, 2.0],
		["rubble_b", 11.0, 13.4, 4.6],
	],
}

static func for_offer(offer: Dictionary) -> String:
	var map_id := String(offer.get("arena", ""))
	return map_id if offer.get("evolution") == true and SETS.has(map_id) else ""

static func build(view: SubViewport, map_id: String, spot: Vector3, direction: Vector3) -> Node3D:
	view.own_world_3d = true
	var spec: Dictionary = Layout.MAPS.get(map_id, {})
	var look: Dictionary = ArenaMap.info(map_id).look
	var stage := Node3D.new()
	stage.name = "PortraitStage"
	view.add_child(stage)
	stage.transform = Transform3D(Basis(Vector3(direction.z, 0, -direction.x), Vector3.UP, direction), spot)
	stage.set_meta("arena", map_id)
	var env := WorldEnvironment.new()
	env.name = "PortraitEnvironment"
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = (look.fog_color as Color).darkened(0.24)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = (look.ambient_color as Color).lightened(0.27)
	env.environment.ambient_light_energy = 0.85
	stage.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = (look.sun_color as Color).lightened(0.34)
	key.light_energy = 1.15
	key.rotation_degrees = Vector3(-38, -145, 0)
	stage.add_child(key)
	var floor_body := StaticBody3D.new()
	floor_body.name = "PortraitFloor"
	floor_body.collision_layer = VoxelPart.LAYER_WORLD
	floor_body.collision_mask = 0
	floor_body.position.y = -0.5
	var floor_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(72.0, 1.0, 72.0)
	floor_shape.shape = shape
	floor_body.add_child(floor_shape)
	stage.add_child(floor_body)
	var boxes := []
	Layout.stone(boxes, Vector3(0, -0.09, 0), Vector3(72.0, 0.18, 72.0), spec.get("ground", look.ground))
	_surfaces(boxes, map_id, spec)
	Layout.batch(stage, "PortraitTerrain", boxes, false)
	for row: Array in SETS[map_id]:
		var asset: String = row[0]
		var prop := VoxelArt.place(stage, asset, Vector3(row[1], 0.0, row[2]), row[1] * 0.075)
		if prop != null:
			prop.scale = Vector3.ONE * float(row[3])
			prop.set_meta("voxel_prop", asset)
			ArenaMap._no_shadow(prop)
	return stage

static func _surfaces(boxes: Array, map_id: String, spec: Dictionary) -> void:
	match map_id:
		"twilight_forest":
			for i in 9:
				var side := -1.0 if i % 2 == 0 else 1.0
				var p := Vector3(side * (2.8 + 0.62 * (i % 3)), 0.015, 2.9 + i * 0.88)
				Layout.stone(boxes, p, Vector3(1.8, 0.04, 1.2), (spec.ground as Color).lerp(spec.moss, 0.34), side * 0.25)
		"marsh":
			Layout.stone(boxes, Vector3(0, 0.02, 7.0), Vector3(34, 0.04, 8.2), Color("456b6c"))
			for i in 7:
				var x := float(i - 3) * 2.3
				Layout.stone(boxes, Vector3(x, 0.057, 4.5 + 0.55 * (i % 3)), Vector3(1.65, 0.03, 0.14), Color("759090"))
				for reed in 3:
					var height := 0.4 + 0.16 * ((i + reed) % 3)
					Layout.stone(boxes, Vector3(x + 0.18 * reed, height * 0.5, 6.8 + 1.1 * (i % 2)), Vector3(0.09, height, 0.09), spec.moss)
		"ruined_temple":
			for z in 5:
				for x in range(-5, 6):
					var tile: Color = (spec.ground as Color).lerp(spec.moss, 0.27 + 0.11 * posmod(x + z, 4))
					Layout.stone(boxes, Vector3(x * 1.5, 0.005, -1.5 + z * 1.5), Vector3(1.43, 0.037, 1.43), tile)
		"temple":
			for z in 6:
				for x in range(-4, 5):
					var tile := Color("a29887").lerp(Color("d4c5ae"), 0.16 + 0.18 * posmod(x + 3 * z, 4))
					Layout.stone(boxes, Vector3(x * 1.72, 0.004, -2.0 + z * 1.72), Vector3(1.68, 0.04, 1.68), tile)
			var gold := Color("c09b5b")
			var ring := Wrath.RING_R * 0.73
			for i in 16:
				var a := i * TAU / 16.0
				Layout.stone(boxes, Vector3(sin(a) * ring, 0.032, 6.4 + cos(a) * ring), Vector3(1.61, 0.019, 0.17), gold, a)
			Layout.stone(boxes, Vector3(0.0, 0.032, 4.4), Vector3(11.8, 0.018, 0.16), gold)
		"lava_cave":
			for i in range(-8, 9):
				var z := 5.7 + sin(i * 0.62) * 1.15
				var color := Color("a03d23").lerp(Color("ef8b44"), 0.38 + 0.11 * posmod(i, 4))
				Layout.stone(boxes, Vector3(i * 1.15, 0.05, z), Vector3(1.16, 0.10, 1.05), color)
				Layout.stone(boxes, Vector3(i * 1.69, 1.0 + 0.30 * posmod(i, 4), 12.3), Vector3(2.2, 3.5 + 0.45 * posmod(i, 5), 2.8), spec.edge, i * 0.07)
		"frozen_lake":
			for i in range(-6, 7):
				var x := i * 1.9
				var z := 2.8 + 0.36 * posmod(i, 4)
				Layout.stone(boxes, Vector3(x, 0.019, z), Vector3(1.83, 0.047, 9.2), Color("618b9f").lerp(spec.moss, 0.15 * posmod(i, 4)), i * 0.025)
				Layout.stone(boxes, Vector3(x * 1.22, 0.8 + 0.27 * posmod(i, 5), 12.8), Vector3(2.6, 2.35 + 0.44 * posmod(i, 3), 3.0), spec.moss, i * 0.12)
		"dragon_lair":
			for i in 13:
				var angle := float(i) * TAU / 13.0
				var p := Vector3(sin(angle) * 8.3, 0.03, cos(angle) * 8.3)
				Layout.stone(boxes, p, Vector3(1.25, 0.06, 0.38), spec.moss, angle + PI * 0.5)
				var x := i * 2.6 - 15.6
				Layout.stone(boxes, Vector3(x, 2.4, 16.0 + 0.8 * (i % 2)), Vector3(3.3, 4.8 + (i % 3) * 1.2, 2.5), spec.edge, i * 0.12)
