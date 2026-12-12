shader_type spatial;
render_mode unshaded, depth_draw_never;

uniform sampler2D flow_field : repeat_enable, filter_linear_mipmap;
varying float seed;

void vertex() {
	seed = float(INSTANCE_ID) * 0.34;
}

// Old three-toed drag marks catch light on just one lip. No hot glow on
// the landing ground, where a player should be able to trust the floor.
void fragment() {
	vec2 p = floor(UV * vec2(86.0, 122.0)) / vec2(86.0, 122.0);
	float grain = texture(flow_field, p * 1.36 + seed).r;
	float fracture = texture(flow_field, p * 0.47 + seed).r;
	float shape = sin(PI * p.y);
	float x = p.x - 0.5 - shape * 0.081 + (grain - 0.5) * 0.022;
	float spacing = 0.142 + p.y * 0.098;
	float claw = clamp(round(x / spacing), -1.0, 1.0);
	float width = (0.011 + shape * 0.020) * (0.63 + 0.79 * fracture);
	float gouge = (x - claw * spacing) / width;
	float start = 0.03 + abs(claw) * 0.13 + 0.046 * claw + grain * 0.09;
	float length_mask = smoothstep(start, start + 0.11, p.y) * (1.0 - smoothstep(0.83 - abs(claw) * 0.14, 0.98, p.y));
	float edge = 1.0 - smoothstep(0.12, 1.22, abs(gouge));
	float soot = 1.0 - smoothstep(0.36, 2.82, abs(gouge));
	float lip = 1.0 - smoothstep(0.04, 0.42, abs(gouge - 1.08));
	vec3 color = mix(vec3(0.095, 0.063, 0.058), vec3(0.80, 0.60, 0.37), lip * 0.84);
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = length_mask * max(0.64 * lip, 0.62 * edge + 0.31 * soot);
}
