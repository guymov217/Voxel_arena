extends Node
## Check actual geometry generated for the rendered and the physics-only arenas.
## The cover must agree even when the two peers use different graphics settings.

var t

func _shapes(arena: Arena) -> Array:
	var signature := []
	for cs: CollisionShape3D in arena.find_children("*", "CollisionShape3D", true, false):
		var shape := cs.shape
		if shape == null:
			continue
		var size := Vector3.ZERO
		if shape is BoxShape3D:
			size = shape.size
		elif shape is CylinderShape3D or shape is CapsuleShape3D:
			size = Vector3(shape.radius, shape.height, shape.radius)
		signature.append([cs.global_transform, shape.get_class(), size, cs.disabled])
	return signature

func test_all_six_visual_layouts_keep_the_headless_boundaries_and_cover() -> void:
	var landmarks := {
		"twilight_forest": "WildernessScenery/WallFootDetails",
		"marsh": "ShallowWater",
		"ruined_temple": "SanctuaryPlinths",
		"lava_cave": "CalderaRelief",
		"frozen_lake": "SmoothIce",
		"dragon_lair": "CitadelMasonry",
	}
	for id: String in ArenaMap.EVOLUTION_MAPS:
		var a := Arena.new()
		var b := Arena.new()
		add_child(a)
		add_child(b)
		a.build(id, false, ArenaMap.sky_of(id))
		b.build(id, true, ArenaMap.sky_of(id))
		var court := b.get_node("Map_" + id)
		t.check(not b.has_node("Sand") and court.has_node("CourtFloor"), "%s has its own exposed floor" % id)
		t.check(court.has_node(landmarks[id]), "%s has its authored detail" % id)
		t.eq(_shapes(a), _shapes(b), "%s artwork never adds a collision or displaces a hitbox" % id)
		t.eq(ArenaMap.obstacles_of(a), ArenaMap.obstacles_of(b), "%s has identical navigation in both builds" % id)
		a.free()
		b.free()

func test_rotation_keeps_the_previous_court_only_when_no_other_fits() -> void:
	var cards := [{"bout": 19}, {"bout": 20}]
	GateChoice.assign_maps(cards, 19, 1, "marsh")
	t.eq(cards.back().get("arena"), "marsh", "the griffin cannot enter dense woodland")
	cards = [{"bout": 19}, {"bout": 21}]
	GateChoice.assign_maps(cards, 19, 1, "marsh")
	t.eq(cards.back().get("arena"), "twilight_forest", "use another layout whenever both fit")
	cards = [{"bout": 19}, {"bout": 20}]
	GateChoice.assign_maps(cards, 19, 3, "marsh")
	t.check(not cards.back().has("arena"), "the oversized griffin stays in the default arena")

func test_original_temple_reaches_both_sides_of_the_campaign_gate() -> void:
	for stage in [25, 26]:
		var cards := [{"bout": 25, "kind": "ladder"}, {"bout": 26, "kind": "other"}]
		GateChoice.assign_maps(cards, stage, 1, "")
		var offer: Dictionary = cards.back()
		t.eq(offer.get("arena"), "temple", "the third chapter unlocks the original court")
		var packet := {"s": stage, "l": 1, "b": [[offer.bout, offer.kind, offer.arena]], "extra": [[]]}
		var remote: Dictionary = YardPlay.clean_gate(bytes_to_var(var_to_bytes(packet))).b[0]
		t.check(remote.evolution and remote.arena == "temple", "guests choose the same arena")
		t.eq(ArenaMap.half_of(remote.arena), Vector2(15, 11), "original play area")
		t.eq(ArenaMap.sky_of(remote.arena), "evening", "original dusk")
		t.eq(ArenaMap.mods_of(remote.arena).footing, 0.85, "polished marble")
		t.eq(ArenaMap.pits_of(remote.arena).size(), 2, "both sacred fires")
		t.eq(ArenaMap.hazards_of(remote.arena)[0].type, "wrath", "the original burning gold")
	for foe in ["dragon", "hydra", "elephant", "mammoth", "griffin", "phoenix"]:
		t.check(not ArenaMap.evolution_compatible("temple", [foe]), "keep oversized rosters outside the new draw")
	t.eq(ArenaMap.clean_choice("ruined_temple"), "ruined_temple", "older fights still resolve their original map")

func test_the_campaign_uses_a_distinct_sky_for_each_landscape() -> void:
	var skies := []
	for id in GateChoice.COURTS + ["dragon_lair"]:
		var look: Dictionary = ArenaMap.info(id).look
		t.check(not skies.has(look.sky.top_color), "distinct sky for %s" % id)
		skies.append(look.sky.top_color)
		t.check(look.sun_color != look.ambient_color, "sun and fill have separate colours")
