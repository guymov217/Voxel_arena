shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float clock;
uniform vec2 limits;
uniform vec3 foam : source_color = vec3(0.83, 0.94, 0.88);
uniform vec3 trough : source_color = vec3(0.045, 0.15, 0.15);
varying float age;
varying vec4 distances;

void vertex() {
	age = clamp(clock - INSTANCE_CUSTOM.x, 0.0, 1.0);
	// Retired slots collapse even while other wakes are still alive.
	float radius = (1.0 - 0.83 * (1.0 - age) * (1.0 - age)) * INSTANCE_CUSTOM.y;
	VERTEX.xz *= age < 1.0 ? radius : 0.0;
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	distances = vec4(p.x - limits.x, limits.y - p.x, p.y - INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w - p.y);
}

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	float d = length(p);
	float r = d + 0.024 * sin(p.x * 14.0 + age * 4.0) * sin(p.y * 10.0 - age * 3.0);
	float outer = 1.0 - smoothstep(0.014, 0.062, abs(r - 0.87));
	float inner = 1.0 - smoothstep(0.008, 0.046, abs(r - 0.54 - 0.13 * age));
	float lip = 1.0 - smoothstep(0.025, 0.11, abs(r - 0.79));
	float rim = min(min(distances.x, distances.y), min(distances.z, distances.w));
	float broken = 0.74 + 0.25 * sin(p.x * 8.1 + p.y * 8.6 + age * 5.0);
	ALBEDO = mix(trough, foam, clamp(outer + inner, 0.0, 1.0));
	ALPHA = max(outer * 0.87 + inner * 0.45, lip * 0.55) * broken * smoothstep(0.0, 0.09, rim) * (1.0 - age);
}
