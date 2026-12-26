shader_type spatial;
// The voxel art (art/voxel/*.glb, scripts/game/voxel_art.gd). The mesh carries each voxel's
// colour with the corner occlusion already baked in; this adds a little grain per voxel (found
// from the model-space position, so it stays put on moving doors) and the material's shading.
// Embers glow and flicker.

uniform float voxel_size = 0.1;
uniform float grain : hint_range(0.0, 0.5) = 0.07;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.4;
uniform float emission = 0.0;
uniform float flicker = 0.0;

varying vec3 local_pos;
varying vec3 local_nrm;

// Stable, separate colour and finish channels from the same cell hash.
vec2 grain_pair(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xy + p.yz) * p.zx);
}

void vertex() {
	local_pos = VERTEX;
	local_nrm = NORMAL;
}

void fragment() {
	vec3 cell = floor(local_pos / voxel_size - local_nrm * 0.5 + 0.0001);
	vec2 noise_pair = grain_pair(cell);
	float n = noise_pair.x;
	float n2 = noise_pair.y;
	vec3 c = COLOR.rgb * (1.0 + grain * (n - 0.5) * 2.0);
	float finish = roughness * (0.88 + 0.24 * n2);
	if (metallic > 0.5) {
		// Iron bands and gilded trim. Retain the baked corner shade,
		// with small dull patches interrupting broad specular highlights.
		float tarnish = smoothstep(0.72, 0.96, n2);
		finish += 0.025 + 0.085 * tarnish;
		c *= 1.0 - 0.07 * tarnish;
	}
	ALBEDO = c;
	ROUGHNESS = clamp(finish, 0.0, 1.0);
	METALLIC = metallic;
	SPECULAR = specular;
	if (emission > 0.0) {
		float f = 1.0 + flicker * (0.22 * sin(TIME * 7.0 + n * 40.0) + 0.12 * sin(TIME * 17.0 + n2 * 25.0));
		EMISSION = c * emission * f;
	}
}
