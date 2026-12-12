shader_type spatial;
// Keep roots anchored and bend leaves and seed heads with the same gust.
render_mode world_vertex_coords;
varying float tip;
varying float grain;

void vertex() {
	tip = max(VERTEX.y - 0.035, 0.0);
	float phase = dot(MODEL_MATRIX[3].xz, vec2(1.12, 0.71));
	float bend = sin(phase - TIME * 1.65) + 0.54 * sin(phase * 2.8 - TIME * 2.7);
	VERTEX.xz += vec2(0.085, 0.038) * (bend + 0.74) * tip * tip;
	grain = floor(tip * 26.0);
}

void fragment() {
	float tone = 0.56 + 0.51 * smoothstep(0.04, 0.57, tip) + 0.07 * sin(floor(grain) * 8.25);
	ALBEDO = COLOR.rgb * tone;
	ROUGHNESS = 0.84;
	SPECULAR = 0.21;
}
