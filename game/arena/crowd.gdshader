shader_type spatial;
#include "res://arena/fan_motion.gdshaderinc"

uniform float flash = 0.0;
varying vec3 local;
varying float part;

void vertex() {
	custom = INSTANCE_CUSTOM;
	part = UV.x;
	local = VERTEX;
	float tilt;
	cheer(VERTEX, custom.a, UV.y, false, MODEL_MATRIX[3].y, tilt);
	NORMAL.yz = mat2(vec2(cos(tilt), -sin(tilt)), vec2(sin(tilt), cos(tilt))) * NORMAL.yz;
}

void fragment() {
	float r = fract(custom.a);
	vec3 skin = mix(vec3(0.91, 0.53, 0.35), vec3(0.18, 0.068, 0.035), hash(r * 37.3));
	vec3 col = skin;
	if (part < 0.5) {
		col = mix(vec3(0.018, 0.023, 0.06), vec3(0.105, 0.095, 0.13), hash(r * 13.1));
	} else if (part < 1.5) {
		vec3 jersey = custom.rgb * custom.rgb;
		col = jersey * mix(0.31, 0.92, hash(r * 43.0));
		vec3 band = dot(jersey, vec3(0.3, 0.6, 0.1)) < 0.33 ? vec3(0.9) : vec3(0.016, 0.02, 0.05);
		float style = hash(r * 29.2);
		float x = abs(local.x);
		float y = local.y;
		float collar = step(1.343 + x * 0.14, y);
		float stripe = step(abs(y - 1.15 - x * 0.42), 0.034) * step(0.54, style);
		float trim = step(abs(y - 1.174), 0.015) * step(0.182, x);
		float crest = step(abs(x - 0.086) + abs(y - 1.26), 0.043) * step(0.06, local.x);
		col = mix(col, band, max(max(stripe, trim), max(collar, crest)) * 0.78);
	} else if (part > 2.5) {
		float x = abs(local.x);
		float y = local.y;
		float cut = hash(r * 11.2);
		float hairline = 1.59 - 0.058 * step(0.078, x) - 0.09 * step(local.z, 0.045);
		float cap = step(0.81, cut);
		vec3 hair = mix(vec3(0.018, 0.009, 0.008), vec3(0.62, 0.32, 0.11), pow(hash(r * 65.1), 4.0));
		if (cut > 0.12 && y > mix(hairline, 1.575, cap)) {
			col = mix(hair, custom.rgb * 0.75, cap);
		} else if (local.z > 0.098) {
			float eyes = step(abs(x - 0.042), 0.015) * step(abs(y - 1.535), 0.012);
			float mouth = step(x, 0.031) * step(abs(y - 1.464 - 0.34 * x), 0.009);
			float gasp_mouth = 1.0 - smoothstep(0.015, 0.025, length(vec2(x, y - 1.47)));
			mouth = mix(mouth, gasp_mouth, max(reaction.x, reaction.y));
			col *= 1.0 - 0.91 * max(eyes, mouth);
		}
	}
	ALBEDO = col;
	ROUGHNESS = 0.87;
	EMISSION = col * (0.062 + flash * 0.46);
}
