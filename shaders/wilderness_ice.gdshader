shader_type spatial;
render_mode depth_draw_never;

// The mesh is exactly the diameter of the grip patch. Stress propagates
// along staggered, forking faults. The same faults survive under the rime.
uniform float seed;
uniform float progress : hint_range(0.0, 1.0);
uniform bool settled;
uniform bool reduced;

float noise2(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float bends(float radius, float id) {
	float k = radius * 8.0;
	return mix(noise2(vec2(floor(k), id)), noise2(vec2(floor(k) + 1.0, id)), fract(k)) - 0.5;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float aa = clamp(fwidth(radius), 0.003, 0.039);
	if (radius >= 1.0) { discard; }
	vec2 tile = floor(p * 42.0 + seed);
	float grain = noise2(tile);
	float patch = noise2(floor(tile / 4.0));
	float jag = grain - 0.5;
	p -= 0.103 * vec2(cos(seed), sin(seed));
	float r = length(p);
	float theta = atan(p.y + 0.0001, p.x) / TAU;
	float s = fract(theta + seed * 0.123) * 9.0;
	float id = seed + floor(s);
	float lead = noise2(vec2(id, seed));
	float bias = noise2(vec2(id, 17.5));
	float twist = bends(r, id) * 0.19 + bends(r * 2.8, id + 15.1) * 0.063;
	float ang = fract(s) - 0.50 + (lead - 0.5) * 0.56 + (bias - 0.5) * 0.19 * r;
	float trunk = (ang + twist) * r * 0.698 + jag * 0.005;
	float branch = r - 0.22 - bias * 0.29;
	float fork = trunk + (lead < 0.48 ? -1.0 : 1.0) * branch * 0.54;
	float tip = min(1.1, 0.67 + 0.74 * bias);
	float front = min(tip, 0.10 + progress * 1.36 - lead * 0.20);
	float distance_to_cut = abs(trunk);
	if (branch > 0.0 && branch < 0.29 + bias * 0.19) {
		distance_to_cut = min(distance_to_cut, abs(fork) * 1.46 + 0.002);
	}
	float splinter = r - 0.48 - 0.28 * lead;
	if (splinter > 0.0 && splinter < 0.09 + 0.26 * bias) {
		float split = trunk - (lead < 0.48 ? -1.0 : 1.0) * splinter * 0.47;
		distance_to_cut = min(distance_to_cut, abs(split) * 1.84 + 0.003);
	}
	// Short tangential seams link some adjacent radial splits.
	float arc = abs(r - (0.25 + 0.11 * twist + 0.05 * sin(theta * TAU * 5.0 + seed)));
	distance_to_cut = min(distance_to_cut, arc * 1.7 + 0.002 + 0.035 * smoothstep(0.41, 0.68, lead));
	float visible = 1.0 - smoothstep(front - 0.05, front + 0.025, r);
	float width = mix(0.021, 0.004, r);
	float groove = (1.0 - smoothstep(width * 0.10, width * 0.48 + aa, distance_to_cut)) * visible;
	float rim = (1.0 - smoothstep(width, width * 1.75 + aa, distance_to_cut)) * visible;
	float dust = 1.0 - smoothstep(0.015, 0.115, distance_to_cut + jag * 0.035);
	float periphery = 1.0 - smoothstep(0.86 + 0.1 * patch, 1.0, radius);
	float slush = 0.16 + patch * 0.20 + grain * 0.28 + 0.30 * dust;
	// A broken outline of ice needles reads early, then recedes into
	// the coarse, pale grip surface. There is no flashing damage cue.
	float edge = smoothstep(0.79 + jag * 0.088, 0.94, radius) * periphery;
	float filigree = 0.35 + 0.51 * patch + 0.22 * grain;
	float border = edge * filigree * (settled ? 0.28 : 1.0);
	float glow = settled || reduced ? 0.0 : visible * smoothstep(front - 0.18, front, r);
	vec3 base = mix(vec3(0.31, 0.49, 0.58), vec3(0.75, 0.87, 0.91), slush);
	vec3 lip = vec3(0.79, 0.95, 0.99);
	vec3 deep = vec3(0.10, 0.22, 0.29);
	vec3 color = mix(base, lip, max(rim, border));
	color = mix(color, deep, groove * (settled ? 0.81 : 0.96));
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	float shine = max(border, rim - groove);
	EMISSION = ALBEDO * ((settled ? 0.095 : 0.42) * shine + 0.33 * glow * dust);
	ROUGHNESS = settled ? 0.88 : 0.47;
	SPECULAR = 0.31;
	float frost = settled ? (0.62 + 0.33 * slush) : (0.09 + 0.16 * progress + 0.31 * visible * dust);
	ALPHA = max(max(frost * periphery, 0.97 * rim), border) * (1.0 - smoothstep(1.0 - aa, 1.0, radius));
}
