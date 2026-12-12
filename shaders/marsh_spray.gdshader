shader_type spatial;
uniform float clock;
uniform vec3 drop : source_color = vec3(0.68, 0.89, 0.85);

void vertex() {
	float t = max(0.0, clock - INSTANCE_CUSTOM.x);
	float seed = float(INSTANCE_ID) + INSTANCE_CUSTOM.x;
	float angle = seed * 2.4;
	float speed = INSTANCE_CUSTOM.y * (0.65 + 0.55 * fract(seed * 0.618));
	float h = t * (2.32 * speed - 4.91 * t);
	VERTEX *= clamp(h * 30.0, 0.0, 1.0) * (0.016 + 0.028 * fract(seed * 0.261));
	VERTEX.y = VERTEX.y * 1.31 + max(0.0, h);
	VERTEX.xz += vec2(cos(angle), sin(angle)) * (0.055 + min(t, 0.9) * speed * 1.25);
}

void fragment() {
	ALBEDO = drop;
	ROUGHNESS = 0.14;
	SPECULAR = 0.4;
}
