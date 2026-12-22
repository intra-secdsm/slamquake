// Embroidered gear in body rest coordinates. Keep these indices in sync with
// WrestlerLook.pattern. The editor can mix each motif with other garments.
const int STORM = 8;
const int VOLTAGE = 9;
const int SUPERNOVA = 10;
const vec3 MIDNIGHT = vec3(0.009, 0.004, 0.024);

void stardust(vec2 h, float px, float lip, inout vec3 col, out float paint) {
	// Winged liner under a red gradient and a pair of gold stars on one cheek.
	vec2 q = vec2(abs(h.x), h.y) - vec2(0.033, 1.793);
	float lid = ellipse(rot(q, -0.22), vec2(0.023, 0.014));
	float wing = segment(q, vec2(0.012, 0.004), vec2(0.046, 0.019));
	float shadow = fill(lid, px + 0.015) * smoothstep(-0.01, 0.012, q.y);
	col = mix(col, paint_color2, shadow);
	float line = max(stroke(lid + 0.006, 0.002, px), fill(wing - 0.002, px));
	line *= smoothstep(0.0, 0.005, q.y);
	col = mix(col, MIDNIGHT, line);
	col = mix(col, paint_color2, lip);
	float star = min(star5(h - vec2(0.056, 1.771), 0.022, 0.48),
		star5(h - vec2(0.086, 1.782), 0.009, 0.47));
	col = mix(col, paint_color2, fill(star - 0.002, px));
	col = mix(col, paint_color, fill(star, px));
	paint = max(max(shadow, line), max(lip, fill(star, px)));
}

// Two tapered wedges and a short return, tilted forward.
float lightning(vec2 q) {
	float x = q.x - 0.43 * q.y;
	float a = max(abs(x + 0.012) - 0.021 + 0.10 * q.y, abs(q.y - 0.04) - 0.048);
	float b = max(abs(x - 0.012) - 0.020 - 0.17 * q.y, abs(q.y + 0.04) - 0.048);
	return min(a, b);
}

float monogram(vec2 q) {
	// An angular M with a deep centre notch.
	q.x = abs(q.x);
	float bar = segment(q, vec2(0.036, 0.026), vec2(0.046, -0.026));
	float vee = segment(q, vec2(0.036, 0.026), vec2(0.0, -0.012));
	return min(bar, vee) - 0.009;
}

// A dark keyline, metal border and inset applique. All strokes fade with distance.
void patch(float d, float width, float px, vec3 ink, inout vec3 base, inout float foil) {
	float backing = fill(d - width * 2.0, px);
	base = mix(base, MIDNIGHT, backing);
	base = mix(base, ink, fill(d, px));
	foil = mix(foil, stroke(d - width * 0.4, width * 0.55, px), backing);
}

#include "res://fx/signature_gear.gdshaderinc"
#include "res://fx/contender_gear.gdshaderinc"

void storm_gear(vec3 p, float px, inout vec3 base, out float foil) {
	float x = abs(p.x);
	float y = waist - p.z;
	// Gold piping over black side panels and a pair of white lightning flashes.
	float slash = y - 0.168 + 0.47 * x;
	base = mix(base, MIDNIGHT, fill(-slash, px));
	foil = max(stroke(slash, 0.005, px), stroke(slash - 0.015, 0.002, px));
	float bolt = lightning(vec2(x - 0.13, 0.103 - y));
	patch(bolt, 0.004, px, pattern_color, base, foil);
	// Stitched hems finish the shorts below the flashes.
	foil = max(foil, stroke(y - (waist - trunks_bottom) + 0.008, 0.003, px));
	patch(monogram(vec2(x, 0.09 - y)), 0.004, px, pattern_color, base, foil);
	float band_edge = y - 0.024;
	base = mix(base, MIDNIGHT, fill(band_edge, px));
	foil = max(foil, max(stroke(band_edge, 0.004, px), stroke(y - 0.006, 0.003, px)));
}

void voltage_gear(vec3 p, float px, inout vec3 base, out float foil) {
	float x = abs(p.x);
	float z = p.z;
	float arc = abs(atan(p.y - 0.005, x - 0.123)) * 0.085;
	// A single diagonal sash continues into the leg stripe.
	float route = z - 1.14 - p.x * 0.72;
	float track = mix(arc - 0.05, abs(route) - 0.084, smoothstep(0.82, 1.01, z));
	float inset = abs(track - 0.022);
	base = mix(base, MIDNIGHT, fill(track - 0.04, px));
	base = mix(base, pattern_color, fill(track, px));
	float dashes = abs(fract((z - 0.6 * x) * 26.0) - 0.5);
	foil = max(stroke(track, 0.004, px), stroke(inset, 0.007, px) * fill((dashes - 0.3) * 0.037, px));
	patch(lightning((p.xz - vec2(0.004, 1.206)) * 0.49) * 2.04, 0.008, px, vec3(0.91), base, foil);
	// Narrow dark pinstripes cross the cyan panels.
	float pin = mod(z - 0.72 * p.x, 0.016) - 0.008;
	base *= 1.0 - 0.42 * stroke(pin, 0.0018, px) * fill(track, px);
	float stripe = z - 0.79 + 0.45 * p.y;
	base = mix(base, pattern_color, stroke(stripe, 0.011, px));
	foil = max(foil, stroke(stripe - 0.027, 0.005, px));
}

void nova_gear(vec3 p, float px, bool chest, inout vec3 base, out float foil) {
	float x = abs(p.x);
	vec2 q = chest ? vec2(p.x, p.z - 1.355) : vec2(p.x - 0.087, p.z - waist + 0.093);
	float r = length(q);
	float angle = atan(q.y, q.x);
	// Sunburst wedges in the satin, with narrow rays of gold between them.
	float ray = abs(fract(angle / TAU * 14.0) - 0.5);
	float wedge = fill((ray - 0.23) * r * 0.45, px);
	base = mix(base, pattern_color, wedge * 0.62);
	foil = stroke(ray * r * 0.45, 0.0017, px);
	float v = chest ? p.z - 1.26 - 0.37 * x : waist - p.z - 0.12 - 0.4 * p.x;
	base = mix(base, vec3(0.125, 0.002, 0.027), fill(v, px));
	foil = mix(foil, max(stroke(v, 0.006, px), stroke(v + 0.016, 0.002, px)), fill(v - 0.007, px));
	// Embroidered seed stars sweep across the dark side panel.
	if (!chest) {
		vec2 local = vec2(p.x + 0.11, p.z - waist + 0.057);
		float small = min(star5(local, 0.024, 0.5), star5(local - vec2(0.055, -0.018), 0.015, 0.51));
		foil = max(foil, fill(small, px));
	}
	float radius = chest ? 0.067 : 0.053;
	patch(star5(q, radius, 0.52), 0.005, px, vec3(0.98, 0.81, 0.51), base, foil);
	foil = max(foil, fill(star5(q, radius * 0.68, 0.52), px));
	if (!chest) {
		foil = max(foil, stroke(waist - p.z - 0.009, 0.007, px));
	}
}

// Stacked padding framed by bound edges. Each pad carries its own emblem.
vec3 ring_pad(vec3 p, float px, out float foil) {
	vec2 q = vec2(abs(p.x) - 0.13, p.z - 0.54);
	float rim = abs(q.y) + 0.15 * abs(q.x);
	vec3 base = mix(pads_color, MIDNIGHT, fill(0.058 - rim, px));
	foil = max(stroke(rim - 0.059, 0.0035, px), stroke(abs(q.y) - 0.073, 0.003, px));
	if (p.y < -0.02) {
		float d = pattern_style == SUPERNOVA ? star5(q, 0.046, 0.5) : lightning(q * 1.83) / 1.83;
		if (pattern_style >= IRON) {
			d = insignia_d(q);
		} else if (pattern_style == VOLTAGE) {
			d = abs(abs(q.y + 0.38 * abs(q.x)) - 0.018) - 0.007;
		}
		patch(d, 0.004, px, pattern_color, base, foil);
	} else {
		base = mix(base, MIDNIGHT, fill(abs(q.y) - 0.039, px));
	}
	return base;
}

vec3 ring_boot(vec3 p, float px, out float foil) {
	float z = p.z;
	float arc = abs(atan(abs(p.x) - 0.14, 0.016 - p.y)) * 0.064;
	float cuff = boot_top - z;
	float vamp = max(arc - 0.039, 0.095 - z);
	vec3 base = mix(boots_color, pads_color, fill(vamp, px));
	foil = stroke(vamp, 0.0025, px);
	if (pattern_style == VOLTAGE || pattern_style == IRON || pattern_style == HAVOC) {
		// Three hook-and-loop straps on a shorter, lightweight boot.
		float strap = abs(mod(z + arc * 0.33, 0.069) - 0.0345) - 0.018;
		float edge = max(strap, max(arc - 0.093, 0.123 - z));
		base = mix(base, MIDNIGHT, fill(edge, px));
		foil = max(foil, stroke(edge, 0.003, px));
		base = mix(base, pattern_color, stroke(edge + 0.012, 0.003, px));
	} else {
		// the tongue under the laces
		float tongue = max(arc - 0.0135, max(-0.122 - p.y, 0.032 - cuff));
		base = mix(base, boots_color * 0.45, fill(tongue, px));
	}
	// Outside badges follow the shins as the legs bend.
	if (arc > 0.046 && z > 0.122) {
		vec2 q = vec2(arc - 0.097, z - boot_top + 0.153);
		float emblem = pattern_style == SUPERNOVA ? star5(q, 0.042, 0.46) : lightning(q);
		if (pattern_style >= IRON) {
			emblem = insignia_d(q);
		}
		patch(emblem, 0.003, px, pattern_color, base, foil);
	}
	float trim = min(abs(cuff - 0.016), abs(z - 0.043));
	base = mix(base, pads_color, fill(trim - 0.013, px));
	foil = max(foil, stroke(trim, 0.005, px));
	float toe = p.y + 0.12;
	base = mix(base, boots_color * 0.58, fill(toe, px));
	foil = max(foil, stroke(toe, 0.003, px));
	foil *= fill(0.027 - z, px);
	return mix(MIDNIGHT, base, fill(0.03 - z, px));
}

float ring_wraps(vec3 p, float px, inout vec3 base, out float foil) {
	vec3 q = vec3(abs(p.x), p.y, p.z) - vec3(0.21, 0.03, 1.52);
	float s = dot(q, vec3(0.765, -0.048, -0.642));
	float wrist = abs(s - 0.522) - (pattern_style == SUPERNOVA ? 0.077 : 0.064);
	float elbow = abs(s - 0.315) - 0.065;
#ifdef GEAR
	float edge = min(min(wrist, elbow), -0.002);
#else
	float edge = 1.0;       // painted on the skin: only Voltage's upper-arm band
#endif
	float rib = stroke(mod(s + q.y * 0.16, 0.017) - 0.0085, 0.0013, px);
	base = mix(pads_color, pattern_color, fill(edge + 0.024, px));
	base *= 1.0 - 0.26 * rib;
	foil = max(stroke(edge + 0.009, 0.004, px), stroke(edge + 0.022, 0.002, px));
	if (pattern_style == IRON || pattern_style == HAVOC) {
		float angle = atan(q.y + 0.048 * s, dot(q, vec3(0.643, 0.0, 0.766)));
		foil = max(foil, rivets(vec2(angle * 0.15 / PI, min(abs(s - 0.522), abs(s - 0.315))), px));
	}
	if (pattern_style == STORM && s < 0.4) {
		base = mix(pads_color, MIDNIGHT, fill(elbow + 0.025, px));
		foil = max(foil, stroke(elbow + 0.036, 0.003, px));
	}
	if (pattern_style == SUPERNOVA) {
		float angle = atan(q.y + 0.048 * s, dot(q, vec3(0.643, 0.0, 0.766)));
		vec2 tile = vec2((fract(angle / TAU * 5.0 + 0.5) - 0.5) * 0.057, s - 0.522);
		float badge = star5(tile, 0.023, 0.51);
		foil = max(foil, fill(badge, px));
	}
	if (pattern_style == VOLTAGE) {
		float band_d = abs(s - 0.158) - 0.023;
		base = mix(base, MIDNIGHT, fill(band_d, px));
		foil = max(foil, stroke(band_d + 0.007, 0.003, px));
		edge = min(edge, band_d + 1.0 - wristbands);
	}
	return fill(edge, px);
}

// Work with the existing garment masks so bare feet, singlets and tops
// still follow the editor's switches.
float apply_headliner_gear(vec3 p, float px, float arm, float lower, float shirt_m,
		float upper_m, float singlet_m, float tank_d, float top_m, float boot_m,
		float knee_m, inout vec3 col, out float foil) {
	float z = p.z;
	float ax = abs(p.x);
	float w = max(0.003, 0.5 * px);
	float gear = 0.0;
	float metal = 0.0;
	vec3 base = col;
	if (arm > 0.0) {
		gear = arm * ring_wraps(p, px, base, metal) * (1.0 - shirt_m);
	} else if (knee_m > 0.0) {
		base = ring_pad(p, px, metal);
		gear = knee_m;
	} else if (pattern_style == SURF && boots < 0.5 && z < 0.21 && wristbands > 0.5) {
		gear = band(z, 0.077, 0.19, w);
		base = mix(pads_color, pattern_color, stroke(z - 0.137, 0.021, px));
		metal = stroke(abs(z - 0.134) - 0.044, 0.004, px);
	} else if (boot_m > 0.0) {
		base = ring_boot(p, px, metal);
		gear = boot_m;
	} else {
		// Extend tights to the seat even where weights transition into the hips.
		float legs = lower * tights * band(z, boot_top, trunks_bottom, w);
		gear = max(max(upper_m, top_m), legs) * (1.0 - shirt_m);
		if (gear > 0.0) {
			base = mix(base, tights_color, legs);
			if (pattern_style == STORM) {
				storm_gear(p, px, base, metal);
			} else if (pattern_style == VOLTAGE) {
				voltage_gear(p, px, base, metal);
			} else if (pattern_style == SUPERNOVA) {
				nova_gear(p, px, top_m > 0.0, base, metal);
			} else if (pattern_style == IRON) {
				iron_gear(p, px, base, metal);
			} else if (pattern_style == CHECKMATE) {
				checkmate_gear(p, px, base, metal);
			} else if (pattern_style == SURF) {
				surf_gear(p, px, base, metal);
			} else if (pattern_style == HAVOC) {
				havoc_gear(p, px, top_m > 0.0, base, metal);
			} else if (pattern_style == LUNAR) {
				lunar_gear(p, px, base, metal);
			} else if (pattern_style >= CATHEDRAL) {
				signature_gear(p, px, base, metal);
			}
			metal = max(metal, singlet_m * stroke(tank_d + 0.005, 0.005, px));
			metal = max(metal, top_m * stroke(tank(p, 1.45, 1.345) + 0.005, 0.005, px));
			base *= weave(vec2(ax + p.y, z), px);
		}
	}
	foil = gear * metal;
	col = mix(col, mix(base, trim_color, metal), gear);
	return gear;
}
