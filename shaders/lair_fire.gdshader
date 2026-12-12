shader_type spatial;
render_mode unshaded;

// Each cluster starts on a scorched parapet. The fire bends with the wind
// while the dislodged sparks rise faster and drift farther into the air.
uniform bool reduced = false;
varying float warmth;
varying float facet;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float t = fract(TIME * (0.78 + seed.x * 0.54) + seed.z);
	float gust = sin(TIME * 1.5 + MODEL_MATRIX[3].x * 0.62);
	float angle = TAU * seed.y;
	vec3 centre;
	float size;
	if (seed.w < 0.5) {
		float h = (0.58 + 1.22 * seed.y) * t;
		float curl = t * sin(t * 5.1 + TIME * 3.0 + seed.z * TAU);
		centre = vec3(0.41 * h * h + 0.19 * curl + 0.13 * gust * t, h, 0.12 * curl);
		size = (0.14 + 0.16 * seed.x) * (1.0 - t * 0.74);
		size *= smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.74, 1.0, t));
		centre.y += 0.12;
		VERTEX.y *= 1.35 + seed.x * 1.05;
		warmth = 1.07 - 0.85 * t + 0.07 * seed.z;
	} else {
		t = fract(TIME * (0.17 + 0.37 * seed.x) + seed.z);
		float flight = 1.1 + 3.7 * seed.y;
		centre = vec3(flight * (0.27 * t + 0.49 * t * t), flight * t, 0.0);
		centre.xz += vec2(cos(angle + t * 5.0), sin(angle + t * 3.0)) * (0.22 + 0.68 * t);
		size = (0.017 + 0.041 * seed.x) * sin(PI * t);
		VERTEX.y *= 1.9;
		warmth = 1.0 - 0.84 * t;
	}
	float spin = angle + t * (seed.w > 0.5 ? 9.5 : 0.61);
	vec2 axis = vec2(cos(spin), sin(spin));
	VERTEX.xy = mat2(axis, vec2(-axis.y, axis.x)) * VERTEX.xy;
	VERTEX = VERTEX * size + centre;
	facet = 0.89 + 0.085 * NORMAL.y + 0.075 * NORMAL.x;
}

void fragment() {
	vec3 fire = mix(vec3(0.73, 0.16, 0.04), vec3(1.0, 0.49, 0.064), smoothstep(0.12, 0.66, warmth));
	fire = mix(fire, vec3(1.0, 0.91, 0.56), smoothstep(0.65, 1.0, warmth)) * facet;
	ALBEDO = OUTPUT_IS_SRGB ? fire : pow(fire, vec3(2.2));
	EMISSION = ALBEDO * warmth * (reduced ? 0.12 : 0.53);
}
