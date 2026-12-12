shader_type spatial;
render_mode unshaded, depth_draw_never;

uniform sampler2D flow_field : repeat_enable, filter_linear_mipmap;
uniform bool timed = false;
uniform bool reduced = false;
uniform float age = 0.0;
varying vec2 phase_offset;

void vertex() {
	phase_offset = MODEL_MATRIX[3].xz * 0.316;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	if (r > 1.0) { discard; }
	// Only the grain snaps to voxels. Wide, rolling folds follow the pressure
	// wave out from the vent and cool into islands of dark, fractured rock.
	vec2 p = phase_offset + uv * (timed ? 0.206 : 0.148);
	float grit = texture(flow_field, floor(p * 360.0) * 0.0048).r;
	float warp = texture(flow_field, p * 1.12).r - 0.5;
	vec2 drift = uv * sin(TIME * 1.15 - r * 6.5 + 0.7 * warp) * 0.007;
	vec2 flow = p + drift + 0.054 * warp;
	float rolling = texture(flow_field, flow * 0.94 + TIME * vec2(-0.004, 0.006)).r;
	float gradient = texture(flow_field, flow * 0.53 - TIME * vec2(0.003, 0.005)).r;
	float vein = 1.0 - smoothstep(0.004, 0.035, abs(warp + 0.048 * (grit - 0.5)));
	float boundary = r + warp * 0.47 + (grit - 0.5) * 0.15;
	float heat;
	float coverage;
	if (!timed) {
		heat = (0.53 + 0.58 * rolling) * (1.0 - smoothstep(0.20, 0.39, boundary));
		heat += 0.54 * vein * (1.0 - smoothstep(0.29, 0.78, r));
		coverage = 1.0 - smoothstep(0.39, 0.80, boundary);
	} else if (age < 0.0) {
		// The bright line stays put while a broken wave converges on impact.
		float pressure = 1.0 + 0.5 * age;
		float rim = smoothstep(0.947 + grit * 0.025, 0.975, r);
		float lip = smoothstep(0.80, 1.0, boundary);
		float wave = 1.0 - smoothstep(0.0, 0.06, abs(r + warp * 0.14 + pressure * 0.85 - 0.94));
		heat = max(0.64 * vein, lip * 0.46) + wave * 0.42;
		heat = max(heat, rim * (0.87 + 0.14 * grit));
		coverage = max(max(rim, wave * (0.20 + 0.62 * grit)), 0.29 * lip + (0.25 + pressure * 0.50) * vein);
		coverage *= smoothstep(0.11, 0.21, r);
	} else {
		float cool = smoothstep(0.38, 2.0, age);
		float edge = boundary + 0.16 * cool;
		float front = 1.0 - smoothstep(age * 4.3 + 0.19, age * 4.3 + 0.38, edge);
		float rock = smoothstep(0.060, 0.147, abs(rolling - 0.49 + 0.024 * (grit - 0.5)));
		float inner = 1.0 - smoothstep(0.0, 0.85, edge);
		float current = mix(0.57, 0.87, gradient) + 0.12 * inner - 0.20 * r;
		heat = current * (1.0 - 0.86 * rock) * (1.0 - 0.72 * cool);
		heat += 0.09 * grit + 0.09 * inner;
		heat = max(heat, vein * (0.55 - cool * 0.22));
		heat = mix(0.15 + 0.45 * vein, heat, front);
		float shore = 1.0 - smoothstep(0.61, 0.97, edge);
		// Broken fingers of molten stone reach the edge of the slow zone.
		float fingers = smoothstep(0.34, 0.68, grit + warp * 0.43) * smoothstep(0.87 + 0.09 * grit, 0.99, r);
		heat = max(heat, (0.64 - cool * 0.13) * fingers);
		coverage = max(mix(0.3 * vein, 0.97, front) * shore, max(fingers * 0.66, vein * 0.84));
		coverage *= 1.0 - smoothstep(0.944 + 0.043 * grit, 1.0, r);
		coverage *= 1.0 - smoothstep(1.78, 2.0, age);
	}
	vec3 crust = mix(vec3(0.11, 0.09, 0.14), vec3(0.36, 0.28, 0.265), grit);
	vec3 color = mix(crust, vec3(0.86, 0.28, 0.065), smoothstep(0.14, 0.51, heat));
	color = mix(color, vec3(0.99, 0.55, 0.113), smoothstep(0.45, 0.78, heat));
	color = mix(color, vec3(1.0, 0.83, 0.37), smoothstep(0.73, 1.04, heat));
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	EMISSION = ALBEDO * smoothstep(0.56, 1.0, heat) * (reduced ? 0.04 : 0.18);
	ALPHA = clamp(coverage, 0.0, 1.0) * (1.0 - smoothstep(0.99, 1.0, r));
}
