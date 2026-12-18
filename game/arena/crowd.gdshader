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
		float cut = hash(fract(custom.a) * 11.2);
		float crown = smoothstep(1.55, 1.66, local.y);
		// Rounded curls, tall flat tops and close crops share the same mesh.
		if (cut > 0.62) {
			VERTEX.xz *= 1.0 + crown * (cut > 0.81 ? 0.55 : 0.82);
			VERTEX.y += crown * (cut > 0.81 ? 0.012 : 0.072);
		} else if (cut < 0.12) {
			VERTEX.y -= 0.024 * crown;
		}
	}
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
		if (style < 0.28) {
			// A pair of horizontal rugby hoops.
			stripe = step(abs(abs(y - 1.12) - 0.067), 0.019);
		} else if (style < 0.54) {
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
			if (style > 0.81) {
				float shades = max(step(abs(x - 0.043), 0.037) * step(abs(y - 1.535), 0.021),
					step(x, 0.03) * step(abs(y - 1.54), 0.006));
				col = mix(col, vec3(0.015, 0.013, 0.043), shades);
			} else if (style < 0.22 && y < 1.453 + x * 0.52) {
				col = mix(col, hair, 0.86);
			}
			float mouth = step(x, 0.031) * step(abs(y - 1.464 - 0.34 * x), 0.009);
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
