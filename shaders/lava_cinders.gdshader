shader_type spatial;
render_mode unshaded;

uniform bool timed = false;
uniform bool reduced = false;
uniform bool bomb = false;
uniform float age = 0.0;
uniform vec3 source;
uniform float radius;
varying float heat;
varying float face;
varying float grain;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	face = 0.74 + dot(NORMAL, vec3(0.095, 0.19, 0.12));
	grain = seed.b;
	heat = seed.r;
	if (!bomb) {
		float angle = seed.r * TAU;
		vec2 direction = vec2(cos(angle), sin(angle));
		float size = 0.012 + seed.a * 0.017;
		vec3 at = vec3(0.0);
		if (!timed || age < 0.0) {
			// A quiet draft from each vent. During the warning, fragments also trail the rock.
			float rise = fract(seed.g + TIME * (0.34 + 0.45 * seed.b));
			at.xz = direction * (0.05 + seed.b * 0.39 + rise * rise * 0.31);
			at.x += rise * 0.18;
			at.y = 0.04 + rise * (0.60 + seed.a);
			if (timed && seed.b > 0.22) {
				at += source;
				at.y += rise * rise * 1.90;
				at.xz *= 1.1;
				size *= 1.38;
			}
			size *= sin(PI * rise);
			heat = 0.55 + 0.55 * (1.0 - rise);
		} else if (seed.b > 0.79) {
			// Secondary spits around the rim keep its extent visible as the core cools.
			float t = fract(seed.g + age * (0.86 + seed.a));
			at.xz = direction * radius * (0.82 + 0.14 * seed.a);
			at.y = 0.05 + (0.17 + 0.35 * seed.b) * t;
			size *= sin(PI * t) * smoothstep(0.08, 0.31, age) * (1.0 - smoothstep(1.57, 1.98, age));
			heat = 0.99 - 0.47 * t;
		} else {
			// Ballistic spray. The time of flight determines launch speed under gravity.
			float delay = seed.b < 0.63 ? seed.b * 0.09 : 0.14 + seed.a * 0.76;
			float flight = 0.44 + seed.g * 1.04;
			float t = clamp((age - delay) / flight, 0.0, 1.0);
			at.xz = direction * radius * (0.12 + (0.21 + 0.62 * fract(seed.b * 11.7)) * t);
			at.y = 0.06 + 4.9 * flight * flight * t * (1.0 - t);
			float drop = seed.a * seed.a * seed.a;
			size = (0.012 + drop * 0.077) * smoothstep(0.0, 0.045, t);
			size *= 1.0 - smoothstep(0.87, 1.0, t);
			size *= 1.0 - smoothstep(1.54, 2.0, age);
			heat = 0.96 - 0.28 * drop - 0.46 * t + 0.12 * seed.g;
			if (seed.a > 0.92) { heat *= 0.36; }
		}
		VERTEX *= vec3(size, size * (1.0 + seed.b * 1.74), size);
		float spin = angle + (timed ? age : TIME) * (4.5 + seed.a * 8.0);
		vec2 axis = vec2(cos(spin), sin(spin));
		VERTEX.xy = mat2(axis, vec2(-axis.y, axis.x)) * VERTEX.xy;
		VERTEX += at;
	}
}

void fragment() {
	float edge = max(abs(UV.x - 0.5), abs(UV.y - 0.5));
	float hot = heat;
	if (bomb) {
		hot += smoothstep(0.365, 0.52, edge) * (0.31 + grain * 0.36);
		hot += 0.11 * sin(floor(UV.y * 4.0) * 35.7 + floor(UV.x * 4.0) * 7.5 + grain * 32.0);
	}
	vec3 cold = vec3(0.36, 0.28, 0.28) * (0.76 + 0.52 * grain);
	vec3 color = mix(cold, vec3(0.89, 0.32, 0.04), smoothstep(0.08, 0.57, hot));
	color = mix(color, vec3(1.0, 0.63, 0.095), smoothstep(0.55, 0.83, hot));
	color = mix(color, vec3(1.0, 0.92, 0.54), smoothstep(0.78, 1.07, hot));
	color *= face;
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	EMISSION = ALBEDO * smoothstep(0.28, 0.92, hot) * (reduced ? 0.19 : 0.57);
}
