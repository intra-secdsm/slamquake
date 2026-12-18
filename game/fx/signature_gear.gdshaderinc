// Indices follow WrestlerLook.pattern. Each emblem also fits the knee and boot patches.
const int CATHEDRAL = 16;
const int MARIGOLD = 17;
const int SPEEDWAY = 18;
const int MAGMA = 19;
const int PRISM = 20;

float signature_mark(vec2 q) {
	vec2 a = abs(q);
	if (pattern_style == CATHEDRAL) {
		// Pointed arch with a keyhole cut through its centre.
		float arch = max(a.x + 0.72 * max(0.0, q.y), -q.y * 0.8) - 0.034;
		float key = min(length(q - vec2(0, 0.009)) - 0.011, max(a.x - 0.005, a.y - 0.023));
		return max(arch, -key);
	}
	if (pattern_style == MARIGOLD) {
		float petals = cos(8.0 * atan(q.y, q.x));
		return max(length(q) - 0.036 - 0.008 * petals, 0.011 - length(q));
	}
	if (pattern_style == SPEEDWAY) {
		return max(abs(abs(q.x + 0.55 * q.y) - 0.016) - 0.008, a.y - 0.033);
	}
	if (pattern_style == MAGMA) {
		float hammer = min(max(a.x - 0.039, abs(q.y - 0.02) - 0.015),
				max(a.x - 0.008, abs(q.y + 0.016) - 0.026));
		return hammer;
	}
	return abs(a.x + a.y * 0.72 - 0.024) - 0.006;
}

void signature_gear(vec3 p, float px, inout vec3 base, out float foil) {
	float x = abs(p.x);
	float z = p.z;
	float y = z - waist;
	foil = 0.0;
	if (pattern_style == CATHEDRAL) {
		// Tall pointed windows, silver tracery and a linked belt.
		float pane = abs(mod(x + 0.045, 0.09) - 0.045);
		float arch = pane + 0.48 * max(0.0, z - 1.25 + 0.45 * x) - 0.038;
		float cut = max(arch, 1.085 - z);
		base = mix(base, pattern_color, fill(cut, px) * (0.22 + 0.6 * smoothstep(1.10, 1.36, z)));
		foil = max(stroke(cut, 0.003, px), stroke(x - 0.166 + 0.05 * sin(z * 9.0), 0.004, px));
		float link = length(vec2(pane, y + 0.015 - x * 0.25) * vec2(0.6, 1.0));
		foil = max(foil, stroke(link - 0.023, 0.004, px));
		patch(signature_mark(vec2(x, y) * 0.57) / 0.57, 0.005, px, pattern_color, base, foil);
	} else if (pattern_style == MARIGOLD) {
		// Scalloped cutwork, two rows of petals and a flower clasp.
		float row = z > 1.18 ? 1.348 : waist - 0.09;
		vec2 q = vec2(mod(p.x + 0.064, 0.128) - 0.064, z - row);
		float scallop = length(q) - 0.061;
		base = mix(base, pattern_color, fill(scallop, px));
		foil = stroke(scallop, 0.004, px);
		patch(signature_mark(q), 0.0025, px, trunks_color, base, foil);
		foil = max(foil, fill(length(q) - 0.010, px));
	} else if (pattern_style == SPEEDWAY) {
		// Checkerboard side stripes cut by a pair of racing chevrons.
		float lane = x - 0.135 - 0.26 * p.y;
		float tile = mod(floor(lane * 32.0) + floor(z * 32.0), 2.0);
		base = mix(base, mix(MIDNIGHT, trim_color, tile), fill(-lane, px));
		float chevron = abs(y + 0.193 - 0.49 * x) - 0.028;
		base = mix(base, pattern_color, fill(chevron, px));
		foil = max(stroke(chevron - 0.015, 0.005, px), stroke(lane, 0.006, px));
		patch(signature_mark(vec2(p.x, y + 0.08)), 0.004, px, trim_color, base, foil);
	} else if (pattern_style == MAGMA) {
		// Forged plates split by glowing seams. Zigzags run around the torso.
		float seam = z + 0.55 * abs(mod(p.x + p.y * 0.4, 0.145) - 0.0725);
		float vein = abs(mod(seam, 0.125) - 0.0625);
		base = mix(base, pattern_color, fill(vein - 0.018, px));
		foil = stroke(vein, 0.004, px);
		float belt = abs(y) - 0.062;
		base = mix(base, MIDNIGHT, fill(belt, px));
		foil = max(foil, stroke(belt, 0.005, px));
		patch(signature_mark(vec2(p.x, y)), 0.004, px, pattern_color, base, foil);
	} else {
		// Alternating ice facets and a diagonal cut through the hip.
		float u = (p.x + 0.45 * p.y) * 13.0 + z * 4.0;
		float v = z * 7.0 - p.x * 5.0;
		float light = hash2(floor(vec2(u, v))) * 0.58 + 0.29 * step(fract(u), fract(v));
		base = mix(base, pattern_color, light);
		float sash = abs(y + 0.13 - 0.62 * p.x) - 0.042;
		base = mix(base, MIDNIGHT, fill(sash, px));
		foil = stroke(sash, 0.005, px);
		patch(signature_mark(vec2(p.x, y + 0.13)), 0.003, px, trim_color, base, foil);
	}
}
