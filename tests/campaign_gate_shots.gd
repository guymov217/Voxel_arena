extends Control
## Interactive portraits built from campaign offers. Only for an isolated QA profile.

const Smooth := preload("res://scripts/fighter/fine_smooth.gd")
const MenuGraphics := preload("res://scripts/ui/menu.gd")
const TARGETS := {9: "twilight_forest", 17: "marsh", 25: "temple", 33: "lava_cave", 41: "frozen_lake", 64: "dragon_lair"}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var output := OS.get_environment("SHOT_DIR")
	if not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output) or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	Save.reset()
	Save.data.evolution = true
	Save.data.settings.erase("physique")
	Save.data.settings.quality = "high"
	MenuGraphics.apply_picture(Save.data.settings)
	Loc.apply("en")
	print("GRAPHICS quality=", Save.data.settings.quality, " style=", Physique.current(), " forced=", Physique.forced,
		" native=", Greedy.core() != null, " smooth_light=", Smooth.live(), " smooth_geometry=", Smooth.skinned())
	if Physique.current() != "human" or not Smooth.skinned():
		get_tree().quit(2)
		return
	var requested := OS.get_environment("GATE_STAGES")
	if requested.is_empty():
		requested = "9,17,25,33,41,64"
	var ok := true
	for value in requested.split(",", false):
		var stage := int(value)
		if not TARGETS.has(stage):
			push_error("Invalid capture stage %s" % value)
			ok = false
			continue
		if not await _capture(stage, TARGETS[stage], output):
			ok = false
	get_tree().quit(0 if ok else 3)

func _capture(stage: int, target: String, output: String) -> bool:
	Save.data.stage = stage
	var cards := []
	var selected := -1
	for seed_ in range(17, 51):
		Save.data.evolution_run = seed_
		cards = GateChoice.at(stage, false)
		selected = cards.find_custom(func(card): return card.get("arena") == target)
		if selected >= 0:
			break
	if selected < 0:
		push_error("Missing %s at stage %d" % [target, stage])
		return false
	print("GATE actual stage=", stage, " run_seed=", Save.data.evolution_run, " offers=", cards, " selected=", selected)
	RenderingServer.render_loop_enabled = false
	var gate := GateScreen.open(self, cards, stage, 1, {"at": selected})
	var budget := 55000
	var override := OS.get_environment("GATE_BUILD_WAIT_MS")
	if override.is_valid_int():
		budget = maxi(1000, int(override))
	var deadline := Time.get_ticks_msec() + budget
	while Time.get_ticks_msec() < deadline and not _ready_portraits(gate):
		await get_tree().process_frame
	var opened := _ready_portraits(gate)
	print("GATE staged stage=", stage, " foes=", gate.cards.map(func(c): return c.foes.size()), " opened_and_settled=", opened)
	var verified := opened and selected < gate.cards.size() and _report_selected(stage, gate.cards[selected])
	for card in gate.cards:
		if card.foes.size() >= 2 and card.foes.size() <= GateScreen.INDIVIDUALS:
			# A single row should read in the order of its caption at rest.
			var last := -INF
			for actor in card.foes:
				var x := (card.cam as Camera3D).unproject_position(actor.torso.global_position).x
				if x <= last:
					push_error("Portrait order disagrees with caption for bout %s" % card.offer.bout)
					verified = false
				last = x
		# The opening animation runs normally above. Make the first-frame loading veil transparent
		# so it doesn't spend several additional frames on its opacity fade during the capture.
		card.svc.modulate.a = 1.0
		var portrait: SubViewport = card.vp
		if portrait.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			portrait.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var screen := get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	var file := "stage-%d-en.png" % stage
	var result := screen.save_png(output.path_join(file))
	print("GATE capture file=", file, " pixels=", screen.get_size(), " target=", target, " verified=", verified, " saved=", error_string(result))
	gate.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return verified and result == OK and screen.get_width() >= 1600 and screen.get_height() >= 900

func _ready_portraits(gate: GateScreen) -> bool:
	for card in gate.cards:
		if not card.get("built", false):
			return false
		var bars: Control = card.get("bars")
		if bars != null and (bars.get_parent() as Control).visible:
			return false
		for actor in card.foes:
			if is_instance_valid(actor) and float(actor.get_meta("settle", 0.0)) < GateScreen.STAND:
				return false
	return true

func _report_selected(stage: int, card: Dictionary) -> bool:
	var portrait: SubViewport = card.vp
	var scene := portrait.get_node_or_null("PortraitStage")
	var picture: TextureRect = scene.get_node_or_null("Landscape/CourtView") as TextureRect if scene != null else null
	var photo: Texture2D = picture.texture if picture != null else null
	if photo == null or photo.resource_path != "res://art/courts/%s.jpg" % TARGETS[stage] or not portrait.own_world_3d:
		return false
	print("GATE backdrop stage=", stage, " court_photo=", photo.resource_path, " photo_pixels=", photo.get_size())
	var checked := 0
	var smoothed := 0
	for actor: Fighter in card.foes:
		if not is_instance_valid(actor) or not is_instance_valid(actor.head) or not is_instance_valid(actor.torso):
			continue
		var torso: Dictionary = actor.torso.fine
		var face: Dictionary = actor.head.fine
		var torso_view := torso.get("mi") as MultiMeshInstance3D
		var head_view := face.get("mi") as MultiMeshInstance3D
		var body_visible: bool = torso.get("body", false) == true and torso_view != null and torso_view.is_visible_in_tree()
		var head_visible: bool = head_view != null and head_view.is_visible_in_tree()
		var body_smooth: bool = body_visible and torso.get("smooth", false) == true and Smooth.is_skin(torso_view.material_override)
		var head_smooth: bool = head_visible and Smooth.is_skin(head_view.material_override)
		var beast := actor is Beast
		var fine_head: bool = head_visible and face.has("front") and not face.get("body", false)
		var beast_head: bool = head_visible and face.get("body", false) == true and face.get("beast", false) == true
		checked += 1
		if body_smooth and head_smooth and (beast_head if beast else fine_head):
			smoothed += 1
		print("DRAW stage=", stage, " selected_bout=", card.offer.bout, " name=", actor.display_name, " family=", "beast" if beast else "fighter",
			" fine_body=", body_visible, " smooth_body=", body_smooth, " fine_head=", fine_head,
			" beast_sculpted_head=", beast_head, " smooth_head=", head_smooth)
	print("DRAW summary stage=", stage, " selected_actors=", checked, " smooth_actors=", smoothed, " native_smoothing_available=", Smooth.skinned())
	return checked > 0 and checked == card.foes.size() and smoothed == checked
