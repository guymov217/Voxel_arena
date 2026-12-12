extends Node
const Air := preload("res://scripts/game/circus_air.gd")
var t
var hazards

func test_wind_budget_and_scope() -> void:
	var arena := Arena.new()
	add_child(arena)
	arena.build("colosseum", false)
	t.check(not arena.has_node("CircusAir"), "no effects on a simulation-only arena")
	for quality in ["low", "medium", "high", "ultra"]:
		Save.data.settings = {"quality": quality}
		Air.install(arena)
		Air.install(arena)
		if quality == "low":
			t.check(not arena.has_node("CircusAir"), "lowest setting keeps original effects")
			continue
		var air := arena.get_node("CircusAir")
		t.check(not air.is_processing(), "the wind uses no process callback")
		t.eq(air.has_node("Grains"), quality != "medium", "fine airborne grains only at high quality")
		t.check(not air.has_node("WheelTracks"), "no track on the round sand")
		for m in air.get_children():
			t.check(m is MultiMeshInstance3D and m.multimesh.instance_count <= 128, "bounded batches")
			t.eq(m.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow pass")
		air.free()
	arena.theme = "temple"
	Air.install(arena)
	t.check(not arena.has_node("CircusAir"), "no sand blown over the temple mosaic")

func test_tracks_follow_only_a_moving_team() -> void:
	Save.data.settings = {"quality": "high"}
	var arena := Arena.new()
	arena.theme = "hippodrome"
	add_child(arena)
	Air.install(arena)
	var air: Air = arena.get_node("CircusAir")
	var marks: MultiMesh = air.get_node("WheelTracks").multimesh
	var car := Node3D.new()
	add_child(car)
	hazards = Hazards.new()
	add_child(hazards)
	var row := {"type": "race", "state": "tele", "w": car}
	hazards.list.append(row)
	air._connect_race()
	air._process(0.1)
	t.eq(marks.visible_instance_count, 0, "gate warning does not mark the sand")
	row.state = "run"
	for z in [0.0, 0.4, 0.4]:
		car.position.z = z
		air._process(0.05)
	t.eq(marks.visible_instance_count, 2, "one mark per tyre after a single step")
	if DisplayServer.get_name() != "headless":
		var right := marks.get_instance_transform(0).origin
		t.check(right.is_equal_approx(Vector3(0.98, 0, -0.55)), "marks follow the model's axle")
	car.position.z += 4.0
	air._process(0.05)
	t.eq(marks.visible_instance_count, 2, "no long stripe on a network correction")
	for i in Air.PAIRS * 2:
		car.rotation.y = i * 0.12
		car.position = Vector3(cos(car.rotation.y), 0, -sin(car.rotation.y)) * 6.2
		air._process(0.07)
	t.eq(marks.visible_instance_count, 2 * Air.PAIRS, "the same slots are reused")
	row.state = "down"
	air._process(0.1)
	t.check(marks.visible_instance_count > 0, "ruts do not pop off at a stop")
	air._process(Air.LIFE)
	t.eq(marks.visible_instance_count, 0, "trails fade without the team")

func test_roses_use_existing_crowd_emitter_and_real_stands() -> void:
	Save.data.settings = {"quality": "high"}
	for venue in ["colosseum", "hippodrome"]:
		var arena := Arena.new()
		add_child(arena)
		arena.theme = venue
		var atmosphere := Atmosphere.new()
		arena.add_child(atmosphere)
		atmosphere.arena = arena
		atmosphere._petals()
		var petals := atmosphere.petals
		var before := petals.amount
		Air.install(arena)
		t.check(atmosphere.petals == petals and petals.amount == before, "same emitter and particle budget")
		t.check(petals.draw_pass_1 is ArrayMesh, "folded mesh replaces the flat square")
		var pm := petals.process_material as ParticleProcessMaterial
		if venue == "hippodrome":
			t.eq(pm.emission_shape, ParticleProcessMaterial.EMISSION_SHAPE_POINTS, "fans sit on two banks")
			t.eq(pm.emission_point_count, 64, "both banks are covered")
		else:
			t.eq(pm.emission_shape, ParticleProcessMaterial.EMISSION_SHAPE_RING, "the round stands still encircle the sand")
		arena.excitement = 0.1
		atmosphere._process(0.1)
		t.check(not petals.emitting, "no flowers while the stands are quiet")
		arena.excitement = 0.9
		atmosphere._process(0.1)
		t.check(petals.emitting, "roses fly during a cheer")
		arena.free()
