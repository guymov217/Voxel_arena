extends TextureRect
## Shared textile for the arena menus. Position and size it like a TextureRect.
## A single cached texture backs every standard, including the main menu.

const CLOTH_FOLDS := [
	0.70, 1.25, 1.02, 0.82, 0.87, 0.96, 1.14, 1.00, 0.95, 0.90, 0.81, 0.72, 0.83, 0.98,
	1.05, 1.10, 1.14, 1.06, 0.96, 0.94, 0.92, 1.00, 1.04, 1.08, 0.98, 0.86, 0.79, 0.75,
	0.72, 0.77, 0.84, 0.91, 0.96, 1.02, 1.04, 0.94, 0.88, 0.90, 0.98, 1.00, 1.05, 1.12,
	1.10, 1.02, 0.94, 0.91, 0.81, 0.78, 0.67, 0.73, 0.83, 0.94, 1.13, 1.23, 1.07, 0.88,
]
static var _cloth: ImageTexture

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_SCALE
	texture = cloth()

static func cloth() -> ImageTexture:
	if not _cloth:
		_cloth = _weave()
	return _cloth

## Generate once. A local seed keeps the same weave on every visit without
## consuming the arena's random sequence. One textured quad draws all threads.
static func _weave() -> ImageTexture:
	var image := Image.create(560, 828, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5971
	for i in CLOTH_FOLDS.size():
		var hem := 756 + 5 * int((28 - absf(27.5 - i)) / 2)
		var edge := hem - (rng.randi_range(2, 6) * 4 if i % 11 == 0 else rng.randi_range(0, 2) * 3)
		for y in range(0, edge, 10):
			var col := Color("81261c").lerp(Color("420f0f"), minf(y / 530.0, 1.0))
			if i == 1 or i == 54 or (y >= hem - 39 and y < hem - 29):
				col = Color("cb8d43")
			elif i == 0 or i == 55:
				col = Color("330f0c")
			var light: float = CLOTH_FOLDS[i] * rng.randf_range(0.96, 1.04)
			image.fill_rect(Rect2i(i * 10, y, 10, mini(10, edge - y)), Color(col.r * light, col.g * light, col.b * light))
		if i > 1 and i < 54:
			image.fill_rect(Rect2i(i * 10, hem - 47, 10, 3), Color("a45a30"))
		for y in range(0, 728, 4):
			image.fill_rect(Rect2i(i * 10, y, 10, 1), image.get_pixel(i * 10, y).darkened(0.04))
	for x in [24, 529]:
		for y in range(0, 715, 10):
			image.fill_rect(Rect2i(x, y, 2, 6), image.get_pixel(x, y).lerp(Color("d09147"), 0.4))
	return ImageTexture.create_from_image(image)

## Coordinates mark the base of the motif, which measures 92 by 26.
static func laurel(canvas: CanvasItem, center: Vector2i) -> void:
	for side in [-1, 1]:
		for i in 7:
			var x: int = center.x + side * (i + 1) * 6
			var y := center.y - int(pow(i * 0.62, 2))
			canvas.draw_rect(Rect2(x, y, 4, 3), Color("b86c33"))
			canvas.draw_rect(Rect2(x + side * 3, y - 2, 4, 3), Color("f2bd70"))
			if i % 2:
				canvas.draw_rect(Rect2(x - side, y - 5, 4, 5), Color("e3a956"))
				canvas.draw_rect(Rect2(x - side * 3, y - 9, 3, 4), Color("f2bd70"))
				canvas.draw_rect(Rect2(x + side * 5, y + 2, 5, 4), Color("d69040"))
				canvas.draw_rect(Rect2(x + side * 8, y + 1, 6, 3), Color("f2bd70"))
	canvas.draw_rect(Rect2(center.x - 3, center.y - 16, 9, 9), Color("f2bd70"))
