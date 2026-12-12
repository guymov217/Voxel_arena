extends RefCounted
## The experimental campaign's personal catalogue and deterministic reward queue.

const VERSION := 1
const STYLES := {
	"guard": "Guardian", "duelist": "Duelist", "berserker": "Berserker", "hunter": "Monster hunter",
}
const SKILLS := {
	"shield_breath": ["guard", "Shield breath", "An active shield block against an enemy returns %d stamina. Once per 5 seconds.", [3, 5]],
	"cover": ["guard", "Cover", "Recover %d%% more stamina near an ally below half vitality. In solo play, when you are below half.", [5, 8]],
	"brace": ["guard", "Heavy stance", "Take %d%% less stagger after standing still for a second with a working shield.", [4, 7]],
	"light_step": ["duelist", "Light step", "Sprinting forward at an angle with at least as much sideways input costs %d%% less sprint stamina.", [6, 10]],
	"spacing": ["duelist", "Spacing", "After a second without sprinting or an active enemy within 4 m, recover %d%% more stamina.", [6, 10]],
	"precision": ["duelist", "Precision", "Two separate direct hits on the same enemy within 3 seconds return %d stamina. Once per 7 seconds.", [3, 5]],
	"resolve": ["berserker", "Resolve", "The first time you fall below 40%% vitality in a bout, recover %d stamina.", [6, 9]],
	"momentum": ["berserker", "Momentum", "Personally defeating an active enemy gives %d%% more stamina recovery for 4 seconds. Once per 10 seconds.", [8, 12]],
	"pressure": ["berserker", "Pressure", "While standing below 35%% vitality, deal %d%% more direct melee damage before impact limits.", [3, 5]],
	"read_signs": ["hunter", "Read the signs", "When a boss warns of an attack, highlight a visible weak point for %.1f seconds at most.", [0.6, 1.0]],
	"approach": ["hunter", "Approach", "Sprinting toward a visible beast or boss from over 5 m costs %d%% less sprint stamina.", [5, 8]],
	"reset_stance": ["hunter", "Back in stance", "If you hit a boss during its opening, recover %d stamina when it closes. Once per 8 seconds.", [4, 6]],
}
const FINISHES := {"bronze": "Bronze trophy finish", "silver": "Silver trophy finish", "gold": "Gold trophy finish"}
const MAX_RECEIPTS := 4096
const MAX_PENDING := MAX_RECEIPTS

static func value(key: String, rank: int) -> float:
	return float(SKILLS[key][3][rank - 1]) if SKILLS.has(key) and rank in [1, 2] else 0.0

static func slots(wins: int) -> int:
	return 3 if wins >= 4 else (2 if wins >= 2 else int(wins >= 1))

static func participant(raw) -> String:
	if not (raw is String) or String(raw).length() != 32 or not String(raw).is_valid_hex_number(false):
		return ""
	return String(raw).to_lower()

static func new_participant() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func receipt_key(run: int, lap: int, bout: int, player: String) -> String:
	return "%d/%d/%d/%s" % [run, lap, bout, player]

static func state(raw, run: int) -> Dictionary:
	var clean := {"version": VERSION, "run": run, "style": "", "intro_seen": false, "ranks": {}, "equipped": [], "receipts": {}, "pending": [], "trophies": {}}
	if run <= 0 or not (raw is Dictionary) or _whole(raw.get("run")) != run or _whole(raw.get("version")) != VERSION:
		return clean
	clean.intro_seen = raw.get("intro_seen") == true
	var style := str(raw.get("style", ""))
	if STYLES.has(style):
		clean.style = style
	var ranks = raw.get("ranks", {})
	if ranks is Dictionary:
		for id in SKILLS:
			var rank := _whole(ranks.get(id))
			if rank in [1, 2]:
				clean.ranks[id] = rank
	var receipts = raw.get("receipts", {})
	if receipts is Dictionary:
		for key in receipts.keys().slice(-MAX_RECEIPTS):
			if _valid_receipt(str(key), run):
				clean.receipts[key] = true
	var pending = raw.get("pending", [])
	var seen := {}
	if pending is Array:
		for p in pending.slice(0, MAX_PENDING):
			if not (p is Dictionary):
				continue
			var player := participant(p.get("player"))
			var lap := _whole(p.get("lap"))
			var bout := _whole(p.get("bout"))
			var boss := str(p.get("boss", "")).left(32)
			var key := receipt_key(run, lap, bout, player)
			if player == "" or not clean.receipts.has(key) or seen.has(key) or boss.is_empty():
				continue
			var preference := str(p.get("style", ""))
			clean.pending.append({"id": key, "player": player, "lap": lap, "bout": bout, "boss": boss,
				"style": preference if STYLES.has(preference) else "", "offer": _clean_offer(p.get("offer"))})
			seen[key] = true
	var trophies = raw.get("trophies", {})
	if trophies is Dictionary:
		for key in trophies.keys().slice(-MAX_RECEIPTS):
			if clean.receipts.has(key) and FINISHES.has(trophies[key]):
				clean.trophies[key] = trophies[key]
	var equipped = raw.get("equipped", [])
	if equipped is Array:
		for id in equipped.slice(0, slots(clean.receipts.size())):
			if clean.ranks.has(id) and not clean.equipped.has(id):
				clean.equipped.append(id)
	return clean

static func _whole(raw) -> int:
	return int(raw) if (raw is int or raw is float) and is_finite(float(raw)) and float(raw) >= 0.0 and float(raw) <= 2147483647.0 else 0

static func _valid_receipt(key: String, run: int) -> bool:
	var parts := key.split("/")
	if parts.size() != 4 or parts[0] != str(run) or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return false
	return parts[1].to_int() > 0 and parts[2].to_int() in range(1, 65) and participant(parts[3]) != ""

static func _clean_offer(raw) -> Array:
	var ids: Array = []
	if raw is Array:
		for id in raw.slice(0, 3):
			if id is String and (SKILLS.has(id) or FINISHES.has(id)) and not ids.has(id):
				ids.append(id)
	return ids if ids.size() == 3 else []

static func set_style(raw, run: int, style: String) -> Dictionary:
	var personal := state(raw, run)
	personal.style = style if STYLES.has(style) else ""
	return personal

## Only the host (or the local campaign's settlement) calls award. Callers validate the authored boss and participant.
static func award(raw, run: int, lap: int, bout: int, boss: String, player: String) -> Dictionary:
	var personal := state(raw, run)
	var id := receipt_key(run, lap, bout, player)
	if not _valid_receipt(id, run) or personal.receipts.has(id) or personal.pending.size() >= MAX_PENDING:
		return personal
	personal.receipts[id] = true
	personal.pending.append({"id": id, "player": player, "lap": lap, "bout": bout, "boss": boss.left(32), "style": personal.style, "offer": []})
	return _reveal(personal)

static func _reveal(personal: Dictionary) -> Dictionary:
	if personal.pending.is_empty() or not personal.pending[0].offer.is_empty():
		return personal
	var receipt: Dictionary = personal.pending[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(receipt.id)
	var styles: Array = STYLES.keys()
	var ordered: Array = []
	if styles.has(receipt.style):
		ordered.append(receipt.style)
		styles.erase(receipt.style)
	while not styles.is_empty():
		ordered.append(styles.pop_at(rng.randi_range(0, styles.size() - 1)))
	var chosen: Array = []
	for style in ordered:
		var id := _draw(personal.ranks, chosen, [style], rng)
		if not id.is_empty():
			chosen.append(id)
		if chosen.size() == 3:
			break
	while chosen.size() < 3:
		var id := _draw(personal.ranks, chosen, ordered, rng)
		if id.is_empty():
			break
		chosen.append(id)
	for finish in FINISHES:
		if chosen.size() == 3:
			break
		chosen.append(finish)
	receipt.offer = chosen
	return personal

static func _draw(ranks: Dictionary, chosen: Array, allowed: Array, rng: RandomNumberGenerator) -> String:
	var candidates: Array[String] = []
	var best := 2
	for id in SKILLS:
		var level := int(ranks.get(id, 0))
		if level >= 2 or level > best or chosen.has(id) or not allowed.has(SKILLS[id][0]):
			continue
		if level < best:
			candidates.clear()
			best = level
		candidates.append(id)
	return candidates[rng.randi_range(0, candidates.size() - 1)] if not candidates.is_empty() else ""

## Selection changes the collection once. Full slots may be left alone, or one skill can be replaced.
static func choose(raw, run: int, receipt: String, id: String, replace_id := "") -> Dictionary:
	var personal := _reveal(state(raw, run))
	if personal.pending.is_empty() or personal.pending[0].id != receipt or not personal.pending[0].offer.has(id):
		return {}
	if FINISHES.has(id):
		personal.trophies[receipt] = id
	elif SKILLS.has(id) and int(personal.ranks.get(id, 0)) < 2:
		personal.ranks[id] = int(personal.ranks.get(id, 0)) + 1
		if not personal.equipped.has(id):
			if personal.equipped.size() < slots(personal.receipts.size()):
				personal.equipped.append(id)
			elif personal.equipped.has(replace_id):
				personal.equipped[personal.equipped.find(replace_id)] = id
	else:
		return {}
	personal.pending.pop_front()
	return _reveal(personal)

static func equip(raw, run: int, id: String, replace_id := "") -> Dictionary:
	var personal := state(raw, run)
	if not personal.ranks.has(id):
		return {}
	if personal.equipped.has(id):
		personal.equipped.erase(id)
	elif personal.equipped.size() < slots(personal.receipts.size()):
		personal.equipped.append(id)
	elif personal.equipped.has(replace_id):
		personal.equipped[personal.equipped.find(replace_id)] = id
	else:
		return {}
	return personal

static func equipped(raw, run: int) -> Dictionary:
	var personal := state(raw, run)
	var out := {}
	for key in personal.equipped:
		out[key] = int(personal.ranks[key])
	return out
