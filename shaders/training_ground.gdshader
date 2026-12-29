shader_type canvas_item;
render_mode unshaded;

// Project the current silhouette onto the arena floor. The ankle line is
// shared with TrainingDuel so the shadow follows the weapon as well as the feet.
uniform vec2 cast = vec2(-0.46, 0.16);
uniform float ground = 614.0;
uniform float opacity = 0.58;

void vertex() {
	float height = ground - VERTEX.y;
	VERTEX = vec2(VERTEX.x, ground) + height * cast;
}

void fragment() {
	// A wider penumbra at the head and weapon, tight around the sandals.
	float height = max(0.0, ground - UV.y / TEXTURE_PIXEL_SIZE.y);
	vec2 s = TEXTURE_PIXEL_SIZE * vec2(2.4, 4.5) * (0.5 + 0.0036 * height);
	float a = COLOR.a * 0.28;
	a += 0.18 * (texture(TEXTURE, UV + s).a + texture(TEXTURE, UV - s).a);
	s.x = -s.x;
	a += 0.18 * (texture(TEXTURE, UV + s).a + texture(TEXTURE, UV - s).a);
	COLOR = vec4(0.052, 0.033, 0.047, opacity * smoothstep(0.10, 0.96, a) * (1.0 - 0.00066 * height));
}
