shader_type spatial;
render_mode unshaded;
uniform bool reduced;
varying vec3 radiance;

// Short, solid tongues rooted at the existing bed of coals. Their tips
// lean in the same breeze that carries away the incense.
void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float a = s.r * TAU * 5.0 + s.g;
	float radius = s.a * sqrt(s.r);
	float time = TIME * (reduced ? 1.25 : 3.2);
	float pulse = sin(time + 9.0*s.g + sin(1.14*time + s.b*TAU));
	float heat = 1.0 - s.r * 0.8 + (reduced ? 0.025 : 0.12) * pulse;
	float h = s.a * (0.42 + 1.42*heat + 0.49*s.b);
	float width = s.a * (0.23 + 0.28*s.g);
	float v = VERTEX.y + 0.5;
	VERTEX.xz *= width * (1.0 - v*0.55);
	VERTEX.xz += radius * vec2(cos(a),sin(a));
	VERTEX.x += v*h * (0.18 + 0.13*sin(time + a));
	VERTEX.y = v*h - 0.02;
	radiance = mix(vec3(1.32,0.125,0.012), vec3(2.1,0.89,0.17), clamp(heat-v*0.51,0.0,1.0));
}
void fragment() {
	ALBEDO = radiance;
}
