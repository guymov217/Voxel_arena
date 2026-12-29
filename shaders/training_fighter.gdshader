shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/training_light.gdshaderinc"

uniform sampler2D court : source_color, filter_linear, repeat_disable;
uniform vec4 stage_rect = vec4(0.0, 0.0, 1600.0, 900.0);
uniform vec3 sunlight = vec3(1.0);
uniform vec3 sky = vec3(1.0);
uniform vec3 bounce = vec3(0.0);
uniform float haze = 0.03;
varying vec2 location;

void vertex() {
	location = ((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - stage_rect.xy) / stage_rect.zw;
}

void fragment() {
	vec3 surface = COLOR.rgb;
	float light = dot(surface, vec3(0.299, 0.587, 0.114));
	float low = smoothstep(0.44, 0.88, UV.y);
	// Nearby sand, water or stone colours the shadow side and the feet.
	vec3 ground = texture(court, court_uv(vec2(location.x, 0.685))).rgb;
	float exposed = dot(ground, vec3(0.299, 0.587, 0.114));
	surface = mix(surface, vec3(light), 0.11);
	surface *= mix(sky, sunlight, smoothstep(0.06, 0.67, light));
	surface *= 0.89 + 0.18 * exposed;
	surface += ground * (0.036 + 0.08 * low) * (1.0 - light);
	float glow = flame(TIME);
	surface += bounce * low * (0.16 + light) * glow * glow;
	surface *= 1.0 - 0.15 * smoothstep(0.34, 1.0, light);
	surface = mix(surface, sky * 0.34, haze);
	// Wrap reflected light around the silhouette without a bright outline.
	vec2 px = TEXTURE_PIXEL_SIZE * 1.4;
	float edge = 1.0 - 0.25 * (texture(TEXTURE, UV + vec2(px.x, 0.0)).a
		+ texture(TEXTURE, UV - vec2(px.x, 0.0)).a
		+ texture(TEXTURE, UV + vec2(0.0, px.y)).a
		+ texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	surface = mix(surface, texture(court, court_uv(location)).rgb, 0.29 * edge);
	COLOR.rgb = surface * (1.0 - 0.21 * smoothstep(0.813, 0.866, UV.y));
}
