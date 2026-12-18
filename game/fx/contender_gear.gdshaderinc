// Body-space motifs for the second group of headliners. Indices follow WrestlerLook.
const int IRON = 11;
const int CHECKMATE = 12;
const int SURF = 13;
const int HAVOC = 14;
const int LUNAR = 15;

float crescent(vec2 q) {
	return max(length(q) - 0.047, 0.042 - length(q - vec2(0.019, 0.015)));
}

float rook(vec2 q) {
	q.x = abs(q.x);
	float tower = max(q.x - 0.019 + 0.15 * q.y, abs(q.y) - 0.033);
	float foot = max(q.x - 0.033, abs(q.y + 0.035) - 0.009);
	float crown = max(q.x - 0.032, abs(q.y - 0.03) - 0.015);
	float cut = max(abs(q.x - 0.012) - 0.005, 0.031 - q.y);
	return max(min(min(tower, foot), crown), -cut);
}

float broken_heart(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y);
	float lobe = length(q - vec2(0.019, 0.016)) - 0.024;
	float tip = max(q.x * 0.8 - q.y * 0.6 - 0.028, q.y - 0.01);
	float split = abs(p.x - 0.38 * p.y + 0.008 * sign(p.y)) - 0.003;
	return max(min(lobe, tip), -split);
}

float rivets(vec2 q, float px) {
	float d = length(vec2(mod(q.x + 0.015, 0.03) - 0.015, q.y));
	return fill(d - 0.005, px);
}

// Each applique fits in a 10 cm patch. Reuse them on the knee and boot panels.
float insignia_d(vec2 q) {
	if (pattern_style >= CATHEDRAL) {
		return signature_mark(q);
	}
	if (pattern_style == IRON) {
		// Steel I-beam.
		return max(min(abs(q.x) - 0.012, max(abs(q.x) - 0.037, 0.024 - abs(q.y))), abs(q.y) - 0.042);
	}
	if (pattern_style == CHECKMATE) {
		return rook(q);
	}
	if (pattern_style == HAVOC) {
		return broken_heart(q);
	}
	if (pattern_style == LUNAR) {
		return crescent(q);
	}
	return length(q) - 0.038;
}

void iron_gear(vec3 p, float px, inout vec3 base, out float foil) {
	// Riveted chest chevrons, side vents and a wide power belt.
	float x = abs(p.x);
	float y = p.z - waist;
	float v = p.z - 1.252 - 0.63 * x;
	float rail = min(abs(v) - 0.039, 0.14 - x);
	base = mix(base, pattern_color, fill(rail, px));
	float cut = mod(p.z - 0.43 * x, 0.043) - 0.0215;
	base = mix(base, MIDNIGHT, stroke(cut, 0.009, px) * fill(0.136 - x, px));
	foil = max(stroke(rail, 0.004, px), stroke(v + 0.058, 0.003, px));
	patch(insignia_d(vec2(x, p.z - 1.283) * 0.7) / 0.7, 0.006, px, trim_color, base, foil);
	float belt_d = abs(y + 0.062) - 0.055;
	if (belt_d < px) {
		float plate = max(x - 0.074, abs(y + 0.062) - 0.042) + 0.2 * max(x - 0.04, 0.0);
		base = mix(MIDNIGHT, pattern_color, fill(plate, px));
		foil = max(stroke(plate, 0.005, px), stroke(belt_d + 0.006, 0.002, px));
		foil = max(foil, rivets(vec2(x, abs(y + 0.062) - 0.019), px));
	}
	foil = max(foil, stroke(p.z - trunks_bottom - 0.016, 0.004, px));
}

void checkmate_gear(vec3 p, float px, inout vec3 base, out float foil) {
	float x = abs(p.x);
	float z = p.z;
	float v = z - 1.115 - 0.65 * x;
	float panel = min(abs(v) - 0.056, 0.137 - x);
	// Follow the outside of the leg around to the back.
	vec2 tile = vec2(x - p.y * 0.72, z) / 0.04;
	float check = mod(floor(tile.x) + floor(tile.y), 2.0);
	vec2 cell = abs(fract(tile) - 0.5);
	check = mix(0.5, check, fill((max(cell.x, cell.y) - 0.5) * 0.04, px * 2.0));
	base = mix(base, mix(MIDNIGHT, pattern_color, check), fill(panel, px));
	foil = max(stroke(panel, 0.005, px), stroke(panel - 0.014, 0.002, px));
	vec2 q = vec2(x, z - 1.28);
	float shield = max(x + 0.38 * abs(q.y) - 0.093, abs(q.y) - 0.092);
	patch(shield, 0.004, px, MIDNIGHT, base, foil);
	patch(rook(q * 0.68) / 0.68, 0.003, px, pattern_color, base, foil);
	float hem = z - trunks_bottom;
	base = mix(base, MIDNIGHT, fill(hem - 0.036, px));
	foil = max(foil, stroke(hem - 0.027, 0.004, px));
}

void surf_gear(vec3 p, float px, inout vec3 base, out float foil) {
	// Sunset fading to coral. The wave wraps continuously around both legs.
	float y = p.z - trunks_bottom;
	float x = p.x;
	base = mix(base * vec3(0.88, 0.12, 0.28), base, smoothstep(0.06, 0.31, y));
	vec2 sun = vec2(x - 0.089, y - 0.221);
	float slats = stroke(mod(y, 0.014) - 0.007, 0.0046, px);
	foil = fill(length(sun) - 0.077, px) * max(slats, step(0.212, y));
	float wave = y - 0.118 + 0.43 * x - 0.017 * sin(28.0 * x);
	float curl = crescent(rot(vec2(x + 0.085, y - 0.19) * 0.58, 1.2)) / 0.58;
	float edge = min(wave, curl);
	base = mix(base, pattern_color, fill(edge, px));
	foil = mix(foil, stroke(edge, 0.006, px), fill(edge - 0.01, px));
	float swell = y - 0.074 + 0.034 * sin(x * 22.0);
	base = mix(base, pads_color, fill(swell, px));
	foil = max(foil, max(stroke(swell, 0.003, px), stroke(y - 0.012, 0.004, px)));
	float belt_d = waist - p.z - 0.039;
	base = mix(base, pads_color, fill(belt_d, px));
	foil = mix(foil, stroke(belt_d, 0.004, px), fill(belt_d - 0.006, px));
	if (p.y < 0.0) {
		vec2 tie = vec2(abs(x), waist - p.z);
		foil = max(foil, fill(segment(tie, vec2(0.02, 0.01), vec2(0.0, 0.033)) - 0.003, px));
		foil = max(foil, fill(segment(tie, vec2(0.0, 0.033), vec2(0.019, 0.08)) - 0.003, px));
	}
}

void havoc_gear(vec3 p, float px, bool chest, inout vec3 base, out float foil) {
	float x = abs(p.x);
	float z = p.z;
	float slash = chest ? z - 1.278 - 0.64 * x : z - 0.895 + 0.52 * p.x;
	// Torn diagonal stripes over a mesh insert.
	float lattice = min(abs(mod(z + p.y + x, 0.021) - 0.0105), abs(mod(z - p.y - x, 0.021) - 0.0105));
	base = mix(base, MIDNIGHT, stroke(lattice, 0.002, px));
	float strap = abs(slash) - 0.025;
	base = mix(base, pattern_color, fill(strap, px));
	base = mix(base, pattern_color, stroke(slash - 0.052, 0.006, px));
	foil = rivets(vec2(p.x, slash), px);
	if (chest) {
		patch(broken_heart(vec2(p.x, z - 1.358) * 0.51) / 0.51, 0.005, px, pattern_color, base, foil);
	} else {
		float belt_d = abs(z - waist + 0.032) - 0.032;
		base = mix(base, MIDNIGHT, fill(belt_d, px));
		foil = max(foil, max(rivets(vec2(x, belt_d + 0.02), px), stroke(belt_d, 0.003, px)));
		patch(broken_heart(vec2(p.x, z - waist + 0.047)), 0.004, px, pattern_color, base, foil);
		float straps = abs(abs(z - 0.712 - 0.24 * p.x) - 0.035);
		base = mix(base, pattern_color, stroke(straps, 0.014, px));
		foil = max(foil, stroke(straps - 0.013, 0.002, px));
	}
}

// A field of four-pointed stars, with the fine ones fading out at match distance.
float starlight(vec2 uv, float px) {
	vec2 cell = floor(uv);
	vec2 q = fract(uv) - 0.5 + 0.45 * (vec2(hash2(cell), hash2(cell + 3.0)) - 0.5);
	float star = (abs(q.x) + abs(q.y) - 0.16 + 2.1 * min(abs(q.x), abs(q.y)));
	return fill(star * 0.044, px) * (1.0 - smoothstep(0.004, 0.015, px)) * step(0.4, hash2(cell + 1.0));
}

void lunar_gear(vec3 p, float px, inout vec3 base, out float foil) {
	float x = abs(p.x);
	float z = p.z;
	float ray = z - 1.04 - x * 0.85;
	base = mix(base, pattern_color, fill(abs(ray) - 0.046, px));
	float side = x - 0.142 + 0.03 * cos(16.0 * z);
	base += pattern_color * 0.35 * fill(-side, px);
	foil = max(stroke(abs(ray) - 0.062, 0.0035, px), stroke(side, 0.004, px));
	foil = max(foil, starlight(vec2(p.x + 0.5 * p.y, z) * 18.0, px));
	// Moon surrounded by a clock dial. Every third hour has a longer index.
	vec2 q = p.xz - vec2(0.0, 1.259);
	float r = length(q);
	if (r < 0.143) {
		float t = atan(q.x, q.y) * 12.0 / TAU;
		float tick = abs(fract(t + 0.5) - 0.5) * 0.061;
		float inner = abs(mod(t + 1.5, 3.0) - 1.5) < 0.25 ? 0.092 : 0.103;
		base = mix(base, MIDNIGHT, fill(r - 0.126, px));
		foil = mix(foil, max(stroke(r - 0.123, 0.004, px), stroke(tick, 0.003, px) *
			band(r, inner, 0.117, px)), fill(r - 0.134, px));
		patch(crescent(q * 0.57) / 0.57, 0.004, px, pattern_color, base, foil);
		foil = max(foil, fill(star5(q - vec2(0.032, 0.027), 0.03, 0.36), px));
	}
}

void punk_paint(vec2 h, float px, float lip, inout vec3 col, out float paint) {
	vec2 q = vec2(abs(h.x), h.y) - vec2(0.035, 1.792);
	float wing = max(abs(q.y - q.x * 0.42) - 0.019 + 0.25 * q.x, abs(q.x - 0.021) - 0.041);
	float slash = max(abs(q.x + q.y * 0.46) - 0.006 - 0.09 * q.y, abs(q.y + 0.015) - 0.035);
	paint = fill(min(wing - 0.004, slash), px);
	col = mix(col, paint_color2, max(paint, lip));
	col = mix(col, paint_color, fill(wing, px));
	paint = max(paint, lip);
}

float eclipse_mask(vec2 h, float ax, float arm, float px, inout vec3 col, inout float foil) {
	float z = h.y;
	float edge = 1.48 + 0.84 * ax - z;
	float eye = ellipse(rot(h - vec2(0.033, 1.792), -0.28), vec2(0.021, 0.009));
	float mask = (1.0 - arm) * fill(max(edge, -eye), px);
	float arch = z - 1.746 - 0.55 * h.x;
	float cheek = z - 1.677 - 0.77 * h.x;
	vec3 base = mix(MIDNIGHT, mask_color, fill(abs(cheek) - 0.027, px));
	float silver = max(stroke(arch, 0.003, px), stroke(cheek + 0.027, 0.003, px));
	if (z > 1.634) {
		// Pointed eye panels, radiating toward the temples.
		float panel = abs(z - 1.781 - 0.41 * h.x) - 0.026 - 0.07 * h.x;
		base = mix(base, mask_color * 0.44, fill(panel, px));
		silver = max(silver, max(stroke(panel, 0.003, px), stroke(eye, 0.003, px)));
		float seam = h.x - 0.012 - 0.18 * (1.754 - z);
		silver = max(silver, stroke(seam, 0.0018, px) * band(z, 1.69, 1.75, px));
	} else {
		float collar = edge + 0.046;
		base = mix(base, mask_color * 0.58, fill(-collar, px));
		silver = max(stroke(collar, 0.003, px), stroke(edge + 0.006, 0.004, px));
	}
	base += mask_color * 0.38 * smoothstep(0.083, 0.21, h.x);
	silver = max(silver, starlight(h * 30.0, px) * band(h.x, 0.1, 0.28, px));
	if (h.x > 0.27) {
		base = laces(vec2(PI * 0.1 - h.x, z), px, base, silver);
	}
	float fade = 1.0 - smoothstep(1.866, 1.892, z);
	base = mix(MIDNIGHT, base, fade);
	silver *= fade;
	col = mix(col, mix(base, mask_trim, silver), mask);
	foil = mix(foil, silver, mask);
	return mask;
}
