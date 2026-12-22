shader_type spatial;
#include "res://arena/fan_motion.gdshaderinc"
// The fans: what they wear and how the light of the ring falls on them. The meshes come from
// blender/wrestle_gen/crowd.py, which lists what the vertex data means.

uniform float flash = 0.0;
uniform vec3 house_a : source_color = vec3(1.0, 0.17, 0.84);    // the venue's colours, from behind and above
uniform vec3 house_b : source_color = vec3(0.0, 0.9, 1.0);
uniform float house = 1.0;
uniform float spill = 1.0;                                      // the ring's light
uniform sampler2D faces : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D prints : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D folds : hint_default_white, filter_linear_mipmap, repeat_enable;

const int SKIN = 0, HEAD = 1, HAIR = 2, TOP = 3, UNDER = 4, BOTTOM = 5, SHOES = 6, CAP = 8, DARK = 9, FOAM = 10, TRIM = 11;
const int CAP_MAN = 1, HOODIE = 2, FLANNEL = 4, VARSITY = 5, PERM = 7, DENIM = 8, GIRL = 11;

varying vec3 local;             // place on the body at rest
varying flat vec3 seat;         // where the fan stands
varying vec3 rest_normal;
varying flat float part;
varying flat vec2 who;
varying flat float mood;        // how far the fan is shouting

void vertex() {
	custom = INSTANCE_CUSTOM;
	local = VERTEX;
	rest_normal = NORMAL;
	part = CUSTOM0.w;
	who = UV2;
	seat = MODEL_MATRIX[3].xyz;
	float rows[4];
	float parts[4];
	mood = choose(custom.a, seat.y, rows, parts);
	bend(VERTEX, NORMAL, int(CUSTOM0.x + 0.5), int(CUSTOM0.y + 0.5), CUSTOM0.z, rows, parts);
}

vec3 pick_skin(float n) {
	const vec3 tones[6] = vec3[6](vec3(0.72, 0.42, 0.30), vec3(0.62, 0.34, 0.22), vec3(0.50, 0.25, 0.14), vec3(0.32, 0.145, 0.075),
		vec3(0.175, 0.075, 0.040), vec3(0.082, 0.034, 0.020));
	float x = pow(n, 1.25) * 4.99;
	return mix(tones[int(x)], tones[int(x) + 1], fract(x));
}

vec3 pick_hair(float n) {
	if (n > 0.94) {
		return vec3(0.34, 0.33, 0.32);
	}
	if (n > 0.87) {
		return vec3(0.24, 0.065, 0.020);
	}
	if (n > 0.72) {
		return vec3(0.42, 0.25, 0.095);
	}
	return mix(vec3(0.010, 0.008, 0.008), vec3(0.085, 0.040, 0.018), n / 0.72);
}

// Seven-segment varsity numerals.
float numeral(vec2 p, float digit, float aa) {
	vec2 q = abs(p);
	const int masks[10] = int[10](63, 6, 91, 79, 102, 109, 125, 7, 127, 111);
	int bits = masks[min(9, int(digit * 10.0))];
	int horizontal = q.y < 0.0375 ? 64 : (p.y > 0.0 ? 1 : 8);
	int vertical = p.x > 0.0 ? (p.y > 0.0 ? 2 : 4) : (p.y > 0.0 ? 32 : 16);
	float bar = max(q.x - 0.043, min(q.y, abs(q.y - 0.075)) - 0.012);
	float upright = max(abs(q.x - 0.036) - 0.012, abs(q.y - 0.0375) - 0.039);
	float d = min((bits & horizontal) != 0 ? bar : 1.0, (bits & vertical) != 0 ? upright : 1.0);
	return 1.0 - smoothstep(-aa, aa, d);
}

float band(float v, float middle, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(v - middle));
}

void fragment() {
	int kind = int(part + 0.5);
	int person = int(who.x + 0.5);
	float r = fract(custom.a);
	float aa = max(length(dFdx(local)), length(dFdy(local)));
	float arm = COLOR.b * 0.6;
	vec3 colour = custom.rgb * custom.rgb;
	colour *= mix(0.42, 1.0, hash(r * 43.0));
	float light_top = step(0.30, dot(colour, vec3(0.3, 0.6, 0.1)));
	vec3 contrast = mix(vec3(0.82), vec3(0.016, 0.018, 0.045), light_top);
	vec3 skin = pick_skin(hash(r * 37.3));
	vec3 hair = pick_hair(hash(r * 65.1));
	vec3 col = skin;
	float rough = 0.62;
	float crease = 0.0;
	float shine = 0.35;

	if (kind == HEAD || kind == SKIN) {
		if (kind == HEAD) {
			vec4 calm = texture(faces, UV);
			vec4 loud = texture(faces, UV + vec2(0.0, 0.5));
			vec4 face = mix(calm, loud, smoothstep(0.35, 0.65, mood));
			face = mix(vec4(0.9, 0.5, 0.0, 0.0), face, smoothstep(-0.018, 0.004, local.z));
			float lips = max(face.g * 2.0 - 1.0, 0.0);
			float beard = max(1.0 - face.g * 2.0, 0.0) * step(0.35, hash(r * 72.3));
			col = skin * face.r * 1.12;
			col = mix(col, mix(skin * vec3(0.95, 0.66, 0.62), mix(skin * vec3(0.95, 0.42, 0.42), vec3(0.42, 0.030, 0.045), 0.6), who.y) * face.r, lips);
			col = mix(col, hair * 0.9, beard * 0.85);
			col = mix(col, vec3(0.80, 0.80, 0.78) * (0.4 + 0.6 * face.r), face.a);
			col = mix(col, mix(hair * 0.35, vec3(0.012), 0.5), face.b);
			// stripes of the home colours on some cheeks
			float cheek = band(abs(local.x), 0.056, 0.017, aa) * max(band(local.y, 1.752 - abs(local.x) * 0.2, 0.0042, aa), band(local.y, 1.739 - abs(local.x) * 0.2, 0.0042, aa));
			col = mix(col, custom.rgb, cheek * step(0.80, hash(r * 78.0)) * step(0.05, local.z));
		}
	} else if (kind == HAIR) {
		float strands = texture(folds, vec2(atan(local.x, local.z) * 0.9, local.y * 0.35)).b;
		col = hair * (0.55 + 0.9 * strands);
		rough = 0.48;
		shine = 0.5;
	} else if (kind == BOTTOM) {
		float style = hash(r * 13.1);
		crease = 0.9;
		vec3 denim = mix(vec3(0.050, 0.085, 0.19), vec3(0.16, 0.24, 0.40), hash(r * 19.7));
		denim = style > 0.72 ? vec3(0.020, 0.021, 0.026) : denim;
		vec4 worn = texture(folds, local.xy * 1.3 + r);
		float front = smoothstep(0.02, 0.09, local.z) * exp(-pow((local.y - 0.72) / 0.17, 2.0));
		col = denim * (0.75 + 0.5 * worn.a) * (1.0 + 0.85 * front * step(style, 0.72));
		// the seams down the sides
		col *= 1.0 - 0.35 * band(rest_normal.z, 0.0, 0.05, 0.03) * step(0.5, abs(rest_normal.x));
		if (person == 3 || person == 10) {
			col = style < 0.4 ? vec3(0.36, 0.27, 0.16) : (style < 0.7 ? vec3(0.03) : contrast * 0.6 + colour * 0.3);
			col = mix(col, contrast, band(abs(local.x), 0.215, 0.012, aa) * step(0.4, style));
		} else if (person == 6 || person == 7 || person == GIRL) {
			col = style < 0.55 ? vec3(0.014, 0.014, 0.018) : (style < 0.8 ? vec3(0.30, 0.01, 0.16) : vec3(0.02, 0.10, 0.30));
			crease = 0.25;
			shine = 0.5;
		}
	} else if (kind == SHOES) {
		float style = hash(r * 83.0);
		col = style > 0.45 ? vec3(0.62) : (style > 0.15 ? vec3(0.020) : colour * 0.7);
		col = mix(col, vec3(0.55, 0.54, 0.51), step(local.y, 0.027));
		col = mix(col, contrast, band(local.z + local.y * 0.7, 0.10, 0.010, aa) * step(0.03, local.y) * 0.8);
		rough = 0.5;
	} else if (kind == CAP) {
		col = person == CAP_MAN ? colour : contrast * 0.5 + colour * 0.35;
		float panel = abs(fract(atan(local.x, local.z - 0.01) * 0.955 + 0.5) - 0.5);
		col *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.03, panel)) * step(1.84, local.y);
		vec2 badge = (local.xy - vec2(0.0, 1.868)) / 0.075 + 0.5;
		if (person == CAP_MAN && local.z > 0.04 && all(greaterThan(badge, vec2(0.0))) && all(lessThan(badge, vec2(1.0)))) {
			vec4 ink = texture(prints, (vec2(badge.x, 1.0 - badge.y) + vec2(0.0, floor(r * 2.0))) / 4.0);
			col = mix(col, ink.rgb, ink.a);
		}
	} else if (kind == DARK) {
		col = vec3(0.012);
		rough = 0.15;
		shine = 0.6;
	} else if (kind == FOAM) {
		col = colour + 0.02;
		rough = 0.95;
		// a "1" on both sides, readable from each
		float side = COLOR.g * 2.0 - 1.0;
		vec2 palm = vec2((UV.x + 0.008) * sign(side), 1.0 - UV.y);
		float one = max(band(palm.x, 0.010, 0.016, aa) * band(palm.y, 0.17, 0.070, aa),
			max(band(palm.x, -0.010, 0.022, aa) * band(palm.y - palm.x * 0.8, 0.222, 0.014, aa), band(palm.x, 0.010, 0.045, aa) * band(palm.y, 0.105, 0.014, aa)));
		col = mix(col, contrast, one * smoothstep(0.5, 0.6, abs(side)));
	} else {
		// shirts, jackets and what is worn under them
		crease = 1.0;
		float style = hash(r * 29.2);
		vec2 chest = vec2(local.x, local.y);
		bool front = rest_normal.z > 0.0;
		col = kind == UNDER ? (light_top > 0.5 ? vec3(0.03) : vec3(0.66)) : colour;
		bool printed = kind == UNDER ? style > 0.4 : true;
		if (kind == TOP && person == DENIM) {
			vec4 worn = texture(folds, local.xy * 1.5 + r);
			col = mix(vec3(0.10, 0.17, 0.33), vec3(0.24, 0.34, 0.50), worn.a);
			float seams = max(band(local.y, 1.40, 0.004, aa), band(abs(local.x), 0.125, 0.004, aa) * step(local.y, 1.40));
			col *= 1.0 - 0.4 * seams;
			printed = false;
		} else if (kind == TOP && person == FLANNEL) {
			// a checked shirt
			vec2 q = vec2(arm > 0.0 ? arm : local.x, arm > 0.0 ? local.z : local.y);
			vec2 cell = abs(fract(q / 0.105) - 0.5);
			float soft = clamp(aa / 0.105, 0.02, 0.5);
			vec2 on = 1.0 - smoothstep(0.24 - soft, 0.24 + soft, cell);
			col = mix(colour * 0.9, vec3(0.014, 0.014, 0.020), 0.46 * (on.x + on.y));
			vec2 fine = 1.0 - smoothstep(0.018 - soft * 0.3, 0.018 + soft * 0.3, abs(cell - 0.40));
			col = mix(col, vec3(0.75), 0.30 * max(fine.x, fine.y) * (1.0 - smoothstep(0.1, 0.3, soft)));
			printed = false;
		} else if (kind == TOP && person == VARSITY) {
			// leather sleeves, striped cuffs and a letter
			vec3 leather = mix(vec3(0.60, 0.55, 0.44), vec3(0.020), step(0.7, style));
			col = mix(colour, leather, smoothstep(0.018, 0.024, arm));
			float ribs = max(step(0.525, arm), step(local.y, 0.975) * step(arm, 0.0));
			float along = arm > 0.0 ? arm - 0.548 : local.y - 0.951;
			col = mix(col, mix(colour * 0.8, contrast, band(abs(along), 0.010, 0.004, aa)), ribs);
			printed = front && local.x > 0.0;
			chest = (chest - vec2(0.105, 1.365)) * 2.2 + vec2(0.0, 1.32);
		} else if (kind == TOP && person == PERM) {
			// the sweatshirt of the decade: blocks of colour and a zigzag
			float zig = local.y - 1.25 - 0.045 * (abs(fract(local.x / 0.11) - 0.5) * 4.0 - 1.0);
			vec3 upper = mix(vec3(0.75), colour.gbr * 0.8 + 0.05, step(0.4, style));
			col = mix(colour, upper, smoothstep(-aa, aa, zig - 0.028) * step(arm, 0.001));
			col = mix(col, vec3(0.015, 0.012, 0.05), band(zig, 0.0, 0.028, aa) * step(arm, 0.001));
			col = mix(col, contrast, max(band(arm, 0.22, 0.02, aa), band(arm, 0.29, 0.02, aa)));
			printed = false;
		} else if (kind == TOP && person != HOODIE && person != GIRL) {
			if (style < 0.27) {
				// contrast sleeves and a number
				float digit = hash(r * 41.0 + step(0.0, local.x));
				float number = numeral((vec2(local.x - sign(local.x) * 0.062, local.y - 1.29)) * 0.86, digit, max(aa, 0.001));
				col = mix(col, contrast, max(smoothstep(0.012, 0.018, arm), number * step(arm, 0.001) * (1.0 - smoothstep(0.02, 0.05, aa))));
				printed = false;
			} else if (style < 0.42) {
				float hoops = band(abs(fract(local.y / 0.115) - 0.5), 0.0, 0.25, clamp(aa / 0.115, 0.02, 0.4));
				col = mix(col, contrast, hoops * 0.9);
				printed = false;
			} else if (style < 0.50) {
				col = mix(col, contrast, smoothstep(-aa, aa, local.y - 1.30 - local.x * 0.9) * 0.95);
			}
		} else if (kind == TOP) {
			// the pouch of a hooded top
			float pouch = max(band(abs(local.x) - max(1.06 - local.y, 0.0) * 0.35, 0.095, 0.0025, aa) * band(local.y, 1.045, 0.075, aa),
				band(local.y, 1.122, 0.0025, aa) * step(abs(local.x), 0.095));
			col *= front ? 1.0 - 0.5 * pouch : 1.0;
		}
		vec2 at = (chest - vec2(0.0, 1.315)) / 0.31 + 0.5;
		if (printed && front && arm < 0.001 && all(greaterThan(at, vec2(0.0))) && all(lessThan(at, vec2(1.0)))) {
			int design = int(hash(r * 57.1) * 15.999);
			if (person == VARSITY) {
				design = 5;
			}
			vec4 ink = textureGrad(prints, (vec2(at.x, 1.0 - at.y) + vec2(float(design % 4), float(design / 4))) / 4.0,
				dFdx(vec2(at.x, -at.y)) * 0.25, dFdy(vec2(at.x, -at.y)) * 0.25);
			col = mix(col, ink.rgb * 0.9, ink.a * 0.95);
		}
		if (kind == TOP || kind == TRIM) {
			// hems and cuffs are sewn double
			col *= 1.0 - 0.25 * max(band(local.y, 0.925, 0.0025, aa), band(arm, 0.215, 0.0025, aa));
		}
	}

	if (crease > 0.0) {
		bool flank = abs(rest_normal.x) > abs(rest_normal.z);
		vec4 fold = texture(folds, (flank ? local.zy : local.xy) / 0.6 + r * 7.0);
		// the picture hangs upside down, and mirrored on the back and one flank
		vec2 n = (fold.rg * 2.0 - 1.0) * vec2(flank ? -sign(rest_normal.x) : sign(rest_normal.z), -1.0) * crease * 0.55;
		// it lies on the body at rest; the camera sees it turned by about as much as the normal
		vec3 right = normalize(cross((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, NORMAL));
		vec3 up = cross(NORMAL, right);
		NORMAL = normalize(NORMAL + right * n.x + up * n.y);
		col *= mix(1.0, (0.78 + 0.36 * fold.b) * (1.0 - 0.35 * COLOR.g), crease);
	}

	// people stand close together: little light reaches their legs
	float packed = mix(0.16, 1.0, smoothstep(0.55, 1.42, local.y));
	float open_ = COLOR.r;
	col *= mix(0.45, 1.0, open_);
	ALBEDO = col;
	AO = open_ * packed;
	AO_LIGHT_AFFECT = 0.85;
	ROUGHNESS = rough;
	SPECULAR = shine * open_;

	// The canvas throws the ring's light on the faces turned to it, less and less towards the back rows.
	// Lamps behind and above the stands draw the venue's colours round hair and shoulders.
	vec3 normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 ring = vec3(0.0, 3.4, 0.0) - seat;
	float far = length(ring.xz);
	float falls = spill * 0.62 / (1.0 + pow(max(far - 7.5, 0.0) / 5.0, 2.0));
	float lit = max(0.0, (dot(normal, normalize(ring)) + 0.30) / 1.30);
	vec3 glow = col * vec3(1.0, 0.95, 0.88) * falls * lit * open_ * packed;
	vec3 tint = mix(house_a, house_b, smoothstep(-0.35, 0.35, sin(atan(seat.x, seat.z) * 3.0 + 0.8)));
	float edge = pow(1.0 - clamp(dot(normal, eye), 0.0, 1.0), 2.6) * smoothstep(-0.25, 0.75, normal.y);
	glow += tint * (0.10 + 0.9 * col) * house * (0.50 * edge + 0.045 * smoothstep(-0.2, 1.0, normal.y)) * packed * open_;
	EMISSION = glow + col * (flash * 0.40) * packed;
}
