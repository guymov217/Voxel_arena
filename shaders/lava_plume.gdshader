shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

uniform sampler2D flow_field : repeat_enable, filter_linear_mipmap;
uniform bool timed = false;
uniform bool reduced = false;
uniform float age;
uniform float radius;
uniform vec3 source;
varying float density;
varying float warmth;
varying vec2 drift;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec2 direction = vec2(cos(TAU * seed.g), sin(TAU * seed.g));
	vec3 centre = vec3(0.0);
	float size;
	float t;
	if (!timed || age < 0.0) {
		t = fract(TIME * 0.34 + seed.r);
		centre.xz = direction * (0.08 + t * seed.a * 0.53);
		centre.x += t * 0.24;
		centre.y = 0.13 + t * (0.58 + seed.a);
		size = 0.54 + t * 0.83;
		density = 0.16;
		if (timed) {
			centre += source;
			centre.y += t * t * 3.7;
			size *= 1.54;
			density = 0.32;
		}
		warmth = 1.0 - smoothstep(0.15, 0.53, t);
	} else {
		t = clamp((age - seed.b * 0.26) / (0.88 + seed.a * 0.85), 0.0, 1.0);
		centre.xz = direction * radius * (0.12 + seed.b * 0.68) * sqrt(t);
		centre.y = 0.16 + t * (1.07 + seed.a * 2.32);
		size = 0.82 + t * 1.68;
		density = 0.42;
		warmth = 1.0 - smoothstep(0.11, 0.53, t);
	}
	density *= smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.36, 1.0, t));
	vec4 view_centre = MODELVIEW_MATRIX * vec4(centre, 1.0);
	density *= smoothstep(0.65, 2.2, -view_centre.z);
	drift = seed.ba + vec2(-0.05, 0.14) * t;
	POSITION = PROJECTION_MATRIX * (view_centre + vec4(VERTEX.xy * size, 0.0, 0.0));
}

void fragment() {
	vec2 p = floor(UV * 42.0) / 42.0;
	float turbulence = texture(flow_field, p * 0.44 + drift).r;
	float edge = length(UV - 0.5) + 0.27 * (turbulence - 0.5);
	float cloud = (1.0 - smoothstep(0.09, 0.43, edge)) * smoothstep(0.16, 0.68, turbulence);
	vec3 color = mix(vec3(0.52, 0.49, 0.51), vec3(1.0, 0.52, 0.18), warmth);
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = density * cloud * (reduced ? 0.7 : 1.0);
}
