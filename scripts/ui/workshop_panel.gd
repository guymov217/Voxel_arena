extends PanelContainer
## Artwork for the inset menus. Paint inside the existing container so focus,
## margins and hit testing remain those of the original controls.
const Standard := preload("res://scripts/ui/arena_standard.gd")
static var _wood: ImageTexture
var _framed := false
var _portrait := false
var _counter := false

func dress(page: String, open: bool, counter: bool) -> void:
	_framed = not open
	_portrait = page == "gladiator"
	_counter = counter
	queue_redraw()

# A small shared, seeded texture. Broad colour bands run with the boards,
# with the occasional short streak of lighter grain along them.
static func oak() -> ImageTexture:
	if _wood:
		return _wood
	var img := Image.create(320, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6198
	for board in 8:
		var top := 32 * board
		var shade := Color("241a15").lerp(Color("36251c"), rng.randf_range(0.0, 0.72))
		img.fill_rect(Rect2i(0, top, 320, 32), shade)
		for i in 78:
			var light := rng.randf_range(0.86, 1.15)
			var ink := Color(shade.r * light, shade.g * light, shade.b * light)
			var x := 4 * rng.randi_range(0, 77)
			var y := top + rng.randi_range(1, 29)
			img.fill_rect(Rect2i(x, y, mini(320 - x, rng.randi_range(6, 65)), rng.randi_range(1, 2)), ink)
		img.fill_rect(Rect2i(0, top, 320, 1), Color("1b1511"))
		img.fill_rect(Rect2i(0, top + 1, 320, 1), shade.lightened(0.028))
	_wood = ImageTexture.create_from_image(img)
	return _wood

func _draw() -> void:
	if not _framed or size.x < 80 or size.y < 80:
		return
	var inset := Vector2.ONE * 2
	var face := Rect2(inset, size - 2 * inset)
	draw_texture_rect(oak(), face, false, Color(1, 1, 1, 0.55 if _counter else 0.90))
	# A cut of the same fabric that hangs beside the forge. The portrait
	# uses the whole heading. Other pages can have a variable-height title.
	var height := (64.0 if size.y < 680.0 else 86.0) if _portrait else 13.0
	var cloth := Standard.cloth()
	var strip := Rect2(inset, Vector2(face.size.x, height))
	draw_texture_rect_region(cloth, strip, Rect2(0, 42, cloth.get_width(), height), Color("efdecc"))
	draw_rect(Rect2(2, height + 2, face.size.x, 2), Color("bd8747"))
	draw_rect(Rect2(2, height + 4, face.size.x, 3), Color("130b08a8"))
	draw_rect(face, Color("9d6a38"), false, 1.0)
	# Stepped brass bindings, kept inside the page's existing gutters.
	for x in [9.0, size.x - 11.0]:
		draw_rect(Rect2(x, height + 5, 2, size.y - height - 10), Color("83532e"))
		for y in [8.0, size.y - 11.0]:
			draw_rect(Rect2(x - 3, y - 3, 8, 8), Color("512616"))
			draw_rect(Rect2(x - 2, y - 2, 6, 6), Color("bf8643"))
			draw_rect(Rect2(x - 2, y - 2, 4, 2), Color("ffe0a0"))
