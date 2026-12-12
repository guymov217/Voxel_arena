shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D flow_field : repeat_enable, filter_linear_mipmap;
uniform bool reduced;
varying vec2 drift;
varying float density;
varying float temperature;
varying float ground;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	ground = seed.w;
	vec2 scale;
	vec3 centre;
	float t;
	if (ground > 0.5) {
		// Narrow, low wind streaks only. No haze at a fighter's eye height.
		t = fract(TIME * (0.12 + seed.y * 0.08) + seed.z);
		centre = vec3(t * 4.6 - 2.0, 0.095 + t * 0.16, sin(seed.x * TAU + t) * 0.51);
		scale = vec2(2.24 + t * 1.31, 0.32 + t * 0.41);
		temperature = 0.0;
		density = 0.23;
	} else {
		t = fract(TIME * (0.18 + 0.093 * seed.y) + seed.z);
		float curl = sin(4.1 * t - TIME * 0.83 + seed.x * 4.8);
		centre = vec3(4.75 * t * t + curl * 0.41, 0.31 + t * (4.15 + seed.x * 3.15), curl * 0.51);
		scale = vec2(1.48 + 3.91 * t, 1.95 + 3.6 * t);
		temperature = 1.0 - smoothstep(0.12, 0.32, t);
		density = 0.49;
	}
	density *= smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.44, 1.0, t));
	vec4 eye = MODELVIEW_MATRIX * vec4(centre, 1.0);
	density *= smoothstep(1.3, 4.3, -eye.z);
	drift = seed.xy + vec2(-0.28, 0.20) * t;
	POSITION = PROJECTION_MATRIX * (eye + vec4(VERTEX.xy * scale, 0.0, 0.0));
}

void fragment() {
	vec2 cell = floor(UV * 54.0) / 54.0;
	float fume = texture(flow_field, drift + cell * 0.41).r;
	float edge = length(UV - 0.5) + 0.33 * (fume - 0.5);
	float mask = (1.0 - smoothstep(0.15, 0.44, edge)) * smoothstep(0.12, 0.65, fume);
	vec3 ash = mix(vec3(0.22, 0.21, 0.24), vec3(0.46, 0.42, 0.39), fume);
	vec3 color = mix(ash, vec3(1.0, 0.51, 0.14), temperature * (reduced ? 0.76 : 1.0));
	if (ground > 0.5) { color = vec3(0.88, 0.69, 0.43); }
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = mask * density;
}
