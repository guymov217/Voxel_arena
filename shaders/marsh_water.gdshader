shader_type spatial;
// Opaque shallows. Use the same three planes as the movement zones. A
// procedural sky keeps the water cheap even in split-screen and portraits.
uniform vec2 metres;
uniform vec4 rocks;
uniform vec2 rock_half;
uniform vec3 deep : source_color = vec3(0.095, 0.218, 0.21);
uniform vec3 silt : source_color = vec3(0.43, 0.41, 0.25);
uniform vec3 skylight : source_color = vec3(0.64, 0.78, 0.84);
uniform vec3 pearl : source_color = vec3(1.0, 0.92, 0.73);
varying vec2 world;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 shore = min(UV, 1.0 - UV) * metres;
	float rock = min(length((world - rocks.xy) / rock_half), length((world - rocks.zw) / rock_half)) - 1.0;
	float edge = min(min(shore.x, shore.y), rock);
	float detail = 1.0 - smoothstep(8.0, 23.0, length(VERTEX));
	vec2 cell = floor(world * 22.0);
	float grit = hash(cell);
	vec2 p = mix(world, (cell + 0.5) / 22.0, 0.60 * detail);
	float bed = field(p * 1.23);
	float shoal = field(p * 0.53 + 31.0);
	float shallows = 1.0 - smoothstep(0.02, 0.4 + 1.14 * bed, edge + (grit - 0.5) * 0.14);
	vec3 floor_color = mix(deep, silt, shallows * (0.46 + 0.56 * shoal));
	floor_color *= 0.64 + bed * 0.36 + shoal * 0.27 + (grit - 0.5) * detail * (0.16 + shallows * 0.39);

	// Crossing, wind-driven capillary waves and facets of reflected sky.
	float long_wave = field(p * vec2(0.92, 3.8) + vec2(-0.27, 0.63) * TIME);
	float short_wave = field(p * vec2(5.2, 2.65) + vec2(-0.81, -0.31) * TIME);
	float swell = sin(p.x * 2.3 + p.y * 13.8 + short_wave * 3.8 + bed * 2.2 + TIME * 1.4);
	float chop = sin(p.x * 21.5 - p.y * 9.8 + long_wave * 6.2 + shoal * 3.4 - TIME * 1.92);
	vec2 slope = vec2((short_wave - 0.5) * 0.14 + chop * 0.038,
		(long_wave - 0.5) * 0.19 + swell * 0.054);
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = mat3(VIEW_MATRIX) * n;
	vec3 look = mat3(INV_VIEW_MATRIX) * VIEW;
	vec3 sky_ray = reflect(-look, n);
	float grazing = pow(1.0 - clamp(dot(n, look), 0.0, 1.0), 3.0);
	// A low, broken treeline in the grazing reflection. The overcast sun
	// is in the same direction as the key light over the aqueduct.
	float trees = field(sky_ray.xz * 9.0 + p * 0.16);
	float sky = smoothstep(0.08 + trees * 0.21, 0.29 + trees * 0.22, sky_ray.y);
	float gleam = max(dot(sky_ray, vec3(0.669, 0.707, -0.230)), 0.0);
	vec3 tint = mix(skylight, pearl, pow(gleam, 6.0));
	float sheen = (0.045 + 0.67 * grazing) * (0.18 + 0.82 * sky);
	sheen += pow(gleam, 96.0) * 0.15;
	float crest = smoothstep(0.76, 1.0, 0.59 * long_wave + 0.25 * short_wave + 0.23 * swell);
	float lacing = (1.0 - smoothstep(0.01, 0.125, abs(edge - 0.12 + long_wave * 0.13))) * smoothstep(0.39, 0.88, bed + grit * 0.20);
	ALBEDO = mix(floor_color, tint, sheen) + tint * (crest * 0.27 + lacing * 0.34);
	ALBEDO *= 0.69 + 0.31 * smoothstep(0.0, 0.22, edge);
	ROUGHNESS = 0.29 + 0.17 * shallows;
	SPECULAR = 0.20;
}
