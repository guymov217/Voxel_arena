shader_type spatial;
render_mode depth_draw_never, specular_disabled;

// Sand compressed by the tyre is dark in the centre; the raised edges
// catch the light. The mark then softens into the raked floor.
uniform float age;
varying float fade;
varying vec2 world_xz;

void vertex() {
	float seconds = age - INSTANCE_CUSTOM.x;
	fade = 1.0 - smoothstep(0.08, 1.25, seconds);
	VERTEX.y += 0.012;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 cell = floor(world_xz * 33.0);
	float noise = fract(52.982 * fract(dot(cell, vec2(0.06711, 0.00584))));
	float x = abs(UV.x - 0.5) + 0.055 * noise;
	float edge = smoothstep(0.16, 0.27, x);
	ALBEDO = mix(vec3(0.125, 0.063, 0.032), vec3(0.84, 0.59, 0.29), edge);
	ROUGHNESS = 1.0;
	ALPHA = fade * (0.34 + 0.23 * noise) * (1.0 - smoothstep(0.29, 0.46, x));
}
