extends RefCounted
## Original two-tone seals shared by the Arena list and each bout's rules.
## Paths share a 64-unit square and the menu's engraved gold outline.

const ART := {
	"bo3": '<path d="M8 7l10 3 30 32-6 6L11 18zM55 8l-10 3-30 31 6 6 31-31z"/><path fill="none" d="M9 37l18 17M37 54l18-17M18 45L7 56m39-11 11 11"/><path fill="#fee4ac" d="M5 53l6 6m42 0 6-6"/>',
	"king": '<path d="M8 21l13 10 11-18 11 18 13-10-6 25H14Z"/><path d="M14 46h36v6H14zM32 28l5 7-5 6-5-6Z"/><circle cx="32" cy="10" r="3"/><circle cx="7" cy="18" r="3"/><circle cx="57" cy="18" r="3"/>',
	"tourney": '<path d="M19 7h26v12q0 16-13 19-13-3-13-19ZM19 12H8q0 16 14 17M45 12h11q0 16-14 17M32 38v11M22 49h20l4 7H18Z"/><path fill="#ffdfa1" d="M32 13l2 5 6 1-5 4 1 5-4-3-4 3 1-5-5-4 6-1Z"/>',
	"ffa": '<path d="M11 30l9 2 3 11 5 3H9L5 37Zm42 0-9 2-3 11-5 3h19l4-9Z"/><circle cx="13" cy="22" r="6"/><circle cx="51" cy="22" r="6"/><path d="M16 49l3-15 13-6 13 6 3 15-16 8Z"/><circle cx="32" cy="17" r="9"/><path fill="none" d="M32 37v12m-6-6h12"/>',
	"teams": '<path fill="#89382b" d="M6 17l13-7 11 7v17Q28 45 18 51 8 45 6 34Z"/><path fill="#324f71" d="M34 17l11-7 13 7v17Q56 45 46 51 36 45 34 34Z"/><path fill="none" d="M12 30l6-6 6 6M12 37l6-6 6 6m16-6 6-6 6 6M40 38l6-6 6 6"/>',
	"endless": '<path d="M4 31q14 0 20-14Q33 3 53 14q-20 1-17 11 2 7 11 0-2 14-18 13t-25-7Z"/><path fill="none" d="M5 41q7 6 14 0t14 0 14 0 12 0M5 51q7 6 14 0t14 0 14 0 12 0"/>',
	"hunt": '<path d="M13 45q0-5 11-14 8-8 16 0 11 9 11 14 0 13-12 9-7-3-14 0-12 4-12-9Z"/><ellipse cx="10" cy="26" rx="5" ry="8" transform="rotate(-25 10 26)"/><ellipse cx="54" cy="26" rx="5" ry="8" transform="rotate(25 54 26)"/><ellipse cx="24" cy="15" rx="5" ry="9"/><ellipse cx="40" cy="15" rx="5" ry="9"/>',
	"hill": '<ellipse cx="32" cy="48" rx="27" ry="9" fill="none"/><path d="M12 48l20-24 20 24ZM32 29V6l21 6-21 6"/><path fill="none" d="M24 34l5 3 4-3 4 3 3-3"/>',
	"lastLimb": '<path d="M15 7h34v7H15zM15 50h34v7H15zM20 14v5l8 11-8 15v5h24v-5L36 30l8-11v-5Z"/><path fill="#fbe0a4" d="M24 19h16l-8 11Zm1 29 7-8 7 8Z"/><path fill="none" d="M7 24l6 5-4 3 6 4m42-12-6 5 4 3-6 4"/>',
	"forgefight": '<path d="M4 34h54l-7 9H40l-3 6 7 6H19l6-6-4-6h-7Z"/><path transform="rotate(-28 31 15)" d="M17 7h25v13H17zM26 20h7v13h-7Z"/><path fill="none" d="M47 25l4-5m1 9 6-2M12 27l-4-4"/>'
}
static var _cache := {}

static func seal(mode: String, px: int) -> Texture2D:
	if not ART.has(mode):
		return UIStyle.glyph("arena", px)
	var key := "%s:%d" % [mode, px]
	if not _cache.has(key):
		var img := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><g fill="#76502d" stroke="#f1cb89" stroke-linecap="round" stroke-linejoin="round" stroke-width="2.6">%s</g></svg>' % ART[mode]
		if img.load_svg_from_string(svg, float(px) / 64.0) != OK:
			return UIStyle.glyph("arena", px)
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]
