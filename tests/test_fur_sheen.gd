extends Node
## Fur and hide take no shine of the sun (the owner's third video: the rearing gorilla's belly showed a net of bright lines along its cells, "white dots", and the ape looked hollow, a mesh with the stands seen
## through it). Found by rendering it from the man's eye with the sun low behind it, one light off at a time: with the sun's shine off the net was gone, with the reflections or the ambient light off it stayed,
## and with the cells drawn without the smooth light it was gone too (the smooth light's way of a cell is no good on the flank an arm lies over at rest, which a rearing ape shows): the shine of the sun lit the
## cells' edges. Fur (kind 8 of voxel_body.gdshader) has none of it now. The shader's table of shine is read from its text, as the render is a thing of the window the tests are run without.

var t

func _spec_table() -> PackedStringArray:
	var src := FileAccess.get_file_as_string("res://shaders/voxel_body.gdshader")
	var rx := RegEx.new()
	rx.compile("const float SPEC\\[14\\] = float\\[\\]\\(([^)]*)\\)")
	var m := rx.search(src)
	return m.get_string(1).split(",") if m != null else PackedStringArray()

func test_fur_has_no_shine_of_the_sun() -> void:
	var spec := _spec_table()
	t.check(spec.size() == 14, "the shader lists the shine of each of its fourteen kinds (%d)" % spec.size())
	if spec.size() == 14:
		t.check(float(spec[8]) <= 0.02, "kind 8, fur and hide, has no shine (%s)" % spec[8].strip_edges())
		# (The others are what they were: skin, leather, steel, bronze, bone, scales, a shell shine.)
		t.check(float(spec[0]) > 0.3 and float(spec[3]) >= 0.5 and float(spec[10]) >= 0.5, "skin, steel and scales still shine (%s, %s, %s)" % [spec[0].strip_edges(), spec[3].strip_edges(), spec[10].strip_edges()])
