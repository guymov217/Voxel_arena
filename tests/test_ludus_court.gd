extends Node
## Both peers dress the same yard. The extra scenery carries no physics
## and leaves the camera clear on the line between spawn and the gate.

const Court := preload("res://scripts/game/ludus_court.gd")
var t

func test_the_yard_only_adds_a_cached_drawing() -> void:
	var host := Node3D.new()
	var guest := Node3D.new()
	add_child(host)
	add_child(guest)
	Court.dress(host)
	Court.dress(guest)
	var drawing := host.get_node("LudusCourt") as MeshInstance3D
	var other := guest.get_node("LudusCourt") as MeshInstance3D
	t.check(host.get_child_count() == 1 and drawing.get_child_count() == 0, "no extra physics or processing nodes")
	t.check(drawing.mesh == other.mesh, "the gate and stall shades share their geometry")
	var mesh := drawing.mesh
	t.eq(mesh.get_surface_count(), 4, "one batch each for wood, linen, stone and standards")
	var clear := true
	var count := 0
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		count += vertices.size()
		for v in vertices:
			if not v.is_finite() or (absf(v.x) < 4.0 and absf(v.z) < 9 and v.y > 0.02 and v.y < 4.7):
				clear = false
	t.check(clear, "the approach is clear of any new obstruction")
	t.check(count > 0 and count < 18000, "bounded scenery vertex count (%d)" % count)
	host.queue_free()
	guest.queue_free()
