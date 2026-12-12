extends Node

const Debug = preload("res://scripts/game/evolution_debug.gd")
const SaveScript = preload("res://scripts/autoload/save.gd")
var t

func _restore(before: String, existed: bool) -> void:
	if existed:
		OS.set_environment(Debug.ENV, before)
	else:
		OS.unset_environment(Debug.ENV)

func test_opt_outs_are_known_independent_and_solo() -> void:
	t.eq(Debug.parse("  AI,invalid , terrain,ai , story "), PackedStringArray(["ai", "terrain", "story"]), "only known unique tokens are accepted")
	var before := OS.get_environment(Debug.ENV)
	var existed := OS.has_environment(Debug.ENV)
	OS.set_environment(Debug.ENV, "injuries,waves")
	var local := Debug.solo("local", false, false)
	var host := Debug.solo("host", false, false)
	var online := Debug.solo("local", false, true)
	var guest := Debug.solo("guest", false, false)
	var party := Debug.solo("local", true, false)
	_restore(before, existed)
	t.eq(local, PackedStringArray(["injuries", "waves"]), "local solo uses requested switches")
	t.check(host.is_empty() and online.is_empty() and guest.is_empty() and party.is_empty(), "networked gameplay ignores debug switches")

func test_switches_keep_evolution_bout_and_other_systems() -> void:
	var before := OS.get_environment(Debug.ENV)
	var existed := OS.has_environment(Debug.ENV)
	OS.set_environment(Debug.ENV, "arenas,skills,audio,ring,story,waves,ai")
	var m := Match.new()
	m.stage_in = false
	add_child(m)
	m.setup({"mode": "campaign", "stage": 49, "bout": 49, "evolution": true, "headless": true, "ring": true,
		"arena": "twilight_forest", "decrees": [], "hazards": [], "evo_skill_loadouts": {1: {"guardian": 1}}})
	_restore(before, existed)
	t.check(m.evolution and m.evolution_bout == 49, "debug switches do not switch the campaign to Classic")
	t.eq(m.arena.theme, ArenaMap.COLOSSEUM, "arena switch uses the existing Colosseum")
	t.check(not m.pace.ring and m.pace.pattern == "" and not m.late_wave.is_empty(), "ring and evolved timing are off, the authored wave remains")
	t.check(m.evo_skill_loadouts.is_empty() and m.story_lesson == null, "skills and personal story are not booted")
	t.check(m.presentation != null and m.presentation.visuals_on and not m.presentation.audio_on, "presentation visuals and audio are independent")
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(m.enemy_tactics != null and m.enemy_tactics.orders.is_empty() and m.evo_feature("injuries"), "injury decisions can run without the team manager issuing orders")
	m.queue_free()

func test_terrain_can_be_off_while_the_map_remains() -> void:
	var before := OS.get_environment(Debug.ENV)
	var existed := OS.has_environment(Debug.ENV)
	OS.set_environment(Debug.ENV, "terrain,presentation")
	var m := Match.new()
	m.stage_in = false
	add_child(m)
	m.setup({"mode": "campaign", "stage": 25, "bout": 25, "evolution": true, "headless": true,
		"arena": "ruined_temple", "decrees": [], "hazards": []})
	_restore(before, existed)
	t.eq(m.arena.theme, "ruined_temple", "the same map stays selected")
	t.check(not m.arena.has_meta("evolution_terrain") and m._evolution_terrain == null, "its terrain simulation is disabled")
	var props := ArenaMap.breakables_of(m.arena)
	t.check(not props.is_empty() and props.all(func(p): return p.diagnostic_fixed), "all standing map props keep their colliders")
	if not props.is_empty():
		var prop: Breakable = props[0]
		t.check(not prop.struck(prop.global_position, 100.0, Vector3.FORWARD) and prop.hp == prop.hp_max, "no dynamic destruction occurs")
	t.check(m.presentation != null and m.presentation.audio_on and not m.presentation.visuals_on, "audio can stay on without visual presentation")
	m.queue_free()

func test_debug_gate_uses_the_classic_wave_label() -> void:
	Save.new_rules(true)
	var before := OS.get_environment(Debug.ENV)
	var existed := OS.has_environment(Debug.ENV)
	OS.set_environment(Debug.ENV, "waves,terrain,ring")
	var cards := GateChoice.at(50, false)
	_restore(before, existed)
	t.check(not cards.is_empty() and cards.all(func(c): return c.get("evolution") == true and c.get("diagnostic_fixed_terrain") == true and not c.get("ring_offer", false)), "debug cards preserve their evolved identity and hide inactive terrain or ring rules")
	if cards.is_empty():
		return
	var card: Dictionary = cards[0].duplicate()
	card.bout = 50
	var dummy := [{"late": true, "spec": {}}]
	t.check(GateScreen.tags_of(card, dummy).has("A second wave"), "preview matches the classic deadline instead of its evolved trigger")

func test_debug_save_is_a_read_only_copy_of_the_normal_profile() -> void:
	var before := OS.get_environment(Debug.ENV)
	var existed := OS.has_environment(Debug.ENV)
	OS.set_environment(Debug.ENV, "skills")
	var live := "user://v_debug_isolation_%d.json" % Time.get_ticks_usec()
	var debug_path := Debug.profile_path(live)
	_restore(before, existed)
	t.check(debug_path != live, "debug path is separate")
	if debug_path == live:
		return
	var original := '{"stage":25,"coins":73,"campaign_mode":"evolution"}'
	var writer := FileAccess.open(live, FileAccess.WRITE)
	writer.store_string(original)
	writer.close()
	var copy := SaveScript.new()
	copy.path = debug_path
	copy._debug_source = live
	copy.load_save()
	t.eq(int(copy.get_value("stage")), 25, "debug profile starts at the normal profile's stage")
	copy.set_value("stage", 26)
	copy.free()
	t.eq(FileAccess.get_file_as_string(live), original, "normal profile bytes did not change")
	t.eq(int(JSON.parse_string(FileAccess.get_file_as_string(debug_path)).stage), 26, "only the separate debug profile advances")
	for file in [live, debug_path, debug_path + ".bak", debug_path + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
