shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/training_light.gdshaderinc"

// Keep the sand sharp at the fighters' feet. Soften the distant stands
// directly on the still court texture, leaving the arena tiles untouched.
void fragment() {
	vec2 uv = court_uv(UV);
	float distance_weight = 1.0 - smoothstep(0.43, 0.73, UV.y);
	vec2 step_uv = vec2(0.00135, 0.0024) * distance_weight;
	vec3 far_color = texture(TEXTURE, uv + step_uv).rgb;
	far_color += texture(TEXTURE, uv - step_uv).rgb;
	far_color += texture(TEXTURE, uv + vec2(step_uv.x, -step_uv.y)).rgb;
	far_color += texture(TEXTURE, uv - vec2(step_uv.x, -step_uv.y)).rgb;
	vec3 court = mix(texture(TEXTURE, uv).rgb, 0.25 * far_color, 0.78);
	float light = dot(court, vec3(0.299, 0.587, 0.114));
	court = mix(court, vec3(light), 0.12 * distance_weight);
	float hot = smoothstep(0.16, 0.65, court.r - court.b) * smoothstep(0.36, 0.84, court.r);
	court *= mix(1.0, flame(TIME), hot);
	COLOR.rgb = court * mix(1.0, 0.78, distance_weight);
}
