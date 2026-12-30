extends Node
## The damage grid of an uninjured gladiator is a solid cuboid per part.
## Probe the same cells a cut queries, independently of hidden render cells.

var t

func _audit(p: VoxelPart, label: String, totals: Dictionary) -> void:
	var g := p.grid
	var volume := g.x * g.y * g.z
	t.eq(p.alive_count, volume, label + " live volume")
	t.eq(p.fx.size(), volume, label + " one voxel per cell")
	var step := p.vf * p.part_scale
	var half := Vector3(g - Vector3i.ONE) * 0.5
	var bones := 0
	var muscle := 0
	for x in g.x:
		for y in g.y:
			for z in g.z:
				var pos := (Vector3(x, y, z) - half) * step
				var hits := p.voxels_within(pos, step * 0.25)
				if hits.size() != 1 or hits[0] != p._cell(x, y, z):
					t.check(false, "%s missing or duplicate hit at %s" % [label, Vector3i(x, y, z)])
					return
				totals.cells += 1
				if x == 0 or x == g.x - 1 or y == 0 or y == g.y - 1 or z == 0 or z == g.z - 1:
					continue
				var i := hits[0]
				var organ := p.organ[i]
				if p.bone[i]:
					bones += 1
					if organ != Anatomy.NONE and not Anatomy.is_bone(organ):
						t.check(false, "%s bone overwrites an organ at %s" % [label, Vector3i(x, y, z)])
						return
				elif p.kinds[i] != 9 or Anatomy.is_bone(organ):
					t.check(false, "%s non-tissue interior at %s" % [label, Vector3i(x, y, z)])
					return
				elif organ == Anatomy.NONE:
					muscle += 1
				else:
					totals.organs += 1
	t.check(bones > 0 and muscle > 0, label + " contains both bone and muscle")
	totals.bone += bones
	totals.muscle += muscle

func test_every_gladiator_has_tissue_throughout_every_part() -> void:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	var original := Physique.forced
	for style in Physique.OFFERED:
		for build in FineBody.BUILDS:
			var label := "%s/%s" % [style, build]
			Physique.forced = style
			var f := w.fighter(Vector3(w.fighters.size() * 2, 1, 0), 0.0, {}, {"build": build})
			Physique.forced = original
			t.eq(Physique.build_of(f), build, label + " requested body")
			t.eq(f.get_meta("physique"), style, label + " requested style")
			t.eq(f.parts.size(), 10, label + " body parts")
			var totals := {"cells": 0, "bone": 0, "muscle": 0, "organs": 0}
			for p: VoxelPart in f.parts:
				_audit(p, label + "/" + p.part_name, totals)
			for organ in Anatomy.INFO:
				t.check(f.organ_total.get(organ, 0) > 0, "%s missing %s" % [label, Anatomy.organ_name(organ)])
				var part := f.head if organ in [Anatomy.SKULL, Anatomy.BRAIN] else f.torso
				t.eq(part.organ.count(organ), f.organ_total.get(organ, 0),
					"%s all %s cells belong to %s" % [label, Anatomy.organ_name(organ), part.part_name])
			t.eq(f.head.organ.count(Anatomy.RIBS), 0, label + " no ribs in the head")
			print("Gladiator %s %s head cells=%d skull=%d brain=%d ribs=%d" % [label, totals,
				f.head.organ.size(), f.head.organ.count(Anatomy.SKULL), f.head.organ.count(Anatomy.BRAIN),
				f.head.organ.count(Anatomy.RIBS)])
