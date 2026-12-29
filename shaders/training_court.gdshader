shader_type canvas_item;
render_mode unshaded;

// Keep the sand sharp at the fighters' feet. Soften the distant stands
// directly on the still court texture, leaving the arena tiles untouched.
void fragment() {
	float distance_weight = 1.0 - smoothstep(0.43, 0.73, UV.y);
	vec2 step_uv = vec2(0.00135, 0.0024) * distance_weight;
	vec3 far_color = texture(TEXTURE, UV + step_uv).rgb;
	far_color += texture(TEXTURE, UV - step_uv).rgb;
	far_color += texture(TEXTURE, UV + vec2(step_uv.x, -step_uv.y)).rgb;
	far_color += texture(TEXTURE, UV - vec2(step_uv.x, -step_uv.y)).rgb;
	vec3 court = mix(COLOR.rgb, 0.25 * far_color, 0.78);
	float light = dot(court, vec3(0.299, 0.587, 0.114));
	court = mix(court, vec3(light), 0.26 * distance_weight);
	COLOR.rgb = court * mix(0.93, 0.59, distance_weight);
}
