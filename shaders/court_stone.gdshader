shader_type spatial;
// The court scenery is instanced as blocks of many sizes. Measure grain
// in metres and in the block's own axes so it stays fixed during a fall.
varying vec3 local_cell;
varying vec3 face;
varying float seed;
varying float height;

float noise3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	local_cell = VERTEX * scale;
	face = abs(NORMAL);
	seed = float(INSTANCE_ID) * 7.0;
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 p = local_cell / 0.085;
	vec3 cell = floor(p);
	float fine = noise3(cell + seed);
	float coarse = noise3(floor(cell * 0.25) + seed);
	float distance_fade = 1.0 - smoothstep(10.0, 28.0, length(VERTEX));
	vec3 border = abs(fract(p) - 0.5) * 2.0 * (1.0 - face);
	float lip = smoothstep(0.91, 1.0, max(max(border.x, border.y), border.z));
	float grain = (fine - 0.5) * 0.32 + (coarse - 0.5) * 0.18 - lip * 0.105;
	float ground = mix(0.62, 1.0, smoothstep(0.0, 0.58, height + fine * 0.12));
	ALBEDO = COLOR.rgb * (1.0 + grain * distance_fade) * ground;
	ROUGHNESS = 0.82 + fine * 0.16;
	SPECULAR = 0.27;
}
