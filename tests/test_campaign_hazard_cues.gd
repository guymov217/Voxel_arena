extends Node

const Cues := preload("res://scripts/ui/campaign_cues.gd")
var t

func _room(id: String) -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 9, "arena": id, "evolution": true, "headless": true,
		"hazards": [], "decrees": [], "seed": 3})
	m.set_physics_process(false)
	m.me.f.teleport(Vector3.ZERO)
	m.me.f.on_ground = true
	m.cam = CameraRig.new()
	m.add_child(m.cam)
	m.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0))
	m.time = 6.0
	return m

func _cues(m: Match) -> Cues:
	var cues := Cues.new(m, ThemeDB.fallback_font)
	add_child(cues)
	cues._process(0.0)
	return cues

func test_vent_warning_respects_camera_and_each_accessibility_setting() -> void:
	var m := _room("lava_cave")
	var previous: Dictionary = Save.get_value("settings", {})
	var settings := previous.duplicate()
	settings.merge({"muted": true, "reduced_flashes": true, "direction_cues": true, "danger_captions": true}, true)
	Save.set_value("settings", settings)
	m._evolution_terrain._set_event(m, {"kind": "lava", "phase": "warn", "at": Vector2(0, 4)}, 2.0)
	var cues := _cues(m)
	t.eq(cues.terrain_caption, Loc.t("Vent"), "a nearby vent has a caption even on mute")
	t.check(cues.terrain_direction.y > 0.9, "an eruption behind the camera points down")
	settings.direction_cues = false
	Save.set_value("settings", settings)
	cues._process(0.0)
	t.check(cues.terrain_direction == Vector2.ZERO and cues.terrain_caption != "", "captions alone")
	settings.direction_cues = true
	settings.danger_captions = false
	Save.set_value("settings", settings)
	cues._process(0.0)
	t.check(cues.terrain_direction != Vector2.ZERO and cues.terrain_caption == "", "direction alone")
	settings.direction_cues = false
	Save.set_value("settings", settings)
	cues._process(0.0)
	t.check(not cues.visible, "both settings off leaves the marked ground alone")
	settings.direction_cues = true
	Save.set_value("settings", settings)
	m.cam.look_at(Vector3(0, 0.08, 4))
	cues._process(0.0)
	t.check(not cues.visible, "no arrow for an eruption already on screen")
	Save.set_value("settings", previous)

func test_guest_uses_the_locked_fall_path_and_clears_the_notice() -> void:
	var m := _room("twilight_forest")
	m.role = "guest"
	var event := {"kind": "fall", "phase": "warn", "at": Vector2(-2.8, -1), "to": Vector2(2.8, -1), "width": 1.15, "pid": 0}
	var packet := {"k": "terrain", "map": "twilight_forest", "seq": 1, "left": 1.2, "rough": {}, "e": event}
	m.guest_message("mapb_all", {"map": "twilight_forest", "terrain": bytes_to_var(var_to_bytes(packet))})
	m.cam.look_at(Vector3(0, 0.08, -1))
	var cues := _cues(m)
	t.eq(cues.terrain_caption, Loc.t("Crush") + " · " + Loc.t("Wood"), "a late guest reads the host's warning")
	t.eq(cues.terrain_direction, Vector2.ZERO, "a strip crossing the screen is visible even with both ends off screen")
	event.at = Vector2(8, 1)
	event.to = Vector2(2.4, 1)
	packet.seq = 2
	m.guest_message("mapb", bytes_to_var(var_to_bytes(packet)))
	cues._process(0.0)
	t.check(cues.terrain_direction.x > 0.5, "the near end of a distant tree can reach this player")
	m._evolution_terrain.advance(m, 1.3)
	cues._process(0.0)
	t.check(not cues.visible, "a stale guest warning disappears at the end of its advertised time")

func test_only_local_pending_danger_uses_the_free_warning_slot() -> void:
	var m := _room("ruined_temple")
	var area = m._evolution_terrain
	area._set_event(m, {"kind": "fall", "phase": "warn", "at": Vector2(2, 1), "to": Vector2(6.25, 1), "width": 0.8, "pid": 0}, 1.5)
	var cues := _cues(m)
	t.eq(cues.terrain_caption, Loc.t("Crush") + " · " + Loc.t("Stone"), "a column is distinct from a tree")
	var boss: Fighter = m.enemies()[0].f
	boss.boss_phase = 1
	boss.boss_warn("chop", 0.6)
	cues._process(0.0)
	t.check(cues.current == boss and cues.terrain_caption == "" and cues.terrain_direction == Vector2.ZERO, "a boss cue takes priority")
	boss.boss_warn("", 0.0)
	m.presentation.waiting = true
	cues._process(0.0)
	t.check(cues.show_intro and cues.terrain_caption == "" and cues.terrain_direction == Vector2.ZERO, "no warning over the introduction")
	m.presentation.waiting = false
	m.hold = true
	cues._process(0.0)
	t.check(not cues.visible, "quiet under the start veil")
	m.hold = false
	m.me.f.state = "down"
	cues._process(0.0)
	t.check(not cues.visible, "no warning for a protected player")
	m.me.f.state = "stand"
	m.me.f.teleport(Vector3(-9, 0, 0))
	cues._process(0.0)
	t.check(not cues.visible, "a distant fall does not take the slot")
	m.me.f.teleport(Vector3.ZERO)
	area.event.phase = "active"
	cues._process(0.0)
	t.check(not cues.visible, "a released fall no longer warns")
	var ice := _room("frozen_lake")
	ice._evolution_terrain._set_event(ice, {"kind": "ice", "phase": "warn", "at": Vector2.ZERO, "strip": 0}, 1.5)
	t.check(not _cues(ice).visible, "improved grip on cracked ice is not a danger")
