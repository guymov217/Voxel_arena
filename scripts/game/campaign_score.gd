extends RefCounted
## Original, seeded voices for the campaign. Built by Sfx's background
## worker, never by the combat loop. A score part lasts exactly four beats
## at 120 bpm. Music adjusts both parts to the tempo of the chosen piece.

const RATE := 16000
const SURFACE := {"twilight_forest": "leaves", "marsh": "water", "ruined_temple": "stone",
	"lava_cave": "lava", "frozen_lake": "ice", "dragon_lair": "lava", "temple": "stone"}
const AIR := {"twilight_forest": "forest", "marsh": "water", "ruined_temple": "stone",
	"lava_cave": "lava", "frozen_lake": "wind", "dragon_lair": "lava", "temple": "stone"}
# Pitch contour in semitones, voice, pulse spacing. The road to freedom
# plays the opening cadence again in octaves with an answering horn.
const THEMES := [
	[[0, 7, 5, 0], "skin", 0.34],
	[[0, 12, 7, 5, 7], "iron", 0.26],
	[[7, 12, 14, 12, 7], "pipe", 0.27],
	[[0, 0, 7, 12, 7], "brass", 0.29],
	[[-12, -5, 0], "stone", 0.46],
	[[12, 13, 7, 8, 0], "choir", 0.30],
	[[0, 7, 0, 12, 7, 0], "skin", 0.21],
	[[0, 7, 5, 0, 12], "brass", 0.30],
]

static func bank() -> Array:
	var keys := ["tension", "peak", "embers"]
	for i in THEMES.size():
		keys.append("theme" + str(i))
	for key in Voices.SIGNATURES:
		keys.append("call_" + key)
	for key in ["sand", "leaves", "water", "ice", "lava", "stone", "fur", "wood", "metal"]:
		keys.append("step_" + key)
	for key in ["forest", "water", "stone", "lava", "wind"]:
		keys.append("air_" + key)
	return keys

static func _stream(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var raw := PackedByteArray()
	raw.resize(buf.size() * 2)
	var ceiling := 1.0
	for v in buf:
		ceiling = maxf(ceiling, absf(v))
	for i in buf.size():
		var edge := minf(1.0, float(mini(i, buf.size() - 1 - i)) / 96.0)
		raw.encode_s16(i * 2, int(buf[i] * edge * 21200.0 / ceiling))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = raw
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = buf.size()
	return stream

static func _note(buf: PackedFloat32Array, at: float, hz: float, length: float, voice: String, gain: float) -> void:
	var start := int(at * RATE)
	var phase := 0.0
	var bend := voice == "skin" or voice == "stone"
	for i in mini(int(length * RATE), buf.size() - start):
		var t := float(i) / RATE
		var life := t / length
		var env := minf(1.0, t * (280.0 if bend or voice == "iron" else 23.0))
		env *= exp(-life * (6.5 if bend else 2.3)) * minf(1.0, (1.0 - life) * 6.0)
		var pitch := 1.0 + (exp(-t * 33.0) * 0.72 if bend else sin(t * 31.0) * 0.008)
		phase += TAU * hz * pitch / RATE
		var v := sin(phase)
		match voice:
			"iron": v += 0.52 * sin(phase * 2.73) + 0.22 * sin(phase * 5.61)
			"stone": v += 0.6 * sin(phase * 1.47) + 0.36 * sin(phase * 2.02)
			"pipe": v += 0.32 * sin(phase * 2.0) + 0.18 * sin(phase * 3.0)
			"brass": v += 0.45 * sin(phase * 2.0) + 0.34 * sin(phase * 3.0) + 0.23 * sin(phase * 4.0)
			"choir": v += 0.74 * sin(phase * 1.011) + 0.35 * sin(phase * 4.0)
			_: v += 0.26 * sin(phase * 1.56)
		buf[start + i] += v * gain * env

static func render(key: String) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	if key == "tension" or key == "peak":
		buf.resize(2 * RATE)
		var beats := [0, 3, 6, 10, 14] if key == "tension" else [1, 4, 7, 8, 11, 12, 13, 15]
		for beat in beats:
			var low := int(beat) % 2 == 0
			_note(buf, float(beat) / 8.0, (68 if low else 95) * (1.7 if key == "peak" else 1.0), 0.36, "skin", 0.86 if low else 0.55)
		return _stream(buf, true)
	if key.begins_with("theme"):
		buf.resize(int(1.95 * RATE))
		var chapter := clampi(key.trim_prefix("theme").to_int(), 0, 7)
		var line: Array = THEMES[chapter]
		for i in line[0].size():
			var t: float = float(line[2]) * i
			var hz := 146.83 * pow(2.0, float(line[0][i]) / 12.0)
			_note(buf, t, hz, 0.63, line[1], 0.66)
			if chapter in [3, 6, 7]:
				_note(buf, t + 0.11, 74.0 + (i % 2) * 20.0, 0.32, "skin", 0.54)
			if chapter == 7:
				_note(buf, t + 0.05, hz * 2.0, 0.68, "pipe", 0.34)
			if chapter == 4:
				_note(buf, t + 0.22, hz, 0.5, "stone", 0.23)
		return _stream(buf, false)
	if key.begins_with("call_"):
		var spec: Array = Voices.SIGNATURES[key.trim_prefix("call_")]
		var bursts := int(spec[3])
		buf.resize(int(RATE * 0.55))
		var phase := 0.0
		var lp := 0.0
		for i in buf.size():
			var t := float(i) / RATE
			var x := t / 0.55
			var attack := fmod(x * bursts, 1.0)
			var env := smoothstep(0.0, 0.09, attack) * (1.0 - smoothstep(0.4, 1.0, attack))
			var f := lerpf(spec[0], spec[1], x) * (1.0 + 0.045 * sin(47.0 * t))
			phase += TAU * f / RATE
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), clampf(f / 680.0, 0.16, 0.95))
			var body := sin(phase) + 0.45 * sin(phase * float(spec[4])) + 0.22 * sin(phase * 3.0)
			buf[i] = env * lerpf(body, lp * 2.2, spec[2])
		return _stream(buf, false)
	var step := key.begins_with("step_") or key == "embers"
	var surface := key.trim_prefix("step_").trim_prefix("air_")
	buf.resize(int((0.24 if step else 3.8) * RATE))
	var dark := 0.0
	var light := 0.0
	var crack := 0.0
	var damp := float({"fur": 0.04, "leaves": 0.55, "water": 0.24, "wind": 0.09, "lava": 0.05, "ice": 0.78, "stone": 0.16}.get(surface, 0.32))
	for i in buf.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		dark = lerpf(dark, n, 0.016)
		light = lerpf(light, n, damp)
		if surface in ["lava", "embers", "water", "forest"] and rng.randf() < 0.0008:
			crack = rng.randf_range(0.15, 0.5)
		crack *= 0.986
		var env := exp(-t * 21.0) if step else (0.72 + 0.22 * sin(TAU * t / 3.8))
		buf[i] = env * (dark * 1.1 + (light - dark) * 0.41) + n * crack
	if step:
		var hz := float({"stone": 140, "wood": 206, "metal": 318, "fur": 70, "ice": 410}.get(surface, 91))
		_note(buf, 0.0, hz, 0.22, "iron" if surface in ["metal", "ice"] else "skin", 0.53)
	elif surface == "forest":
		for i in 3:
			_note(buf, 1.63 + i * 0.16, 1410 + i * 164, 0.18, "pipe", 0.1)
	elif surface == "water" or surface == "stone":
		_note(buf, 0.85, 453 if surface == "water" else 76, 0.62, "stone", 0.19)
		_note(buf, 2.76, 518 if surface == "water" else 81, 0.54, "stone", 0.16)
	return _stream(buf, not step)
