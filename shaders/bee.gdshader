shader_type spatial;

// Fold the two wings about their roots in the same opaque pass as the body.
// UV.x is the side of a wing (zero on the body). The sine and cosine of
// the stroke are evaluated once per insect, in simulation time.
void vertex() {
	if (UV.x != 0.0) {
		vec2 hinge = vec2(0.010 * UV.x, 0.013);
		vec2 cs = vec2(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y * UV.x);
		mat2 rotation = mat2(cs, vec2(-cs.y, cs.x));
		VERTEX.xy = hinge + rotation * (VERTEX.xy - hinge);
		NORMAL.xy = rotation * NORMAL.xy;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV.y;
	SPECULAR = 0.32;
}
