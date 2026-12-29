// All layers use the same crop, including the 5:4 gate panoramas.
uniform vec4 court_crop = vec4(1.0, 1.0, 0.0, 0.0);
uniform float fire = 0.0;

vec2 court_uv(vec2 point) {
	return abs(point * court_crop.xy + court_crop.zw);
}

float flame(float seconds) {
	return 1.0 + fire * (0.088 * sin(6.2 * seconds) + 0.048 * sin(13.71 * seconds + 1.2)
		+ 0.037 * sin(21.1 * seconds + 0.6));
}
