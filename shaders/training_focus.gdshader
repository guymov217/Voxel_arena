shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

// The shared court remains one 3D scene. Use the actual depth buffer to
// soften the distant seats, never the guard, a weapon tip or a pair of feet.
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D frame : hint_screen_texture, filter_linear, repeat_disable;
uniform float focus_end = 7.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float z = textureLod(depth_map, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float far_weight = smoothstep(focus_end, focus_end + 6.0, -view.z / view.w);
	if (far_weight <= 0.0) {
		discard;
	}
	vec2 step_uv = vec2(clamp(VIEWPORT_SIZE.y / 900.0, 0.8, 1.8)) / VIEWPORT_SIZE;
	vec2 a = step_uv * vec2(0.60, 1.35);
	vec2 b = step_uv * vec2(1.35, -0.60);
	vec3 color = textureLod(frame, SCREEN_UV, 0.0).rgb * 0.24;
	color += (textureLod(frame, SCREEN_UV + a, 0.0).rgb + textureLod(frame, SCREEN_UV - a, 0.0).rgb
		+ textureLod(frame, SCREEN_UV + b, 0.0).rgb + textureLod(frame, SCREEN_UV - b, 0.0).rgb) * 0.19;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(color, vec3(luma), 0.14) * (OUTPUT_IS_SRGB ? 0.83 : 0.68);
	ALPHA = 0.9 * far_weight;
}
