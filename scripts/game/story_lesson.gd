extends RefCounted
## Per-match evidence, never a replay tape. Guests receive only the host's verdict.
const HISTORY := 8.0
const KEY := "story_practice"
const VERSION := 2
const LIFE := [100.0, 100.0, 65.0, 30.0]
const ACTOR_KEYS := ["name", "skin", "build", "color", "body", "loadout", "worn", "mods", "inventory"]
var events := {}
var entry := {}

func remember(spec: Dictionary, inventory: Dictionary, skills: Dictionary) -> void:
	for k in ACTOR_KEYS:
		if spec.has(k):
			entry[k] = spec[k]
	entry["inventory"] = inventory
	entry["ranks"] = skills
	entry = entry.duplicate(true)

func _trim(rows: Array, time: float) -> void:
	while not rows.is_empty() and (rows.size() > 64 or float(rows[0].time) < time - HISTORY):
		rows.pop_front()

func record(m, target, source, part, cause: String, opened_bleed := false) -> void:
	if not is_instance_valid(target) or not target.player:
		return
	var actor = m.entity_of(target)
	if not actor:
		return
	var rows: Array = events.get(actor.id, [])
	var foe: bool = is_instance_valid(source) and source is Fighter and source.team != target.team
	var event := {"time": m.time, "cause": cause, "part": "", "function": 1.0,
		"decisive": not target.alive or target.petrified or target.is_out(),
		"opened_bleed": opened_bleed,
		"source": source.display_name if foe else "", "phase": source.boss_phase if foe else 0,
		"warning": source.boss_warn_kind if foe else ""}
	if is_instance_valid(part) and part is VoxelPart:
		event.part = part.label if part.label != "" else part.part_name
		event.function = part.function()
	# A teammate may fight on for much longer than the rolling hit history.
	if not target.alive and cause not in ["hit", "gaze"]:
		event.phase = _boss_phase(m)
		actor.story_death = event
	rows.append(event)
	_trim(rows, m.time)
	events[actor.id] = rows

static func _boss_phase(m) -> int:
	for enemy in m.enemies():
		if enemy.get("boss", false) and is_instance_valid(enemy.f):
			return int(enemy.f.boss_phase)
	return 0

func record_exit(m, e: Dictionary, cause: String) -> void:
	if not e.has("story_exit") or e.story_exit.cause != cause:
		# A teammate might drive the boss into a new phase after this fall.
		e.story_exit = {"cause": cause, "phase": _boss_phase(m)}

func verdict(m, e: Dictionary) -> Dictionary:
	var rows: Array = events.get(e.id, [])
	_trim(rows, m.time)
	var fact := {"blocks": e.f.story_blocks, "lifts": int(e.get("story_lifts", 0)),
		"phase": 0, "source": "", "cause": "", "part": "", "delayed": false,
		"players": m.players_count, "crowd": bool(m.stage_info.get("crowd", false))}
	var exit_fact: Dictionary = e.get("story_exit", {})
	fact.phase = int(exit_fact.phase) if not exit_fact.is_empty() else _boss_phase(m)
	# Stone is reversible. Only diagnose a statue while it is still one.
	if e.f.alive and e.f.petrified:
		var by = m.entity_by_id(int(e.f.torso.stone_src))
		if by and is_instance_valid(by.f) and by.f.boss_key in ["medusa", "basilisk"]:
			fact.source = by.f.display_name
			fact.cause = "gaze"
			if exit_fact.get("cause") != "gaze":
				fact.phase = by.f.boss_phase
		return fact
	# Never re-run is_out() while producing a receipt. Only a confirmed
	# living KO includes this optional flag. An older fatal "ko" stays fatal.
	if e.f.alive and not exit_fact.is_empty() and exit_fact.cause != "gaze":
		fact.cause = exit_fact.cause
		if fact.cause == "ko":
			fact.nonfatal = true
		return fact
	# die() can be called inside apply_hit, before the same step emits the hit.
	var death: Dictionary = e.get("story_death", {})
	var hit := {}
	for row in rows:
		if row.cause == "hit":
			hit = row
		elif row.cause != "gaze":
			death = row
	if not death.is_empty() and not e.f.alive:
		fact.cause = death.cause
		fact.phase = death.phase
		if death.cause == "bleed":
			fact.delayed = hit.get("opened_bleed", false) and float(death.time) - float(hit.time) > 0.5
	if not hit.is_empty():
		fact.source = hit.source
		fact.part = hit.part
		if hit.phase > 0 and fact.cause == "":
			fact.phase = hit.phase
		if fact.cause == "":
			fact.cause = "hit"
	return fact

static func clean(v) -> Dictionary:
	if not v is Dictionary:
		return {}
	var cause := str(v.get("cause", ""))
	var fact := {"blocks": clampi(int(Net.num(v.get("blocks"))), 0, 999), "lifts": clampi(int(Net.num(v.get("lifts"))), 0, 999),
		"players": clampi(int(Net.num(v.get("players"))), 1, 4), "crowd": v.get("crowd") == true,
		"phase": clampi(int(Net.num(v.get("phase"))), 0, 3), "source": Net.clean_name(v.get("source"), 36, ""),
		"cause": cause if cause in ["gaze", "bleed", "hit", "decap", "brain", "heart", "ko", "shattered", "wounds", "unfit"] else "",
		"part": Net.clean_name(v.get("part"), 24, ""), "delayed": v.get("delayed") == true}
	if fact.cause == "ko" and v.get("nonfatal") == true:
		fact.nonfatal = true
	return fact

static func advice(fact: Dictionary) -> String:
	var who := String(fact.get("source", ""))
	match fact.get("cause", ""):
		"gaze":
			return Loc.t("%s turned you to stone.") % who if who != "" else ""
		"bleed":
			return Loc.t("You bled out after the last blow.") if fact.get("delayed", false) else Loc.t("You bled out.")
		"decap", "brain", "ko":
			if fact.get("nonfatal", false):
				return Loc.t("A head injury knocked you out.")
			return Loc.t("A head injury ended your fight.")
		"heart":
			return Loc.t("A heart wound ended your fight.")
		"shattered":
			return Loc.t("Your statue shattered.")
		"wounds":
			return Loc.t("Your wounds ended the fight.")
		"unfit":
			return Loc.t("You could no longer fight.")
		"hit":
			var part := String(fact.get("part", ""))
			if who != "" and part != "":
				return Loc.t("Last recorded hit · %s · %s") % [who, Loc.t(part)]
			if who != "":
				return Loc.t("Last recorded hit · %s") % who
			if part != "":
				return Loc.t("Last recorded hit · %s") % Loc.t(part)
	return ""

## Signature includes authored data. A changed arena/roster invalidates the
## lesson instead of silently training against a different creature.
static func signature(arena: String, bout: int) -> String:
	if arena != ArenaMap.COLOSSEUM and not ArenaMap.has(arena):
		return ""
	var card := Ladder.bout(bout)
	if card.is_empty():
		return ""
	var data := [ArenaMap.info(arena), MapProps.places(arena), card, Net.arena_digest()]
	for en in card.foes + card.get("late", []):
		var kind: Dictionary = Data.beasts.get(en.beast, {}) if en.has("beast") else Data.enemy_type(en.e)
		if kind.is_empty():
			return ""
		data.append(kind)
	return JSON.stringify(JSON.from_native(data), "", true, true).sha256_text()

func save_loss(m, fact: Dictionary) -> void:
	if entry.is_empty() or m.mode != "campaign" or not m.evolution:
		return
	var arena := ArenaMap.clean_choice(m.arena.theme)
	var bout := int(m.evolution_bout)
	# Own entry equipment only, no peer profiles, simulation input or recording.
	# Preserve typed arrays and colour values in the JSON save without objects.
	Save.set_value(KEY, {"version": VERSION, "arena": arena, "bout": bout, "stage": m.stage, "lap": m.lap,
		"signature": signature(arena, bout), "actor": Marshalls.variant_to_base64(entry, false),
		"seed": str(m.rng.seed), "sky": m.arena.time_of_day,
		"party": m.coop, "players": int(fact.get("players", 1)), "crowd": bool(fact.get("crowd", false)),
		"phase": int(fact.get("phase", 0)), "gaze": fact.get("cause", "") == "gaze"})

static func latest() -> Dictionary:
	var record = Save.get_value(KEY, {})
	return record if record is Dictionary else {}

static func valid(record: Dictionary) -> bool:
	if int(Net.num(record.get("version"))) != VERSION or not record.get("actor") is String or record.actor.length() > 4000000:
		return false
	var stage := int(Net.num(record.get("stage")))
	if stage < 1 or stage > Ladder.BOUTS.size() or int(Net.num(record.get("lap"))) < 1:
		return false
	var sig := signature(str(record.get("arena", "")), int(record.get("bout", 0)))
	return sig != "" and sig == record.get("signature")

static func options(record: Dictionary, at_phase: bool) -> Dictionary:
	if not valid(record) or Net.active():
		return {}
	var actor = Marshalls.base64_to_variant(record.actor, false)
	if not actor is Dictionary or not actor.get("loadout") is Dictionary:
		return {}
	var opts := {"mode": "training", "role": "local", "story_practice": true, "arena": record.arena,
		"stage": clampi(int(record.stage), 1, Ladder.BOUTS.size()), "bout": int(record.bout), "lap": maxi(1, int(record.lap)),
		"seed": str(record.get("seed", "")).to_int(), "sky": Arena.clean_sky(str(record.get("sky", "noon"))),
		"story_players": clampi(int(record.get("players", 1)), 1, 4), "crowd": record.get("crowd") == true,
		"story_phase": clampi(int(record.get("phase", 1)), 1, 3) if at_phase else 1,
		"training": {"respawn": false}, "decrees": [], "hazards": [], "evo_skill_loadouts": {1: actor.get("ranks", {})}}
	for k in ACTOR_KEYS:
		if actor.has(k):
			opts[k] = actor[k]
	return opts
