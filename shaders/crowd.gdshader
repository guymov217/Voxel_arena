shader_type spatial;
// Spectators in the stands (one MultiMesh per section): each bobs, jumps and throws its arms up as the
// fight gets exciting. UV2.x tags the box a vertex belongs to: 0 tunic, 1 head, 2 left arm,
// 3 right arm, 4 legs, 5 hair, 6 wreath, 7 belt, 8 eyes, 9 sash, 10 long hair, 11 a sign's stick,
// 12 the sign, 13 a vendor's basket. UV2.y is a baked shade (faces turned up lit, down in
// shadow, darker toward each box's foot). INSTANCE_CUSTOM: skin colour (rgb) and a phase (a),
// which also picks each one's hair, and who wears a hat or a sash, who is a woman (long hair,
// a long dress) and who waves a sign. COLOR: the tunic, and in its alpha who he is (1 the common
// crowd, 0.5 a citizen in a toga, 0.25 a vendor with his basket). At the height of the fight the
// keen ones stand up.
uniform float excitement : hint_range(0.0, 1.0) = 0.2;
// The spectator in fine voxels (Arena._spectator_mesh_fine): an arm's sleeve and its bare forearm
// and hand (tag .25 over the arm's), the lap, the bare shins (.25) and the sandals (.4), the lips
// (.25 over the eyes').
uniform bool fine = false;
// xz on the floor, elapsed seconds, response type. Zero in a quiet seat.
uniform vec4 response = vec4(0.0);
uniform vec4 favourite : source_color = vec4(0.0);
uniform float motion_rate = 1.0;
varying vec3 col;

// The same shoulder and elbow transforms move the arm and whatever it holds.
vec2 swing(vec2 p, vec2 cs) {
	return vec2(dot(p, cs), dot(p, vec2(-cs.y, cs.x)));
}

void vertex() {
	float tag = UV2.x;
	float shade = UV2.y;
	float ph = INSTANCE_CUSTOM.a;
	float t = TIME * motion_rate * (3.0 + ph * 2.5) + ph * 40.0;
	float beat = sin(t);
	float keen = step(0.55 - excitement * 0.5, fract(ph * 7.31));
	float role = COLOR.a;
	bool toga = role > 0.35 && role < 0.75;
	bool vendor = role < 0.35;
	bool woman = !vendor && fract(ph * 23.91) < 0.3;
	bool waves_sign = !vendor && keen > 0.5 && fract(ph * 47.3) < 0.12;
	bool wreath = fract(ph * 19.3) < 0.24 && !vendor;
	bool sash = (fract(ph * 36.7) < 0.4 || toga) && !vendor;
	bool prop = tag > 10.5 && tag < 12.5;
	bool hide = (tag > 5.5 && tag < 6.5 && !wreath) || (tag > 8.5 && tag < 9.5 && !sash);
	hide = hide || (tag > 9.5 && tag < 10.5 && !woman);
	hide = hide || (prop && !waves_sign) || (tag > 12.5 && !vendor);
	float cheer = vendor ? 0.0 : smoothstep(0.22, 0.92, excitement) * keen;
	float reply = 0.0;
	float sway = 0.0;
	float bow = 0.0;
	if (response.w > 0.0 && !vendor) {
		vec2 seat = MODEL_MATRIX[3].xz;
		float dist = length(seat - response.xy);
		float delay = dist * 0.028 + ph * 0.09;
		float elapsed = response.z - delay;
		float window = smoothstep(0.0, 0.18, elapsed) * (1.0 - smoothstep(0.83, 1.28, elapsed));
		if (response.w == 6.0) {
			cheer *= smoothstep(0.5, 1.6, response.z);
		} else if (response.w == 5.0) {
			reply = window * (1.0 - smoothstep(3.0, 9.0, dist));
			bow = -0.6 * reply;
			cheer *= 1.0 - reply;
		} else if (response.w == 4.0) {
			cheer = max(cheer, window * (1.0 - smoothstep(7.0, 30.0, dist)));
		} else {
			// A solo gesture is echoed locally. The paired wave reaches all seats.
			float side = dot(normalize(seat + vec2(0.001)), normalize(response.xy + vec2(0.001)));
			reply = window * (dot(response.xy,response.xy) < 0.01 ? 1.0 : smoothstep(-0.18,0.6,side));
			if (response.w == 3.0) {
				bow = 0.79 * reply;
				cheer *= 1.0 - reply;
			} else {
				cheer = max(cheer, reply);
				if (response.w == 2.0) { sway = sin(elapsed * 10.5) * reply; }
			}
		}
	}
	float lift = cheer * (0.11 + 0.05 * beat) + 0.008 * (1.0 + beat);
	bool legs = tag > 3.5 && tag < 4.5;
	if ((tag > 1.5 && tag < 3.5) || prop) {
		// Reach towards the arena instead of swinging into adjacent spectators.
		float side = tag > 2.5 ? 1.0 : -1.0;
		float pulse = sin(t + side * (ph * 4.0));
		float up = clamp(cheer * (0.85 + 0.3 * pulse) + excitement * 0.12, 0.0, 1.0);
		if (response.w == 1.0) {
			up = mix(up, side > 0.0 ? 1.0 : 0.16, reply);
		} else if (response.w == 2.0) {
			up = mix(up, 0.72 + 0.28 * side * sway, reply);
		}
		float angle = 0.16 + 0.14 * pulse + 2.84 * up;
		float bend = (0.34 + 0.94 * fract(ph * 27.8)) * (1.0 - up);
		if (waves_sign && side > 0.0) {
			angle = 2.85 + 0.18 * beat;
			bend = 0.0;
		}
		vec2 pivot = vec2(fine ? 0.405 : 0.435, 0.0);
		// Open the foreshortened seated pose into a full reach. Keep the
		// shoulder anchored and carry the sign with the hand.
		float reach = waves_sign && side > 0.0 ? 1.0 : up;
		float forearm = max(0.0, pivot.x - VERTEX.y);
		VERTEX.x += side * min(0.05, forearm * 0.22) * reach;
		if (fine && VERTEX.y < 0.285) {
			vec2 elbow = vec2(0.285, 0.0);
			vec2 rot = vec2(cos(bend), sin(bend));
			VERTEX.yz = elbow + swing(VERTEX.yz - elbow, rot);
			NORMAL.yz = swing(NORMAL.yz, rot);
		}
		VERTEX.y -= min(0.25, forearm) * 0.38 * reach;
		vec2 rot = vec2(cos(angle), sin(angle));
		VERTEX.yz = pivot + swing(VERTEX.yz - pivot, rot);
		NORMAL.yz = swing(NORMAL.yz, rot);
	}
	// Small differences in posture and gaze break up a line of identical faces.
	// Stay attached to the steps as the spectators rise to cheer.
	if (legs) {
		VERTEX.y += lift * smoothstep(0.02, 0.135, VERTEX.y);
	} else {
		bool head = (tag > 0.5 && tag < 1.5) || (tag > 4.5 && tag < 6.5)
			|| (tag > 7.5 && tag < 8.5) || (tag > 9.5 && tag < 10.5) || tag > 12.5;
		if (head) {
			float gaze = (fract(31.7 * ph) - 0.5) * 0.46 + 0.11 * sin(t * 0.28);
			vec2 turn = vec2(cos(gaze), sin(gaze));
			VERTEX.xz = swing(VERTEX.xz, turn);
			NORMAL.xz = swing(NORMAL.xz, turn);
		}
		float lean = 0.05 + 0.15 * fract(ph * 13.17) - 0.15 * cheer + 0.028 * beat;
		VERTEX.z += (lean + bow) * (VERTEX.y - 0.13);
		VERTEX.x += sway * 0.32 * (VERTEX.y - 0.13);
		VERTEX.y -= abs(bow) * max(0.0, VERTEX.y - 0.13) * 0.43;
		VERTEX.y += lift;
	}
	if (hide) {
		VERTEX = vec3(0.0, 0.3, 0.0);
	}
	vec3 tunic = toga ? vec3(0.92, 0.85, 0.70) : COLOR.rgb;
	float k = fract(ph * 17.71);
	vec3 hair = k < 0.35 ? vec3(0.068, 0.045, 0.038) : (k < 0.65 ? vec3(0.24, 0.125, 0.064) :
		(k < 0.8 ? vec3(0.47, 0.21, 0.092) : (k < 0.91 ? vec3(0.71, 0.49, 0.23) : vec3(0.62, 0.57, 0.51))));
	vec3 gilt = vec3(0.96, 0.70, 0.28);
	if (tag > 9.5 && tag < 10.5) {
		col = hair;
	} else if (tag > 10.5 && tag < 11.5) {
		col = vec3(0.36, 0.24, 0.12);
	} else if (tag > 11.5 && tag < 12.5) {
		k = fract(ph * 53.61);
		col = k < 0.3 ? vec3(0.7, 0.12, 0.08) : (k < 0.55 ? vec3(0.14, 0.26, 0.62) : (k < 0.75 ? vec3(0.18, 0.5, 0.2) : vec3(0.92, 0.88, 0.78)));
		if (fract(ph * 12.56) < 0.45) { col = mix(col, favourite.rgb, favourite.a); }
		if (tag > 12.1) { col = gilt; }
	} else if (tag > 12.5) {
		col = vec3(0.5, 0.34, 0.16);
	} else if (tag > 0.5 && tag < 1.5) {
		bool beard = !woman && fract(ph * 93.7) < 0.44;
		col = tag > 1.1 && beard ? hair : INSTANCE_CUSTOM.rgb;
	} else if (tag > 3.5 && tag < 4.5) {
		float sub = fract(tag + 0.001);
		if (!fine) {
			col = woman ? tunic * 0.85 : tunic * 0.45;
		} else if (sub > 0.3) {
			col = vec3(0.3, 0.19, 0.1);
		} else if (sub > 0.1) {
			col = woman ? tunic * 0.85 : INSTANCE_CUSTOM.rgb;
		} else {
			col = woman ? tunic * 0.85 : tunic * 0.9;
		}
	} else if (tag > 1.5 && tag < 3.5) {
		col = !fine ? mix(tunic, INSTANCE_CUSTOM.rgb, 0.5) : (fract(tag + 0.001) > 0.1 ? INSTANCE_CUSTOM.rgb : tunic);
	} else if (tag > 4.5 && tag < 5.5) {
		col = tag > 5.1 ? mix(hair, INSTANCE_CUSTOM.rgb, 0.68) : hair;
	} else if (tag > 5.5 && tag < 6.5) {
		col = fract(ph * 11.89) < 0.55 ? vec3(0.45, 0.55, 0.19) : gilt;
	} else if (tag > 6.5 && tag < 7.5) {
		col = vec3(0.2, 0.12, 0.06);
	} else if (tag > 7.5 && tag < 8.5) {
		// The eyes; the lips (.25) a darker red of the skin.
		col = fract(tag + 0.001) > 0.1 ? INSTANCE_CUSTOM.rgb * vec3(0.66, 0.42, 0.38) : vec3(0.04, 0.03, 0.03);
	} else if (tag > 8.5) {
		col = toga ? vec3(0.55, 0.105, 0.14) : vec3(0.96, 0.83, 0.61);
	} else {
		col = tag > 0.1 ? mix(tunic, gilt, 0.48) : tunic;
	}
	// A little sky in the shadows of the stands. Compress the brightest
	// linen and skin equally on both meshes so a seat never changes hue at LOD.
	vec3 tint = OUTPUT_IS_SRGB ? vec3(0.31, 0.29, 0.27) : vec3(0.105, 0.093, 0.085);
	col = mix(col * shade, tint, 0.31) * vec3(0.84, 0.86, 0.90);
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.98;
	SPECULAR = 0.125;
}
