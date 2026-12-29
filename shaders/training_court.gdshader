shader_type canvas_item;
render_mode unshaded;

uniform float stage_height = 1.0;
uniform vec2 framing;

void vertex() {
	UV.y *= stage_height;
	UV += framing;
}

// Keep the sand sharp at the fighters' feet. Soften the distant stands
// directly on the still court texture, leaving the arena tiles untouched.
void fragment() {
	// For 5:4 gate images, frame lower to keep the floor in view.
	vec2 uv = UV;
	if (TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x < 1.5) {
		uv.y = 0.245 + 0.703125 * uv.y;
	}
	float distance_weight = 1.0 - smoothstep(0.43, 0.73, UV.y);
	vec2 step_uv = vec2(0.00135, 0.0024) * distance_weight;
	vec3 far_color = texture(TEXTURE, uv + step_uv).rgb;
	far_color += texture(TEXTURE, uv - step_uv).rgb;
	far_color += texture(TEXTURE, uv + vec2(step_uv.x, -step_uv.y)).rgb;
	far_color += texture(TEXTURE, uv - vec2(step_uv.x, -step_uv.y)).rgb;
	vec3 court = mix(texture(TEXTURE, uv).rgb, 0.25 * far_color, 0.78);
	float light = dot(court, vec3(0.299, 0.587, 0.114));
	court = mix(court, vec3(light), 0.12 * distance_weight);
	COLOR.rgb = court * mix(0.97, 0.76, distance_weight);
}
