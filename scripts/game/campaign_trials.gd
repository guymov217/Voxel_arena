extends RefCounted
## Build-local research switches. Never deserialize settings from a save or a peer.
## Run comparisons with isolated XDG profiles. Production exports use the baseline.
const ENV := "VA_CAMPAIGN_TRIALS"
const FEATURES := ["tactics", "opening", "counter", "regroup", "volleys", "bosses", "care", "repairs",
	"loan", "crowd", "flank", "reserve", "purse", "favourite", "relief"]
static var _active: Dictionary = parse(OS.get_environment(ENV)) if OS.is_debug_build() else {}

static func parse(spec: String) -> Dictionary:
	var active := {}
	for part in spec.split(",", false):
		var key := part.strip_edges().to_lower()
		if key in FEATURES:
			active[key] = true
	return active

static func enabled(key: String) -> bool:
	return _active.has(key)

static func set_for_test(spec: String) -> void:
	if OS.is_debug_build() and "--test" in OS.get_cmdline_user_args():
		_active = parse(spec)

## Only constructors and actual resets may call this. Checkpoint restores and
## reconnects keep their exact purse, regardless of the active experiment.
static func opening_coins(normal: int, evolution: bool) -> int:
	return 150 if evolution and enabled("purse") else normal

## Fail closed on malformed scopes. A missing chapter list must never turn
## a targeted experiment into a general raise. Chapter numbers are one-based.
static func relief_for(stage: int, ordinary_pay: int) -> int:
	if not enabled("relief") or stage < 1 or stage > 64 or stage % 4 == 0 or ordinary_pay <= 0:
		return 0
	var chapters := OS.get_environment("VA_RELIEF_CHAPTERS").split(",")
	for chapter in chapters:
		if chapter not in ["1","2","3","4","5","6","7","8"]:
			return 0
	return roundi(ordinary_pay * 0.05) if str(ceili(stage / 8.0)) in chapters else 0

## Do not mix trial, journal, production or separate experiment saves.
static func profile_path(normal: String) -> String:
	if _active.is_empty():
		return normal
	var keys := _active.keys()
	keys.sort()
	var tag := ",".join(keys)
	if enabled("relief"):
		tag += "/" + OS.get_environment("VA_RELIEF_CHAPTERS")
	return normal.trim_suffix(".json") + "_trial_" + tag.sha256_text().left(12) + ".json"
