extends RefCounted
## The catalogue photos use exactly the fitted meshes, rendered once in
## tests/armour_catalogue.gd. Index by stable id, never by the shop order.
const IDS := [
	"leatherCap", "vambraces", "ironJaw", "leatherJerkin", "skullPlate", "greaves",
	"cuisses", "helmet", "pauldrons", "manica", "manicaL", "steelGreaves",
	"scaleMail", "murmilloHelm", "lorica", "goldHelmet", "steelLorica", "goldLorica",
]
const COLUMNS := 6
const SIZE := 160
const DIR := "res://art/armour_previews/"
static var _sheets := {}

static func sheet() -> String:
	var style := Physique.current()
	if style == "strong":
		return style
	if style != "human":
		return ""
	var look = Save.get_value("look", {})
	var build := int(look.get("build", 0)) if look is Dictionary else 0
	return FineBody.BUILDS[clampi(build, 0, FineBody.BUILDS.size() - 1)]

static func preview(parent: Control, id: String, px: int, wear := {}) -> TextureRect:
	var index := IDS.find(id)
	# Custom and damaged pieces are shown only on the live fitting.
	if index < 0 or (wear.has(id) and Armory.plates_lost(id, wear)[0] > 0):
		return null
	var key := sheet()
	if key.is_empty():
		return null
	if not _sheets.has(key):
		var path := DIR + key + ".png"
		if not ResourceLoader.exists(path):
			return null
		var source := load(path) as Texture2D
		if not source or source.get_size() != Vector2(COLUMNS * SIZE, ceili(float(IDS.size()) / COLUMNS) * SIZE):
			return null
		_sheets[key] = source
	var tile := AtlasTexture.new()
	tile.atlas = _sheets[key]
	tile.region = Rect2(Vector2(index % COLUMNS, floori(float(index) / COLUMNS)) * SIZE, Vector2.ONE * SIZE)
	tile.filter_clip = true
	var rect := Thumbs._slot(parent, px)
	rect.set_meta("preview_key", "armour:" + key + ":" + id)
	rect.texture = tile
	return rect
