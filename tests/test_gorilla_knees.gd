extends Node
## The slit across the gorilla's leg (the owner: "the gorilla's model is still hollow in part", and "why not add the missing voxels"): the voxels of the gorilla are all there (its model has no
## hollow in it, and its skin is on flesh), what showed the sand through it was the skin at a hind knee: in the stance it fights from, the knee is held bent a long way and the common reach of
## a joint's skin over its neighbour's (Beast.JOINT_OVER, JOINT_BAND) left a jagged slit across the leg, seen in the game's own camera. Drawing only: its hind knees are drawn with a wider reach
## of their own (Beast.JOINT_REACH, a table of species and the part that hangs there), every other joint of every beast as it was.

var t

func test_the_gorillas_hind_knees_are_drawn_with_a_wider_reach() -> void:
	for n in ["legBLLo", "legBRLo"]:
		var r := Beast.joint_reach_of("gorilla", n)
		t.check(r.x >= 2.0 * Beast.JOINT_OVER and r.y >= 2.0 * Beast.JOINT_BAND, "%s: over %.0f, band %.0f (the common %.0f and %.0f)" % [n, r.x, r.y, Beast.JOINT_OVER, Beast.JOINT_BAND])
	var parts: Array = Data.beasts["gorilla"].parts
	for n in ["legBLLo", "legBRLo"]:
		var found = null
		for p in parts:
			if p.name == n:
				found = p
		t.check(found != null and found.parent == n.replace("Lo", ""), "and they are the lower parts of its hind legs, hung from the thighs (%s)" % str(found.parent if found != null else null))

func test_every_other_joint_is_drawn_as_it_was() -> void:
	var common := Vector2(Beast.JOINT_OVER, Beast.JOINT_BAND)
	var others := 0
	for sp in Data.beasts.keys():
		for p in Data.beasts[sp].get("parts", []):
			if sp == "gorilla" and (p.name == "legBLLo" or p.name == "legBRLo"):
				continue
			others += 1
			if Beast.joint_reach_of(sp, p.name) != common:
				t.check(false, "%s %s is drawn with %s, not the common reach" % [sp, p.name, str(Beast.joint_reach_of(sp, p.name))])
	t.check(others > 100, "every other joint of every beast (%d of them) has the common reach" % others)
	Beast.joint_reach_on = false
	t.check(Beast.joint_reach_of("gorilla", "legBLLo") == common, "and with the table lifted the knees' as well")
	Beast.joint_reach_on = true
