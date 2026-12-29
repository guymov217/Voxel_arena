shader_type canvas_item;
render_mode unshaded;

// Apply the same environment to live and pre-rendered guards. Skylight
// colours the unlit side, with ground bounce strongest below the knees.
uniform vec3 sunlight = vec3(1.0);
uniform vec3 sky = vec3(1.0);
uniform vec3 bounce = vec3(0.0);
uniform float haze = 0.03;
void fragment() {
	vec3 surface = COLOR.rgb;
	float light = dot(surface, vec3(0.299, 0.587, 0.114));
	float low = smoothstep(0.44, 0.88, UV.y);
	surface = mix(surface, vec3(light), 0.10);
	surface *= mix(sky, sunlight, smoothstep(0.06, 0.67, light));
	surface += bounce * low * (0.15 + light);
	surface *= 1.0 - 0.12 * smoothstep(0.34, 1.0, light);
	surface = mix(surface, sky * 0.34, haze);
	COLOR.rgb = surface;
}
