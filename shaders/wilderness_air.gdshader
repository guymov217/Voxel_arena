shader_type spatial;
render_mode cull_disabled;

// One stream of immutable seeds. Ambient drift is entirely GPU driven.
// Kind 0 = wind leaf, 1 = falling crown, 2 = litter, 3 = snow, 4 = ice chip.
uniform int kind;
uniform float age = 0.0;
uniform vec2 push;
varying vec3 tint;

mat2 rotate(float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	vec4 rnd = INSTANCE_CUSTOM;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 offset = vec3(0.0);
	float phase = rnd.x * TAU;
	vec2 dir = vec2(cos(phase), sin(phase));
	float time = (kind == 0 || kind == 3) ? TIME : age;
	float spin = phase + time * (1.4 + 3.2 * rnd.z);
	float bank = sin(phase + time * (2.6 + rnd.w * 2.3)) * 1.15;
	float pitch = sin(spin * 0.74) * 0.62;
	float size = 0.094 + rnd.w * 0.079;
	if (kind == 0 || kind == 3) {
		float t = fract(rnd.y + time * (0.093 + 0.069 * rnd.z));
		float sway = sin(time * 1.27 + phase + 0.63 * origin.z);
		float gust = sin(0.67 * time + 0.19 * origin.x);
		float drift = t * (1.9 + 2.35 * rnd.w) + 0.37 * gust;
		offset.xz = vec2(1.0, 0.35) * drift + vec2(sway * 0.66, cos(spin * 0.53) * 0.43);
		offset.y = -t * origin.y;
		if (kind == 3) {
			size = 0.013 + 0.021 * rnd.w * rnd.w;
			VERTEX *= vec3(1.0, 0.74, 0.78);
		} else {
			offset.y += (0.09 * sway + 0.13 * gust) * sin(t * PI);
			bank += sin(phase + time * 1.38) * 1.2;
		}
		size *= smoothstep(0.0, 0.060, t) * (1.0 - smoothstep(0.91, 1.0, t));
	} else if (kind == 4) {
		// Little facets shear off the advancing front, then drop back.
		float flight = 0.26 + rnd.y * 0.42;
		float t = clamp((age - rnd.z * 0.13) / flight, 0.0, 1.0);
		offset.xz = dir * (0.14 + rnd.w * 0.78 + t * 0.34);
		offset.y = 4.9 * flight * flight * t * (1.0 - t);
		size = (0.021 + rnd.y * 0.042) * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.76, 1.0, t));
		VERTEX *= vec3(1.52, 0.53, 0.96);
		bank = t * 8.0;
	} else {
		float t = max(0.0, age - rnd.z * 0.15);
		float span = kind == 1 ? 3.55 : 2.15;
		float drag = 1.0 - exp(-1.85 * t);
		float swirl = sin(phase + t * 3.1);
		offset.xz = dir * (rnd.y * 1.17 + drag * (0.92 + rnd.z * 1.24));
		offset.xz += push * (kind == 1 ? drag * 2.1 : drag * 0.74) + vec2(0.42, 0.17) * t;
		offset.xz += vec2(-dir.y, dir.x) * (0.34 * swirl * drag);
		if (kind == 1) {
			// Fast initial release, then air resistance arrests the tumble.
			offset.y = (rnd.z - 0.48) * 1.7 + 0.28 * swirl - (t - drag * 0.30) * (1.53 + rnd.y * 1.0);
		} else {
			offset.y = t * (1.55 + 1.96 * rnd.y - t * 3.0);
		}
		float airborne = smoothstep(0.03, 0.58, origin.y + offset.y);
		offset.y = max(offset.y, 0.021 + 0.013 * rnd.z - origin.y);
		bank = (bank + t * (1.9 + 4.7 * rnd.w)) * airborne;
		pitch *= airborne;
		spin = phase + (1.0 - exp(-t * 2.7)) * (3.8 + 5.4 * rnd.w);
		size *= smoothstep(0.0, 0.075, t) * (1.0 - smoothstep(span - 0.78, span, age));
	}
	// Keep individual near-camera leaves and flakes out of the player's sight.
	size *= smoothstep(0.65, 1.85, distance(origin + offset, CAMERA_POSITION_WORLD));
	VERTEX *= size;
	mat2 roll = rotate(bank);
	mat2 turn = rotate(spin);
	mat2 tilt = rotate(pitch);
	VERTEX.yz = roll * VERTEX.yz;
	NORMAL.yz = roll * NORMAL.yz;
	VERTEX.xy = tilt * VERTEX.xy;
	NORMAL.xy = tilt * NORMAL.xy;
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
	VERTEX += offset;
	vec3 green = mix(vec3(0.33, 0.45, 0.20), vec3(0.70, 0.66, 0.32), rnd.z);
	vec3 ochre = mix(vec3(0.60, 0.33, 0.14), vec3(0.91, 0.68, 0.31), rnd.w);
	vec3 leaf = mix(green, ochre, smoothstep(0.39, 0.68, rnd.y));
	vec3 crystal = mix(vec3(0.64, 0.78, 0.87), vec3(0.97, 0.99, 1.0), rnd.y);
	vec3 color = kind < 3 ? leaf : crystal;
	tint = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}

void fragment() {
	float vein = 1.0 - smoothstep(0.01, 0.095, abs(UV.y - 0.5));
	ALBEDO = tint * (kind < 3 ? 0.86 + 0.14 * UV.x + 0.24 * vein : 1.0);
	ROUGHNESS = kind == 4 ? 0.27 : 0.79;
	EMISSION = tint * (kind == 3 ? 0.39 : 0.12);
}
