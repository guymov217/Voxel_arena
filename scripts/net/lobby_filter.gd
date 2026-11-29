class_name LobbyFilter
extends RefCounted
## The list of open rooms, narrowed and ordered, and the one Quick play takes. A room is {id, name, players, mode, kind, cap, pw} (Net._describe); a filter is {kind: "any" | "arena" | "campaign",
## free: only rooms with a place free, open: only rooms with no password}. Pure.

static func clean(f) -> Dictionary:
	var out := {"kind": "any", "free": true, "open": false}
	if f is Dictionary:
		var k := String(f.get("kind", "any"))
		out.kind = k if k == "arena" or k == "campaign" else "any"
		out.free = bool(f.get("free", true))
		out.open = bool(f.get("open", false))
	return out

## The room's size: what it says, else what its kind takes.
static func cap_of(l: Dictionary) -> int:
	var c := int(l.get("cap", 0))
	if c > 0:
		return c
	return Net.MAX_PLAYERS if String(l.get("kind", "")) == Net.KIND_ARENA else Net.CAMPAIGN_PLAYERS

static func has_place(l: Dictionary) -> bool:
	return int(l.get("players", 0)) < cap_of(l)

static func matches(l: Dictionary, f: Dictionary) -> bool:
	if l.get("ver_ok", true) == false:
		return false   # (a room of another build cannot be joined: it is counted, not listed)
	var kind := String(f.get("kind", "any"))
	if kind != "any" and String(l.get("kind", "")) != kind:
		return false
	if bool(f.get("free", true)) and not has_place(l):
		return false
	if bool(f.get("open", false)) and bool(l.get("pw", false)):
		return false
	return true

## How many of the rooms are of another build of the game (they are not listed, and the list says there are some).
static func other_versions(list: Array) -> int:
	var n := 0
	for l in list:
		if l is Dictionary and l.get("ver_ok", true) == false:
			n += 1
	return n

## The rooms a filter lets through: the fullest first (a room with people in it is a game that will start), then by name.
static func apply(list: Array, f: Dictionary) -> Array:
	var out := []
	for l in list:
		if l is Dictionary and matches(l, f):
			out.append(l)
	out.sort_custom(func(a, b):
		if int(a.get("players", 0)) != int(b.get("players", 0)):
			return int(a.get("players", 0)) > int(b.get("players", 0))
		return String(a.get("name", "")) < String(b.get("name", "")))
	return out

## The room Quick play joins: an Arena room with a place free and no password, the fullest first ({} when there is none).
static func best(list: Array) -> Dictionary:
	var ok := apply(list, {"kind": "arena", "free": true, "open": true})
	return ok[0] if not ok.is_empty() else {}
