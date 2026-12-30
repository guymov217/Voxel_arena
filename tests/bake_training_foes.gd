extends Node
## Rebuild the opponent portraits and animated guard samples from the same rigs as Training.
## godot --rendering-method gl_compatibility --fixed-fps 24 --disable-render-loop -- --probe bake_training_foes
## Optional FOES (comma-separated IDs) and FORCE_LOOK for a partial rebuild.
const Duel := preload("res://scripts/ui/training_duel.gd")

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	RenderingServer.render_loop_enabled = false
	var stage := SubViewport.new()
	stage.size = Vector2i(Duel.PANEL)
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	var duel := Duel.new()
	duel.render_opponents = true
	stage.add_child(duel)
	duel.position.x = Duel.PANEL.x * 0.5 - Duel.CENTERS[1]
	duel.light("colosseum")
	var roster := ["gladiator"]
	for key in Data.campaign.enemies:
		roster.append("foe:" + key)
	roster.append_array(Data.beasts.keys())
	if OS.has_environment("FOES"):
		roster = Array(OS.get_environment("FOES").split(","))
	for style in Physique.OFFERED if Physique.forced.is_empty() else [Physique.forced]:
		Physique.forced = style
		var dir := Duel.portrait_path("gladiator", style).get_base_dir()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		for who in roster:
			seed(317)
			duel._update(1, who, {})
			for tick in 5000:
				await get_tree().process_frame
				if duel.actors[1] and duel.actors[1].is_visible_in_tree():
					break
				OS.delay_msec(1)
			if not duel.actors[1] or not duel.actors[1].is_visible_in_tree():
				push_error("Could not pose " + who)
				get_tree().quit(1)
				return
			# The court projects the captured silhouette onto its own floor.
			# The old camera's contact shadow would be baked into the first
			# image and every opening frame, also shifting shot.ground.
			duel.shadows[1].hide()
			var shot := Duel.Stage.shot_for(duel.actors[1])
			var field: Rect2 = shot.field
			var lens := duel.cameras[1]
			lens.transform = shot.view
			lens.set_frustum(Duel.Stage.portrait_height(field, Duel.PANEL) * Duel.Stage.NEAR,
				field.get_center() * Duel.Stage.NEAR, Duel.Stage.NEAR, 92)
			var sun := duel.views[1].get_node("Key") as DirectionalLight3D
			sun.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-135), 0)
			sun.light_energy = 1.35
			sun.light_color = Color(1, 0.88, 0.74)
			duel.views[1].get_node("Rim").light_energy = 0.18
			duel.sky.ambient_light_color = Color(0.86, 0.88, 0.97)
			duel.sky.ambient_light_energy = 0.74
			RenderingServer.render_loop_enabled = true
			for tick in 2:
				duel.views[1].render_target_update_mode = SubViewport.UPDATE_ONCE
				stage.render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
			var img := stage.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			var rect := img.get_used_rect()
			var path := Duel.portrait_path(who, style)
			if rect.size.x < 24 or rect.size.y < 24 or img.save_webp(path, true, 0.96) != OK:
				push_error("Invalid capture " + path + " " + str(rect))
				get_tree().quit(1)
				return
			var motion := Duel.Motion.new(duel.actors[1], 1)
			var clip := Resource.new()
			var frames: Array[PackedByteArray] = []
			RenderingServer.render_loop_enabled = true
			for i in range(1, Duel.Motion.STEPS + 1):
				motion.opening(i)
				duel.views[1].render_target_update_mode = SubViewport.UPDATE_ONCE
				stage.render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				var frame := stage.get_texture().get_image()
				var used := frame.get_used_rect()
				if not Rect2i(Vector2i.ONE, frame.get_size() - 2 * Vector2i.ONE).encloses(used):
					push_warning("Opening reaches edge: %s %s %d %s" % [style, who, i, used])
				frames.append(frame.save_webp_to_buffer(true, 0.88))
			RenderingServer.render_loop_enabled = false
			clip.set_meta("frames", frames)
			shot.ground = float(rect.end.y)
			clip.set_meta("shot", shot)
			if ResourceSaver.save(clip, Duel.clip_path(path)) != OK:
				push_error("Could not write opening for " + who)
				get_tree().quit(1)
				return
			print("BAKED ", style, " ", who, " ", rect)
		duel.stamps[1] = null
	get_tree().quit()
