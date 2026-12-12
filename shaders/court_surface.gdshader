shader_type spatial;
// Single-pass surfaces. The geometry and navigation edges never move.
uniform vec4 base_color : source_color;
uniform int surface_id = 0;
uniform vec2 metres;
varying vec2 world_point;

float hash2(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + 1.0), f.x), f.y);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = (floor(world_point * 16.0) + 0.5) / 16.0;
	vec2 dist = min(UV, 1.0 - UV) * metres;
	float edge = min(dist.x, dist.y);
	float grain = hash2(floor(world_point * 16.0));
	float near_k = 1.0 - smoothstep(12.0, 26.0, length(VERTEX));
	float mottle = field(p * 1.6 + 4.5);
	vec3 color = base_color.rgb * (0.78 + 0.33 * mottle + (grain - 0.5) * 0.24 * near_k);
	float wet = 0.0;
	if (surface_id == 1) {
		// Shallows. Small travelling wave fronts catch the sky in short runs.
		float band = field(p * vec2(1.4, 4.8) + TIME * vec2(0.12, -0.31));
		float wave = sin(p.y * 12.0 + p.x * 2.3 + 6.0 * mottle + TIME * 1.15);
		float glint = smoothstep(0.76, 0.97, wave * 0.28 + band * 0.8);
		float shore = 1.0 - smoothstep(0.0, 0.42 + mottle * 0.46, edge);
		color *= (0.49 + band * 0.55) * vec3(0.88, 0.99, 1.03);
		color = mix(color, color * vec3(1.46, 1.19, 0.72), shore);
		color += vec3(0.056, 0.081, 0.074) * (glint + 0.17 * shore * mottle);
		NORMAL_MAP = vec3(0.5 + 0.017 * wave, 0.5 + (band - 0.5) * 0.14, 1.0);
		wet = 0.44;
	} else if (surface_id == 2) {
		// Frost collects on the edges. The darker central ice stays legible.
		float vein = 1.0 - smoothstep(0.002, 0.025, abs(field(p * vec2(1.4, 0.55)) - 0.48));
		float frost = 1.0 - smoothstep(0.025, 0.12 + 0.65 * mottle * mottle + grain * 0.20, edge);
		color = mix(color * vec3(0.74,0.88,1.0), vec3(0.58,0.79,0.86), 0.27 * frost + 0.064 * vein);
		wet = 0.64 - 0.32 * frost;
	} else if (surface_id == 3) {
		// Pale raised path with irregular worn flagstones and a damp rim.
		vec2 flag = p * vec2(0.86, 1.23);
		flag.x += 0.5 * mod(floor(flag.y), 2.0);
		vec2 seam = abs(fract(flag) - 0.5);
		float grout = smoothstep(0.43, 0.50, max(seam.x, seam.y));
		color *= (0.90 + hash2(floor(flag)) * 0.16 - grout * 0.22);
		color *= 0.64 + 0.36 * smoothstep(0.0, 0.20 + mottle * 0.32, edge);
	} else {
		float coal = field(p * 7.4);
		color *= 0.3 + coal;
		EMISSION = vec3(1.0, 0.21, 0.025) * smoothstep(0.39, 0.95, coal) * (0.66 + 0.1 * sin(TIME * 1.84));
	}
	ALBEDO = color;
	SPECULAR = surface_id == 1 ? 0.23 : 0.18 + wet * 0.30;
	ROUGHNESS = 0.90 - wet * 0.58;
}
