extends Node
## A fur so dark that it is one black shape in the arena's shade (the gorilla's, the bull's, Cerberus's: their painted fur is 0.04 to 0.03 of the light, a man's skin 0.3) is lifted by the body
## shader (voxel_body.gdshader: dark_fur_gain, dark_fur_sky, fur_dark_lo, fur_dark_hi; the owner, #439: the gorilla's model is not whole). The picture is the arena's tone and grade, which crush
## all under a hundredth of the light to black: a gorilla's chest under the sun stood at 12 of 255 and in the shade at 2; the lift (gain 1.6, sky 3.0) brings the shade to 12 and the sun to 43 (measured on the chest, the arena's own light).
## Only a fur darker than fur_dark_hi is touched (the lion's, the wolf's, the elephant's are as they were). Drawing only.

var t

func _src() -> String:
	return FileAccess.get_file_as_string("res://shaders/voxel_body.gdshader")

## A uniform's default in the shader's own text.
func _uniform(src: String, name: String) -> float:
	var re := RegEx.new()
	re.compile("uniform\\s+float\\s+" + name + "\\b[^=;]*=\\s*([0-9.]+)\\s*;")
	var m := re.search(src)
	return float(m.get_string(1)) if m != null else -1.0

## The middle of the painted fur's light (linear luminance) of a sculpted beast: every fine cell painted as fur (kind 8).
func _fur(species: String) -> float:
	var lums := []
	for d in Data.beasts[species].parts:
		var cells: PackedInt32Array = FineBody.beast_data(species, String(d.name)).get("cells", PackedInt32Array())
		for s in cells.size() / FineBody.CELL:
			var paint := cells[s * FineBody.CELL + 8]
			if ((paint >> 24) & 63) != 8:
				continue
			var c := Color8((paint >> 16) & 255, (paint >> 8) & 255, paint & 255).srgb_to_linear()
			lums.append(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
	lums.sort()
	return float(lums[lums.size() / 2]) if not lums.is_empty() else -1.0

## What the shader makes of it: its colour times 1 + gain, as dark as it is (the shader: c *= 1.0 + dark_fur_gain * fur_dark).
func _lifted(lum: float, src: String) -> float:
	var dark := 1.0 - smoothstep(_uniform(src, "fur_dark_lo"), _uniform(src, "fur_dark_hi"), lum)
	return lum * (1.0 + _uniform(src, "dark_fur_gain") * dark)

func test_the_shader_lifts_the_darkest_furs_and_lights_them_in_the_shade() -> void:
	var src := _src()
	t.check(src.contains("fur_dark = 1.0 - smoothstep(fur_dark_lo, fur_dark_hi") and src.contains("EMISSION += c * dark_fur_sky * fur_dark"), "the body shader has the lift (the gain on the colour, the sky's light on it)")
	t.check(_uniform(src, "dark_fur_gain") >= 1.0, "it more than doubles the darkest colour (gain %.1f)" % _uniform(src, "dark_fur_gain"))
	t.check(_uniform(src, "dark_fur_sky") >= 2.5, "and gives off enough of it in the shade to be seen: under 2 it stays black (sky %.1f)" % _uniform(src, "dark_fur_sky"))

func test_no_fur_stays_as_dark_as_the_gorillas_was() -> void:
	var src := _src()
	for species in ["gorilla", "bull", "cerberus"]:
		var raw := _fur(species)
		var lifted := _lifted(raw, src)
		print("   %-9s fur %.3f -> %.3f" % [species, raw, lifted])
		t.check(raw > 0.0 and raw < 0.05, "%s: its painted fur is very dark (%.3f)" % [species, raw])
		t.check(lifted >= 0.065 and lifted >= 1.6 * raw, "%s: and the shader lifts it (%.3f)" % [species, lifted])

func test_a_fur_that_is_not_dark_is_as_it_was() -> void:
	var src := _src()
	for species in ["lion", "wolf", "elephant", "tiger"]:
		var raw := _fur(species)
		t.check(raw >= _uniform(src, "fur_dark_hi"), "%s: its fur is lighter than the lift reaches (%.3f)" % [species, raw])
		t.check(is_equal_approx(_lifted(raw, src), raw), "%s: and is left as it is" % species)
