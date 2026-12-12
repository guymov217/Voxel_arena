extends Node

const Geometry := preload("res://scripts/game/evolution_arenas.gd")
const PortraitStage := preload("res://scripts/ui/gate_portrait_stage.gd")
var t

func _arena(id: String, draw := false) -> Arena:
	var a := Arena.new()
	add_child(a)
	a.build(id, draw, ArenaMap.sky_of(id))
	return a

func _match(id: String, role: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "role": role, "arena": id, "headless": true, "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": []})
	m.set_physics_process(false)
	return m

func _wire(data):
	return bytes_to_var(var_to_bytes(data))

func test_all_campaign_maps_have_clear_human_spawns_and_open_routes() -> void:
	t.eq(ArenaMap.choices(), ["colosseum", "temple", "hippodrome"], "the classic selector keeps its three arenas")
	for id: String in ArenaMap.EVOLUTION_MAPS:
		var a := _arena(id)
		var obs := ArenaMap.obstacles_of(a)
		var h := ArenaMap.half_of(id)
		t.check(not obs.is_empty(), "%s has world cover" % id)
		var thumbnail := Geometry.preview_cover(id)
		t.eq(thumbnail.size(), obs.size(), "%s gate preview represents all cover" % id)
		t.eq(thumbnail.filter(func(prop): return prop.breakable).size(), ArenaMap.breakables_of(a).size(), "%s gate preview marks each breakable" % id)
		for i in mini(obs.size(), thumbnail.size()):
			var bounds := Rect2(obs[i].min, obs[i].max - obs[i].min)
			t.check(bounds.is_equal_approx(thumbnail[i].box), "%s gate preview uses the real cover positions and sizes" % id)
		for list in ["a", "b", "ring"]:
			var places := ArenaMap.spawn_list(id, list)
			t.eq(places.size(), 8, "%s %s has eight spawn slots" % [id, list])
			for p: Vector3 in places:
				t.eq(ArenaMap.free_near(id, obs, p, 0.65), p, "%s %s %s has placement clearance" % [id, list, p])
		for z in [-h.y + 1.25, h.y - 1.25]:
			var end_x := h.x - 3.0
			t.check(ArenaMap.line_clear(obs, Vector3(-end_x, 1, z), Vector3(end_x, 1, z)), "%s leaves a flank route at z=%.2f" % [id, z])
		for prop in MapProps.places(id):
			t.eq(ArenaMap.free_near(id, obs, prop.pos, 0.7), prop.pos, "%s %s is clear of cover" % [id, prop.kind])
		a.queue_free()
		await get_tree().process_frame
	t.check(ArenaMap.evolution_compatible("dragon_lair", ["dragon"], 1), "dragon can enter its lair")
	t.check(not ArenaMap.evolution_compatible("ruined_temple", ["dragon"], 1), "a dragon uses its open lair or the classic court")

func test_temple_fall_warns_then_replicates_its_exact_cover_state() -> void:
	var host := _match("ruined_temple", "solo")
	var guest := _match("ruined_temple", "guest")
	var p := ArenaMap.breakable(host.arena, 0)
	var q := ArenaMap.breakable(guest.arena, 0)
	var terrain = host.arena.get_meta("evolution_terrain")
	t.eq(ArenaMap.breakables_of(host.arena).size(), 3, "three distinct marked columns")
	t.eq(p.pid, q.pid, "host and guest produce stable IDs")
	var before := ArenaMap.obstacles_of(host.arena).size()
	host.time = 6.0
	p.struck(p.global_position + Vector3.UP, 250.0, Vector3.RIGHT)
	t.eq(terrain.event.get("phase"), "warn", "the column gives a warning before removal")
	t.eq(ArenaMap.obstacles_of(host.arena).size(), before, "the column's collision remains during warning")
	guest.guest_message("mapb", _wire(terrain.packet()))
	guest.guest_message("mapb", _wire({"k": "section", "map": "ruined_temple", "row": p.map_state()}))
	t.eq(q.map_state(), p.map_state(), "the exact warning and HP reach the guest")
	var p2 := ArenaMap.breakable(host.arena, 1)
	p2.struck(p2.global_position + Vector3.UP, 250.0, Vector3.LEFT)
	t.check(p2.broken, "a competing column crumbles without starting a second timed fall")
	t.eq(terrain.event.get("pid"), p.pid, "the original warning was kept")
	terrain.advance(host, 1.6)
	t.check(p.broken, "host removes the fallen column's collision")
	t.eq(ArenaMap.obstacles_of(host.arena).size(), before - 2, "both prop footprints were removed")
	var row := p.map_state()
	guest.guest_message("mapb_all", _wire({"map": "ruined_temple", "sections": [row, p2.map_state()], "terrain": terrain.packet()}))
	t.check(q.broken, "a late state packet removes the guest column")
	t.eq(ArenaMap.obstacles_of(guest.arena).size(), before - 2, "late state produces the host's exact obstacles")
	guest.guest_message("mapb", _wire({"k": "section", "map": "ruined_temple", "row": [p.pid, 1, p.hp_max, 0, 0]}))
	t.check(q.broken, "an earlier warning cannot restore collision")
	host.queue_free()
	guest.queue_free()
	await get_tree().process_frame

func test_gate_only_adds_a_miniature_to_an_evolved_arena_card() -> void:
	var holder := Control.new()
	add_child(holder)
	holder.size = Vector2(1280, 800)
	var offers := [{"bout": 3, "kind": "ladder", "arena": "colosseum", "evolution": true},
		{"bout": 3, "kind": "ladder", "arena": "temple", "evolution": true},
		{"bout": 3, "kind": "ladder", "arena": "ruined_temple", "evolution": true}]
	var gate := GateScreen.open(holder, offers, 3, 1, {"previews": false})
	await get_tree().process_frame
	for i in gate.cards.size():
		var portrait: Control = gate.cards[i].svc
		var nameplate := portrait.get_node("ArenaOverlay/ArenaBanner") as PanelContainer
		var title := nameplate.get_node("ArenaTitle") as Label
		var map_name := Loc.t(ArenaMap.name_of(offers[i].arena))
		t.eq(title.text, map_name, "every Evolution card names its actual arena")
		t.eq(nameplate.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the banner leaves card interaction to its panel")
		t.eq(title.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the arena title leaves card interaction to its panel")
		t.check(not GateScreen.tags_of(offers[i], []).has(ArenaMap.name_of(offers[i].arena)), "the banner is the only map heading")
		var thumbnail := portrait.get_node_or_null("ArenaMiniature") as Control
		if i != 0:
			t.check(thumbnail != null and thumbnail.size == Vector2(116, 72), "the evolved card displays a small map inside its portrait")
			if thumbnail != null:
				t.eq(thumbnail.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the thumbnail does not intercept card interaction")
		else:
			t.eq(thumbnail, null, "the classic card keeps its portrait")
	var classic := {"bout": 3, "kind": "ladder", "arena": "temple"}
	var classic_gate := GateScreen.open(holder, [classic], 3, 1, {"previews": false})
	t.eq(classic_gate.find_child("ArenaBanner", true, false), null, "Original cards have no dedicated map banner")
	t.eq(classic_gate.find_child("ArenaMiniature", true, false), null, "the Classic Temple card keeps the legacy surface")
	t.check(GateScreen.tags_of(classic, []).has(ArenaMap.name_of("temple")), "the map still appears in the Original card's chips")
	holder.queue_free()
	await get_tree().process_frame

func test_gate_arena_banner_preserves_long_localized_names_at_960_by_540() -> void:
	var locale := Loc.code()
	Loc.apply("it")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	# Match the project's 1600 x 900 canvas scaled into a 960 x 540 window.
	viewport.size_2d_override = Vector2i(1600, 900)
	viewport.size_2d_override_stretch = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var holder := Control.new()
	viewport.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var offers := [{"bout": 9, "kind": "ladder", "evolution": true},
		{"bout": 10, "kind": "crowd", "evolution": true},
		{"bout": 11, "kind": "other", "arena": "twilight_forest", "evolution": true}]
	var gate := GateScreen.open(holder, offers, 9, 1, {"previews": false})
	for frame in 5:
		await get_tree().process_frame
	var default_title := (gate.cards[0].svc as Control).get_node("ArenaOverlay/ArenaBanner/ArenaTitle") as Label
	t.eq(default_title.text, Loc.t(ArenaMap.COLOSSEUM_NAME), "a card without a map override names the default court")
	var portrait: Control = gate.cards[2].svc
	var title := portrait.get_node("ArenaOverlay/ArenaBanner/ArenaTitle") as Label
	var italian := Loc.t("Twilight Forest")
	t.eq(title.text, italian, "the full Italian arena title is used")
	t.check(title.get_theme_font_size("font_size") * (float(viewport.size.x) / holder.size.x) >= 15.0,
		"the main title stays at least 15 pixels at 960 x 540")
	# Stress the wrap without introducing a fake localized entry into the catalog.
	title.text = italian + " · " + italian
	for frame in 5:
		await get_tree().process_frame
	t.check(title.get_line_count() >= 2 and title.get_visible_line_count() == title.get_line_count(), "the long title wraps without losing a line")
	t.check(portrait.get_global_rect().encloses(title.get_global_rect()), "wrapped text stays inside the existing portrait")
	for card in gate.cards:
		t.check(holder.get_global_rect().encloses(card.panel.get_global_rect()), "card stays onscreen at 960 x 540")
	viewport.queue_free()
	Loc.apply(locale)
	await get_tree().process_frame

func test_gate_portraits_use_lightweight_themed_worlds_for_all_six_evolution_maps() -> void:
	var expected := {"twilight_forest": "cypress_a", "marsh": "aqueduct", "ruined_temple": "column",
		"lava_cave": "rubble_a", "frozen_lake": "rubble_b", "dragon_lair": "column_broken"}
	var colors := {}
	var only_evolved := GateScreen.new()
	add_child(only_evolved)
	only_evolved.offers = [{"evolution": true, "arena": "twilight_forest"}]
	only_evolved._build_world()
	t.eq(only_evolved.arena, null, "all-themed offers skip even the shared Colosseum build")
	for id: String in ArenaMap.EVOLUTION_MAPS:
		t.eq(PortraitStage.for_offer({"evolution": true, "arena": id}), id, "each Evolution court has a portrait set")
		t.eq(PortraitStage.for_offer({"arena": id}), "", "Classic offers preserve the existing portrait")
		var view := SubViewport.new()
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view)
		var set := PortraitStage.build(view, id, Vector3(9, 0, 0), Vector3.RIGHT)
		var terrain := set.get_node("PortraitTerrain") as MultiMeshInstance3D
		var env := set.get_node("PortraitEnvironment") as WorldEnvironment
		colors[env.environment.background_color] = true
		var bodies := set.find_children("*", "CollisionObject3D", true, false)
		t.eq(bodies.map(func(body): return String(body.name)), ["PortraitFloor"], id + " only needs a floor collider for stance")
		t.check(view.own_world_3d, id + " isolates its preview lighting and foes")
		t.check(terrain.multimesh.instance_count < 80, id + " uses one small terrain batch")
		var props := set.get_children().filter(func(child): return child.has_meta("voxel_prop"))
		t.check(props.any(func(child): return child.get_meta("voxel_prop") == expected[id]), id + " uses familiar game scenery")
		t.check(props.all(func(child): return child.position.z > 3.0), id + " keeps props behind the opponents")
		view.queue_free()
	t.eq(colors.size(), 6, "all six scenery palettes are distinguishable")
	t.eq(PortraitStage.for_offer({"evolution": true, "arena": "colosseum"}), "", "the Colosseum keeps the legacy preview")
	# This one built just the shared container, so it never changed the parent viewport's render state.
	only_evolved.previews = false
	only_evolved.queue_free()
	await get_tree().process_frame

func test_original_temple_evolution_card_names_its_real_cover_hazards_and_art() -> void:
	var locale := Loc.code()
	Loc.apply("it")
	var offer := {"evolution": true, "arena": "temple", "bout": 21, "kind": "other"}
	var holder := Control.new()
	add_child(holder)
	var gate := GateScreen.open(holder, [offer], 21, 1, {"previews": false})
	var card: Dictionary = gate.cards[0]
	var thumbnail := (card.svc as Control).get_node("ArenaMiniature") as Control
	var title := (card.svc as Control).get_node("ArenaOverlay/ArenaBanner/ArenaTitle") as Label
	t.eq(title.text, Loc.t("The Temple Court"), "an evolved original Temple card carries the classic title")
	var description := (card.panel as Control).find_child("CourtDescription", true, false) as Label
	var footing: float = ArenaMap.info("temple").mods.footing
	t.eq(description.text, "%s · %s · %s ×%.2f" % [Loc.t("Floor traps"), Loc.t("Fire"), Loc.t("Footing"), footing],
		"the compact localized rules identify classic traps, fire and marble footing")
	var original := _arena("temple")
	var obstacles := ArenaMap.obstacles_of(original)
	var preview: Array = thumbnail.get("_cover")
	t.eq(preview.size(), obstacles.size(), "the miniature contains all original Temple footprints")
	t.eq(thumbnail.get("_limit"), ArenaMap.half_of("temple"), "the miniature uses the original court bounds")
	for i in mini(preview.size(), obstacles.size()):
		var shape := Rect2(obstacles[i].min, obstacles[i].max - obstacles[i].min)
		t.check((preview[i].box as Rect2).is_equal_approx(shape), "original Temple cover footprint %d" % i)
		t.eq(preview[i].get("soft", false), obstacles[i].get("soft", false), "the sacred fire pits are shown as hazards")
	t.eq(preview.filter(func(p): return p.breakable).size(), ArenaMap.breakables_of(original).size(), "the miniature marks each original destructible prop")
	t.eq(PortraitStage.for_offer(offer), "temple", "the Evolution card uses an original Temple backdrop")
	t.eq(PortraitStage.for_offer({"arena": "temple"}), "", "a Classic Temple card keeps its old shared view")
	t.eq(PortraitStage.for_offer({"arena": "ruined_temple", "evolution": true}), "ruined_temple", "legacy Ruined Temple cards retain their own set")
	var view := SubViewport.new()
	holder.add_child(view)
	var scenery := PortraitStage.build(view, "temple", Vector3(9, 0, 0), Vector3.RIGHT)
	var props := scenery.get_children().filter(func(child): return child.has_meta("voxel_prop"))
	var meshes := props.map(func(prop): return String(prop.get_meta("voxel_prop")))
	t.check(meshes.has("colossus") and meshes.has("altar") and meshes.has("brazier_tall"), "the small view uses original Temple assets")
	t.eq(scenery.find_children("*", "CollisionObject3D", true, false).size(), 1, "the portrait has a stance floor and lightweight scenery")
	original.queue_free()
	holder.queue_free()
	Loc.apply(locale)
	await get_tree().process_frame

func test_surfaces_and_vent_schedule() -> void:
	var marsh := _arena("marsh")
	var mt = marsh.get_meta("evolution_terrain")
	t.eq(mt.surface(Vector2.ZERO), Vector2(0.88, 1.0), "water only changes pace")
	for z in [-4.6, 4.6]:
		t.eq(mt.surface(Vector2(0, z)), Vector2.ONE, "causeways remain dry")
	marsh.queue_free()
	var lake := _arena("frozen_lake")
	var it = lake.get_meta("evolution_terrain")
	t.eq(it.surface(Vector2(0, -6.1)), Vector2(1.0, 0.85), "smooth ice only changes braking")
	t.check(Fighter.map_braking(Vector2(-2.0, 1.0), Vector2.RIGHT, 0.85).is_equal_approx(Vector2(-1.7, 1.0)), "ice weakens stopping and preserves lateral acceleration")
	t.eq(Fighter.map_braking(Vector2(2.0, 1.0), Vector2.RIGHT, 0.85), Vector2(2.0, 1.0), "ice does not weaken forward acceleration")
	it.rough[0] = Vector2(0, -6.1)
	t.eq(it.surface(Vector2(0, -6.1)), Vector2.ONE, "the rough patch restores normal braking")
	t.eq(it.surface(Vector2(7, -6.1)), Vector2(1.0, 0.85), "the rest of the strip stays smooth")
	lake.queue_free()
	var m := _match("lava_cave", "solo")
	var vt = m.arena.get_meta("evolution_terrain")
	m.time = 11.99
	vt.advance(m, 0.01)
	t.check(vt.event.is_empty(), "no vent starts before 12 seconds")
	m.time = 12.0
	vt.advance(m, 0.01)
	t.eq(vt.event.get("phase"), "warn", "a two-second warning comes before the hot ground")
	t.eq(vt.surface(Geometry.LAVA_VENTS[0]), Vector2.ONE, "the warning is safe to cross")
	m.time = 14.0
	vt.advance(m, 2.0)
	t.eq(vt.event.get("phase"), "active", "the marked vent activates")
	t.eq(vt.surface(Geometry.LAVA_VENTS[0]), Vector2(0.88, 1.0), "hot radius slows grounded fighters")
	m.time = 16.0
	vt.advance(m, 2.0)
	t.check(vt.event.is_empty(), "the vent clears after two seconds")
	m.time = 28.0
	vt.advance(m, 0.01)
	t.eq(vt.event.get("at"), Geometry.LAVA_VENTS[1], "the next vent follows the same deterministic schedule")
	m.queue_free()
	await get_tree().process_frame

func test_dragon_perimeter_cover_blocks_projectiles_and_loses_sections() -> void:
	var m := _match("dragon_lair", "solo")
	var a := m.arena
	await get_tree().physics_frame
	var space := a.get_world_3d().direct_space_state
	var d := ArenaMap.breakable(a, 0)
	for o: Dictionary in ArenaMap.obstacles_of(a):
		var rect := Rect2(o.min, o.max - o.min)
		t.check(rect.get_center().clamp(rect.position, rect.end).length() >= 13.0, "lair obstacle centers stay beyond the landing court")
	var start := d.global_position + Vector3(0, 2.9, -4)
	var finish := d.global_position + Vector3(0, 2.9, 4)
	var ray := PhysicsRayQueryParameters3D.create(start, finish, VoxelPart.LAYER_WORLD)
	t.eq(space.intersect_ray(ray).get("collider"), d, "the same world ray as breath strikes marked cover")
	m.throwables.spit("fire", start, Vector3.BACK * Match.stream_speed(12.0), null)
	for i in 35:
		m.throwables._update_drops(1.0 / 120.0)
	var glob: Dictionary = m.throwables.drops.front()
	t.check(glob.p.z < d.global_position.z - 1.0, "a real breath glob hits and stays on the near side of the rock")
	d.struck(d.global_position + Vector3.UP, 48.0, Vector3.FORWARD)
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(not d.broken and d.map_state()[4] == 1, "one hit removes the top but keeps the base")
	t.check(space.intersect_ray(ray).is_empty(), "removed upper cover lets a high ray through")
	ray.from.y = 1.2
	ray.to.y = 1.2
	t.eq(space.intersect_ray(ray).get("collider"), d, "the base keeps blocking a low ray")
	m.queue_free()
	await get_tree().process_frame
