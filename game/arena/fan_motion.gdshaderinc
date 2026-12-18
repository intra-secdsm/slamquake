// Both meshes start at the same seat and share a phase. Seeds >= 1 hold a sign.
uniform float excitement : hint_range(0.0, 1.0) = 0.3;
// Gasp, near fall, title celebration, seconds since the cue.
uniform vec4 reaction = vec4(0.0);
// Keep seeds constant within each triangle. Interpolation noise changes the hash.
varying flat vec4 custom;
varying flat float tier_light;

float tier_brightness(float height) {
	return mix(1.0, 0.34, smoothstep(0.5, 6.0, height));
}

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void cheer(inout vec3 pos, float seed, float side, bool sign_board, float row_height, out float tilt) {
	float r = fract(seed);
	float phase = r * TAU;
	float keen = hash(r * 91.7);
	float e = clamp(excitement * (0.55 + keen * 0.9), 0.0, 1.0);
	float wave = sin(TIME * (3.0 + keen * 2.5) + phase);
	// The title wave travels up the tiers. Sign holders use the same timing as their boards.
	float gasp = reaction.x * (0.78 + 0.22 * keen);
	float roar = reaction.y * mix(0.7, 1.0, keen);
	float crest = 0.0;
	if (reaction.z > 0.0) {
		crest = 0.5 + 0.5 * sin(reaction.w * 5.6 - row_height * 1.15 + keen * 0.6);
	}
	tilt = 0.0;
	if (sign_board || abs(side) > 0.5) {
		float lift = smoothstep(0.2, 0.78, e) * (0.77 + 0.23 * sin(TIME * 4.0 + phase + side));
		tilt = seed >= 1.0 ? 2.69 + wave * 0.11 * e : mix(0.14, 2.8, lift);
		// Lower boards and reach toward the ring at two, then punch the air on a kick-out.
		tilt = mix(tilt, seed >= 1.0 ? 1.37 : 1.05 + keen * 0.63, gasp);
		tilt = mix(tilt, 2.77 + wave * 0.28, roar);
		tilt = mix(tilt, 1.86 + crest * 1.12, reaction.z);
		if (seed < 1.0 && side * (r - 0.5) > 0.2) {
			// Some fans pump just one fist while the other arm stays low.
			tilt = mix(tilt, 0.42 + 0.3 * wave, max(roar, reaction.z));
		}
		// Rotate the forearm about the elbow before the shoulder. Board
		// holders keep a straight reach so their grip stays on the sign.
		float bend = 0.0;
		if (seed < 1.0 && pos.y < 0.99) {
			bend = (0.36 + 0.96 * keen) * (1.0 - 0.72 * lift) * (1.0 - 0.7 * roar);
			vec2 forearm = pos.yz - vec2(0.99, 0.0);
			pos.yz = vec2(0.99, 0.0) + mat2(vec2(cos(bend), -sin(bend)),
				vec2(sin(bend), cos(bend))) * forearm;
		}
		float cs = cos(tilt), sn = sin(tilt);
		if (sign_board) {
			// Bottom of the board rests in the hands, 57 cm from the shoulders.
			pos += vec3(0.0, 1.31 - 0.57 * cs + 0.142, 0.57 * sn - 0.025);
		} else {
			vec3 pivot = vec3(0.212 * side, 1.31, 0.0);
			vec3 p = pos - pivot;
			pos = pivot + vec3(p.x, p.y * cs + p.z * sn, -p.y * sn + p.z * cs);
			tilt += bend;
		}
	}
	float bounce = max(0.0, sin(TIME * (3.5 + keen * 3.0) + phase));
	float jump = bounce * 0.14 * smoothstep(0.45, 1.0, e);
	jump = mix(jump, 0.10 + 0.25 * max(wave, 0.0), roar);
	jump = mix(jump, crest * crest * 0.27, reaction.z);
	pos.z += max(0.0, pos.y - 0.76) * gasp * 0.32;
	pos.y += jump * (1.0 - reaction.x) - min(pos.y, 0.76) * gasp * 0.31;
	pos.x += sin(TIME * 0.7 + phase) * 0.025 * pos.y;
}
