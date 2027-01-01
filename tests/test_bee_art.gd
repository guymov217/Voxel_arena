extends Node

var t
const Art := preload("res://scripts/game/bee_art.gd")

func test_a_single_cached_surface_contains_both_hinges_and_the_body() -> void:
	var mesh := Art.mesh()
	t.check(mesh == Art.mesh() and mesh.get_surface_count() == 1, "one shared draw surface")
	var rows := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = rows[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = rows[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = rows[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = rows[Mesh.ARRAY_INDEX]
	var parts := {}
	var valid := true
	for i in vertices.size():
		parts[roundi(uv[i].x)] = true
		valid = valid and vertices[i].length() < 0.065 and normals[i].is_normalized()
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var face := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		valid = valid and face.dot(normals[a]) > 0.0 and uv[a].x == uv[b].x and uv[a].x == uv[c].x
	t.check(valid, "closed faces, outward normals, no triangles bridging moving parts")
	t.eq(parts.size(), 3, "stationary body and two independent wings")
	t.check(indices.size() <= 2400, "under 800 triangles")

class SampleMatch:
	extends Node
	var headless := false
	var entities := []
	var role := "local"
	var time := 0.3

func test_honey_and_mystery_bees_share_a_batch_without_moving_sting_points() -> void:
	var m := SampleMatch.new()
	add_child(m)
	var pots := Throwables.new(m)
	m.add_child(pots)
	var bees := [{"on":true,"p":Vector3(1,2,3),"v":Vector3.UP}, {"on":false}, {"on":true,"p":Vector3.ZERO,"v":Vector3.ZERO}]
	var saved := bees.duplicate(true)
	pots.hives = [{"bees":bees}]
	pots.swarms = [{"pos":Vector3.ONE}]
	pots._draw_bees(0.0)
	var mm := pots._bee_mm.multimesh
	t.check(mm.visible_instance_count == 18 and mm.use_custom_data, "two survivors plus one cloud")
	# The headless dummy driver does not retain per-instance data. Inspect
	# the frame and wing rotation passed to it instead.
	var frame := Art.flight(bees[0].p, bees[0].v, pots._bee_clock, 0.0)
	t.eq(frame.origin, bees[0].p, "drawing centred on real bee")
	t.check(frame.basis.is_finite() and Art.flight(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0).basis.is_finite(), "vertical and stationary flight")
	var before := Art.stroke(pots._bee_clock, 0.0)
	pots._draw_bees(0.02)
	t.check(Art.stroke(pots._bee_clock, 0.0) != before, "wings flap at rest")
	t.eq(bees, saved, "rendering changes no simulation state")
	pots.clear()
	t.eq(mm.visible_instance_count, 0, "all bees gone after clearing")
	m.free()

func test_guest_follows_packets_without_spurious_stings_or_stale_drawings() -> void:
	var m := SampleMatch.new()
	add_child(m)
	m.role = "guest"
	var pots := Throwables.new(m)
	m.add_child(pots)
	pots.set_bees([100,0,0])
	pots._draw_bees(0.01)
	var mm := pots._bee_mm.multimesh
	t.eq(pots._guest_bee_position(0), Vector3.RIGHT, "first snapshot starts at the host position")
	pots.set_bees([160,0,0])
	pots._draw_bees(0.05)
	t.check(is_equal_approx(pots._guest_bee_position(0).x, 1.3), "smooth travel over a packet interval")
	pots.set_bees([360,0,0,120,0,0])
	pots._draw_bees(0.01)
	t.check(is_equal_approx(pots._guest_bee_position(0).x, 3.6), "avoid joining different bees")
	pots.set_bees([])
	pots._draw_bees(0.01)
	t.check(mm.visible_instance_count == 0 and pots.hives.is_empty(), "no leftover local or guest bees")
	m.free()

func test_mystery_snapshots_are_optional_bounded_and_expire_if_the_last_one_is_lost() -> void:
	var m := SampleMatch.new()
	add_child(m)
	var pots := Throwables.new(m)
	m.add_child(pots)
	t.eq(pots._bee_packet(), {}, "no traffic while idle")
	pots.swarms = [{"pos":Vector3(2, 1.5, -3)}]
	var packet := pots._bee_packet()
	t.eq(packet, {"b":[],"c":[1, 200, 150, -300]}, "send one centre per cloud")
	pots.swarms.clear()
	t.eq(pots._bee_packet(), {"b":[]}, "one empty transmission to clear the view")
	t.eq(pots._bee_packet(), {}, "stop sending after clearing")
	m.role = "guest"
	pots.set_bees(packet.b, packet.c)
	pots._draw_bees(0.03)
	var mm := pots._bee_mm.multimesh
	t.eq(mm.visible_instance_count, 16, "guest reconstructs swarm from one centre")
	t.check(pots.swarms.is_empty() and pots.hives.is_empty(), "no guest attacks created")
	pots._draw_bees(1.0)
	t.eq(mm.visible_instance_count, 0, "dropped final packet does not leave an immortal swarm")
	var oversized := []
	oversized.resize(Throwables.CLOUD_CAP * 3 + 4)
	oversized.fill(0)
	for bad in [[], 3, {}, [1,0,1], [1,0,NAN,0], [1,0,"x",0], oversized]:
		pots.set_bees([50,0,0], bad)
		pots._draw_bees(0.01)
		t.eq(mm.visible_instance_count, 1, "malformed extra rows do not replace a valid honey bee")
	pots.set_bees([0,0,INF])
	pots._draw_bees(0.01)
	t.eq(mm.visible_instance_count, 0, "nonfinite coordinates discarded")
	m.free()
