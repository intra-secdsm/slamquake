// Both meshes start at the same seat and share a phase. Seeds >= 1 hold a sign.
uniform float excitement : hint_range(0.0, 1.0) = 0.3;
// Keep seeds constant within each triangle. Interpolation noise changes the hash.
varying flat vec4 custom;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void cheer(inout vec3 pos, float seed, float side, bool sign_board, out float tilt) {
	float r = fract(seed);
	float phase = r * TAU;
	float keen = hash(r * 91.7);
	float e = clamp(excitement * (0.55 + keen * 0.9), 0.0, 1.0);
	float wave = sin(TIME * (3.0 + keen * 2.5) + phase);
	tilt = 0.0;
	if (sign_board || abs(side) > 0.5) {
		float lift = smoothstep(0.2, 0.78, e) * (0.77 + 0.23 * sin(TIME * 4.0 + phase + side));
		tilt = seed >= 1.0 ? 2.69 + wave * 0.11 * e : mix(0.14, 2.8, lift);
		float cs = cos(tilt), sn = sin(tilt);
		if (sign_board) {
			// Bottom of the board rests in the hands, 57 cm from the shoulders.
			pos += vec3(0.0, 1.31 - 0.57 * cs + 0.142, 0.57 * sn - 0.025);
		} else {
			vec3 pivot = vec3(0.212 * side, 1.31, 0.0);
			vec3 p = pos - pivot;
			pos = pivot + vec3(p.x, p.y * cs + p.z * sn, -p.y * sn + p.z * cs);
		}
	}
	float bounce = max(0.0, sin(TIME * (3.5 + keen * 3.0) + phase));
	pos.y += bounce * 0.14 * smoothstep(0.45, 1.0, e);
	pos.x += sin(TIME * 0.7 + phase) * 0.025 * pos.y;
}
