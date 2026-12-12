extends RefCounted
## Stock emblems and isometric projections of custom designs, cached without
## starting a viewport or a fighter.
const REGION := {"Head": "helmet", "Body": "steelLorica", "Arms": "manica", "Legs": "greaves"}
static var _cache := {}

static func decorate(b: Button, region: String, px: int) -> void:
	if not REGION.has(region):
		return
	b.icon = texture(REGION[region])
	b.add_theme_constant_override("icon_max_width", px)
	b.add_theme_constant_override("h_separation", 6)

static func texture(id: String) -> Texture2D:
	if not Data.armor.has(id):
		return null
	if not _cache.has(id):
		if _cache.size() >= 64:
			_cache.erase(_cache.keys()[0])
		_cache[id] = _draw_piece(id, Data.armor[id])
	return _cache[id]

## The combat shells are rectangular collision surfaces. For the rack, identify
## each stock piece by its fitted silhouette and its own colour, trim and crest.
const CUTS := {
	"leatherCap": '<path d="M7 40V26l6-11 12-6h14l12 6 6 11v14l-6 9-4-14H17l-4 14Z"/><path fill="#653721" d="M6 31h52v8H6z"/><path d="M32 10v20M15 33v4m34-4v4"/>',
	"skullPlate": '<path d="M6 43V27L17 14l15-4 15 4 11 13v16Z"/><path d="M4 37h56v8H4zM27 12h10v24H27z"/><path fill="#ffe2a3" d="M13 39h4v4h-4zm17 0h4v4h-4zm17 0h4v4h-4z"/>',
	"ironJaw": '<path d="M6 11h9l4 16 13 7 13-7 4-16h9v26L39 54H25L6 37Z"/><path fill="none" d="M14 29v6l14 12h8l14-12v-6M32 34v11"/>',
	"helmet": '<path fill="#bc3828" d="M26 17V5h12v12Z"/><path d="M10 30V20l10-6h24l10 6v10l-6 6v15l-12 8V41l5-7H23l5 7v18l-12-8V36Z"/><path d="M7 26h50v7H7zM29 14h6v12h-6z"/>',
	"goldHelmet": '<path fill="#ec9e27" d="M9 25V9l12 10 11-14 11 14L55 9v16Z"/><path d="M10 30V20l22-5 22 5v10l-6 6v15l-12 8V41l5-7H23l5 7v18l-12-8V36ZM7 26h50v7H7z"/><path fill="#a6372a" d="M32 21l5 6-5 6-5-6Z"/>',
	"murmilloHelm": '<path fill="#b74229" d="M10 5h34l10 6-14 6v7H22v-8Z"/><path d="M9 32V21l16-6h14l16 6v11l-4 14-12 12H25L13 46Z"/><path d="M4 24h56v6H4z"/><path fill="#241b16" d="M14 32l15 1v6H17Zm36 0-15 1v6h12Z"/><path d="M24 44v6m5-6v10m6-10v10m5-10v6"/>',
	"pauldrons": '<path d="M4 32l3-13 10-7 11 5v23L8 49ZM60 32l-3-13-10-7-11 5v23l20 9Z"/><path d="M5 30l23-9M6 39l22-9m31 0-23-9m22 18-22-9"/>',
	"manica": '<path d="M32 5h11l9 8-2 23-23 23-15-13 19-18Z"/><path d="M24 12l9-7h12l11 10v8H25Z"/><path d="M30 29h20M28 32l14 12M21 38l14 13M15 44l14 12"/>',
	"vambraces": '<path d="M4 14h24l-3 37H11Zm32 0h24l-7 37H39Z"/><path fill="#784227" d="M4 13h24v6H4zm32 0h24v6H36zM8 42h18v6H8zm30 0h18v6H38z"/><path d="M12 24l11 12m0-12L12 36m30-12 10 12m0-12L42 36"/>',
	"cuisses": '<path d="M5 12h23l1 34-11 10L7 46Zm31 0h23l-2 34-11 10-11-10Z"/><path d="M6 20h22M7 30h21M8 40h21m7-20h22M36 30h21M35 40h21"/>',
	"greaves": '<path d="M6 16l11-8 11 8-4 19v17l-15 4v-9l3-6Zm30 0 11-8 11 8-6 25 3 6v9l-15-4V35Z"/><path d="M17 11v34m30-34v34M9 22l8 4 9-4m12 0 9 4 8-4"/>',
	"steelGreaves": '<path d="M5 16l12-9 12 9-5 22v12L7 58l-2-7 7-9Zm30 0 12-9 12 9-7 26 7 9-2 7-17-8V38Z"/><path d="M4 14l13-8 13 8-4 8-9 6-9-6Zm30 0 13-8 13 8-4 8-9 6-9-6Z"/><path d="M17 28v17m30-17v17M11 35h14m14 0h14"/>',
}
const CHEST := '<path d="M7 11l13-5 3 7 9 4 9-4 3-7 13 5-4 13 4 8-8 11v13l-17 4-17-4V43L7 32l4-8Z"/>'
const TRIM := {
	"leatherJerkin": '<path d="M14 8l30 47m6-47L20 55" stroke="#572914" stroke-width="5"/><path fill="#57301d" d="M14 44h36v7H14z"/><path fill="#f9c366" d="M28 43h8v9h-8z"/>',
	"scaleMail": '<path d="M9 21l8 6 7-6 8 6 8-6 7 6 8-6M9 30l8 6 7-6 8 6 8-6 7 6 8-6M14 38l7 6 11-6 11 6 7-6M15 47l9 6 8-6 8 6 9-6" fill="none"/>',
	"lorica": '<path d="M9 29l23 5 23-5M13 36l19 5 19-5M15 43l17 4 17-4M15 50l17 4 17-4M32 19v15"/>',
	"steelLorica": '<path d="M13 36l19 5 19-5M15 43l17 4 17-4M15 50l17 4 17-4"/><path d="M4 15l15-9 5 6-4 8-15 4Zm56 0L45 6l-5 6 4 8 15 4Z"/><path fill="#efbc5a" d="M32 21l5 7-5 7-5-7Z"/>',
	"goldLorica": '<path d="M13 36l19 5 19-5M15 43l17 4 17-4M15 50l17 4 17-4"/><path fill="#9c3528" d="M32 21l5 7-5 7-5-7Z"/><path fill="#fff0ad" d="M13 20l13 5v7l-8-4Zm38 0-13 5v7l8-4Z"/>',
}

static func _emblem(id: String, base: Color) -> Texture2D:
	var art: String = CHEST + TRIM[id] if TRIM.has(id) else CUTS.get(id, "")
	if id == "manicaL":
		art = '<g transform="translate(64 0) scale(-1 1)">' + CUTS.manica + '</g>'
	if art.is_empty():
		return null
	var tint := base.lightened(0.08)
	var gradient := '<linearGradient id="m" x1="0" x2="1"><stop stop-color="#%s"/><stop offset=".33" stop-color="#%s"/><stop offset=".63" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient>' % [tint.darkened(0.24).to_html(false), tint.lightened(0.42).to_html(false), tint.to_html(false), tint.darkened(0.38).to_html(false)]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs>%s</defs><g fill="url(#m)" stroke="#f2cb83" stroke-width="1.8" stroke-linejoin="round">%s</g></svg>' % [gradient, art]
	var image := Image.new()
	if image.load_svg_from_string(svg, 2.0) != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _draw_piece(id: String, piece: Dictionary) -> Texture2D:
	var base := ArmorStyle.base_color(id, piece, Color.WHITE)
	var stamp := _emblem(id, base)
	if stamp:
		return stamp
	var cells := {}
	var view := Rect2i()
	var first := true
	for part in piece.parts:
		var plates: Array = piece.parts[part]
		var colors := ArmorStyle.cells(id, piece, plates, base)
		# Centre on the relevant limb. A pair is laid out side by side.
		var origin := Vector3i.ZERO
		if part.ends_with("L") or part.ends_with("R"):
			origin.x = 5 if part.ends_with("L") else -5
			if part.begins_with("forearm") or part.begins_with("shin"):
				origin.y -= 8
				origin.x += signi(origin.x)
		for i in plates.size():
			var c: Array = plates[i]
			var p := origin + Vector3i(c[0], c[1], c[2])
			var screen := _project(p)
			view = Rect2i(screen, Vector2i.ZERO) if first else view.expand(screen)
			first = false
			cells[p] = colors[i][0]
	var order := cells.keys()
	order.sort_custom(func(a: Vector3i, b: Vector3i): return a.x * 2 + a.y - a.z * 4 < b.x * 2 + b.y - b.z * 4)
	var size := view.size + Vector2i(16, 20)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for p: Vector3i in order:
		var front := not cells.has(p + Vector3i.FORWARD)
		var right := not cells.has(p + Vector3i.RIGHT)
		var top := not cells.has(p + Vector3i.UP)
		if not (front or right or top):
			continue
		var start := _project(p) - view.position + Vector2i(2, 2)
		var col: Color = cells[p]
		# Each column projects a top face above the front or right face.
		var face := col.lightened(0.1)
		var side := col.darkened(0.34)
		var cap := col.lightened(0.38)
		for x in 12:
			var y := 4 + (x >> 2) if x < 8 else 13 - x
			var edge := 3 - x if x < 4 else (x - 4) >> 2
			if top:
				image.fill_rect(Rect2i(start.x + x, start.y + edge, 1, y - edge), cap)
			if (x < 8 and front) or (x >= 8 and right):
				image.fill_rect(Rect2i(start.x + x, start.y + y, 1, 10), face if x < 8 else side)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _project(p: Vector3i) -> Vector2i:
	return Vector2i(8 * p.x + 4 * p.z, 2 * p.x - 10 * p.y - 4 * p.z)
