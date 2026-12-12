shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;

// A narrow stream just above the ground. The same seed and position drive
// the sand skipping through it. Receive the shadows of stalls and awnings.
uniform bool grit = false;
uniform vec3 ochre : source_color = vec3(0.95, 0.76, 0.47);
varying float strength;
varying float roll;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float t = fract(TIME * (0.18 + 0.12 * seed.r) + seed.g);
	float gust = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.67, 1.0, t));
	roll = seed.b * 5.0 + t * 2.0;
	strength = gust;
	if (grit) {
		float id = float(INSTANCE_ID) + 1.0;
		float hop = fract(6.0 * t + id * 0.43);
		float height = hop * (1.0 - hop) * (0.19 + 0.32 * fract(id * 0.29));
		VERTEX *= (0.011 + 0.015 * fract(id * 0.61)) * gust;
		VERTEX += vec3((fract(id * 0.83) - 0.5) * 2.1, height + 0.01, (fract(id * 0.37) - 0.5) * 0.63);
	} else {
		VERTEX.y += 0.035 + gust * (0.03 + 0.025 * sin(roll * 3.0 + VERTEX.x * 2.4));
		VERTEX.z *= 0.55 + 0.45 * seed.a;
	}
	VERTEX.x += (t - 0.5) * 6.0;
	VERTEX.z += 0.16 * sin(roll);
}

void fragment() {
	ALBEDO = ochre;
	ROUGHNESS = 1.0;
	float strength_here = strength;
	if (!grit) {
		vec2 q = UV * 2.0 - 1.0;
		q.y += 0.12 * sin(q.x * 4.0 + roll);
		float envelope = max(0.0, 1.0 - dot(q, q));
		float grains = 0.5 + 0.5 * sin(19.0 * q.y + 3.0 * q.x + roll);
		strength_here *= envelope * envelope * (0.15 + 0.28 * grains * grains);
	}
	ALPHA = strength_here;
}
