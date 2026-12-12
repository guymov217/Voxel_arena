shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform bool marble = false;
uniform bool reduced = false;
uniform float elapsed;
uniform vec2 axis;
varying vec3 tint;
varying float opacity;
varying vec2 drift;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	vec3 p;
	vec2 size;
	float t;
	if (marble) {
		t = clamp((elapsed - 0.27 - s.g * 0.13) / (0.76 + s.b*0.25), 0.0, 1.0);
		p = vec3(0.0,0.09 + 0.50*t,0.0);
		p.xz = axis * (s.r + 0.05) + vec2(s.g - 0.5,s.b - 0.5) * (0.62 + 2.42*t);
		size = vec2(0.74 + t,0.38 + t);
		tint = vec3(0.64,0.48,0.35);
		opacity = (reduced ? 0.21 : 0.34);
	} else {
		t = fract(TIME * (0.27 + 0.06*s.g) + s.r);
		float v = t * 3.4 + TIME * 0.73;
		p = vec3(0.77*t*t + t*0.21*sin(v + s.g), s.a*0.7 + t*2.32, 0.22*t*cos(v+s.b));
		size = vec2(s.a*1.8 + 0.96*t, 0.71 + 1.07*t);
		tint = mix(vec3(1.29,0.48,0.12), vec3(0.32,0.26,0.35), smoothstep(0.03,0.63,t));
		opacity = reduced ? 0.135 : 0.19;
	}
	vec4 centre = MODELVIEW_MATRIX * vec4(p,1.0);
	opacity *= smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.35,1.0,t))*smoothstep(0.5,2.0,-centre.z);
	drift = vec2(s.g,t+s.b) * 6.28;
	POSITION = PROJECTION_MATRIX * (centre + vec4(VERTEX.xy*size,0.0,0.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 curl = sin(p.yx*5.0+drift+sin(p*4.0-drift));
	float edge = length(p + 0.15*curl);
	ALBEDO = tint;
	ALPHA = opacity * (1.0-smoothstep(0.12,0.95,edge)) * (0.78 + 0.21*curl.y);
}
