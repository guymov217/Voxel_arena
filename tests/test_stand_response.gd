extends Node

const Reaction := preload("res://scripts/game/stand_response.gd")
const Wear := preload("res://scripts/fighter/campaign_wear.gd")
var t

func test_two_fighters_can_lead_a_wave_but_one_cannot_spam() -> void:
	var r := Reaction.new()
	var side := Vector3(7, 1, 8)
	t.check(r.start(Reaction.BOW, side, 11), "first bow")
	t.eq(r.event, Vector4(7, 8, 0, Reaction.BOW), "nearby stands only")
	r.advance(0.33, null, null)
	t.check(not r.start(Reaction.BOW, side, 11), "same fighter cannot widen the wave")
	t.check(not r.start(Reaction.DANCE, side, 12), "must match the gesture")
	t.check(r.start(Reaction.BOW, side, 12), "match within the window")
	t.eq(Vector2(r.event.x, r.event.y), Vector2.ZERO, "paired bow reaches the whole arena")
	t.check(not r.start(Reaction.BOW, side, 13), "third bow cannot restart it")
	r.advance(2.7, null, null)
	t.eq(r.event, Vector4.ZERO, "resets the drawing")
	r.advance(1.0, null, null)
	t.check(r.start(Reaction.SALUTE, side, 11), "new wave after cooldown")
	r.advance(0.56, null, null)
	t.check(not r.start(Reaction.SALUTE, side, 12), "late reply stays local")

func test_giant_entry_quiets_the_stands_then_releases_them() -> void:
	var r := Reaction.new()
	t.check(r.start(Reaction.HUSH, Vector3.ZERO), "entry")
	t.check(r.advance(0.24, null, null) < 0.2, "fall quiet")
	t.check(not r.start(Reaction.IMPACT, Vector3.ONE), "simultaneous hit is suppressed")
	t.eq(r.advance(1.7, null, null), 1.0, "normal sound resumes")
	t.check(not r.start(Reaction.DUCK, Vector3.INF), "no invalid coordinates")

func test_tags_clear_all_previous_rows_without_sideways_drift() -> void:
	var used: Array[Rect2] = [Rect2(100,100,90,20),Rect2(90,122,80,20)]
	t.eq(Match.tag_lift(Rect2(98,127,30,20),used),49.0,"climbs past both names")
	t.eq(Match.tag_lift(Rect2(192,104,60,22),used),0.0,"separate labels need no lift")

func test_event_echo_is_suppressed_without_merging_distinct_calls() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none"}, "headless":true, "seed":2})
	var hud := Hud.new(m)
	add_child(hud)
	hud.add_feed("A")
	hud.add_feed("B")
	hud.add_feed("A")
	t.eq(hud.feed_box.get_child_count(), 2,"one card for two identical recent messages")
	var first := hud.feed_box.get_child(0)
	m.time += 0.9
	hud.add_feed("A")
	t.eq(hud.feed_box.get_child(0), first, "echo keeps the original card")
	m.time += 0.4
	hud.add_feed("A")
	t.eq(hud.feed_box.get_child_count(), 2,"a later repeat replaces the older card")
	t.check(first.is_queued_for_deletion(), "old announcement is retired")
	t.eq(hud.feed_box.get_child(1).get_meta("at"), m.time, "new event uses the match clock")
	hud.free()
	m.let_go()
	m.free()

class Shallow:
	var map_id := "marsh"
	var wet := true
	func surface(_p: Vector2) -> Vector2:
		return Vector2(0.5 if wet else 1.0, 0.0)

func test_contact_wear_has_no_effect_on_damage_or_mass() -> void:
	var f := Fighter.new()
	add_child(f)
	var p := VoxelPart.new()
	f.add_child(p)
	f.parts.append(p)
	var mi := MultiMeshInstance3D.new()
	p.add_child(mi)
	p.fine.mi = mi
	p.alive_count = 1
	p.alive = PackedByteArray([1])
	p.half_ext = Vector3(0.09, 0.18, 0.08)
	p.global_position = Vector3(1,0.18,0)
	var water := Shallow.new()
	Wear.update(f,0.12,water)
	t.eq(p.residue_kind,Wear.MUD,"mud on the lower leg")
	var thick := p.campaign_dust.w
	water.wet = false
	Wear.update(f,0.15,water)
	t.check(p.campaign_dust.w < thick and p.campaign_dust.w > 0.0,"wet earth fades after leaving the water")
	p.hp = 86
	p.spots.append({"kind":"fire", "lp":Vector3.UP * 0.1, "t":1.0})
	var before := [p.hp,p.mass,p.integrity,p.alive.duplicate(),p.colors.duplicate()]
	Wear.update(f,0.15,null)
	t.eq(p.residue_kind,Wear.SOOT,"fire darkens the surface even after the initial fire damage")
	p.spots.clear()
	Wear.update(f,16.0,null)
	t.eq(p.campaign_dust,Vector4.ZERO,"soot expires")
	t.eq(before,[p.hp,p.mass,p.integrity,p.alive,p.colors],"drawing leaves physics and injury data untouched")
	p.global_position.x = Arena.RADIUS - 0.05
	p.linear_velocity.x = 2.0
	t.check(Wear._scrape(p,""),"moving plate against the wall")
	t.eq(p.residue_kind,Wear.SCRAPE,"metal scuff")
	f.free()

func test_reflected_light_belongs_to_the_map() -> void:
	var marsh := ArenaMap.sky_material("marsh")
	var ice := ArenaMap.sky_material("frozen_lake")
	t.eq(marsh.get_shader_parameter("ground_color"),Color("47736a"),"marsh remains green")
	t.eq(ice.get_shader_parameter("ground_color"),Color("91b0c5"),"ice reflects blue")

func test_forged_tip_is_relative_to_the_surviving_handle() -> void:
	var w := Weapon.new()
	w.grip_main = Vector3(0.12,0.65,0)
	w._tip_dir = Vector3.DOWN
	w._far0 = 0.8
	w.reach_full = 0.8
	w.reach = 0.4
	t.check(w.contact_tip().is_equal_approx(Vector3(0.12,0.25,0)), "reversed and broken design leaves dirt on its far end")
	w.free()

func test_supporters_are_neighbours_with_their_own_side_even_on_other_tiers() -> void:
	var bowl := Arena.new()
	bowl.voxel = true
	var red := 0
	var blue := 0
	var unaligned := 0
	for row in bowl._bowl_seats():
		var origin: Vector3 = row[0].origin
		var phase: float = row[2].a
		var code := roundi(row[1].a * 10.0)
		if code < 4:
			continue  # vendors
		if phase < 0.21:
			t.check(code in [5, 10], "uncommitted spectator keeps their role")
			unaligned += 1
		elif floori(atan2(origin.x, origin.z) * 12.0 / TAU) & 1:
			t.check(code in [4, 8], "blue bay keeps both togas and tunics")
			blue += 1
		else:
			t.check(code in [6, 9], "red bay keeps both togas and tunics")
			red += 1
	t.check(red > 200 and blue > 200 and unaligned > 100, "both teams have supporters and independents")
	bowl.free()

func test_same_colour_hits_and_finishes_reach_near_and_far_together() -> void:
	var r := Reaction.new()
	var near := ShaderMaterial.new()
	near.shader = preload("res://shaders/crowd.gdshader")
	var far := near.duplicate() as ShaderMaterial
	t.check(r.impact(Vector3.ONE, 1, false, 0), "red fighter hits a blue")
	r.advance(0.31, near, far)
	for mat in [near, far]:
		t.eq(mat.get_shader_parameter("support"), Vector2(1, -1), "red cheers and blue folds")
	t.check(not r.impact(Vector3.RIGHT, 0, false, 1), "a tap cannot restart a response")
	t.check(r.impact(Vector3.RIGHT, 1, true, 0), "the follow-up knockout is felt")
	t.check(r.event.z > 0.30, "the supporters don't drop their arms to start over")
	r.advance(0.01, near, far)
	t.eq(near.get_shader_parameter("support"), Vector2(2, -2), "stronger, longer finish")
	r.advance(Reaction.DURATION, near, far)
	for mat in [near, far]:
		t.eq(mat.get_shader_parameter("support"), Vector2.ZERO, "allegiance response clears on both materials")
	t.check(r.impact(Vector3.ONE, 0, false, 4), "another faction hits red")
	r.advance(0.01, near, far)
	t.eq(near.get_shader_parameter("support"), Vector2(-1, 0), "no credit to blue")
	t.check(r.start(Reaction.SALUTE, Vector3.ZERO, 7), "fighter can still salute")
	t.check(not r.impact(Vector3.ONE, 1, true, 0), "preserve the salute")
	r.advance(0.01, near, far)
	t.eq(far.get_shader_parameter("support"), Vector2.ZERO, "salute clears the hit")

func test_guest_uses_the_existing_hit_packet_for_fan_reactions() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none"}, "headless":true, "seed":2})
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/crowd.gdshader")
	m.arena.crowd_mat = mat
	# Keep Fx headless, but allow the match to forward the event to the shader.
	m.headless = false
	var hit := {"k":"hit", "p":[1,1,1], "d":[0,0,1], "v":m.me.id, "J":12.0, "side":1, "o":0}
	m.guest_message("fx", hit)
	t.eq(m.arena.response.event, Vector4.ZERO, "ordinary glancing taps don't wake the stands")
	hit.J = 27.0
	m.guest_message("fx", hit)
	m.arena.response.advance(0.1, mat, null)
	t.eq(mat.get_shader_parameter("support"), Vector2(-1, 1), "guest sees the same attacking and defending sides")
	hit.ko = true
	hit.J = 4.0  # Below the body FX threshold, but still a finishing blow.
	m.guest_message("fx", hit)
	m.arena.response.advance(0.1, mat, null)
	t.eq(mat.get_shader_parameter("support"), Vector2(-2, 2), "finishing hit travels on the hit message")
	m.headless = true
	m.let_go()
	m.free()

func test_local_finisher_is_not_lost_below_the_particle_threshold() -> void:
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none"}, "headless":true, "seed":2})
	var foe = m.spawn_fighter({"kind":"bot", "team":Match.ENEMY_TEAM, "pos":Vector3(0,0.1,3), "name":"Opponent", "loadout":{"main":"gladius"}})
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/crowd.gdshader")
	m.arena.crowd_mat = mat
	m.headless = false
	var blow := {"kind":"hit", "attacker":m.me.f, "char":foe.f, "part":foe.f.torso,
		"p":Vector3(0,1,3), "dir":Vector3.BACK, "J":4.0, "type":"blunt", "res":{}, "killed":false}
	m.combat.hit.emit(blow)
	t.eq(m.arena.response.event, Vector4.ZERO, "a light hit has no wave")
	blow.killed = true
	m.combat.hit.emit(blow)
	m.arena.response.advance(0.1, mat, null)
	t.eq(mat.get_shader_parameter("support"), Vector2(2,-2), "both sections notice a light finisher")
	m.headless = true
	m.let_go()
	m.free()
