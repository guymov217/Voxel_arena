extends RefCounted
## Developer-only comparison switches. Set VA_EVOLUTION_OFF to one or more
## comma-separated feature names before launch. No switch is read from a save,
## lobby, or packet. The debug process writes to its own profile.

const ENV := "VA_EVOLUTION_OFF"
const FEATURES := ["models", "ai", "injuries", "waves", "ring", "skills", "arenas", "terrain", "audio", "presentation", "story"]

static func parse(spec: String) -> PackedStringArray:
	var out := PackedStringArray()
	for name_ in spec.split(",", false):
		var key := name_.strip_edges().to_lower()
		if key in FEATURES and key not in out:
			out.append(key)
	return out

static func disabled() -> PackedStringArray:
	return parse(OS.get_environment(ENV)) if OS.is_debug_build() and OS.has_environment(ENV) else PackedStringArray()

static func solo(role: String, party: bool, networked: bool) -> PackedStringArray:
	return disabled() if role == "local" and not party and not networked else PackedStringArray()

static func profile_path(normal_path: String) -> String:
	return normal_path.trim_suffix(".json") + "_debug.json" if not disabled().is_empty() else normal_path
