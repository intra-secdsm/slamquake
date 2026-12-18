shader_type spatial;
#include "res://arena/fan_motion.gdshaderinc"

uniform float flash = 0.0;
varying vec3 local;
varying float part;

void vertex() {
	custom = INSTANCE_CUSTOM;
	tier_light = tier_brightness(MODEL_MATRIX[3].y);
	part = UV.x;
	local = VERTEX;
	if (part > 2.5) {
		float seed = fract(custom.a);
		float cut = hash(seed * 11.2);
		// Turn about the neck. Face paint stays in the unrotated local coordinates.
		float glance = sin(TIME * (0.8 + seed) + seed * TAU) * 0.22;
		mat2 turn = fan_rotation(glance * (1.0 - reaction.x));
		VERTEX.xz = turn * VERTEX.xz;
		NORMAL.xz = turn * NORMAL.xz;
		float crown = smoothstep(1.55, 1.66, local.y);
		// Rounded curls, tall flat tops and close crops share the same mesh.
		if (cut > 0.62) {
			VERTEX.xz *= 1.0 + crown * (cut > 0.81 ? 0.55 : 0.82);
			VERTEX.y += crown * (cut > 0.81 ? 0.012 : 0.072);
		} else if (cut < 0.12) {
			VERTEX.y -= 0.024 * crown;
		}
	}
	cheer(VERTEX, NORMAL, custom.a, UV.y, false, MODEL_MATRIX[3].y);
}

// Two-colour varsity numerals, built from straight bars on the chest.
float jersey_number(vec2 p, float digit, float aa) {
	vec2 q = abs(p);
	// Seven segments, starting at the top and proceeding clockwise.
	const int masks[10] = int[10](63, 6, 91, 79, 102, 109, 125, 7, 127, 111);
	int bits = masks[min(9, int(digit * 10.0))];
	int horizontal = q.y < 0.0375 ? 64 : (p.y > 0.0 ? 1 : 8);
	int vertical = p.x > 0.0 ? (p.y > 0.0 ? 2 : 4) : (p.y > 0.0 ? 32 : 16);
	float bar = max(q.x - 0.043, min(q.y, abs(q.y - 0.075)) - 0.011);
	float upright = max(abs(q.x - 0.036) - 0.011, abs(q.y - 0.0375) - 0.039);
	float d = min((bits & horizontal) != 0 ? bar : 1.0, (bits & vertical) != 0 ? upright : 1.0);
	return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
	float r = fract(custom.a);
	vec3 skin = mix(vec3(0.91, 0.53, 0.35), vec3(0.18, 0.068, 0.035), hash(r * 37.3));
	vec3 col = skin;
	if (part < 0.5) {
		col = mix(vec3(0.018, 0.023, 0.06), vec3(0.105, 0.095, 0.13), hash(r * 13.1));
		if (hash(r * 13.1) > 0.67 && local.y < 0.47) {
			col = local.y < 0.18 ? vec3(0.70, 0.69, 0.65) : skin;
		}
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
		if (style < 0.33) {
			// Contrasting sleeves and paired jersey numbers.
			float aa = max(max(fwidth(local.x), fwidth(y)), 0.001);
			float digit = hash(r * 41.0 + step(0.0, local.x));
			// Signed x, so the digit left of the centre line is not mirrored.
			float number = jersey_number(vec2(local.x - sign(local.x) * 0.06, y - 1.17), digit, aa);
			stripe = max(step(0.18, x), number * (1.0 - smoothstep(0.03, 0.07, aa)));
			crest = 0.0;
		} else if (style < 0.54) {
			// A pair of horizontal rugby hoops.
			stripe = step(abs(abs(y - 1.12) - 0.067), 0.019);
		} else if (style < 0.72) {
			stripe = step(abs(x - 0.069), 0.024) * step(y, 1.32);
		}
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
			float style = hash(r * 72.3);
			// Team-colour cheek stripes stay clear of the mouth.
			float cheek = step(abs(x - 0.061), 0.025) * step(abs(y - 1.499 + 0.18 * x), 0.009);
			col = mix(col, custom.rgb, cheek * step(0.62, hash(r * 78.0)));
			if (style > 0.81) {
				float shades = max(step(abs(x - 0.043), 0.037) * step(abs(y - 1.535), 0.021),
					step(x, 0.03) * step(abs(y - 1.54), 0.006));
				col = mix(col, vec3(0.015, 0.013, 0.043), shades);
			} else if (style < 0.22 && y < 1.453 + x * 0.52) {
				col = mix(col, hair, 0.86);
			}
			float grin = mix(-0.08, 0.48, hash(r * 61.4));
			float mouth = step(x, 0.031) * step(abs(y - 1.464 - grin * x), 0.009);
			float brows = step(abs(x - 0.043), 0.024) * step(abs(y - 1.562 - 0.13 * (x - 0.04)), 0.005);
			float blink = smoothstep(0.985, 0.999, cos(TIME * 1.7 + r * TAU));
			eyes *= 1.0 - blink * step(0.003, abs(y - 1.535));
			col *= 1.0 - 0.74 * brows;
			float gasp_mouth = 1.0 - smoothstep(0.015, 0.025, length(vec2(x, y - 1.47)));
			mouth = mix(mouth, gasp_mouth, max(reaction.x, reaction.y));
			col *= 1.0 - 0.91 * max(eyes, mouth);
		}
	}
	// Keep shoes and wrist tape distinct from the long limbs.
	if (part < 0.5 && local.y < 0.095) {
		col = mix(vec3(0.03), vec3(0.67), step(0.56, hash(r * 83.0)));
	}
	if (part > 1.5 && part < 2.5 && abs(local.y - 0.82) < 0.032) {
		col = mix(vec3(0.8), custom.rgb, step(0.45, r));
	}
	col *= tier_light;
	ALBEDO = col;
	ROUGHNESS = 0.87;
	EMISSION = col * (0.062 + flash * 0.46);
}
