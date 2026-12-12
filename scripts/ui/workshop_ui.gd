extends RefCounted
## Shared pictograms for the anvil and yard stalls. Textures are created on demand
## at the requested size and shared across every redraw of the same menu.
const PATHS := {
	"frame_model": "M3 9V3h6m6 0h6v6M3 15v6h6m6 0h6v-6M12 8v8m-4-4h8",
	"grip": "M6 12V7a1.5 1.5 0 0 1 3 0v4-7a1.5 1.5 0 0 1 3 0v7-6a1.5 1.5 0 0 1 3 0v6-4a1.5 1.5 0 0 1 3 0v8l-3 6H9l-5-6q-2-3 2-3Z",
	"both": "M2 14V8m3 5V5m3 8V7M2 14l3 6h4l2-7M22 14V8m-3 5V5m-3 8V7m6 7-3 6h-4l-2-7",
	"ring": "M21 12A9 9 0 1 1 3 12a9 9 0 1 1 18 0ZM18 12A6 6 0 1 1 6 12a6 6 0 1 1 12 0Z",
	"eraser": "M3 14 14 3l7 7-10 11H8ZM8 9l7 7m-4 5h10",
	"select": "M3 8V3h5m8 0h5v5M3 16v5h5m12-1-4-4-2 4-4-10 10 4-4 2",
	"line": "M3 17h4v4H3ZM17 3h4v4h-4ZM7 17 17 7",
	"random": "M3 6h4q3 0 6 6t6 6h2m-3-3 3 3-3 3M3 18h4q2 0 3-3M14 9q2-3 5-3h2m-3-3 3 3-3 3",
	"twist": "M6 3h13l2 14h-7M3 8l11-2 3 14-12 2Z M9 11l3 2-2 4-3-3Z",
	"horizontal": "M12 2v20M3 5l6 12H3ZM21 5l-6 12h6Z",
	"vertical": "M2 12h20M5 3l12 6H5ZM5 21l12-6H5Z",
	"depth": "M3 7l9-5 9 5-9 5ZM3 17l9-5 9 5-9 5ZM4 11v2M20 11v2",
	"axes": "M3 12h18M12 3v18M6 9l-3 3 3 3m12-6 3 3-3 3M9 6l3-3 3 3M9 18l3 3 3-3",
	"off": "M21 12A9 9 0 1 1 3 12a9 9 0 1 1 18 0ZM6 6l12 12",
	"roll": "M12 2v20M4 12a8 4 0 1 1 3 3M3 16l1-4 4 1",
	"tilt": "M2 12h20M12 20a4 8 0 1 1 3-3M16 21l-4-1 1-4",
	"speed": "M3 18a10 10 0 1 1 18 0H3Zm9-4 5-6m-6 6a1 1 0 1 1 2 1 1 1 0 1 1-2-1Z",
	"blow": "M3 13l6-2-3-8 7 6 5-6-1 7 5 1-6 4 2 6-6-4-6 4 2-6Z",
	"reach": "M2 6v12M22 6v12M5 12h14M8 9l-3 3 3 3m8-6 3 3-3 3",
	"durable": "M12 2 3 6v6q1 6 9 10 8-4 9-10V6ZM7 12l3 3 7-7",
	"weight": "M7 8h10l4 13H3Zm8-3a3 3 0 1 1-6 0 3 3 0 1 1 6 0Z",
	"wind": "M3 8h9a3 3 0 1 0-3-3m-4 7h14a3 3 0 1 0-3-3M3 16h9a3 3 0 1 1-3 3",
	"drop": "M12 2C10 6 5 10 5 14a7 7 0 1 0 14 0c0-4-5-8-7-12ZM9 14q0 3 3 3",
	"footing": "M8 3h7v9l6 3v4H4v-6Zm-4 16v2h17v-2M10 9h4m-4 3h4",
	"bandage": "M4 14 14 4q3-3 6 0t0 6L10 20q-3 3-6 0t0-6Zm4-4 6 6M10 8l6 6",
	"elixir": "M9 3h6m-5 0v6l-5 7q-2 5 2 5h10q4 0 2-5l-5-7V3M7 14h10",
	"road": "M3 21l7-18h4l7 18ZM12 8v2m0 4v3",
	"hour": "M5 3h14M5 21h14M7 3v5l5 4-5 4v5M17 3v5l-5 4 5 4v5",
	"bow": "M4 4q15 1 16 16L4 4Zm2 14L20 4M15 4h5v5",
	"dagger": "M5 19l6-6m-4-3 7 7m-6-6L18 3l3 1-1 4-8 7M3 17l4 4",
	"spear": "M2 22 15 9m-4-1 10-5-5 10Z",
	"round": "M22 12A10 10 0 1 1 2 12a10 10 0 1 1 20 0ZM16 12A4 4 0 1 1 8 12a4 4 0 1 1 8 0ZM12 2v6m0 8v6M2 12h6m8 0h6",
	"scutum": "M5 4Q12 1 19 4v16q-7 3-14 0ZM12 3v5m0 8v5M8 12l4-4 4 4-4 4Z",
}
static var cache := {}

static func icon(id: String, px := 24) -> Texture2D:
	if not PATHS.has(id):
		return UIStyle.glyph(id, px)
	var key := id + str(px)
	if not cache.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#edc384" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"/></svg>' % PATHS[id]
		var image := Image.new()
		if image.load_svg_from_string(svg, float(px) / 24.0) != OK:
			return null
		cache[key] = ImageTexture.create_from_image(image)
	return cache[key]

static func family(id: String) -> String:
	return {"blade":"gladius", "blunt":"mace", "crossbow":"bow"}.get(id, id if id != "" else "forge")

static func picture(id: String, px := 24) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = icon(id, px)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic

static func popup(menu: PopupMenu, symbols: Array) -> void:
	for i in mini(menu.item_count, symbols.size()):
		menu.set_item_icon(i, icon(symbols[i], 20))
	menu.add_theme_constant_override("v_separation", 13)
	menu.add_theme_constant_override("h_separation", 13)
	menu.add_theme_font_override("font", UIStyle.body("medium"))
	menu.add_theme_font_size_override("font_size", 19)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("18110c")
	plate.border_color = Color("a37b49")
	plate.set_border_width_all(1)
	plate.set_content_margin_all(13)
	menu.add_theme_stylebox_override("panel", plate)

static func focused_glyph(id: String) -> String:
	return {"B":"cube", "X":"eraser", "L":"line", "H":"grip", "V":"select", "+":"settings"}.get(id, "cube")
